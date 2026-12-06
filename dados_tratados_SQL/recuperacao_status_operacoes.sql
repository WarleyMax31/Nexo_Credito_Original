-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- RECUPERAÇÃO DE STATUS E CLASSIFICAÇÃO FINAL
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE OR REPLACE VIEW
    nexo_staging.vw_operacoes_credito_final AS

WITH historico_tratado AS (

    SELECT

        nexo_utils.fn_tratar_identificador(registro_id)
            AS id_operacao,

        nexo_utils.fn_tratar_texto(status_novo)
            AS status_evento,

        nexo_utils.fn_tratar_data(data_alteracao)
            AS data_evento

    FROM nexo_raw.historico_status

    WHERE nexo_utils.fn_tratar_texto(tipo_registro)
        = 'OPERAÇÃO'

),

historico_resumo AS (

    SELECT

        id_operacao,

        MAX(data_evento) AS ultima_data,

        SUM(data_evento IS NULL)
            AS datas_invalidas

    FROM historico_tratado

    GROUP BY id_operacao

),

ultimo_status AS (

    SELECT

        h.id_operacao,

        r.ultima_data,

        r.datas_invalidas,

        MAX(h.status_evento)
            AS status_historico,

        COUNT(DISTINCT h.status_evento)
            AS status_distintos,

        SUM(h.status_evento IS NULL)
            AS status_invalidos

    FROM historico_tratado AS h

    INNER JOIN historico_resumo AS r
        ON h.id_operacao = r.id_operacao

        AND h.data_evento = r.ultima_data

    GROUP BY
        h.id_operacao,
        r.ultima_data,
        r.datas_invalidas

),

recuperacao AS (

    SELECT

        o.*,

        h.status_historico,

        h.ultima_data AS data_status_historico,

        CASE

            WHEN o.status_operacao IS NOT NULL
                THEN NULL

            WHEN o.quantidade_versoes > 1
                THEN NULL

            WHEN h.status_distintos <> 1
                OR h.status_invalidos > 0
                OR h.datas_invalidas > 0
                THEN NULL

            WHEN h.ultima_data < o.data_solicitacao
                OR h.ultima_data > CURDATE()
                THEN NULL

            WHEN h.status_historico = 'LIBERADA'

                AND o.data_aprovacao IS NOT NULL

                AND o.data_liberacao IS NOT NULL

                AND h.ultima_data >= o.data_liberacao

                AND o.valor_aprovado > 0

                AND o.valor_total_contratado IS NOT NULL

                THEN h.status_historico

            WHEN h.status_historico = 'REPROVADA'

                AND o.data_aprovacao IS NULL

                AND o.data_liberacao IS NULL

                AND (
                    o.valor_aprovado = 0
                    OR o.valor_aprovado IS NULL
                )

                THEN h.status_historico

            WHEN h.status_historico = 'CANCELADA'

                AND o.data_liberacao IS NULL

                AND (
                    o.data_aprovacao IS NULL
                    OR h.ultima_data >= o.data_aprovacao
                )

                THEN h.status_historico

            WHEN h.status_historico = 'APROVADA'

                AND o.data_aprovacao IS NOT NULL

                AND h.ultima_data >= o.data_aprovacao

                AND o.data_liberacao IS NULL

                AND o.valor_aprovado > 0

                THEN h.status_historico

            WHEN h.status_historico = 'EM ANÁLISE'

                AND o.data_aprovacao IS NULL

                AND o.data_liberacao IS NULL

                THEN h.status_historico

            ELSE NULL

        END AS status_recuperado

    FROM nexo_staging.vw_operacoes_credito_qualidade AS o

    LEFT JOIN ultimo_status AS h
        ON o.operacao_id = h.id_operacao

),

dados_consolidados AS (

    SELECT

        r.*,

        COALESCE(
            status_operacao,
            status_recuperado
        ) AS status_final,

        CASE

            WHEN status_recuperado IS NOT NULL
                THEN 1

            ELSE 0

        END AS status_foi_recuperado,

        CASE

            WHEN status_recuperado IS NOT NULL

                THEN REPLACE(
                    REPLACE(
                        REPLACE(
                            motivos_inconsistencia,
                            'STATUS NAO INFORMADO; ',
                            ''
                        ),
                        '; STATUS NAO INFORMADO',
                        ''
                    ),
                    'STATUS NAO INFORMADO',
                    ''
                )

            ELSE motivos_inconsistencia

        END AS motivos_restantes

    FROM recuperacao AS r

),

qualidade_final AS (

    SELECT

        d.*,

        CONCAT_WS('; ',

            NULLIF(motivos_restantes, ''),

            IF(
                status_foi_recuperado = 1
                AND status_final = 'LIBERADA'
                AND taxa_juros_mensal IS NULL,

                'OPERACAO LIBERADA SEM TAXA',

                NULL
            )

        ) AS diagnostico_final

    FROM dados_consolidados AS d

)

SELECT

    qualidade_final.*,

    CASE

        WHEN diagnostico_final = ''
            THEN 'STAGING'

        ELSE 'QUARANTINE'

    END AS destino_final

FROM qualidade_final;

-- =====================================================
-- AUDITORIA DA RECUPERAÇÃO
-- =====================================================

SELECT

    COUNT(*) AS status_originalmente_ausentes,

    SUM(status_historico IS NOT NULL)
        AS status_historico_encontrado,

    SUM(status_foi_recuperado)
        AS status_recuperados,

    SUM(status_final IS NULL)
        AS status_nao_recuperados,

    SUM(
        status_foi_recuperado = 1
        AND destino_final = 'STAGING'
    ) AS recuperados_para_staging,

    SUM(
        status_foi_recuperado = 1
        AND destino_final = 'QUARANTINE'
    ) AS recuperados_na_quarentena

FROM nexo_staging.vw_operacoes_credito_final

WHERE status_operacao IS NULL\G


-- Distribuição dos status recuperados

SELECT
    status_recuperado,
    destino_final,
    COUNT(*) AS quantidade

FROM nexo_staging.vw_operacoes_credito_final

WHERE status_foi_recuperado = 1

GROUP BY
    status_recuperado,
    destino_final;


-- Distribuição definitiva por camada

SELECT

    destino_final,

    COUNT(*) AS total_registros,

    COUNT(DISTINCT operacao_id)
        AS operacoes_distintas,

    SUM(empresa_recuperada)
        AS empresas_recuperadas,

    SUM(status_foi_recuperado)
        AS status_recuperados,

    SUM(valor_solicitado)
        AS total_solicitado,

    SUM(valor_aprovado)
        AS total_aprovado,

    SUM(valor_total_contratado)
        AS total_contratado

FROM nexo_staging.vw_operacoes_credito_final

GROUP BY destino_final;


-- Diagnóstico final da quarentena

SELECT

    diagnostico_final,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_operacoes_credito_final

WHERE destino_final = 'QUARANTINE'

GROUP BY diagnostico_final

ORDER BY quantidade DESC;

