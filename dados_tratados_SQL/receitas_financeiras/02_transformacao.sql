-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: RECEITAS_FINANCEIRAS
-- TRANSFORMACAO E ESTRUTURA FISICA
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- 01. VIEW DEFINITIVA

CREATE OR REPLACE VIEW
    nexo_staging.vw_receitas_financeiras_final AS

WITH operacoes_raw AS (

    SELECT DISTINCT
        nexo_utils.fn_tratar_identificador(operacao_id)
            AS operacao_id

    FROM nexo_raw.operacoes_credito

),

base AS (

    SELECT

        r.*,

        COUNT(*) OVER (
            PARTITION BY r.receita_id
        ) AS quantidade_registros_id,

        o.empresa_id,

        o.status_operacao,

        o.data_solicitacao,

        o.data_liberacao,

        CASE

            WHEN r.operacao_id IS NULL
                THEN 'AUSENTE'

            WHEN o.operacao_id IS NOT NULL
                THEN 'STAGING'

            WHEN ro.operacao_id IS NOT NULL
                THEN 'RAW_NAO_APROVADA'

            ELSE 'INEXISTENTE'

        END AS origem_operacao,

        valor_bruto - impostos_estimados
            AS valor_liquido_calculado,

        valor_liquido -
            (valor_bruto - impostos_estimados)
            AS diferenca_liquido_original

    FROM nexo_staging.vw_receitas_financeiras_tratados r

    LEFT JOIN nexo_staging.operacoes_credito o
        ON r.operacao_id = o.operacao_id

    LEFT JOIN operacoes_raw ro
        ON r.operacao_id = ro.operacao_id

),

classificacao AS (

    SELECT

        *,

        CASE

            WHEN valor_bruto IS NULL
                OR impostos_estimados IS NULL
                OR valor_liquido IS NULL

            THEN 'VALORES INCOMPLETOS'

            WHEN valor_bruto <= 0
                OR impostos_estimados < 0
                OR impostos_estimados > valor_bruto
                OR valor_liquido < 0

            THEN 'VALORES INVALIDOS'

            WHEN ABS(diferenca_liquido_original) <= 0.01

            THEN 'CONSISTENTE'

            WHEN impostos_estimados > 0
                AND valor_liquido = valor_bruto

            THEN 'IMPOSTOS NAO DEDUZIDOS'

            WHEN impostos_estimados > 0
                AND valor_liquido =
                    valor_bruto + impostos_estimados

            THEN 'IMPOSTOS ADICIONADOS'

            ELSE 'DIVERGENCIA NAO IDENTIFICADA'

        END AS classificacao_financeira

    FROM base

),

regras AS (

    SELECT

        *,

        NULLIF(

            CONCAT_WS(
                ' | ',

                CASE

                    WHEN receita_id IS NULL
                        OR receita_id NOT REGEXP
                            '^RFI[0-9]{4}$'

                    THEN 'IDENTIFICADOR INVALIDO'

                END,

                CASE

                    WHEN quantidade_registros_id > 1

                    THEN 'IDENTIFICADOR DUPLICADO'

                END,

                CASE

                    WHEN origem_operacao = 'AUSENTE'

                    THEN 'OPERACAO AUSENTE'

                    WHEN origem_operacao = 'INEXISTENTE'

                    THEN 'OPERACAO INEXISTENTE'

                    WHEN origem_operacao =
                        'RAW_NAO_APROVADA'

                    THEN 'OPERACAO NAO APROVADA'

                END,

                CASE

                    WHEN origem_operacao = 'STAGING'

                        AND (
                            status_operacao IS NULL
                            OR status_operacao <> 'LIBERADA'
                            OR data_liberacao IS NULL
                        )

                    THEN 'OPERACAO NAO LIBERADA'

                END,

                CASE

                    WHEN data_receita IS NULL

                    THEN 'DATA INVALIDA'

                    WHEN data_receita < data_solicitacao

                    THEN 'RECEITA ANTERIOR A SOLICITACAO'

                    WHEN data_receita < data_liberacao

                    THEN 'RECEITA ANTERIOR A LIBERACAO'

                END,

                CASE

                    WHEN tipo_receita IS NULL

                        OR tipo_receita NOT IN (

                            'JUROS CONTRATUAIS',

                            'MULTA E JUROS DE MORA',

                            'TARIFA DE ORIGINAÇÃO'

                        )

                    THEN 'TIPO RECEITA INVALIDO'

                END,

                CASE

                    WHEN status_receita IS NULL

                        OR status_receita NOT IN (

                            'RECONHECIDA',

                            'PENDENTE DE CONCILIAÇÃO'

                        )

                    THEN 'STATUS RECEITA INVALIDO'

                END,

                CASE

                    WHEN classificacao_financeira IN (

                        'VALORES INCOMPLETOS',

                        'VALORES INVALIDOS',

                        'DIVERGENCIA NAO IDENTIFICADA'

                    )

                    THEN classificacao_financeira

                END

            ),

            ''

        ) AS diagnostico_qualidade

    FROM classificacao

),

