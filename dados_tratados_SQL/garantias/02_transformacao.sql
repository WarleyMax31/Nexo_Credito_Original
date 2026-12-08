-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: GARANTIAS
-- ETAPA 02: TRANSFORMACAO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE OR REPLACE VIEW
    nexo_staging.vw_garantias_final AS

WITH relacionamento AS (

    SELECT

        g.*,

        o.valor_aprovado,
        o.status_operacao,
        o.data_solicitacao,
        o.data_liberacao,

        COUNT(*) OVER (
            PARTITION BY g.garantia_id
        ) AS quantidade_id,

        CASE

            WHEN o.operacao_id IS NOT NULL
                THEN 'STAGING'

            WHEN EXISTS (

                SELECT 1
                FROM nexo_quarantine.operacoes_credito q
                WHERE q.operacao_id = g.operacao_id

            ) THEN 'QUARANTINE'

            ELSE 'INEXISTENTE'

        END AS origem_operacao

    FROM nexo_staging.vw_garantias_tratadas g

    LEFT JOIN nexo_staging.operacoes_credito o
        ON g.operacao_id = o.operacao_id

),

indicadores AS (

    SELECT

        r.*,

        CAST(

            ROUND(
                valor_estimado
                / NULLIF(valor_aprovado, 0) * 100,
                2
            )

            AS DECIMAL(24,6)

        ) AS cobertura_calculada,

        CASE

            WHEN percentual_cobertura >= 100
                THEN 'INTEGRAL OU SUPERIOR'

            WHEN percentual_cobertura > 0
                THEN 'PARCIAL'

            ELSE 'INDETERMINADA'

        END AS classificacao_cobertura

    FROM relacionamento r

),

comparacao AS (

    SELECT

        i.*,

        CAST(
            percentual_cobertura - cobertura_calculada
            AS DECIMAL(24,6)
        ) AS diferenca_cobertura

    FROM indicadores i

),

qualidade AS (

    SELECT

        c.*,

        NULLIF(

            CONCAT_WS('; ',

                CASE
                    WHEN origem_operacao = 'QUARANTINE'
                    THEN 'OPERACAO_EM_QUARENTENA'
                END,

                CASE
                    WHEN origem_operacao = 'INEXISTENTE'
                    THEN 'OPERACAO_INEXISTENTE'
                END,

                CASE
                    WHEN quantidade_id > 1
                    THEN 'ID_DUPLICADO'
                END,

                CASE
                    WHEN garantia_id IS NULL
                        OR operacao_id IS NULL
                        OR tipo_garantia IS NULL
                        OR descricao_ficticia IS NULL
                        OR valor_estimado IS NULL
                        OR data_avaliacao IS NULL
                        OR percentual_cobertura IS NULL
                        OR status_garantia IS NULL

                    THEN 'CAMPO_OBRIGATORIO_INVALIDO'
                END,

                CASE
                    WHEN valor_estimado <= 0
                        OR percentual_cobertura <= 0
                    THEN 'VALOR_INVALIDO'
                END,

                CASE
                    WHEN origem_operacao = 'STAGING'
                        AND (
                            valor_aprovado IS NULL
                            OR valor_aprovado <= 0
                        )
                    THEN 'BASE_COBERTURA_INVALIDA'
                END,

                CASE
                    WHEN ABS(diferenca_cobertura) > 0.01
                    THEN 'DIVERGENCIA_COBERTURA'
                END,

                CASE
                    WHEN status_garantia NOT IN (

                        'ATIVA',
                        'BAIXADA',
                        'CANCELADA',
                        'EM EXECUÇÃO',
                        'EM REAVALIAÇÃO',
                        'EM CONSTITUIÇÃO'

                    )
                    THEN 'STATUS_INVALIDO'
                END,

                CASE
                    WHEN tipo_garantia NOT IN (

                        'PENHOR DE RECEBÍVEIS',
                        'AVAL DOS SÓCIOS',
                        'CESSÃO FIDUCIÁRIA DE DUPLICATAS',
                        'ALIENAÇÃO FIDUCIÁRIA DE VEÍCULOS',
                        'ALIENAÇÃO FIDUCIÁRIA DE IMÓVEL',
                        'PENHOR DE ESTOQUE',
                        'FIANÇA BANCÁRIA'

                    )
                    THEN 'TIPO_GARANTIA_INVALIDO'
                END

            ),

            ''

        ) AS diagnostico_qualidade,

        NULLIF(

            CONCAT_WS('; ',

                CASE
                    WHEN data_avaliacao < data_solicitacao
                    THEN 'AVALIACAO_ANTES_SOLICITACAO'
                END,

                CASE
                    WHEN data_avaliacao > data_liberacao
                    THEN 'AVALIACAO_APOS_LIBERACAO'
                END,

                CASE
                    WHEN status_garantia = 'ATIVA'
                        AND status_operacao <> 'LIBERADA'
                    THEN 'GARANTIA_ATIVA_OPERACAO_NAO_LIBERADA'
                END

            ),

            ''

        ) AS alertas_qualidade

    FROM comparacao c

)

