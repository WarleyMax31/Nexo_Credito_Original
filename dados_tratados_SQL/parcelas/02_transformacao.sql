-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: PARCELAS
-- ETAPA 02: TRANSFORMACAO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


CREATE OR REPLACE VIEW
    nexo_staging.vw_parcelas_tratadas AS

SELECT

    nexo_utils.fn_tratar_identificador(
        parcela_id
    ) AS parcela_id,

    nexo_utils.fn_tratar_identificador(
        contrato_id
    ) AS contrato_id,

    nexo_utils.fn_tratar_inteiro(
        numero_parcela
    ) AS numero_parcela,

    nexo_utils.fn_tratar_data(
        data_vencimento
    ) AS data_vencimento,

    nexo_utils.fn_tratar_monetario(
        valor_principal
    ) AS valor_principal,

    nexo_utils.fn_tratar_monetario(
        valor_juros
    ) AS valor_juros,

    nexo_utils.fn_tratar_monetario(
        valor_parcela
    ) AS valor_parcela,

    nexo_utils.fn_tratar_texto(
        status_parcela
    ) AS status_parcela,

    nexo_utils.fn_tratar_inteiro(
        dias_atraso
    ) AS dias_atraso,

    nexo_utils.fn_tratar_monetario(
        saldo_devedor
    ) AS saldo_devedor_original

FROM nexo_raw.parcelas;

-- =====================================================
-- CALCULO DO SALDO DEVEDOR PROGRAMADO
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_parcelas_saldos AS

WITH amortizacao AS (

    SELECT

        p.*,

        SUM(valor_principal) OVER (

            PARTITION BY contrato_id

            ORDER BY numero_parcela, parcela_id

            ROWS BETWEEN UNBOUNDED PRECEDING
                AND CURRENT ROW

        ) AS principal_acumulado

    FROM nexo_staging.vw_parcelas_tratadas AS p

)

SELECT

    a.*,

    c.valor_contratado,

    c.quantidade_parcelas
        AS quantidade_prevista,

    CASE

        WHEN c.contrato_id IS NOT NULL
            THEN 'STAGING'

        WHEN EXISTS (

            SELECT 1

            FROM nexo_quarantine.contratos AS q

            WHERE q.contrato_id = a.contrato_id

        ) THEN 'QUARANTINE'

        ELSE 'INEXISTENTE'

    END AS origem_contrato,

    CAST(

        c.valor_contratado - a.principal_acumulado

        AS DECIMAL(18,2)

    ) AS saldo_devedor_calculado

FROM amortizacao AS a

LEFT JOIN nexo_staging.contratos AS c

    ON a.contrato_id = c.contrato_id;

-- =====================================================
-- VALIDACAO DOS SALDOS DEVEDORES
-- =====================================================

SELECT

    origem_contrato,

    COUNT(*) AS total_registros,

    SUM(saldo_devedor_original < 0)
        AS saldos_negativos,

    SUM(
        saldo_devedor_original < 0
        AND saldo_devedor_calculado >= 0
    ) AS negativos_candidatos_recuperacao,

    SUM(saldo_devedor_calculado < -0.01)
        AS saldos_calculados_negativos,

    SUM(
        saldo_devedor_original >= 0

        AND ABS(
            saldo_devedor_original
            - saldo_devedor_calculado
        ) > 0.01

    ) AS divergencias_saldos_positivos

FROM nexo_staging.vw_parcelas_saldos

GROUP BY origem_contrato;


-- Detalhamento dos registros inconsistentes

SELECT

    parcela_id,

    contrato_id,

    numero_parcela,

    status_parcela,

    saldo_devedor_original,

    saldo_devedor_calculado,

    origem_contrato

FROM nexo_staging.vw_parcelas_saldos

WHERE saldo_devedor_original < 0

ORDER BY contrato_id, numero_parcela;


-- Validar coerencia entre status e dias de atraso

SELECT

    status_parcela,

    COUNT(*) AS quantidade,

    MIN(dias_atraso) AS menor_atraso,

    MAX(dias_atraso) AS maior_atraso,

    ROUND(AVG(dias_atraso), 2)
        AS media_atraso,

    SUM(dias_atraso = 0)
        AS sem_atraso,

    SUM(dias_atraso > 0)
        AS com_atraso

