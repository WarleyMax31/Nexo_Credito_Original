-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- ETAPA 04: CONSOLIDAÇÃO DAS TRANSFORMAÇÕES
-- =====================================================
SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

SELECT

    o.operacao_id,
    h.historico_id,
    h.status_anterior,
    h.status_novo,
    h.data_alteracao,
    h.motivo_alteracao

FROM nexo_staging.vw_operacoes_credito_tratadas AS o

LEFT JOIN nexo_raw.historico_status AS h

    ON o.operacao_id =
        nexo_utils.fn_tratar_identificador(h.registro_id)

    AND nexo_utils.fn_tratar_texto(h.tipo_registro)
        = 'OPERAÇÃO'

WHERE o.status_operacao IS NULL

ORDER BY o.operacao_id

LIMIT 30;


-- =====================================================
-- CONSOLIDAÇÃO DAS REGRAS DE QUALIDADE
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_operacoes_credito_qualidade AS

WITH operacoes AS (

    SELECT

        o.*,

        COUNT(*) OVER (
            PARTITION BY operacao_id
        ) AS quantidade_versoes

    FROM nexo_staging.vw_operacoes_credito_tratadas AS o

),

recuperacao AS (

    SELECT

        o.*,

        o.empresa_id AS empresa_id_original,

        COALESCE(o.empresa_id, a.empresa_id)
            AS empresa_id_recuperada,

        CASE
            WHEN o.empresa_id IS NULL
                AND a.empresa_id IS NOT NULL
                THEN 1
            ELSE 0
        END AS empresa_recuperada,

        CASE
            WHEN a.analise_id IS NOT NULL
                THEN 'STAGING'
            WHEN q.analise_id IS NOT NULL
                THEN 'QUARANTINE'
            ELSE 'INEXISTENTE'
        END AS origem_analise,

        a.empresa_id AS empresa_da_analise

    FROM operacoes AS o

    LEFT JOIN nexo_staging.analises_credito AS a
        ON o.analise_id = a.analise_id

    LEFT JOIN nexo_quarantine.analises_credito AS q
        ON o.analise_id = q.analise_id

),

qualidade AS (

    SELECT

        r.*,

        CONCAT_WS('; ',

            IF(
                quantidade_versoes > 1,
                'DUPLICIDADE DIVERGENTE',
                NULL
            ),

            IF(
                origem_analise = 'QUARANTINE',
                'ANALISE EM QUARENTENA',
                NULL
            ),

            IF(
                origem_analise = 'INEXISTENTE',
                'ANALISE INEXISTENTE',
                NULL
            ),

            IF(
                empresa_id_recuperada IS NULL,
                'EMPRESA NAO INFORMADA',
                NULL
            ),

            IF(
                empresa_id_recuperada IS NOT NULL
                AND e.empresa_id IS NULL,
                'EMPRESA INEXISTENTE',
                NULL
            ),

            IF(
                empresa_id_recuperada <> empresa_da_analise,
                'EMPRESA DIVERGENTE DA ANALISE',
                NULL
            ),

            IF(
                valor_aprovado > valor_solicitado,
                'APROVADO MAIOR QUE SOLICITADO',
                NULL
            ),

            IF(
                valor_total_contratado < valor_aprovado,
                'CONTRATADO MENOR QUE APROVADO',
                NULL
            ),

            IF(
                taxa_juros_mensal < 0,
                'TAXA DE JUROS NEGATIVA',
                NULL
            ),

            IF(
                status_operacao IS NULL,
                'STATUS NAO INFORMADO',
                NULL
            ),

            IF(
                status_operacao = 'LIBERADA'
                AND taxa_juros_mensal IS NULL,
                'OPERACAO LIBERADA SEM TAXA',
                NULL
            ),

            IF(
                status_operacao = 'EM ANÁLISE'
                AND (
                    data_aprovacao IS NOT NULL
                    OR data_liberacao IS NOT NULL
                ),
                'STATUS INCOMPATIVEL COM AS DATAS',
                NULL
            )

        ) AS motivos_inconsistencia,

        CONCAT_WS('; ',

            IF(
                taxa_juros_mensal = 0,
                'TAXA ZERADA',
                NULL
            ),

            IF(
                taxa_juros_mensal > 10,
                'TAXA ELEVADA',
                NULL
            )

        ) AS alertas_qualidade

    FROM recuperacao AS r

    LEFT JOIN nexo_staging.empresas AS e
        ON r.empresa_id_recuperada = e.empresa_id

)

SELECT

    qualidade.*,

    CASE

        WHEN motivos_inconsistencia <> ''
            THEN 'QUARANTINE'

        ELSE 'STAGING'

    END AS camada_destino

FROM qualidade;


-- =====================================================
-- DISTRIBUIÇÃO DOS REGISTROS POR CAMADA
-- =====================================================

SELECT

    camada_destino,

    COUNT(*) AS total_registros,

    COUNT(DISTINCT operacao_id)
        AS operacoes_distintas,

    ROUND(COUNT(*) * 100.0 / 1000, 2)
        AS percentual,

    SUM(empresa_recuperada)
        AS empresas_recuperadas,

    SUM(valor_solicitado)
        AS total_solicitado,

    SUM(valor_aprovado)
        AS total_aprovado,

    SUM(valor_total_contratado)
        AS total_contratado

FROM nexo_staging.vw_operacoes_credito_qualidade

GROUP BY camada_destino;


-- =====================================================
-- DISTRIBUIÇÃO DAS INCONSISTÊNCIAS
-- =====================================================

SELECT

    motivos_inconsistencia,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_operacoes_credito_qualidade

WHERE camada_destino = 'QUARANTINE'

GROUP BY motivos_inconsistencia

ORDER BY quantidade DESC;


-- =====================================================
-- VALIDAÇÃO DOS ALERTAS DE QUALIDADE
-- =====================================================

SELECT

    camada_destino,

    alertas_qualidade,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_operacoes_credito_qualidade

WHERE alertas_qualidade <> ''

GROUP BY
    camada_destino,
    alertas_qualidade;


-- =====================================================
-- VALIDAÇÃO DA RECUPERAÇÃO DAS EMPRESAS
-- =====================================================

SELECT

    operacao_id,
    analise_id,
    empresa_id_original,
    empresa_id_recuperada,
    camada_destino

FROM nexo_staging.vw_operacoes_credito_qualidade

WHERE empresa_recuperada = 1;