tratamento AS (

    SELECT

        receita_id,
        operacao_id,
        empresa_id,
        data_receita,
        tipo_receita,
        valor_bruto,
        impostos_estimados,

        valor_liquido AS valor_liquido_original,

        CASE

            WHEN diagnostico_qualidade IS NULL

                AND classificacao_financeira IN (

                    'IMPOSTOS NAO DEDUZIDOS',

                    'IMPOSTOS ADICIONADOS'

                )

            THEN valor_liquido_calculado

            ELSE valor_liquido

        END AS valor_liquido,

        status_receita,
        status_operacao,
        data_solicitacao,
        data_liberacao,
        origem_operacao,
        quantidade_registros_id,
        valor_liquido_calculado,
        diferenca_liquido_original,
        classificacao_financeira,
        diagnostico_qualidade,

        CASE

            WHEN diagnostico_qualidade IS NULL

                AND classificacao_financeira IN (

                    'IMPOSTOS NAO DEDUZIDOS',

                    'IMPOSTOS ADICIONADOS'

                )

            THEN 1

            ELSE 0

        END AS valor_liquido_recuperado

    FROM regras

)

SELECT

    *,

    valor_liquido - valor_liquido_calculado
        AS diferenca_liquido_final,

    ROUND(

        impostos_estimados /
        NULLIF(valor_bruto, 0) * 100,

        4

    ) AS percentual_impostos,

    ROUND(

        valor_liquido /
        NULLIF(valor_bruto, 0) * 100,

        4

    ) AS percentual_liquido,

    CASE

        WHEN diagnostico_qualidade IS NULL

            AND status_receita = 'RECONHECIDA'

        THEN valor_liquido

        ELSE 0

    END AS valor_liquido_reconhecido,

    CASE

        WHEN diagnostico_qualidade IS NULL

            AND status_receita =
                'PENDENTE DE CONCILIAÇÃO'

        THEN valor_liquido

        ELSE 0

    END AS valor_liquido_pendente,

    NULLIF(

        CONCAT_WS(
            ' | ',

            CASE

                WHEN valor_liquido_recuperado = 1

                THEN 'VALOR LIQUIDO RECALCULADO'

            END,

            CASE

                WHEN status_receita =
                    'PENDENTE DE CONCILIAÇÃO'

                THEN 'RECEITA PENDENTE DE CONCILIACAO'

            END

        ),

        ''

    ) AS alertas_qualidade,

    CASE

        WHEN diagnostico_qualidade IS NULL
            THEN 'STAGING'

        ELSE 'QUARANTINE'

    END AS destino

FROM tratamento;


-- 02. ESTRUTURA FISICA STAGING

CREATE TABLE IF NOT EXISTS
    nexo_staging.receitas_financeiras (

    receita_id CHAR(7) NOT NULL,

    operacao_id CHAR(7) NOT NULL,

    empresa_id CHAR(7) NOT NULL,

    data_receita DATE NOT NULL,

    tipo_receita VARCHAR(50) NOT NULL,

    valor_bruto DECIMAL(18,2) NOT NULL,

    impostos_estimados DECIMAL(18,2) NOT NULL,

    valor_liquido_original DECIMAL(18,2) NOT NULL,

    valor_liquido DECIMAL(18,2) NOT NULL,

    status_receita VARCHAR(50) NOT NULL,

    status_operacao VARCHAR(30) NOT NULL,

    data_solicitacao DATE,

    data_liberacao DATE NOT NULL,

    origem_operacao VARCHAR(20) NOT NULL,

    quantidade_registros_id BIGINT UNSIGNED NOT NULL,

    valor_liquido_calculado DECIMAL(18,2) NOT NULL,

    diferenca_liquido_original DECIMAL(20,2) NOT NULL,

    classificacao_financeira VARCHAR(50) NOT NULL,

    valor_liquido_recuperado BOOLEAN NOT NULL,

    diferenca_liquido_final DECIMAL(20,2) NOT NULL,

    percentual_impostos DECIMAL(26,4) NOT NULL,

    percentual_liquido DECIMAL(26,4) NOT NULL,

    valor_liquido_reconhecido DECIMAL(18,2) NOT NULL,

    valor_liquido_pendente DECIMAL(18,2) NOT NULL,

    alertas_qualidade VARCHAR(500),

    PRIMARY KEY (receita_id),

    CONSTRAINT fk_receitas_operacao

        FOREIGN KEY (operacao_id)

        REFERENCES nexo_staging.operacoes_credito (
            operacao_id
        ),

    CONSTRAINT fk_receitas_empresa

        FOREIGN KEY (empresa_id)

        REFERENCES nexo_staging.empresas (
            empresa_id
        ),

    CONSTRAINT ck_receitas_bruto

        CHECK (valor_bruto > 0),

    CONSTRAINT ck_receitas_impostos

        CHECK (
            impostos_estimados >= 0

            AND impostos_estimados <= valor_bruto
        ),

    CONSTRAINT ck_receitas_liquido

        CHECK (

            valor_liquido >= 0

            AND valor_liquido <= valor_bruto

        ),

    CONSTRAINT ck_receitas_conciliacao

        CHECK (

            valor_liquido_calculado =
                valor_bruto - impostos_estimados

            AND diferenca_liquido_final =
                valor_liquido - valor_liquido_calculado

            AND ABS(diferenca_liquido_final) <= 0.01

        ),

    CONSTRAINT ck_receitas_data

        CHECK (

            data_receita >= data_liberacao

            AND (

                data_solicitacao IS NULL

                OR data_receita >= data_solicitacao

            )

        ),

    CONSTRAINT ck_receitas_tipo

        CHECK (

            tipo_receita IN (

                'JUROS CONTRATUAIS',

                'MULTA E JUROS DE MORA',

                'TARIFA DE ORIGINAÇÃO'

            )

        ),

    CONSTRAINT ck_receitas_status

        CHECK (

            status_receita IN (

                'RECONHECIDA',

                'PENDENTE DE CONCILIAÇÃO'

            )

        ),

    CONSTRAINT ck_receitas_origem

        CHECK (

            origem_operacao = 'STAGING'

            AND status_operacao = 'LIBERADA'

        ),

    CONSTRAINT ck_receitas_unicidade

        CHECK (quantidade_registros_id = 1),

    CONSTRAINT ck_receitas_recuperacao

        CHECK (

            (

                valor_liquido_recuperado = 0

                AND valor_liquido =
                    valor_liquido_original

            )

            OR

            (

                valor_liquido_recuperado = 1

                AND valor_liquido =
                    valor_liquido_calculado

                AND impostos_estimados > 0

                AND (

                    valor_liquido_original =
                        valor_bruto

                    OR valor_liquido_original =
                        valor_bruto + impostos_estimados

                )

            )

        ),

    CONSTRAINT ck_receitas_classificacao

        CHECK (

            (

                status_receita = 'RECONHECIDA'

                AND valor_liquido_reconhecido =
                    valor_liquido

                AND valor_liquido_pendente = 0

            )

            OR

            (

                status_receita =
                    'PENDENTE DE CONCILIAÇÃO'

                AND valor_liquido_pendente =
                    valor_liquido

                AND valor_liquido_reconhecido = 0

            )

        )

)

ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;


