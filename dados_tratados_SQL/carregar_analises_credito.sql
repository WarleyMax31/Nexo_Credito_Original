-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- ETAPA 25: CARREGAMENTO DAS ANÁLISES DE CRÉDITO
-- =====================================================

START TRANSACTION;

-- Carregamento dos registros consistentes

INSERT INTO nexo_staging.analises_credito (

    analise_id,
    empresa_id,
    data_analise,
    faturamento_analisado,
    endividamento_total,
    score_credito,
    risco_credito,
    limite_solicitado,
    limite_aprovado,
    status_analise,
    motivo_reprovacao

)

SELECT

    analise_id,
    empresa_id,
    data_analise,
    faturamento_analisado,
    endividamento_total,
    score_credito,
    risco_credito,
    limite_solicitado,
    limite_aprovado,
    status_analise,
    motivo_reprovacao

FROM nexo_staging.vw_analises_credito_tratadas

WHERE diagnostico_qualidade =
    'SEM INCONSISTENCIAS IDENTIFICADAS';


-- Carregamento dos registros inconsistentes

INSERT INTO nexo_quarantine.analises_credito (

    analise_id,
    empresa_id,
    data_analise,
    faturamento_analisado,
    endividamento_total,
    score_credito,
    risco_credito,
    limite_solicitado,
    limite_aprovado,
    status_analise,
    motivo_reprovacao,
    diagnostico_qualidade

)

SELECT

    analise_id,
    empresa_id,
    data_analise,
    faturamento_analisado,
    endividamento_total,
    score_credito,
    risco_credito,
    limite_solicitado,
    limite_aprovado,
    status_analise,
    motivo_reprovacao,
    diagnostico_qualidade

FROM nexo_staging.vw_analises_credito_tratadas

WHERE diagnostico_qualidade <>
    'SEM INCONSISTENCIAS IDENTIFICADAS';

-- =====================================================
-- ETAPA 26: CONCILIAÇÃO ENTRE AS CAMADAS
-- =====================================================

SELECT
    'RAW' AS camada,
    COUNT(*) AS quantidade
FROM nexo_raw.analises_credito

UNION ALL

SELECT
    'STAGING',
    COUNT(*)
FROM nexo_staging.analises_credito

UNION ALL

SELECT
    'QUARANTINE',
    COUNT(*)
FROM nexo_quarantine.analises_credito;


-- =====================================================
-- ETAPA 27: CONCILIAÇÃO FINANCEIRA ENTRE AS CAMADAS
-- =====================================================

SELECT
    'VIEW TRATADA' AS camada,
    COUNT(*) AS registros,
    SUM(limite_solicitado) AS total_solicitado,
    SUM(limite_aprovado) AS total_aprovado

FROM nexo_staging.vw_analises_credito_tratadas

UNION ALL

SELECT
    'STAGING',
    COUNT(*),
    SUM(limite_solicitado),
    SUM(limite_aprovado)

FROM nexo_staging.analises_credito

UNION ALL

SELECT
    'QUARANTINE',
    COUNT(*),
    SUM(limite_solicitado),
    SUM(limite_aprovado)

FROM nexo_quarantine.analises_credito;

-- =====================================================
-- ETAPA 28: CONCILIAÇÃO FINANCEIRA FINAL
-- =====================================================

WITH origem AS (

    SELECT
        SUM(faturamento_analisado) AS faturamento,
        SUM(endividamento_total) AS endividamento,
        SUM(limite_solicitado) AS solicitado,
        SUM(limite_aprovado) AS aprovado

    FROM nexo_staging.vw_analises_credito_tratadas

),

destinos AS (

    SELECT
        faturamento_analisado,
        endividamento_total,
        limite_solicitado,
        limite_aprovado

    FROM nexo_staging.analises_credito

    UNION ALL

    SELECT
        faturamento_analisado,
        endividamento_total,
        limite_solicitado,
        limite_aprovado

    FROM nexo_quarantine.analises_credito

)

SELECT

    o.faturamento - SUM(d.faturamento_analisado)
        AS diferenca_faturamento,

    o.endividamento - SUM(d.endividamento_total)
        AS diferenca_endividamento,

    o.solicitado - SUM(d.limite_solicitado)
        AS diferenca_solicitado,

    o.aprovado - SUM(d.limite_aprovado)
        AS diferenca_aprovado

FROM destinos AS d

CROSS JOIN origem AS o

GROUP BY
    o.faturamento,
    o.endividamento,
    o.solicitado,
    o.aprovado\G