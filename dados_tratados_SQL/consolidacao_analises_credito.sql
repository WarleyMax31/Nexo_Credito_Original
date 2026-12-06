-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- TABELA: ANALISES_CREDITO
-- ETAPA 21: CONSOLIDAÇÃO DAS TRANSFORMAÇÕES
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_analises_credito_tratadas AS

WITH dados_padronizados AS (

    SELECT

        -- Identificadores
        UPPER(TRIM(analise_id)) AS analise_id,

        UPPER(TRIM(empresa_id)) AS empresa_id,

        -- Data da análise
        CASE

            WHEN TRIM(data_analise) REGEXP
                '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(
                    TRIM(data_analise), '%Y-%m-%d'
                )

            WHEN TRIM(data_analise) REGEXP
                '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
                THEN STR_TO_DATE(
                    TRIM(data_analise), '%d/%m/%Y'
                )

            WHEN TRIM(data_analise) REGEXP
                '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(
                    TRIM(data_analise), '%d-%m-%y'
                )

            ELSE NULL

        END AS data_analise,

        -- Limpeza dos campos monetários
        NULLIF(
            TRIM(REPLACE(faturamento_analisado, 'R$', '')),
            ''
        ) AS faturamento_analisado,

        NULLIF(
            TRIM(REPLACE(endividamento_total, 'R$', '')),
            ''
        ) AS endividamento_total,

        NULLIF(
            TRIM(REPLACE(limite_solicitado, 'R$', '')),
            ''
        ) AS limite_solicitado,

        NULLIF(
            TRIM(REPLACE(limite_aprovado, 'R$', '')),
            ''
        ) AS limite_aprovado,

        -- Score de crédito
        CASE

            WHEN TRIM(score_credito) REGEXP '^[0-9]+$'
                THEN CAST(TRIM(score_credito) AS SIGNED)

            ELSE NULL

        END AS score_credito,

        -- Risco de crédito
        UPPER(TRIM(REGEXP_REPLACE(
            risco_credito, '[[:space:]]+', ' '
        ))) AS risco_credito,

        -- Status da análise
        UPPER(TRIM(REGEXP_REPLACE(
            status_analise, '[[:space:]]+', ' '
        ))) AS status_analise,

        -- Motivo de reprovação
        NULLIF(
            UPPER(TRIM(REGEXP_REPLACE(
                motivo_reprovacao, '[[:space:]]+', ' '
            ))), ''
        ) AS motivo_reprovacao

    FROM nexo_raw.analises_credito
),

dados_convertidos AS (

    SELECT

        analise_id,
        empresa_id,
        data_analise,

        -- Faturamento analisado
        CAST(

            CASE

                WHEN faturamento_analisado REGEXP
                    '^-?[0-9]+([.][0-9]{1,2})?$'
                    THEN faturamento_analisado

                WHEN faturamento_analisado REGEXP
                    '^-?([0-9]+|[0-9]{1,3}([.][0-9]{3})+),[0-9]{1,2}$'
                    THEN REPLACE(
                        REPLACE(faturamento_analisado, '.', ''),
                        ',', '.'
                    )

                ELSE NULL

            END AS DECIMAL(18,2)

        ) AS faturamento_analisado,

        -- Endividamento total
        CAST(

            CASE

                WHEN endividamento_total REGEXP
                    '^-?[0-9]+([.][0-9]{1,2})?$'
                    THEN endividamento_total

                WHEN endividamento_total REGEXP
                    '^-?([0-9]+|[0-9]{1,3}([.][0-9]{3})+),[0-9]{1,2}$'
                    THEN REPLACE(
                        REPLACE(endividamento_total, '.', ''),
                        ',', '.'
                    )

                ELSE NULL

            END AS DECIMAL(18,2)

        ) AS endividamento_total,

        score_credito,
        risco_credito,

        -- Limite solicitado
        CAST(

            CASE

                WHEN limite_solicitado REGEXP
                    '^-?[0-9]+([.][0-9]{1,2})?$'
                    THEN limite_solicitado

                WHEN limite_solicitado REGEXP
                    '^-?([0-9]+|[0-9]{1,3}([.][0-9]{3})+),[0-9]{1,2}$'
                    THEN REPLACE(
                        REPLACE(limite_solicitado, '.', ''),
                        ',', '.'
                    )

                ELSE NULL

            END AS DECIMAL(18,2)

        ) AS limite_solicitado,

        -- Limite aprovado
        CAST(

            CASE

                WHEN limite_aprovado REGEXP
                    '^-?[0-9]+([.][0-9]{1,2})?$'
                    THEN limite_aprovado

                WHEN limite_aprovado REGEXP
                    '^-?([0-9]+|[0-9]{1,3}([.][0-9]{3})+),[0-9]{1,2}$'
                    THEN REPLACE(
                        REPLACE(limite_aprovado, '.', ''),
                        ',', '.'
                    )

                ELSE NULL

            END AS DECIMAL(18,2)

        ) AS limite_aprovado,

        status_analise,
        motivo_reprovacao

    FROM dados_padronizados
)

SELECT

    a.*,

    -- Classificação da qualidade do registro
    CASE

        WHEN e.empresa_id IS NULL
            THEN 'EMPRESA INEXISTENTE'

        WHEN a.status_analise = 'REPROVADA'
            AND a.limite_aprovado > 0
            THEN 'REPROVADA COM LIMITE POSITIVO'

        WHEN a.status_analise = 'APROVADA'
            AND a.limite_aprovado = 0
            THEN 'APROVADA COM LIMITE ZERO'

        ELSE 'SEM INCONSISTENCIAS IDENTIFICADAS'

    END AS diagnostico_qualidade

FROM dados_convertidos AS a

LEFT JOIN nexo_staging.empresas AS e
    ON a.empresa_id = e.empresa_id;

==============================================================

SELECT
    COUNT(*) AS total_registros,
    COUNT(DISTINCT analise_id) AS analises_unicas,
    COUNT(data_analise) AS datas_convertidas,
    COUNT(score_credito) AS scores_convertidos,
    COUNT(faturamento_analisado) AS faturamentos_convertidos,
    COUNT(endividamento_total) AS endividamentos_convertidos,
    COUNT(limite_solicitado) AS solicitacoes_convertidas,
    COUNT(limite_aprovado) AS limites_convertidos

FROM nexo_staging.vw_analises_credito_tratadas\G