-- 03. ESTRUTURA FISICA QUARANTINE

CREATE TABLE IF NOT EXISTS
    nexo_quarantine.receitas_financeiras (

    quarentena_id BIGINT UNSIGNED
        AUTO_INCREMENT PRIMARY KEY,

    receita_id TEXT,

    operacao_id TEXT,

    empresa_id CHAR(7),

    data_receita DATE,

    tipo_receita TEXT,

    valor_bruto DECIMAL(18,2),

    impostos_estimados DECIMAL(18,2),

    valor_liquido_original DECIMAL(18,2),

    valor_liquido DECIMAL(18,2),

    status_receita TEXT,

    status_operacao VARCHAR(30),

    data_solicitacao DATE,

    data_liberacao DATE,

    origem_operacao VARCHAR(20),

    quantidade_registros_id BIGINT UNSIGNED,

    valor_liquido_calculado DECIMAL(20,2),

    diferenca_liquido_original DECIMAL(20,2),

    classificacao_financeira VARCHAR(50),

    valor_liquido_recuperado BOOLEAN NOT NULL,

    diferenca_liquido_final DECIMAL(20,2),

    percentual_impostos DECIMAL(26,4),

    percentual_liquido DECIMAL(26,4),

    valor_liquido_reconhecido DECIMAL(18,2),

    valor_liquido_pendente DECIMAL(18,2),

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

    SUM(valor_bruto)
        AS receita_bruta,

    SUM(impostos_estimados)
        AS impostos,

    SUM(valor_liquido_original)
        AS receita_liquida_original,

    SUM(valor_liquido)
        AS receita_liquida_tratada,

    SUM(valor_liquido_calculado)
        AS receita_liquida_calculada,

    SUM(diferenca_liquido_original)
        AS divergencia_original,

    SUM(diferenca_liquido_final)
        AS divergencia_final,

    SUM(valor_liquido_recuperado)
        AS registros_recuperados,

    SUM(valor_liquido_reconhecido)
        AS receita_reconhecida,

    SUM(valor_liquido_pendente)
        AS receita_pendente

FROM nexo_staging.vw_receitas_financeiras_final

GROUP BY destino;


-- 05. CLASSIFICACAO DAS DIVERGENCIAS

SELECT

    destino,

    classificacao_financeira,

    COUNT(*) AS quantidade,

    SUM(valor_liquido_recuperado)
        AS recuperados,

    SUM(diferenca_liquido_original)
        AS diferenca_original,

    SUM(diferenca_liquido_final)
        AS diferenca_final

FROM nexo_staging.vw_receitas_financeiras_final

GROUP BY
    destino,
    classificacao_financeira;


-- 06. MOTIVOS DA QUARENTENA

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade,

    SUM(valor_bruto)
        AS valor_bruto,

    SUM(valor_liquido_original)
        AS valor_liquido_original

FROM nexo_staging.vw_receitas_financeiras_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade

ORDER BY quantidade DESC;


-- FIM DA TRANSFORMACAO