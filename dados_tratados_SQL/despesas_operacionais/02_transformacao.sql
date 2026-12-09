-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: DESPESAS_OPERACIONAIS
-- TRANSFORMACAO E ESTRUTURA FISICA
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- 01. VIEW DEFINITIVA

CREATE OR REPLACE VIEW
    nexo_staging.vw_despesas_operacionais_final AS

WITH base AS (

    SELECT
        *,

        COUNT(*) OVER (
            PARTITION BY despesa_id
        ) AS quantidade_registros_id,

        COUNT(*) OVER (
            PARTITION BY
                data_despesa,
                categoria_despesa,
                descricao,
                departamento,
                valor_despesa,
                status_pagamento
        ) AS quantidade_lancamentos_similares

    FROM
        nexo_staging.vw_despesas_operacionais_tratados

),

qualidade AS (

    SELECT
        *,

        NULLIF(

            CONCAT_WS(
                ' | ',

                CASE
                    WHEN despesa_id IS NULL
                        OR despesa_id NOT REGEXP
                            '^DES[0-9]{4}$'
                    THEN 'IDENTIFICADOR INVALIDO'
                END,

                CASE
                    WHEN quantidade_registros_id > 1
                    THEN 'IDENTIFICADOR DUPLICADO'
                END,

                CASE
                    WHEN data_despesa IS NULL
                    THEN 'DATA INVALIDA'
                END,

                CASE
                    WHEN categoria_despesa IS NULL
                        OR categoria_despesa NOT IN (
                            'ALUGUEL E CONDOMÍNIO',
                            'ANÁLISE DE CRÉDITO E BUREAUS',
                            'AUDITORIA E CONSULTORIA',
                            'COBRANÇA E RECUPERAÇÃO',
                            'DESPESAS GERAIS',
                            'FOLHA DE PAGAMENTO',
                            'IMPOSTOS E TAXAS',
                            'MARKETING E EVENTOS',
                            'SERVIÇOS JURÍDICOS',
                            'TECNOLOGIA E SOFTWARE'
                        )
                    THEN 'CATEGORIA INVALIDA'
                END,

                CASE
                    WHEN descricao IS NULL
                    THEN 'DESCRICAO AUSENTE'
                END,

                CASE
                    WHEN departamento IS NULL
                        OR departamento NOT IN (
                            'RECURSOS HUMANOS',
                            'TECNOLOGIA',
                            'ADMINISTRATIVO',
                            'CONTROLADORIA',
                            'FINANCEIRO',
                            'JURÍDICO',
                            'COBRANÇA',
                            'COMERCIAL',
                            'CRÉDITO'
                        )
                    THEN 'DEPARTAMENTO INVALIDO'
                END,

                CASE
                    WHEN valor_despesa IS NULL
                    THEN 'VALOR AUSENTE OU INVALIDO'

                    WHEN valor_despesa < 0
                    THEN 'VALOR NEGATIVO SEM ESTORNO COMPROVADO'

                    WHEN valor_despesa = 0
                    THEN 'VALOR ZERADO'
                END,

                CASE
                    WHEN status_pagamento IS NULL
                        OR status_pagamento NOT IN (
                            'PAGO',
                            'A PAGAR',
                            'CANCELADO'
                        )
                    THEN 'STATUS INVALIDO'
                END

            ),

            ''

        ) AS diagnostico_qualidade

    FROM base

)

SELECT

    *,

    CASE
        WHEN diagnostico_qualidade IS NULL
            AND status_pagamento = 'PAGO'
        THEN valor_despesa
        ELSE 0
    END AS valor_despesa_paga,

    CASE
        WHEN diagnostico_qualidade IS NULL
            AND status_pagamento = 'A PAGAR'
        THEN valor_despesa
        ELSE 0
    END AS valor_despesa_pendente,

    CASE
        WHEN diagnostico_qualidade IS NULL
            AND status_pagamento = 'CANCELADO'
        THEN valor_despesa
        ELSE 0
    END AS valor_despesa_cancelada,

    CASE
        WHEN diagnostico_qualidade IS NULL
            AND status_pagamento IN (
                'PAGO',
                'A PAGAR'
            )
        THEN valor_despesa
        ELSE 0
    END AS valor_despesa_valida,

    NULLIF(

        CONCAT_WS(
            ' | ',

            CASE
                WHEN status_pagamento = 'CANCELADO'
                THEN 'DESPESA CANCELADA'
            END,

            CASE
                WHEN status_pagamento = 'A PAGAR'
                THEN 'PAGAMENTO PENDENTE'
            END,

            CASE
                WHEN quantidade_lancamentos_similares > 1
                THEN 'LANCAMENTOS SIMILARES'
            END,

            CASE
                WHEN valor_despesa < 0
                THEN 'POSSIVEL ESTORNO NAO COMPROVADO'
            END

        ),

        ''

    ) AS alertas_qualidade,

    CASE
        WHEN diagnostico_qualidade IS NULL
        THEN 'STAGING'
        ELSE 'QUARANTINE'
    END AS destino

