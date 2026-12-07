-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: RENEGOCIACOES
-- ETAPA 01: DIAGNOSTICO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- 01. Estrutura da tabela

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw', 'renegociacoes'
);


-- 02. Valores ausentes

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw', 'renegociacoes'
);


-- 03. Duplicidades

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw',
    'renegociacoes',
    'renegociacao_id'
);


-- 04. Integridade referencial RAW

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'renegociacoes', 'contrato_id',
    'nexo_raw', 'contratos', 'contrato_id'
);


-- 05. Integridade referencial STAGING

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'renegociacoes', 'contrato_id',
    'nexo_staging', 'contratos', 'contrato_id'
);


-- 06. Integridade referencial QUARANTINE

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'renegociacoes', 'contrato_id',
    'nexo_quarantine', 'contratos', 'contrato_id'
);


-- 07. Status das renegociacoes

SELECT
    nexo_utils.fn_tratar_texto(
        status_renegociacao
    ) AS status_renegociacao,

    COUNT(*) AS quantidade

FROM nexo_raw.renegociacoes

GROUP BY 1
ORDER BY quantidade DESC;


-- 08. Motivos das renegociacoes

SELECT
    nexo_utils.fn_tratar_texto(
        motivo_renegociacao
    ) AS motivo_renegociacao,

    COUNT(*) AS quantidade

FROM nexo_raw.renegociacoes

GROUP BY 1
ORDER BY quantidade DESC;


-- 09. Amostra dos registros

SELECT *
FROM nexo_raw.renegociacoes
LIMIT 15;

CREATE OR REPLACE VIEW
    nexo_staging.vw_renegociacoes_tratadas AS

SELECT

    nexo_utils.fn_tratar_identificador(
        renegociacao_id
    ) AS renegociacao_id,

    nexo_utils.fn_tratar_identificador(
        contrato_id
    ) AS contrato_id,

    nexo_utils.fn_tratar_data(
        data_renegociacao
    ) AS data_renegociacao,

    nexo_utils.fn_tratar_monetario(
        saldo_anterior
    ) AS saldo_anterior,

    nexo_utils.fn_tratar_monetario(
        valor_renegociado
    ) AS valor_renegociado,

    nexo_utils.fn_tratar_inteiro(
        novo_prazo_meses
    ) AS novo_prazo_meses,

    nexo_utils.fn_tratar_percentual(
        nova_taxa_mensal
    ) AS nova_taxa_mensal,

    nexo_utils.fn_tratar_texto(
        motivo_renegociacao
    ) AS motivo_renegociacao,

    nexo_utils.fn_tratar_texto(
        status_renegociacao
    ) AS status_renegociacao

FROM nexo_raw.renegociacoes;

-- =====================================================
-- VALIDACAO FINANCEIRA
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    SUM(data_renegociacao IS NULL)
        AS datas_ausentes_ou_invalidas,

    SUM(saldo_anterior IS NULL)
        AS saldos_ausentes_ou_invalidos,

    SUM(valor_renegociado IS NULL)
        AS valores_ausentes_ou_invalidos,

    SUM(novo_prazo_meses IS NULL)
        AS prazos_ausentes_ou_invalidos,

    SUM(nova_taxa_mensal IS NULL)
        AS taxas_ausentes_ou_invalidas,

    SUM(saldo_anterior <= 0)
        AS saldos_nao_positivos,

    SUM(valor_renegociado <= 0)
        AS valores_nao_positivos,

    SUM(novo_prazo_meses <= 0)
        AS prazos_nao_positivos,

    SUM(nova_taxa_mensal < 0)
        AS taxas_negativas,

    SUM(nova_taxa_mensal = 0)
        AS taxas_zeradas,

    SUM(nova_taxa_mensal > 10)
        AS taxas_acima_de_10_pct,

    SUM(valor_renegociado > saldo_anterior)
        AS renegociacoes_com_acrescimo,

    SUM(valor_renegociado < saldo_anterior)
        AS renegociacoes_com_reducao,

    SUM(valor_renegociado = saldo_anterior)
        AS renegociacoes_sem_variacao,

    SUM(saldo_anterior)
        AS total_saldo_anterior,

    SUM(valor_renegociado)
        AS total_renegociado,

    MIN(novo_prazo_meses)
        AS menor_prazo,

    MAX(novo_prazo_meses)
        AS maior_prazo,

    MIN(nova_taxa_mensal)
        AS menor_taxa,

    MAX(nova_taxa_mensal)
        AS maior_taxa

FROM nexo_staging.vw_renegociacoes_tratadas\G

WITH contratos AS (

    SELECT

        contrato_id,

        COUNT(*) AS quantidade

    FROM nexo_staging.vw_renegociacoes_tratadas

    GROUP BY contrato_id

)

SELECT

    COUNT(*) AS contratos_renegociados,

    SUM(quantidade = 1)
        AS renegociacao_unica,

    SUM(quantidade > 1)
        AS multiplas_renegociacoes,

    MAX(quantidade)
        AS maior_quantidade_renegociacoes

FROM contratos\G

SELECT

    c.status_contrato,

    r.status_renegociacao,

    COUNT(*) AS quantidade,

    SUM(
        r.data_renegociacao < c.data_inicio
    ) AS datas_anteriores_inicio,

    SUM(
        r.data_renegociacao >
        c.data_vencimento_final
    ) AS datas_apos_vencimento,

    SUM(
        r.saldo_anterior > c.valor_contratado
    ) AS saldo_acima_principal,

    SUM(
        r.nova_taxa_mensal > c.taxa_mensal
    ) AS taxas_aumentadas,

    SUM(
        r.nova_taxa_mensal < c.taxa_mensal
    ) AS taxas_reduzidas,

    SUM(
        r.nova_taxa_mensal = c.taxa_mensal
    ) AS taxas_mantidas,

    SUM(r.saldo_anterior)
        AS total_saldo_anterior,

    SUM(r.valor_renegociado)
        AS total_renegociado

FROM nexo_staging.vw_renegociacoes_tratadas AS r

INNER JOIN nexo_staging.contratos AS c

    ON r.contrato_id = c.contrato_id

GROUP BY
    c.status_contrato,
    r.status_renegociacao;

