-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: PARCELAS
-- ETAPA 01: DIAGNOSTICO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- 01. Diagnostico estrutural

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw', 'parcelas'
);


-- 02. Valores ausentes

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw', 'parcelas'
);


-- 03. Duplicidade da chave primaria

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw', 'parcelas', 'parcela_id'
);


-- 04. Integridade referencial

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'parcelas', 'contrato_id',
    'nexo_staging', 'contratos', 'contrato_id'
);


-- 05. Distribuicao dos status

SELECT
    nexo_utils.fn_tratar_texto(status_parcela)
        AS status_parcela,

    COUNT(*) AS quantidade

FROM nexo_raw.parcelas

GROUP BY 1

ORDER BY quantidade DESC;


-- 06. Duplicidade da chave composta

WITH parcelas AS (

    SELECT
        nexo_utils.fn_tratar_identificador(
            contrato_id
        ) AS contrato_id,

        nexo_utils.fn_tratar_inteiro(
            numero_parcela
        ) AS numero_parcela

    FROM nexo_raw.parcelas

)

SELECT
    contrato_id,
    numero_parcela,
    COUNT(*) AS quantidade

FROM parcelas

GROUP BY contrato_id, numero_parcela

HAVING COUNT(*) > 1;


-- 07. Amostra dos dados originais

SELECT *

FROM nexo_raw.parcelas

LIMIT 10;

-- =====================================================
-- 08. DIAGNOSTICO FINANCEIRO E CONVERSAO
-- =====================================================

WITH parcelas AS (

    SELECT

        nexo_utils.fn_tratar_inteiro(
            numero_parcela
        ) AS numero_parcela,

        nexo_utils.fn_tratar_data(
            data_vencimento
        ) AS data_vencimento,

        nexo_utils.fn_tratar_monetario(
            valor_principal
        ) AS valor_principal,

        nexo_utils.fn_tratar_monetario(
            valor_juros
        ) AS valor_juros,

        nexo_utils.fn_tratar_monetario(
            valor_parcela
        ) AS valor_parcela,

        nexo_utils.fn_tratar_monetario(
            saldo_devedor
        ) AS saldo_devedor,

        nexo_utils.fn_tratar_inteiro(
            dias_atraso
        ) AS dias_atraso

    FROM nexo_raw.parcelas

)

SELECT

    COUNT(*) AS total_registros,

    SUM(numero_parcela IS NULL)
        AS numero_invalido,

    SUM(data_vencimento IS NULL)
        AS datas_invalidas,

    SUM(valor_principal IS NULL)
        AS principal_invalido,

    SUM(valor_juros IS NULL)
        AS juros_invalidos,

    SUM(valor_parcela IS NULL)
        AS parcela_invalida,

    SUM(saldo_devedor IS NULL)
        AS saldo_invalido,

    SUM(dias_atraso IS NULL)
        AS dias_atraso_invalidos,

    SUM(numero_parcela <= 0)
        AS numeracao_nao_positiva,

    SUM(valor_principal <= 0)
        AS principal_nao_positivo,

    SUM(valor_juros < 0)
        AS juros_negativos,

    SUM(valor_parcela <= 0)
        AS parcelas_nao_positivas,

    SUM(saldo_devedor < 0)
        AS saldos_negativos,

    SUM(dias_atraso < 0)
        AS atrasos_negativos,

    SUM(
        ABS(
            valor_principal
            + valor_juros
            - valor_parcela
        ) > 0.01
    ) AS divergencias_financeiras,

    SUM(valor_principal)
        AS total_principal,

    SUM(valor_juros)
        AS total_juros,

    SUM(valor_parcela)
        AS total_parcelas,

    SUM(saldo_devedor)
        AS total_saldo_devedor

FROM parcelas\G

-- =====================================================
-- 09. CONCILIACAO ENTRE CONTRATOS E PARCELAS
-- =====================================================

WITH parcelas AS (

    SELECT

        nexo_utils.fn_tratar_identificador(
            contrato_id
        ) AS contrato_id,

        COUNT(*) AS quantidade_real,

        COUNT(DISTINCT
            nexo_utils.fn_tratar_inteiro(
                numero_parcela
            )
        ) AS numeros_distintos,

        MIN(
            nexo_utils.fn_tratar_inteiro(
                numero_parcela
            )
        ) AS primeira_parcela,

        MAX(
            nexo_utils.fn_tratar_inteiro(
                numero_parcela
            )
        ) AS ultima_parcela,

        SUM(
            nexo_utils.fn_tratar_monetario(
                valor_principal
            )
        ) AS total_principal

    FROM nexo_raw.parcelas

    GROUP BY 1

)

SELECT

    COUNT(*) AS contratos_analisados,

    SUM(p.contrato_id IS NULL)
        AS contratos_sem_parcelas,

    SUM(
        c.quantidade_parcelas
        <> COALESCE(p.quantidade_real, 0)
    ) AS divergencia_quantidade,

    SUM(
        p.numeros_distintos <> p.quantidade_real
        OR p.primeira_parcela <> 1
        OR p.ultima_parcela <> c.quantidade_parcelas
    ) AS divergencia_numeracao,

    SUM(
        ABS(
            c.valor_contratado - p.total_principal
        ) > 0.01
    ) AS divergencia_principal

FROM nexo_staging.contratos AS c

LEFT JOIN parcelas AS p
    ON c.contrato_id = p.contrato_id\G

    