-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: RECEITAS_FINANCEIRAS
-- DIAGNOSTICO CONSOLIDADO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- 01. DIAGNOSTICO PADRAO

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw', 'receitas_financeiras'
);

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw', 'receitas_financeiras'
);

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw', 'receitas_financeiras', 'receita_id'
);

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'receitas_financeiras', 'operacao_id',
    'nexo_raw', 'operacoes_credito', 'operacao_id'
);

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'receitas_financeiras', 'operacao_id',
    'nexo_staging', 'operacoes_credito', 'operacao_id'
);


-- 02. PADRONIZACAO PRELIMINAR

CREATE OR REPLACE VIEW
    nexo_staging.vw_receitas_financeiras_tratados AS

SELECT

    nexo_utils.fn_tratar_identificador(receita_id)
        AS receita_id,

    nexo_utils.fn_tratar_identificador(operacao_id)
        AS operacao_id,

    nexo_utils.fn_tratar_data(data_receita)
        AS data_receita,

    nexo_utils.fn_tratar_texto(tipo_receita)
        AS tipo_receita,

    nexo_utils.fn_tratar_monetario(valor_bruto)
        AS valor_bruto,

    nexo_utils.fn_tratar_monetario(impostos_estimados)
        AS impostos_estimados,

    nexo_utils.fn_tratar_monetario(valor_liquido)
        AS valor_liquido,

    nexo_utils.fn_tratar_texto(status_receita)
        AS status_receita

FROM nexo_raw.receitas_financeiras;


-- 03. PERFIL CONSOLIDADO

SELECT

    COUNT(*) AS total_registros,

    COUNT(DISTINCT receita_id)
        AS receitas_distintas,

    COUNT(DISTINCT operacao_id)
        AS operacoes_distintas,

    MIN(CHAR_LENGTH(receita_id))
        AS tamanho_minimo_id,

    MAX(CHAR_LENGTH(receita_id))
        AS tamanho_maximo_id,

    SUM(receita_id IS NULL)
        AS ids_ausentes,

    SUM(data_receita IS NULL)
        AS datas_invalidas,

    SUM(tipo_receita IS NULL)
        AS tipos_ausentes,

    SUM(status_receita IS NULL)
        AS status_ausentes,

    SUM(valor_bruto IS NULL)
        AS valores_brutos_ausentes,

    SUM(impostos_estimados IS NULL)
        AS impostos_ausentes,

    SUM(valor_liquido IS NULL)
        AS valores_liquidos_ausentes,

    MIN(data_receita)
        AS primeira_receita,

    MAX(data_receita)
        AS ultima_receita

FROM nexo_staging.vw_receitas_financeiras_tratados;


-- 04. CONCILIACAO FINANCEIRA

SELECT

    SUM(valor_bruto)
        AS total_bruto,

    SUM(impostos_estimados)
        AS total_impostos,

    SUM(valor_liquido)
        AS total_liquido,

    SUM(

        CASE

            WHEN valor_bruto IS NOT NULL
                AND impostos_estimados IS NOT NULL

            THEN valor_bruto - impostos_estimados

        END

    ) AS total_liquido_calculado,

    SUM(

        valor_liquido -
        (valor_bruto - impostos_estimados)

    ) AS diferenca_financeira,

    SUM(

        ABS(
            valor_liquido -
            (valor_bruto - impostos_estimados)
        )

    ) AS diferenca_absoluta_total,

    SUM(

        ABS(
            valor_liquido -
            (valor_bruto - impostos_estimados)
        ) > 0.01

    ) AS registros_divergentes,

    SUM(valor_bruto < 0)
        AS valores_brutos_negativos,

    SUM(valor_bruto = 0)
        AS valores_brutos_zerados,

    SUM(impostos_estimados < 0)
        AS impostos_negativos,

    SUM(impostos_estimados > valor_bruto)
        AS impostos_superiores_receita,

    SUM(valor_liquido < 0)
        AS valores_liquidos_negativos,

    SUM(valor_liquido > valor_bruto)
        AS valores_liquidos_superiores_bruto

FROM nexo_staging.vw_receitas_financeiras_tratados;


-- 05. DISTRIBUICAO FINANCEIRA