FROM nexo_staging.vw_parcelas_tratadas

GROUP BY status_parcela;

-- =====================================================
-- CONSOLIDACAO FINAL DAS PARCELAS
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_parcelas_final AS

WITH qualidade AS (

    SELECT

        p.*,

        CASE

            WHEN origem_contrato = 'STAGING'

                AND saldo_devedor_original < 0

                AND saldo_devedor_calculado >= 0

            THEN saldo_devedor_calculado

            ELSE saldo_devedor_original

        END AS saldo_devedor,


        CASE

            WHEN origem_contrato = 'STAGING'

                AND saldo_devedor_original < 0

                AND saldo_devedor_calculado >= 0

            THEN 1

            ELSE 0

        END AS saldo_recuperado,


        CASE

            WHEN status_parcela = 'PAGA'
                AND dias_atraso > 0

            THEN 1

            ELSE 0

        END AS divergencia_status_atraso,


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

                    WHEN parcela_id IS NULL
                        OR contrato_id IS NULL
                        OR numero_parcela IS NULL
                        OR data_vencimento IS NULL
                        OR valor_principal IS NULL
                        OR valor_juros IS NULL
                        OR valor_parcela IS NULL
                        OR saldo_devedor_original IS NULL
                        OR dias_atraso IS NULL
                        OR status_parcela IS NULL

                    THEN 'CAMPO_OBRIGATORIO_INVALIDO'

                END,

                CASE

                    WHEN numero_parcela <= 0

                        OR numero_parcela > quantidade_prevista

                    THEN 'NUMERO_PARCELA_INVALIDO'

                END,

                CASE

                    WHEN valor_principal <= 0

                        OR valor_juros < 0

                        OR valor_parcela <= 0

                        OR dias_atraso < 0

                    THEN 'VALOR_INVALIDO'

                END,

                CASE

                    WHEN ABS(
                        valor_principal
                        + valor_juros
                        - valor_parcela
                    ) > 0.01

                    THEN 'DIVERGENCIA_FINANCEIRA'

                END,

                CASE

                    WHEN saldo_devedor_original < 0

                        AND (

                            saldo_devedor_calculado IS NULL

                            OR saldo_devedor_calculado < 0

                        )

                    THEN 'SALDO_NEGATIVO_NAO_RECUPERADO'

                END,

                CASE

                    WHEN saldo_devedor_calculado < 0

                    THEN 'SALDO_CALCULADO_NEGATIVO'

                END,

                CASE

                    WHEN origem_contrato = 'STAGING'

                        AND saldo_devedor_calculado IS NULL

                    THEN 'SALDO_CALCULADO_AUSENTE'

                END,

                CASE

                    WHEN saldo_devedor_original >= 0

                        AND ABS(
                            saldo_devedor_original
                            - saldo_devedor_calculado
                        ) > 0.01

                    THEN 'DIVERGENCIA_SALDO_DEVEDOR'

                END,

                CASE

                    WHEN status_parcela NOT IN (

                        'PAGA',
                        'PAGA COM ATRASO',
                        'PARCIALMENTE PAGA',
                        'VENCIDA',
                        'A VENCER'

                    )

                    THEN 'STATUS_INVALIDO'

                END

            ),

            ''

        ) AS diagnostico_qualidade

    FROM nexo_staging.vw_parcelas_saldos AS p

)

SELECT

    q.*,

    NULLIF(

        CONCAT_WS('; ',

            CASE

                WHEN saldo_recuperado = 1

                THEN 'SALDO_DEVEDOR_RECUPERADO'

            END,

            CASE

                WHEN divergencia_status_atraso = 1

                THEN 'STATUS_PAGA_COM_DIAS_DE_ATRASO'

            END

        ),

        ''

    ) AS alertas_qualidade,


    CASE

        WHEN diagnostico_qualidade IS NULL

        THEN 'STAGING'

        ELSE 'QUARANTINE'

    END AS destino

FROM qualidade AS q;


SELECT

    destino,

    COUNT(*) AS total_registros,

    SUM(saldo_recuperado)
        AS saldos_recuperados,

    SUM(divergencia_status_atraso)
        AS alertas_status_atraso,

    SUM(saldo_devedor < 0)
        AS saldos_negativos_restantes,

    ROUND(
        100.0 * COUNT(*) / 11244,
        2
    ) AS percentual

