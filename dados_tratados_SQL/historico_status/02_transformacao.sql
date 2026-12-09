-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: HISTORICO_STATUS
-- TRANSFORMACAO E ESTRUTURA FISICA
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- 01. VIEW DEFINITIVA

CREATE OR REPLACE VIEW
    nexo_staging.vw_historico_status_final AS

WITH referencias_status AS (

    SELECT

        tipo_registro,
        status_anterior,
        motivo_alteracao,

        COUNT(*) AS quantidade_evidencias,

        MIN(status_novo) AS status_candidato

    FROM nexo_staging.vw_historico_status_tratados

    WHERE status_novo IS NOT NULL
        AND status_anterior IS NOT NULL
        AND motivo_alteracao IS NOT NULL
        AND status_anterior <> status_novo

    GROUP BY
        tipo_registro,
        status_anterior,
        motivo_alteracao

    HAVING COUNT(DISTINCT status_novo) = 1
        AND COUNT(*) >= 2

),

operacoes_raw AS (

    SELECT DISTINCT

        nexo_utils.fn_tratar_identificador(operacao_id)
            AS operacao_id

    FROM nexo_raw.operacoes_credito

),

contratos_raw AS (

    SELECT DISTINCT

        nexo_utils.fn_tratar_identificador(contrato_id)
            AS contrato_id

    FROM nexo_raw.contratos

),

base AS (

    SELECT

        h.*,

        COUNT(*) OVER (
            PARTITION BY h.historico_id
        ) AS quantidade_registros_id,

        COUNT(*) OVER (
            PARTITION BY
                h.tipo_registro,
                h.registro_id,
                h.data_alteracao
        ) AS eventos_mesma_data,

        o.operacao_id,

        c.contrato_id,

        r.status_candidato,

        COALESCE(
            r.quantidade_evidencias, 0
        ) AS quantidade_evidencias,

        CASE

            WHEN o.operacao_id IS NOT NULL
                OR c.contrato_id IS NOT NULL

            THEN 'STAGING'

            WHEN ro.operacao_id IS NOT NULL
                OR rc.contrato_id IS NOT NULL

            THEN 'RAW_NAO_APROVADA'

            ELSE 'INEXISTENTE'

        END AS origem_registro

    FROM nexo_staging.vw_historico_status_tratados h

    LEFT JOIN referencias_status r

        ON h.tipo_registro = r.tipo_registro
        AND h.status_anterior = r.status_anterior
        AND h.motivo_alteracao = r.motivo_alteracao

    LEFT JOIN nexo_staging.operacoes_credito o

        ON h.tipo_registro = 'OPERAÇÃO'
        AND h.registro_id = o.operacao_id

    LEFT JOIN nexo_staging.contratos c

        ON h.tipo_registro = 'CONTRATO'
        AND h.registro_id = c.contrato_id

    LEFT JOIN operacoes_raw ro

        ON h.tipo_registro = 'OPERAÇÃO'
        AND h.registro_id = ro.operacao_id

    LEFT JOIN contratos_raw rc

        ON h.tipo_registro = 'CONTRATO'
        AND h.registro_id = rc.contrato_id

),

tratamento AS (

    SELECT

        historico_id,
        tipo_registro,
        registro_id,
        operacao_id,
        contrato_id,
        status_anterior,

        status_novo AS status_novo_original,

        CASE

            WHEN status_novo IS NULL
                AND status_candidato IS NOT NULL
                AND origem_registro = 'STAGING'

            THEN status_candidato

            ELSE status_novo

        END AS status_novo,

        data_alteracao_original,
        data_alteracao,
        motivo_alteracao,
        origem_registro,
        quantidade_registros_id,
        eventos_mesma_data,
        status_candidato,
        quantidade_evidencias,

        CASE

            WHEN status_novo IS NULL
                AND status_candidato IS NOT NULL
                AND origem_registro = 'STAGING'

            THEN 1

            ELSE 0

        END AS status_recuperado

    FROM base

),

qualidade AS (

    SELECT

        *,

        NULLIF(

            CONCAT_WS(
                ' | ',

                CASE

                    WHEN historico_id IS NULL
                        OR historico_id NOT REGEXP
                            '^HST[0-9]{5}$'

                    THEN 'IDENTIFICADOR INVALIDO'

                END,

                CASE

                    WHEN quantidade_registros_id > 1

                    THEN 'IDENTIFICADOR DUPLICADO'

                END,

                CASE

                    WHEN tipo_registro IS NULL
                        OR tipo_registro NOT IN (
                            'OPERAÇÃO',
                            'CONTRATO'
                        )

                    THEN 'TIPO REGISTRO INVALIDO'

                END,

                CASE

                    WHEN origem_registro = 'INEXISTENTE'

                    THEN 'REGISTRO REFERENCIADO INEXISTENTE'

                    WHEN origem_registro = 'RAW_NAO_APROVADA'

                    THEN 'REGISTRO REFERENCIADO NAO APROVADO'

                END,

                CASE

                    WHEN status_anterior IS NULL

                    THEN 'STATUS ANTERIOR AUSENTE'

                END,

                CASE

                    WHEN status_novo IS NULL

                    THEN 'STATUS NOVO AUSENTE'

                END,

                CASE

                    WHEN status_anterior = status_novo

                    THEN 'TRANSICAO SEM ALTERACAO'

                END,

                CASE

                    WHEN data_alteracao IS NULL

                    THEN 'DATA INVALIDA'

                END,

                CASE

                    WHEN motivo_alteracao IS NULL

                    THEN 'MOTIVO AUSENTE'

                END

            ),

            ''

        ) AS diagnostico_qualidade,

        NULLIF(

            CONCAT_WS(
                ' | ',

                CASE

                    WHEN status_recuperado = 1

                    THEN 'STATUS INFERIDO POR EVIDENCIA HISTORICA'

                END,

                CASE

                    WHEN eventos_mesma_data > 1

                    THEN 'MULTIPLOS EVENTOS NA MESMA DATA'

                END,

                CASE

                    WHEN status_candidato IS NOT NULL

                        AND status_novo_original IS NOT NULL

                        AND status_novo_original <> status_candidato

                    THEN 'DIVERGENCIA COM PADRAO HISTORICO'

                END

            ),

            ''

        ) AS alertas_qualidade

    FROM tratamento

)