SELECT

    tipo_receita,

    status_receita,

    COUNT(*) AS quantidade,

    SUM(valor_bruto)
        AS receita_bruta,

    SUM(impostos_estimados)
        AS impostos,

    SUM(valor_liquido)
        AS receita_liquida,

    SUM(

        ABS(
            valor_liquido -
            (valor_bruto - impostos_estimados)
        ) > 0.01

    ) AS divergencias

FROM nexo_staging.vw_receitas_financeiras_tratados

GROUP BY
    tipo_receita,
    status_receita

ORDER BY
    tipo_receita,
    quantidade DESC;


-- 06. INTEGRIDADE REFERENCIAL E FINANCEIRA

WITH operacoes_raw AS (

    SELECT DISTINCT

        nexo_utils.fn_tratar_identificador(operacao_id)
            AS operacao_id

    FROM nexo_raw.operacoes_credito

),

base AS (

    SELECT

        r.*,

        o.status_operacao,

        o.data_solicitacao,

        o.data_liberacao,

        CASE

            WHEN r.operacao_id IS NULL
                THEN 'AUSENTE'

            WHEN o.operacao_id IS NOT NULL
                THEN 'STAGING'

            WHEN ro.operacao_id IS NOT NULL
                THEN 'RAW_NAO_APROVADA'

            ELSE 'INEXISTENTE'

        END AS origem_operacao

    FROM nexo_staging.vw_receitas_financeiras_tratados r

    LEFT JOIN nexo_staging.operacoes_credito o
        ON r.operacao_id = o.operacao_id

    LEFT JOIN operacoes_raw ro
        ON r.operacao_id = ro.operacao_id

)

SELECT

    origem_operacao,

    status_operacao,

    status_receita,

    COUNT(*) AS quantidade,

    SUM(valor_bruto)
        AS total_bruto,

    SUM(valor_liquido)
        AS total_liquido,

    SUM(

        CASE

            WHEN data_receita < data_solicitacao
                THEN 1

            ELSE 0

        END

    ) AS receitas_anteriores_solicitacao,

    SUM(

        CASE

            WHEN data_receita < data_liberacao
                THEN 1

            ELSE 0

        END

    ) AS receitas_anteriores_liberacao

FROM base

GROUP BY

    origem_operacao,

    status_operacao,

    status_receita;


-- 07. DUPLICIDADES POR IDENTIFICADOR

WITH versoes AS (

    SELECT DISTINCT

        receita_id,
        operacao_id,
        data_receita,
        tipo_receita,
        valor_bruto,
        impostos_estimados,
        valor_liquido,
        status_receita

    FROM nexo_staging.vw_receitas_financeiras_tratados

),

registros AS (

    SELECT

        receita_id,

        COUNT(*) AS quantidade_registros

    FROM nexo_staging.vw_receitas_financeiras_tratados

    WHERE receita_id IS NOT NULL

    GROUP BY receita_id

    HAVING COUNT(*) > 1

),

controle AS (

    SELECT

        receita_id,

        COUNT(*) AS quantidade_versoes

    FROM versoes

    GROUP BY receita_id

)

SELECT

    r.receita_id,

    r.quantidade_registros,

    c.quantidade_versoes,

    CASE

        WHEN c.quantidade_versoes = 1
            THEN 'IDENTICA'

        ELSE 'DIVERGENTE'

    END AS classificacao

FROM registros r

INNER JOIN controle c
    ON r.receita_id = c.receita_id;


-- 08. AMOSTRA DE INCONSISTENCIAS FINANCEIRAS

SELECT

    receita_id,

    operacao_id,

    tipo_receita,

    status_receita,

    valor_bruto,

    impostos_estimados,

    valor_liquido,

    valor_bruto - impostos_estimados
        AS valor_liquido_calculado,

    valor_liquido -
        (valor_bruto - impostos_estimados)
        AS diferenca_financeira

FROM nexo_staging.vw_receitas_financeiras_tratados

WHERE

    valor_bruto IS NULL

    OR impostos_estimados IS NULL

    OR valor_liquido IS NULL

    OR valor_bruto <= 0

    OR impostos_estimados < 0

    OR impostos_estimados > valor_bruto

    OR valor_liquido < 0

    OR valor_liquido > valor_bruto

    OR ABS(

        valor_liquido -
        (valor_bruto - impostos_estimados)

    ) > 0.01

ORDER BY ABS(

    valor_liquido -
    (valor_bruto - impostos_estimados)

) DESC

LIMIT 20;


-- FIM DO DIAGNOSTICO