SELECT

    q.*,

    CASE
        WHEN diagnostico_qualidade IS NULL
            THEN 'STAGING'
        ELSE 'QUARANTINE'
    END AS destino,

    CASE

        WHEN diagnostico_qualidade IS NULL
            AND status_garantia = 'ATIVA'
            AND status_operacao = 'LIBERADA'

        THEN 1

        ELSE 0

    END AS elegivel_cobertura,

    CASE

        WHEN diagnostico_qualidade IS NULL
            AND status_garantia = 'ATIVA'
            AND status_operacao = 'LIBERADA'

        THEN valor_estimado

        ELSE 0

    END AS valor_garantia_elegivel

FROM qualidade q;

CREATE OR REPLACE VIEW
    nexo_staging.vw_cobertura_operacoes AS

WITH garantias AS (

    SELECT

        operacao_id,

        COUNT(*) AS quantidade_garantias,

        SUM(elegivel_cobertura)
            AS quantidade_garantias_elegiveis,

        SUM(valor_estimado)
            AS valor_total_garantias,

        SUM(valor_garantia_elegivel)
            AS valor_garantias_elegiveis

    FROM nexo_staging.vw_garantias_final

    WHERE destino = 'STAGING'

    GROUP BY operacao_id

),

cobertura AS (

    SELECT

        o.operacao_id,
        o.empresa_id,
        o.valor_aprovado,

        COALESCE(g.quantidade_garantias, 0)
            AS quantidade_garantias,

        COALESCE(g.quantidade_garantias_elegiveis, 0)
            AS quantidade_garantias_elegiveis,

        COALESCE(g.valor_total_garantias, 0)
            AS valor_total_garantias,

        COALESCE(g.valor_garantias_elegiveis, 0)
            AS valor_garantias_elegiveis

    FROM nexo_staging.operacoes_credito o

    LEFT JOIN garantias g
        ON o.operacao_id = g.operacao_id

    WHERE o.status_operacao = 'LIBERADA'
        AND o.valor_aprovado > 0

)

SELECT

    c.*,

    ROUND(
        valor_garantias_elegiveis
        / NULLIF(valor_aprovado, 0) * 100,
        2
    ) AS percentual_cobertura_operacao,

    LEAST(
        valor_aprovado,
        valor_garantias_elegiveis
    ) AS valor_credito_coberto,

    GREATEST(
        valor_aprovado - valor_garantias_elegiveis,
        0
    ) AS valor_credito_sem_cobertura,

    CASE

        WHEN valor_garantias_elegiveis = 0
            THEN 'SEM COBERTURA'

        WHEN valor_garantias_elegiveis < valor_aprovado
            THEN 'COBERTURA PARCIAL'

        ELSE 'COBERTURA INTEGRAL'

    END AS classificacao_cobertura

FROM cobertura c;

-- VALIDACAO DA TRANSFORMACAO

SELECT

    destino,

    COUNT(*) AS total_registros,

    COUNT(DISTINCT garantia_id)
        AS ids_distintos,

    SUM(valor_estimado)
        AS valor_total_garantias,

    SUM(elegivel_cobertura)
        AS garantias_elegiveis,

    SUM(valor_garantia_elegivel)
        AS valor_garantias_elegiveis,

    SUM(percentual_cobertura > 100)
        AS coberturas_acima_100,

    SUM(alertas_qualidade IS NOT NULL)
        AS registros_com_alertas

FROM nexo_staging.vw_garantias_final

GROUP BY destino;

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade,

    SUM(valor_estimado)
        AS valor_envolvido

FROM nexo_staging.vw_garantias_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade

ORDER BY quantidade DESC;

SELECT

    COUNT(*) AS registros,

    COUNT(cobertura_calculada)
        AS coberturas_calculadas,

    SUM(ABS(diferenca_cobertura) <= 0.01)
        AS coberturas_conciliadas,

    SUM(ABS(diferenca_cobertura) > 0.01)
        AS divergencias,

    MAX(ABS(diferenca_cobertura))
        AS maior_diferenca

FROM nexo_staging.vw_garantias_final

WHERE destino = 'STAGING'\G