SELECT

    *,

    CASE

        WHEN diagnostico_qualidade IS NULL

        THEN 'STAGING'

        ELSE 'QUARANTINE'

    END AS destino

FROM qualidade;


-- 02. ESTRUTURA FISICA STAGING

CREATE TABLE IF NOT EXISTS
    nexo_staging.historico_status (

    historico_id CHAR(8) NOT NULL,
    tipo_registro VARCHAR(20) NOT NULL,
    registro_id CHAR(7) NOT NULL,

    operacao_id CHAR(7),
    contrato_id CHAR(7),

    status_anterior VARCHAR(100) NOT NULL,
    status_novo_original VARCHAR(100),
    status_novo VARCHAR(100) NOT NULL,

    data_alteracao_original TEXT,
    data_alteracao DATE NOT NULL,

    motivo_alteracao TEXT NOT NULL,

    origem_registro VARCHAR(20) NOT NULL,

    quantidade_registros_id BIGINT UNSIGNED NOT NULL,
    eventos_mesma_data BIGINT UNSIGNED NOT NULL,

    status_candidato VARCHAR(100),

    quantidade_evidencias BIGINT UNSIGNED NOT NULL,

    status_recuperado BOOLEAN NOT NULL,

    alertas_qualidade VARCHAR(500),

    PRIMARY KEY (historico_id),

    CONSTRAINT fk_historico_operacao

        FOREIGN KEY (operacao_id)

        REFERENCES nexo_staging.operacoes_credito (
            operacao_id
        ),

    CONSTRAINT fk_historico_contrato

        FOREIGN KEY (contrato_id)

        REFERENCES nexo_staging.contratos (
            contrato_id
        ),

    CONSTRAINT ck_historico_entidade

        CHECK (

            (
                tipo_registro = 'OPERAÇÃO'
                AND operacao_id IS NOT NULL
                AND contrato_id IS NULL
                AND registro_id = operacao_id
            )

            OR

            (
                tipo_registro = 'CONTRATO'
                AND contrato_id IS NOT NULL
                AND operacao_id IS NULL
                AND registro_id = contrato_id
            )

        ),

    CONSTRAINT ck_historico_transicao

        CHECK (
            status_anterior <> status_novo
        ),

    CONSTRAINT ck_historico_origem

        CHECK (
            origem_registro = 'STAGING'
        ),

    CONSTRAINT ck_historico_unicidade

        CHECK (
            quantidade_registros_id = 1
        ),

    CONSTRAINT ck_historico_recuperacao

        CHECK (

            (
                status_recuperado = 0
                AND status_novo_original IS NOT NULL
                AND status_novo = status_novo_original
            )

            OR

            (
                status_recuperado = 1
                AND status_novo_original IS NULL
                AND status_candidato IS NOT NULL
                AND status_novo = status_candidato
                AND quantidade_evidencias >= 2
            )

        )

)

ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;


-- 03. ESTRUTURA FISICA QUARANTINE

CREATE TABLE IF NOT EXISTS
    nexo_quarantine.historico_status (

    quarentena_id BIGINT UNSIGNED
        AUTO_INCREMENT PRIMARY KEY,

    historico_id TEXT,
    tipo_registro TEXT,
    registro_id TEXT,

    operacao_id CHAR(7),
    contrato_id CHAR(7),

    status_anterior TEXT,
    status_novo_original TEXT,
    status_novo TEXT,

    data_alteracao_original TEXT,
    data_alteracao DATE,

    motivo_alteracao TEXT,

    origem_registro VARCHAR(20),

    quantidade_registros_id BIGINT UNSIGNED,
    eventos_mesma_data BIGINT UNSIGNED,

    status_candidato TEXT,

    quantidade_evidencias BIGINT UNSIGNED,

    status_recuperado BOOLEAN NOT NULL,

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

    tipo_registro,
    destino,
    origem_registro,

    COUNT(*) AS quantidade,

    SUM(status_recuperado)
        AS status_recuperados,

    SUM(status_novo IS NULL)
        AS status_ausentes,

    SUM(eventos_mesma_data > 1)
        AS eventos_com_data_compartilhada

FROM nexo_staging.vw_historico_status_final

GROUP BY
    tipo_registro,
    destino,
    origem_registro;


-- 05. RESUMO DAS INCONSISTENCIAS

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_historico_status_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade

ORDER BY quantidade DESC;


-- 06. EVIDENCIAS DOS STATUS AUSENTES

SELECT

    tipo_registro,
    status_anterior,
    motivo_alteracao,
    status_candidato,
    origem_registro,
    quantidade_evidencias,
    status_recuperado,
    destino,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_historico_status_final

WHERE status_novo_original IS NULL

GROUP BY

    tipo_registro,
    status_anterior,
    motivo_alteracao,
    status_candidato,
    origem_registro,
    quantidade_evidencias,
    status_recuperado,
    destino;


-- FIM DA TRANSFORMACAO