FROM qualidade;


-- 02. ESTRUTURA FISICA STAGING

CREATE TABLE IF NOT EXISTS
    nexo_staging.despesas_operacionais (

    despesa_id CHAR(7) NOT NULL,
    data_despesa DATE NOT NULL,
    categoria_despesa VARCHAR(100) NOT NULL,
    descricao TEXT NOT NULL,
    departamento VARCHAR(50) NOT NULL,
    valor_despesa DECIMAL(18,2) NOT NULL,
    status_pagamento VARCHAR(20) NOT NULL,

    quantidade_registros_id
        BIGINT UNSIGNED NOT NULL,

    quantidade_lancamentos_similares
        BIGINT UNSIGNED NOT NULL,

    valor_despesa_paga
        DECIMAL(18,2) NOT NULL,

    valor_despesa_pendente
        DECIMAL(18,2) NOT NULL,

    valor_despesa_cancelada
        DECIMAL(18,2) NOT NULL,

    valor_despesa_valida
        DECIMAL(18,2) NOT NULL,

    alertas_qualidade VARCHAR(500),

    PRIMARY KEY (despesa_id),

    CONSTRAINT ck_despesas_valor
        CHECK (valor_despesa > 0),

    CONSTRAINT ck_despesas_unicidade
        CHECK (quantidade_registros_id = 1),

    CONSTRAINT ck_despesas_similares
        CHECK (quantidade_lancamentos_similares >= 1),

    CONSTRAINT ck_despesas_status
        CHECK (
            status_pagamento IN (
                'PAGO',
                'A PAGAR',
                'CANCELADO'
            )
        ),

    CONSTRAINT ck_despesas_classificacao
        CHECK (

            (
                status_pagamento = 'PAGO'
                AND valor_despesa_paga = valor_despesa
                AND valor_despesa_pendente = 0
                AND valor_despesa_cancelada = 0
            )

            OR

            (
                status_pagamento = 'A PAGAR'
                AND valor_despesa_pendente = valor_despesa
                AND valor_despesa_paga = 0
                AND valor_despesa_cancelada = 0
            )

            OR

            (
                status_pagamento = 'CANCELADO'
                AND valor_despesa_cancelada = valor_despesa
                AND valor_despesa_paga = 0
                AND valor_despesa_pendente = 0
            )

        ),

    CONSTRAINT ck_despesas_conciliacao
        CHECK (

            valor_despesa = (
                valor_despesa_paga
                + valor_despesa_pendente
                + valor_despesa_cancelada
            )

            AND valor_despesa_valida = (
                valor_despesa_paga
                + valor_despesa_pendente
            )

        )

)

ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;


-- 03. ESTRUTURA FISICA QUARANTINE

CREATE TABLE IF NOT EXISTS
    nexo_quarantine.despesas_operacionais (

    quarentena_id BIGINT UNSIGNED
        AUTO_INCREMENT PRIMARY KEY,

    despesa_id TEXT,
    data_despesa DATE,
    categoria_despesa TEXT,
    descricao TEXT,
    departamento TEXT,
    valor_despesa DECIMAL(18,2),
    status_pagamento TEXT,

    quantidade_registros_id
        BIGINT UNSIGNED,

    quantidade_lancamentos_similares
        BIGINT UNSIGNED,

    valor_despesa_paga
        DECIMAL(18,2),

    valor_despesa_pendente
        DECIMAL(18,2),

    valor_despesa_cancelada
        DECIMAL(18,2),

    valor_despesa_valida
        DECIMAL(18,2),

    alertas_qualidade TEXT,

    diagnostico_qualidade TEXT NOT NULL,

    data_quarentena DATETIME
        DEFAULT CURRENT_TIMESTAMP

)

ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;


-- 04. RESUMO CONSOLIDADO

SELECT

    destino,

    COUNT(*) AS quantidade,

    SUM(valor_despesa)
        AS total_lancamentos,

    SUM(valor_despesa_paga)
        AS total_pago,

    SUM(valor_despesa_pendente)
        AS total_pendente,

    SUM(valor_despesa_cancelada)
        AS total_cancelado,

    SUM(valor_despesa_valida)
        AS total_valido_nao_cancelado

FROM nexo_staging.vw_despesas_operacionais_final

GROUP BY destino;


-- 05. MOTIVOS DA QUARENTENA

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade,

    SUM(valor_despesa)
        AS total_lancamentos

FROM nexo_staging.vw_despesas_operacionais_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade;


-- FIM DA TRANSFORMACAO