SELECT

    classificacao_cobertura,

    COUNT(*) AS quantidade_operacoes,

    SUM(valor_aprovado)
        AS total_credito_aprovado,

    SUM(valor_garantias_elegiveis)
        AS total_garantias_elegiveis,

    SUM(valor_credito_coberto)
        AS total_credito_coberto,

    SUM(valor_credito_sem_cobertura)
        AS total_sem_cobertura

FROM nexo_staging.vw_cobertura_operacoes

GROUP BY classificacao_cobertura;

SELECT

    COUNT(*) AS operacoes_liberadas,

    SUM(valor_aprovado)
        AS credito_aprovado,

    SUM(valor_garantias_elegiveis)
        AS garantias_elegiveis,

    SUM(valor_credito_coberto)
        AS credito_coberto,

    SUM(valor_credito_sem_cobertura)
        AS credito_sem_cobertura,

    ROUND(

        SUM(valor_credito_coberto)
        / NULLIF(SUM(valor_aprovado), 0) * 100,

        2

    ) AS percentual_credito_coberto,

    ROUND(

        SUM(valor_credito_sem_cobertura)
        / NULLIF(SUM(valor_aprovado), 0) * 100,

        2

    ) AS percentual_credito_sem_cobertura

FROM nexo_staging.vw_cobertura_operacoes\G

SELECT

    COUNT(*) AS total_operacoes,

    COUNT(DISTINCT operacao_id)
        AS operacoes_distintas,

    SUM(

        valor_aprovado <>

        valor_credito_coberto
        + valor_credito_sem_cobertura

    ) AS divergencias_financeiras

FROM nexo_staging.vw_cobertura_operacoes;

CREATE TABLE IF NOT EXISTS nexo_staging.garantias (

    garantia_id CHAR(7) NOT NULL,
    operacao_id CHAR(7) NOT NULL,

    tipo_garantia VARCHAR(100) NOT NULL,
    descricao_ficticia VARCHAR(255) NOT NULL,

    valor_estimado DECIMAL(18,2) NOT NULL,
    data_avaliacao DATE NOT NULL,

    percentual_cobertura DECIMAL(12,6) NOT NULL,

    status_garantia VARCHAR(30) NOT NULL,

    valor_aprovado DECIMAL(18,2) NOT NULL,

    cobertura_calculada DECIMAL(24,6) NOT NULL,

    diferenca_cobertura DECIMAL(24,6) NOT NULL,

    classificacao_cobertura VARCHAR(30) NOT NULL,

    elegivel_cobertura BOOLEAN NOT NULL,

    valor_garantia_elegivel DECIMAL(18,2) NOT NULL,

    alertas_qualidade VARCHAR(255) NULL,

    PRIMARY KEY (garantia_id),

    CONSTRAINT fk_garantias_operacoes

        FOREIGN KEY (operacao_id)

        REFERENCES nexo_staging.operacoes_credito (
            operacao_id
        ),

    CHECK (valor_estimado > 0),

    CHECK (valor_aprovado > 0),

    CHECK (percentual_cobertura > 0),

    CHECK (ABS(diferenca_cobertura) <= 0.01),

    CHECK (elegivel_cobertura IN (0,1)),

    CHECK (
        valor_garantia_elegivel =
        CASE
            WHEN elegivel_cobertura = 1
                THEN valor_estimado
            ELSE 0
        END
    )

)
ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS nexo_quarantine.garantias (

    quarentena_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    garantia_id VARCHAR(50) NULL,
    operacao_id VARCHAR(50) NULL,

    tipo_garantia VARCHAR(150) NULL,
    descricao_ficticia TEXT NULL,

    valor_estimado DECIMAL(18,2) NULL,
    data_avaliacao DATE NULL,

    percentual_cobertura DECIMAL(12,6) NULL,

    status_garantia VARCHAR(100) NULL,

    valor_aprovado DECIMAL(18,2) NULL,

    cobertura_calculada DECIMAL(24,6) NULL,

    diferenca_cobertura DECIMAL(24,6) NULL,

    classificacao_cobertura VARCHAR(30) NULL,

    elegivel_cobertura BOOLEAN NOT NULL,

    valor_garantia_elegivel DECIMAL(18,2) NOT NULL,

    origem_operacao VARCHAR(20) NOT NULL,

    diagnostico_qualidade TEXT NOT NULL,

    alertas_qualidade VARCHAR(255) NULL,

    data_quarentena DATETIME NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (quarentena_id),

    INDEX idx_garantia_id (garantia_id),

    INDEX idx_operacao_id (operacao_id)

)
ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;