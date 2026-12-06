-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- ETAPA 04: RESOLUÇÃO DAS INCONSISTÊNCIAS
-- =====================================================

WITH duplicidades AS (

    SELECT
        operacao_id,

        COUNT(DISTINCT JSON_ARRAY(empresa_id)) > 1
            AS empresa,

        COUNT(DISTINCT JSON_ARRAY(analise_id)) > 1
            AS analise,

        COUNT(DISTINCT JSON_ARRAY(tipo_operacao)) > 1
            AS tipo,

        COUNT(DISTINCT JSON_ARRAY(data_solicitacao)) > 1
            AS solicitacao,

        COUNT(DISTINCT JSON_ARRAY(data_aprovacao)) > 1
            AS aprovacao,

        COUNT(DISTINCT JSON_ARRAY(data_liberacao)) > 1
            AS liberacao,

        COUNT(DISTINCT JSON_ARRAY(valor_solicitado)) > 1
            AS valor_solicitado,

        COUNT(DISTINCT JSON_ARRAY(valor_aprovado)) > 1
            AS valor_aprovado,

        COUNT(DISTINCT JSON_ARRAY(taxa_juros_mensal)) > 1
            AS taxa,

        COUNT(DISTINCT JSON_ARRAY(prazo_meses)) > 1
            AS prazo,

        COUNT(DISTINCT JSON_ARRAY(valor_total_contratado)) > 1
            AS valor_contratado,

        COUNT(DISTINCT JSON_ARRAY(status_operacao)) > 1
            AS status_operacao

    FROM nexo_staging.vw_operacoes_credito_tratadas

    GROUP BY operacao_id

    HAVING COUNT(*) > 1
)

SELECT
    COUNT(*) AS ids_duplicados,
    SUM(empresa) AS divergencia_empresa,
    SUM(analise) AS divergencia_analise,
    SUM(tipo) AS divergencia_tipo,
    SUM(solicitacao) AS divergencia_data_solicitacao,
    SUM(aprovacao) AS divergencia_data_aprovacao,
    SUM(liberacao) AS divergencia_data_liberacao,
    SUM(valor_solicitado) AS divergencia_valor_solicitado,
    SUM(valor_aprovado) AS divergencia_valor_aprovado,
    SUM(taxa) AS divergencia_taxa,
    SUM(prazo) AS divergencia_prazo,
    SUM(valor_contratado) AS divergencia_valor_contratado,
    SUM(status_operacao) AS divergencia_status

FROM duplicidades\G


-- =====================================================
-- RECUPERAÇÃO DE EMPRESA_ID
-- =====================================================

SELECT
    o.operacao_id,
    o.analise_id,
    o.empresa_id AS empresa_original,

    COALESCE(a.empresa_id, q.empresa_id)
        AS empresa_identificada,

    CASE

        WHEN a.analise_id IS NOT NULL
            THEN 'RECUPERAVEL VIA STAGING'

        WHEN q.analise_id IS NOT NULL
            THEN 'ANALISE EM QUARENTENA'

        ELSE 'SEM REFERENCIA'

    END AS diagnostico

FROM nexo_staging.vw_operacoes_credito_tratadas AS o

LEFT JOIN nexo_staging.analises_credito AS a
    ON o.analise_id = a.analise_id

LEFT JOIN nexo_quarantine.analises_credito AS q
    ON o.analise_id = q.analise_id

WHERE o.empresa_id IS NULL

ORDER BY o.operacao_id;


-- =====================================================
-- INVESTIGAÇÃO DO HISTÓRICO DE STATUS
-- =====================================================

DESCRIBE nexo_raw.historico_status;

SELECT

    nexo_utils.fn_tratar_texto(tipo_registro)
        AS tipo_registro,

    COUNT(*) AS quantidade

FROM nexo_raw.historico_status

GROUP BY
    nexo_utils.fn_tratar_texto(tipo_registro);


-- =====================================================
-- DISTRIBUIÇÃO DAS TAXAS DE JUROS
-- =====================================================

SELECT

    CASE

        WHEN taxa_juros_mensal IS NULL
            THEN 'NAO INFORMADA'

        WHEN taxa_juros_mensal < 0
            THEN 'NEGATIVA'

        WHEN taxa_juros_mensal = 0
            THEN 'ZERADA'

        WHEN taxa_juros_mensal <= 5
            THEN 'ACIMA DE 0 A 5%'

        WHEN taxa_juros_mensal <= 10
            THEN 'ACIMA DE 5 A 10%'

        WHEN taxa_juros_mensal <= 20
            THEN 'ACIMA DE 10 A 20%'

        ELSE 'ACIMA DE 20%'

    END AS faixa_taxa,

    COUNT(*) AS quantidade,

    MIN(taxa_juros_mensal) AS taxa_minima,

    MAX(taxa_juros_mensal) AS taxa_maxima,

    ROUND(AVG(taxa_juros_mensal), 4)
        AS taxa_media

FROM nexo_staging.vw_operacoes_credito_tratadas

GROUP BY faixa_taxa

ORDER BY MIN(taxa_juros_mensal);


