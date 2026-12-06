-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- TABELA: OPERACOES_CREDITO
-- METODOLOGIA: ELT OTIMIZADO
-- ETAPA 01: DIAGNÓSTICO CONSOLIDADO
-- =====================================================

USE nexo_raw;

-- 1. Estrutura da tabela

DESCRIBE nexo_raw.operacoes_credito;

-- 2. Quantidade e unicidade dos registros

SELECT
    COUNT(*) AS total_registros,

    COUNT(DISTINCT
        nexo_utils.fn_tratar_identificador(operacao_id)
    ) AS operacoes_unicas,

    COUNT(DISTINCT
        nexo_utils.fn_tratar_identificador(empresa_id)
    ) AS empresas_distintas,

    COUNT(DISTINCT
        nexo_utils.fn_tratar_identificador(analise_id)
    ) AS analises_distintas

FROM nexo_raw.operacoes_credito\G


-- 3. Diagnóstico de valores ausentes

SELECT

    SUM(NULLIF(TRIM(operacao_id), '') IS NULL)
        AS operacao_id,

    SUM(NULLIF(TRIM(empresa_id), '') IS NULL)
        AS empresa_id,

    SUM(NULLIF(TRIM(analise_id), '') IS NULL)
        AS analise_id,

    SUM(NULLIF(TRIM(tipo_operacao), '') IS NULL)
        AS tipo_operacao,

    SUM(NULLIF(TRIM(data_solicitacao), '') IS NULL)
        AS data_solicitacao,

    SUM(NULLIF(TRIM(data_aprovacao), '') IS NULL)
        AS data_aprovacao,

    SUM(NULLIF(TRIM(data_liberacao), '') IS NULL)
        AS data_liberacao,

    SUM(NULLIF(TRIM(valor_solicitado), '') IS NULL)
        AS valor_solicitado,

    SUM(NULLIF(TRIM(valor_aprovado), '') IS NULL)
        AS valor_aprovado,

    SUM(NULLIF(TRIM(taxa_juros_mensal), '') IS NULL)
        AS taxa_juros_mensal,

    SUM(NULLIF(TRIM(prazo_meses), '') IS NULL)
        AS prazo_meses,

    SUM(NULLIF(TRIM(valor_total_contratado), '') IS NULL)
        AS valor_total_contratado,

    SUM(NULLIF(TRIM(status_operacao), '') IS NULL)
        AS status_operacao

FROM nexo_raw.operacoes_credito\G


-- 4. Identificação de duplicidades

SELECT

    nexo_utils.fn_tratar_identificador(operacao_id)
        AS operacao_id,

    COUNT(*) AS quantidade

FROM nexo_raw.operacoes_credito

GROUP BY
    nexo_utils.fn_tratar_identificador(operacao_id)

HAVING COUNT(*) > 1;


-- 5. Categorias de operações

SELECT

    nexo_utils.fn_tratar_texto(tipo_operacao)
        AS tipo_operacao,

    COUNT(*) AS quantidade

FROM nexo_raw.operacoes_credito

GROUP BY
    nexo_utils.fn_tratar_texto(tipo_operacao)

ORDER BY quantidade DESC;


-- 6. Categorias de status

SELECT

    nexo_utils.fn_tratar_texto(status_operacao)
        AS status_operacao,

    COUNT(*) AS quantidade

FROM nexo_raw.operacoes_credito

GROUP BY
    nexo_utils.fn_tratar_texto(status_operacao)

ORDER BY quantidade DESC;


-- =====================================================
-- ETAPA 02: TRANSFORMAÇÃO PADRONIZADA
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_operacoes_credito_tratadas AS

SELECT

    nexo_utils.fn_tratar_identificador(operacao_id)
        AS operacao_id,

    nexo_utils.fn_tratar_identificador(empresa_id)
        AS empresa_id,

    nexo_utils.fn_tratar_identificador(analise_id)
        AS analise_id,

    nexo_utils.fn_tratar_texto(tipo_operacao)
        AS tipo_operacao,

    nexo_utils.fn_tratar_data(data_solicitacao)
        AS data_solicitacao,

    nexo_utils.fn_tratar_data(data_aprovacao)
        AS data_aprovacao,

    nexo_utils.fn_tratar_data(data_liberacao)
        AS data_liberacao,

    nexo_utils.fn_tratar_monetario(valor_solicitado)
        AS valor_solicitado,

    nexo_utils.fn_tratar_monetario(valor_aprovado)
        AS valor_aprovado,

    nexo_utils.fn_tratar_percentual(taxa_juros_mensal)
        AS taxa_juros_mensal,

    nexo_utils.fn_tratar_inteiro(prazo_meses)
        AS prazo_meses,

    nexo_utils.fn_tratar_monetario(valor_total_contratado)
        AS valor_total_contratado,

    nexo_utils.fn_tratar_texto(status_operacao)
        AS status_operacao

FROM nexo_raw.operacoes_credito;


-- Visualização dos dados tratados

SELECT *
FROM nexo_staging.vw_operacoes_credito_tratadas
LIMIT 5\G


-- Validação das conversões

SELECT
    COUNT(*) AS total_registros,
    COUNT(operacao_id) AS operacoes_identificadas,
    COUNT(data_solicitacao) AS solicitacoes_convertidas,
    COUNT(data_aprovacao) AS aprovacoes_convertidas,
    COUNT(data_liberacao) AS liberacoes_convertidas,
    COUNT(valor_solicitado) AS valores_solicitados,
    COUNT(valor_aprovado) AS valores_aprovados,
    COUNT(taxa_juros_mensal) AS taxas_convertidas,
    COUNT(prazo_meses) AS prazos_convertidos,
    COUNT(valor_total_contratado) AS valores_contratados

FROM nexo_staging.vw_operacoes_credito_tratadas\G