FROM nexo_staging.vw_parcelas_final

GROUP BY destino;

SELECT

    destino,

    COUNT(*) AS registros,

    SUM(valor_principal)
        AS total_principal,

    SUM(valor_juros)
        AS total_juros,

    SUM(valor_parcela)
        AS total_parcelas,

    SUM(saldo_devedor_original)
        AS total_saldo_original,

    SUM(saldo_devedor)
        AS total_saldo_tratado,

    SUM(
        saldo_devedor - saldo_devedor_original
    ) AS ajuste_saldos

FROM nexo_staging.vw_parcelas_final

GROUP BY destino;

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_parcelas_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade

ORDER BY quantidade DESC;

SELECT

    destino,

    alertas_qualidade,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_parcelas_final

WHERE alertas_qualidade IS NOT NULL

GROUP BY
    destino,
    alertas_qualidade

ORDER BY quantidade DESC;

-- =====================================================
-- CRIACAO DA TABELA STAGING
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_staging.parcelas (

    parcela_id CHAR(9) NOT NULL,

    contrato_id CHAR(7) NOT NULL,

    numero_parcela SMALLINT UNSIGNED NOT NULL,

    data_vencimento DATE NOT NULL,

    valor_principal DECIMAL(18,2) NOT NULL,

    valor_juros DECIMAL(18,2) NOT NULL,

    valor_parcela DECIMAL(18,2) NOT NULL,

    status_parcela VARCHAR(30) NOT NULL,

    dias_atraso INT UNSIGNED NOT NULL,

    saldo_devedor DECIMAL(18,2) NOT NULL,

    saldo_devedor_original DECIMAL(18,2) NOT NULL,

    saldo_devedor_calculado DECIMAL(18,2) NOT NULL,

    saldo_recuperado BOOLEAN NOT NULL,

    divergencia_status_atraso BOOLEAN NOT NULL,

    alertas_qualidade VARCHAR(255) NULL,

    PRIMARY KEY (parcela_id),

    UNIQUE KEY uk_contrato_parcela (
        contrato_id,
        numero_parcela
    ),

    CONSTRAINT fk_parcelas_contratos

        FOREIGN KEY (contrato_id)

        REFERENCES nexo_staging.contratos (
            contrato_id
        ),

    CHECK (numero_parcela > 0),

    CHECK (valor_principal > 0),

    CHECK (valor_juros >= 0),

    CHECK (valor_parcela > 0),

    CHECK (saldo_devedor >= 0),

    CHECK (saldo_devedor_calculado >= 0),

    CHECK (
        ABS(
            valor_principal
            + valor_juros
            - valor_parcela
        ) <= 0.01
    ),

    CHECK (
        status_parcela IN (
            'PAGA',
            'PAGA COM ATRASO',
            'PARCIALMENTE PAGA',
            'VENCIDA',
            'A VENCER'
        )
    )

)
ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

-- =====================================================
-- CRIACAO DA TABELA QUARANTINE
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_quarantine.parcelas (

    quarentena_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    parcela_id VARCHAR(50) NULL,

    contrato_id VARCHAR(50) NULL,

    numero_parcela BIGINT NULL,

    data_vencimento DATE NULL,

    valor_principal DECIMAL(18,2) NULL,

    valor_juros DECIMAL(18,2) NULL,

    valor_parcela DECIMAL(18,2) NULL,

    status_parcela VARCHAR(100) NULL,

    dias_atraso BIGINT NULL,

    saldo_devedor DECIMAL(18,2) NULL,

    saldo_devedor_original DECIMAL(18,2) NULL,

    saldo_devedor_calculado DECIMAL(18,2) NULL,

    saldo_recuperado BOOLEAN NOT NULL,

    divergencia_status_atraso BOOLEAN NOT NULL,

    origem_contrato VARCHAR(20) NOT NULL,

    diagnostico_qualidade TEXT NOT NULL,

    alertas_qualidade VARCHAR(255) NULL,

    data_quarentena DATETIME NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (quarentena_id),

    INDEX idx_parcela_id (parcela_id),

    INDEX idx_contrato_id (contrato_id)

)
ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;
