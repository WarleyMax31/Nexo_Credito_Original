-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- TABELA: CONTRATOS
-- CONSOLIDAÇÃO E QUALIDADE DOS DADOS
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE OR REPLACE VIEW
    nexo_staging.vw_contratos_final AS

WITH operacoes_quarentena AS (

    SELECT DISTINCT operacao_id

    FROM nexo_quarantine.operacoes_credito

),

recuperacao AS (

    SELECT

        c.*,

        c.taxa_mensal AS taxa_mensal_original,

        o.taxa_juros_mensal AS taxa_operacao,

        o.valor_aprovado AS valor_aprovado_operacao,

        o.status_operacao,

        o.prazo_meses,

        o.data_aprovacao,

        o.data_liberacao,

        CASE

            WHEN c.taxa_mensal IS NULL
                AND o.taxa_juros_mensal >= 0
                AND o.status_operacao = 'LIBERADA'
                AND c.valor_contratado = o.valor_aprovado
                AND c.quantidade_parcelas = o.prazo_meses
                THEN o.taxa_juros_mensal

            ELSE c.taxa_mensal

        END AS taxa_mensal_final,

        CASE

            WHEN o.operacao_id IS NOT NULL
                THEN 'STAGING'

            WHEN q.operacao_id IS NOT NULL
                THEN 'QUARANTINE'

            ELSE 'INEXISTENTE'

        END AS origem_operacao,

        COUNT(*) OVER (
            PARTITION BY c.contrato_id
        ) AS quantidade_versoes

    FROM nexo_staging.vw_contratos_tratados AS c

    LEFT JOIN nexo_staging.operacoes_credito AS o
        ON c.operacao_id = o.operacao_id

    LEFT JOIN operacoes_quarentena AS q
        ON c.operacao_id = q.operacao_id

),

qualidade AS (

    SELECT

        r.*,

        CASE

            WHEN taxa_mensal_original IS NULL
                AND taxa_mensal_final IS NOT NULL
                THEN 1

            ELSE 0

        END AS taxa_recuperada,

        CONCAT_WS('; ',

            IF(
                quantidade_versoes > 1,
                'CONTRATO DUPLICADO',
                NULL
            ),

            IF(
                origem_operacao = 'QUARANTINE',
                'OPERACAO EM QUARENTENA',
                NULL
            ),

            IF(
                origem_operacao = 'INEXISTENTE',
                'OPERACAO INEXISTENTE',
                NULL
            ),

            IF(
                origem_operacao = 'STAGING'
                AND status_operacao <> 'LIBERADA',
                'OPERACAO NAO LIBERADA',
                NULL
            ),

            IF(
                origem_operacao = 'STAGING'
                AND (
                    valor_aprovado_operacao IS NULL
                    OR valor_contratado <>
                        valor_aprovado_operacao
                ),
                'VALOR CONTRATADO DIVERGENTE',
                NULL
            ),

            IF(
                taxa_mensal_final IS NULL,
                'TAXA NAO INFORMADA',
                NULL
            ),

            IF(
                taxa_mensal_final < 0,
                'TAXA NEGATIVA',
                NULL
            ),

            IF(
                taxa_mensal_original IS NOT NULL
                AND taxa_operacao IS NOT NULL
                AND taxa_mensal_original <> taxa_operacao,
                'TAXA DIVERGENTE DA OPERACAO',
                NULL
            ),

            IF(
                data_assinatura IS NULL
                OR data_inicio IS NULL
                OR data_vencimento_final IS NULL
                OR data_assinatura > CURDATE()
                OR data_inicio < data_assinatura
                OR data_vencimento_final < data_inicio,
                'DATAS INVALIDAS',
                NULL
            ),

            IF(
                data_assinatura < data_aprovacao
                OR data_inicio < data_liberacao,
                'DATAS DIVERGENTES DA OPERACAO',
                NULL
            ),

            IF(
                valor_contratado IS NULL
                OR valor_contratado <= 0,
                'VALOR CONTRATADO INVALIDO',
                NULL
            ),

            IF(
                quantidade_parcelas IS NULL
                OR quantidade_parcelas <= 0,
                'QUANTIDADE DE PARCELAS INVALIDA',
                NULL
            ),

            IF(
                status_contrato IS NULL
                OR status_contrato NOT IN (
                    'ATIVO',
                    'LIQUIDADO',
                    'RENEGOCIADO',
                    'INADIMPLENTE'
                ),
                'STATUS INVALIDO',
                NULL
            ),

            IF(
                contrato_id IS NULL
                OR contrato_id NOT REGEXP '^CTR[0-9]{4}$'
                OR operacao_id IS NULL
                OR operacao_id NOT REGEXP '^OPE[0-9]{4}$'
                OR numero_contrato_ficticio IS NULL
                OR numero_contrato_ficticio
                    NOT REGEXP '^NCC-[0-9]{4}-[0-9]{6}$',
                'IDENTIFICADOR INVALIDO',
                NULL
            )

        ) AS diagnostico_final,

        CONCAT_WS('; ',

            IF(
                taxa_mensal_final = 0,
                'TAXA ZERADA',
                NULL
            ),

            IF(
                taxa_mensal_final > 10,
                'TAXA ELEVADA',
                NULL
            ),

            IF(
                quantidade_parcelas <> prazo_meses,
                'PRAZO DIVERGENTE DA OPERACAO',
                NULL
            )

        ) AS alertas_qualidade

    FROM recuperacao AS r

)

