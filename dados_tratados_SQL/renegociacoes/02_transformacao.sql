-- =====================================================
-- NEXO CREDITO
-- TABELA: RENEGOCIACOES
-- ETAPA 02: TRANSFORMACAO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE OR REPLACE VIEW
    nexo_staging.vw_renegociacoes_final AS

WITH relacionamento AS (

    SELECT

        r.*,

        c.status_contrato,
        c.valor_contratado,
        c.data_inicio,
        c.data_vencimento_final,

        c.taxa_mensal AS taxa_original,
        c.quantidade_parcelas AS prazo_original,

        COUNT(*) OVER (
            PARTITION BY r.renegociacao_id
        ) AS quantidade_id,

        COUNT(*) OVER (
            PARTITION BY r.contrato_id
        ) AS quantidade_renegociacoes,

        CASE

            WHEN c.contrato_id IS NOT NULL
                THEN 'STAGING'

            WHEN EXISTS (

                SELECT 1
                FROM nexo_quarantine.contratos AS q
                WHERE q.contrato_id = r.contrato_id

            ) THEN 'QUARANTINE'

            ELSE 'INEXISTENTE'

        END AS origem_contrato

    FROM nexo_staging.vw_renegociacoes_tratadas AS r

    LEFT JOIN nexo_staging.contratos AS c
        ON r.contrato_id = c.contrato_id

),

indicadores AS (

    SELECT

        r.*,

        CAST(
            valor_renegociado - saldo_anterior
            AS DECIMAL(18,2)
        ) AS variacao_valor,

        ROUND(
            (valor_renegociado - saldo_anterior)
            / NULLIF(saldo_anterior, 0) * 100,
            4
        ) AS percentual_variacao,

        nova_taxa_mensal - taxa_original
            AS variacao_taxa_pp,

        CAST(novo_prazo_meses AS SIGNED)
            - CAST(prazo_original AS SIGNED)
            AS variacao_prazo,

        CASE

            WHEN valor_renegociado > saldo_anterior
                THEN 'ACRESCIMO'

            WHEN valor_renegociado < saldo_anterior
                THEN 'REDUCAO'

            WHEN valor_renegociado = saldo_anterior
                THEN 'SEM_VARIACAO'

            ELSE 'INDETERMINADO'

        END AS classificacao_variacao

    FROM relacionamento AS r

),

qualidade AS (

    SELECT

        i.*,

        NULLIF(

            CONCAT_WS('; ',

                CASE
                    WHEN origem_contrato = 'QUARANTINE'
                    THEN 'CONTRATO_EM_QUARENTENA'
                END,

                CASE
                    WHEN origem_contrato = 'INEXISTENTE'
                    THEN 'CONTRATO_INEXISTENTE'
                END,

                CASE
                    WHEN quantidade_id > 1
                    THEN 'ID_DUPLICADO'
                END,

                CASE
                    WHEN renegociacao_id IS NULL
                        OR contrato_id IS NULL
                        OR data_renegociacao IS NULL
                        OR saldo_anterior IS NULL
                        OR valor_renegociado IS NULL
                        OR novo_prazo_meses IS NULL
                        OR nova_taxa_mensal IS NULL
                        OR motivo_renegociacao IS NULL
                        OR status_renegociacao IS NULL
                    THEN 'CAMPO_OBRIGATORIO_INVALIDO'
                END,

                CASE
                    WHEN saldo_anterior <= 0
                        OR valor_renegociado <= 0
                        OR novo_prazo_meses <= 0
                        OR nova_taxa_mensal < 0
                    THEN 'VALOR_INVALIDO'
                END,

                CASE
                    WHEN data_renegociacao < data_inicio
                    THEN 'DATA_ANTERIOR_AO_CONTRATO'
                END,

                CASE
                    WHEN status_renegociacao NOT IN (
                        'EM ANDAMENTO',
                        'CONCLUÍDA',
                        'DESCUMPRIDA'
                    )
                    THEN 'STATUS_INVALIDO'
                END

            ),

            ''

        ) AS diagnostico_qualidade,

        NULLIF(

            CONCAT_WS('; ',

                CASE
                    WHEN data_renegociacao >
                         data_vencimento_final
                    THEN 'RENEGOCIACAO_APOS_VENCIMENTO'
                END,

                CASE
                    WHEN status_contrato = 'LIQUIDADO'
                        AND status_renegociacao = 'EM ANDAMENTO'
                    THEN 'CONTRATO_LIQUIDADO_RENEGOCIACAO_ABERTA'
                END,

                CASE
                    WHEN saldo_anterior > valor_contratado
                    THEN 'SALDO_ACIMA_PRINCIPAL'
                END,

                CASE
                    WHEN nova_taxa_mensal = 0
                    THEN 'TAXA_ZERADA'
                END,

                CASE
                    WHEN nova_taxa_mensal > 10
                    THEN 'TAXA_ELEVADA'
                END

            ),

            ''

        ) AS alertas_qualidade

    FROM indicadores AS i

)

SELECT

    q.*,

    CASE
        WHEN diagnostico_qualidade IS NULL
            THEN 'STAGING'
        ELSE 'QUARANTINE'
    END AS destino

FROM qualidade AS q;

