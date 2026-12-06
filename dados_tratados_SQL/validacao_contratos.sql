SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- TABELA: CONTRATOS
-- VALIDAÇÃO DAS REGRAS DE NEGÓCIO
-- =====================================================

SELECT

    COUNT(*) AS contratos_analisados,

    SUM(c.valor_contratado = o.valor_aprovado)
        AS valores_correspondentes,

    SUM(c.valor_contratado <> o.valor_aprovado)
        AS valores_divergentes,

    SUM(o.valor_aprovado IS NULL)
        AS valores_indisponiveis,

    SUM(c.valor_contratado)
        AS total_contratado,

    SUM(o.valor_aprovado)
        AS total_aprovado,

    SUM(o.valor_total_contratado)
        AS total_operacoes,

    SUM(
        o.valor_total_contratado - o.valor_aprovado
    ) AS diferenca_total_principal

FROM nexo_staging.vw_contratos_tratados AS c

INNER JOIN nexo_staging.operacoes_credito AS o
    ON c.operacao_id = o.operacao_id\G

SELECT

    c.contrato_id,
    c.operacao_id,
    c.valor_contratado,
    o.valor_aprovado,

    c.valor_contratado - o.valor_aprovado
        AS diferenca

FROM nexo_staging.vw_contratos_tratados AS c

INNER JOIN nexo_staging.operacoes_credito AS o
    ON c.operacao_id = o.operacao_id

WHERE c.valor_contratado <> o.valor_aprovado

ORDER BY ABS(diferenca) DESC;

SELECT

    COUNT(*) AS taxas_ausentes,

    SUM(
        o.operacao_id IS NOT NULL
        AND o.taxa_juros_mensal IS NOT NULL
        AND o.taxa_juros_mensal >= 0
    ) AS taxas_recuperaveis,

    SUM(
        o.operacao_id IS NOT NULL
        AND o.taxa_juros_mensal IS NULL
    ) AS operacoes_sem_taxa,

    SUM(o.operacao_id IS NULL)
        AS operacoes_fora_staging

FROM nexo_staging.vw_contratos_tratados AS c

LEFT JOIN nexo_staging.operacoes_credito AS o
    ON c.operacao_id = o.operacao_id

WHERE c.taxa_mensal IS NULL\G

SELECT

    c.contrato_id,
    c.operacao_id,

    c.taxa_mensal AS taxa_contrato,

    o.taxa_juros_mensal AS taxa_operacao,

    ROUND(
        c.taxa_mensal - o.taxa_juros_mensal,
        6
    ) AS diferenca_taxa,

    c.status_contrato,

    CASE

        WHEN c.taxa_mensal < 0
            THEN 'TAXA NEGATIVA'

        WHEN c.taxa_mensal = 0
            THEN 'TAXA ZERADA'

        WHEN c.taxa_mensal > 10
            THEN 'TAXA ELEVADA'

        ELSE 'TAXA DIVERGENTE'

    END AS diagnostico

FROM nexo_staging.vw_contratos_tratados AS c

INNER JOIN nexo_staging.operacoes_credito AS o
    ON c.operacao_id = o.operacao_id

WHERE c.taxa_mensal <> o.taxa_juros_mensal

ORDER BY ABS(diferenca_taxa) DESC;

WITH operacoes_raw AS (

    SELECT DISTINCT

        nexo_utils.fn_tratar_identificador(
            operacao_id
        ) AS operacao_id

    FROM nexo_raw.operacoes_credito

),

operacoes_quarentena AS (

    SELECT DISTINCT operacao_id

    FROM nexo_quarantine.operacoes_credito

)

SELECT

    c.contrato_id,
    c.operacao_id,
    c.valor_contratado,
    c.status_contrato,

    CASE

        WHEN r.operacao_id IS NULL
            THEN 'INEXISTENTE NA RAW'

        ELSE 'EXISTENTE NA RAW'

    END AS diagnostico

FROM nexo_staging.vw_contratos_tratados AS c

LEFT JOIN nexo_staging.operacoes_credito AS o
    ON c.operacao_id = o.operacao_id

LEFT JOIN operacoes_quarentena AS q
    ON c.operacao_id = q.operacao_id

LEFT JOIN operacoes_raw AS r
    ON c.operacao_id = r.operacao_id

WHERE o.operacao_id IS NULL
    AND q.operacao_id IS NULL

ORDER BY c.operacao_id;


SELECT

    SUM(
        contrato_id IS NULL
        OR contrato_id NOT REGEXP '^CTR[0-9]{4}$'
    ) AS contratos_invalidos,

    SUM(
        operacao_id IS NULL
        OR operacao_id NOT REGEXP '^OPE[0-9]{4}$'
    ) AS operacoes_invalidas,

    SUM(
        numero_contrato_ficticio IS NULL
        OR numero_contrato_ficticio
            NOT REGEXP '^NCC-[0-9]{4}-[0-9]{6}$'
    ) AS numeros_contratos_invalidos

FROM nexo_staging.vw_contratos_tratados\G