SELECT

    qualidade.*,

    CASE

        WHEN diagnostico_final = ''
            THEN 'STAGING'

        ELSE 'QUARANTINE'

    END AS destino_final

FROM qualidade;

-- =====================================================
-- DISTRIBUIÇÃO FINAL DOS REGISTROS
-- =====================================================

SELECT

    destino_final,

    COUNT(*) AS total_registros,

    COUNT(DISTINCT contrato_id)
        AS contratos_distintos,

    ROUND(
        COUNT(*) * 100.0 /
        (SELECT COUNT(*) FROM nexo_raw.contratos),
        2
    ) AS percentual,

    SUM(taxa_recuperada)
        AS taxas_recuperadas,

    SUM(valor_contratado)
        AS total_contratado

FROM nexo_staging.vw_contratos_final

GROUP BY destino_final;

-- =====================================================
-- MOTIVOS DA QUARENTENA
-- =====================================================

SELECT

    diagnostico_final,

    COUNT(*) AS quantidade,

    SUM(valor_contratado)
        AS total_contratado

FROM nexo_staging.vw_contratos_final

WHERE destino_final = 'QUARANTINE'

GROUP BY diagnostico_final

ORDER BY quantidade DESC;

-- =====================================================
-- RASTREABILIDADE DAS RECUPERAÇÕES
-- =====================================================

SELECT

    contrato_id,
    operacao_id,
    taxa_mensal_original,
    taxa_operacao,
    taxa_mensal_final,
    destino_final,
    alertas_qualidade

FROM nexo_staging.vw_contratos_final

WHERE taxa_recuperada = 1

ORDER BY contrato_id;


-- Resumo das recuperações

SELECT

    SUM(taxa_mensal_original IS NULL)
        AS taxas_originalmente_ausentes,

    SUM(taxa_recuperada)
        AS taxas_recuperadas,

    SUM(taxa_mensal_final IS NULL)
        AS taxas_nao_recuperadas,

    SUM(
        taxa_recuperada = 1
        AND destino_final = 'STAGING'
    ) AS recuperadas_para_staging

FROM nexo_staging.vw_contratos_final\G

-- =====================================================
-- CONCILIAÇÃO ENTRE ORIGEM E CONSOLIDAÇÃO
-- =====================================================

SELECT

    (
        SELECT COUNT(*)
        FROM nexo_raw.contratos
    ) - COUNT(*)
        AS diferenca_registros,

    (
        SELECT SUM(valor_contratado)
        FROM nexo_staging.vw_contratos_tratados
    ) - SUM(valor_contratado)
        AS diferenca_valor_contratado,

    (
        SELECT SUM(quantidade_parcelas)
        FROM nexo_staging.vw_contratos_tratados
    ) - SUM(quantidade_parcelas)
        AS diferenca_parcelas

FROM nexo_staging.vw_contratos_final\G


-- Alertas de qualidade

SELECT

    destino_final,
    alertas_qualidade,
    COUNT(*) AS quantidade

FROM nexo_staging.vw_contratos_final

WHERE alertas_qualidade <> ''

GROUP BY
    destino_final,
    alertas_qualidade;