-- VALIDACAO QUANTITATIVA E FINANCEIRA

SELECT

    destino,

    COUNT(*) AS total_registros,

    COUNT(DISTINCT renegociacao_id)
        AS ids_distintos,

    SUM(saldo_anterior)
        AS total_saldo_anterior,

    SUM(valor_renegociado)
        AS total_renegociado,

    SUM(variacao_valor)
        AS variacao_total,

    ROUND(
        SUM(variacao_valor)
        / NULLIF(SUM(saldo_anterior), 0) * 100,
        2
    ) AS percentual_variacao_total,

    SUM(alertas_qualidade IS NOT NULL)
        AS registros_com_alertas

FROM nexo_staging.vw_renegociacoes_final

GROUP BY destino;

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade,

    SUM(valor_renegociado)
        AS valor_envolvido

FROM nexo_staging.vw_renegociacoes_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade

ORDER BY quantidade DESC;

SELECT

    destino,

    alertas_qualidade,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_renegociacoes_final

WHERE alertas_qualidade IS NOT NULL

GROUP BY destino, alertas_qualidade

ORDER BY quantidade DESC;

SELECT

    status_renegociacao,

    COUNT(*) AS quantidade,

    COUNT(DISTINCT contrato_id)
        AS contratos_distintos,

    SUM(saldo_anterior)
        AS saldo_anterior,

    SUM(valor_renegociado)
        AS valor_renegociado,

    SUM(variacao_valor)
        AS variacao_total,

    ROUND(AVG(taxa_original), 2)
        AS media_taxa_original,

    ROUND(AVG(nova_taxa_mensal), 2)
        AS media_nova_taxa,

    ROUND(AVG(novo_prazo_meses), 2)
        AS media_novo_prazo

FROM nexo_staging.vw_renegociacoes_final

WHERE destino = 'STAGING'

GROUP BY status_renegociacao;

CREATE TABLE IF NOT EXISTS nexo_staging.renegociacoes (

    renegociacao_id CHAR(7) NOT NULL,
    contrato_id CHAR(7) NOT NULL,

    data_renegociacao DATE NOT NULL,

    saldo_anterior DECIMAL(18,2) NOT NULL,
    valor_renegociado DECIMAL(18,2) NOT NULL,

    novo_prazo_meses SMALLINT UNSIGNED NOT NULL,
    nova_taxa_mensal DECIMAL(12,6) NOT NULL,

    motivo_renegociacao VARCHAR(150) NOT NULL,
    status_renegociacao VARCHAR(30) NOT NULL,

    taxa_original DECIMAL(12,6) NOT NULL,
    prazo_original SMALLINT UNSIGNED NOT NULL,

    variacao_valor DECIMAL(18,2) NOT NULL,
    percentual_variacao DECIMAL(24,4) NOT NULL,
    variacao_taxa_pp DECIMAL(12,6) NOT NULL,
    variacao_prazo BIGINT NOT NULL,

    classificacao_variacao VARCHAR(20) NOT NULL,

    quantidade_renegociacoes INT UNSIGNED NOT NULL,

    alertas_qualidade VARCHAR(255) NULL,

    PRIMARY KEY (renegociacao_id),

    CONSTRAINT fk_renegociacoes_contratos

        FOREIGN KEY (contrato_id)

        REFERENCES nexo_staging.contratos (
            contrato_id
        ),

    CHECK (saldo_anterior > 0),
    CHECK (valor_renegociado > 0),
    CHECK (novo_prazo_meses > 0),
    CHECK (nova_taxa_mensal >= 0),

    CHECK (
        status_renegociacao IN (
            'CONCLUÍDA',
            'EM ANDAMENTO',
            'DESCUMPRIDA'
        )
    ),

    CHECK (
        variacao_valor =
        valor_renegociado - saldo_anterior
    )

)
ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS nexo_quarantine.renegociacoes (

    quarentena_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    renegociacao_id VARCHAR(50) NULL,
    contrato_id VARCHAR(50) NULL,

    data_renegociacao DATE NULL,

    saldo_anterior DECIMAL(18,2) NULL,
    valor_renegociado DECIMAL(18,2) NULL,

    novo_prazo_meses BIGINT NULL,
    nova_taxa_mensal DECIMAL(12,6) NULL,

    motivo_renegociacao TEXT NULL,
    status_renegociacao VARCHAR(100) NULL,

    taxa_original DECIMAL(12,6) NULL,
    prazo_original BIGINT NULL,

    variacao_valor DECIMAL(18,2) NULL,
    percentual_variacao DECIMAL(24,4) NULL,
    variacao_taxa_pp DECIMAL(12,6) NULL,
    variacao_prazo BIGINT NULL,

    classificacao_variacao VARCHAR(20) NULL,

    quantidade_renegociacoes BIGINT NULL,

    origem_contrato VARCHAR(20) NOT NULL,

    diagnostico_qualidade TEXT NOT NULL,
    alertas_qualidade VARCHAR(255) NULL,

    data_quarentena DATETIME NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (quarentena_id),

    INDEX idx_renegociacao_id (
        renegociacao_id
    ),

    INDEX idx_contrato_id (
        contrato_id
    )

)
ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

