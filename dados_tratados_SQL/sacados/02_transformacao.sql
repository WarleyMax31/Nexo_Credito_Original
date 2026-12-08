-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: SACADOS
-- ETAPA 02: TRANSFORMACAO
-- CAMADA: STAGING
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- =====================================================
-- 01. VIEW DEFINITIVA DE TRANSFORMACAO
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_sacados_final AS

WITH padronizacao AS (

    SELECT

        nexo_utils.fn_tratar_identificador(
            sacado_id
        ) AS sacado_id,

        nexo_utils.fn_tratar_texto(
            razao_social
        ) AS razao_social,

        cnpj_ficticio AS cnpj_original,

        NULLIF(
            REGEXP_REPLACE(
                cnpj_ficticio,
                '[^0-9]',
                ''
            ),
            ''
        ) AS cnpj_ficticio,

        nexo_utils.fn_tratar_texto(
            cidade
        ) AS cidade,

        estado AS estado_original,

        nexo_utils.fn_tratar_uf(
            estado
        ) AS estado,

        nexo_utils.fn_tratar_nome_estado(
            estado
        ) AS nome_estado

    FROM nexo_raw.sacados

),

indicadores AS (

    SELECT

        p.*,

        COUNT(*) OVER (
            PARTITION BY sacado_id
        ) AS quantidade_id,

        COUNT(*) OVER (
            PARTITION BY cnpj_ficticio
        ) AS quantidade_cnpj,

        COUNT(*) OVER (
            PARTITION BY razao_social
        ) AS quantidade_razao_social,

        CASE

            WHEN estado IS NOT NULL

                AND nexo_utils.fn_tratar_texto(
                    estado_original
                ) <> estado

            THEN 1

            ELSE 0

        END AS estado_corrigido

    FROM padronizacao p

),

qualidade AS (

    SELECT

        i.*,

        NULLIF(

            CONCAT_WS('; ',

                CASE
                    WHEN sacado_id IS NULL
                    THEN 'ID_AUSENTE'
                END,

                CASE
                    WHEN sacado_id
                        NOT REGEXP '^SAC[0-9]{4}$'
                    THEN 'ID_INVALIDO'
                END,

                CASE
                    WHEN quantidade_id > 1
                    THEN 'ID_DUPLICADO'
                END,

                CASE
                    WHEN razao_social IS NULL
                    THEN 'RAZAO_SOCIAL_AUSENTE'
                END,

                CASE
                    WHEN cnpj_ficticio IS NULL
                    THEN 'CNPJ_AUSENTE'
                END,

                CASE
                    WHEN cnpj_ficticio
                        NOT REGEXP '^[0-9]{14}$'
                    THEN 'CNPJ_INVALIDO'
                END,

                CASE
                    WHEN cnpj_original
                        REGEXP '[^0-9./[:space:]-]'
                    THEN 'CNPJ_CARACTER_INVALIDO'
                END,

                CASE
                    WHEN cnpj_ficticio IS NOT NULL
                        AND quantidade_cnpj > 1
                    THEN 'CNPJ_DUPLICADO'
                END,

                CASE
                    WHEN estado IS NULL
                    THEN 'ESTADO_INVALIDO'
                END,

                CASE
                    WHEN estado IS NOT NULL
                        AND nome_estado IS NULL
                    THEN 'NOME_ESTADO_INVALIDO'
                END

            ),

            ''

        ) AS diagnostico_qualidade,

        NULLIF(

            CONCAT_WS('; ',

                CASE
                    WHEN cidade IS NULL
                    THEN 'CIDADE_AUSENTE'
                END,

                CASE
                    WHEN razao_social IS NOT NULL

                        AND quantidade_razao_social > 1

                    THEN 'RAZAO_SOCIAL_DUPLICADA'
                END

            ),

            ''

        ) AS alertas_qualidade

    FROM indicadores i

)

SELECT

    q.*,

    CASE

        WHEN diagnostico_qualidade IS NULL
            THEN 'STAGING'

        ELSE 'QUARANTINE'

    END AS destino

FROM qualidade q;

-- =====================================================
-- 02. VALIDACAO QUANTITATIVA
-- =====================================================

SELECT

    destino,

    COUNT(*) AS total_registros,

    COUNT(DISTINCT sacado_id)
        AS ids_distintos,

    COUNT(DISTINCT cnpj_ficticio)
        AS cnpjs_distintos,

    COUNT(DISTINCT estado)
        AS ufs_distintas,

    SUM(estado_corrigido)
        AS estados_corrigidos,

    SUM(alertas_qualidade IS NOT NULL)
        AS registros_com_alertas

FROM nexo_staging.vw_sacados_final

GROUP BY destino;

-- =====================================================
-- 03. CONCILIACAO RAW E VIEW
-- =====================================================

SELECT

    r.total_raw,

    v.total_processado,

    v.total_staging,

    v.total_quarantine,

    CAST(r.total_raw AS SIGNED)
        - CAST(v.total_processado AS SIGNED)
        AS diferenca_registros,

    CASE

        WHEN r.total_raw = v.total_processado

            AND v.total_processado =
                v.total_staging + v.total_quarantine

        THEN 'APROVADO'

        ELSE 'REPROVADO'

    END AS resultado

FROM (

    SELECT COUNT(*) AS total_raw

    FROM nexo_raw.sacados

) r

CROSS JOIN (

    SELECT

        COUNT(*) AS total_processado,

        SUM(destino = 'STAGING')
            AS total_staging,

        SUM(destino = 'QUARANTINE')
            AS total_quarantine

    FROM nexo_staging.vw_sacados_final

) v;

-- =====================================================
-- 04. DIAGNOSTICO DE QUARENTENA
-- =====================================================

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_sacados_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade

ORDER BY quantidade DESC;

-- =====================================================
-- 05. ALERTAS DE QUALIDADE
-- =====================================================

SELECT

    destino,

    alertas_qualidade,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_sacados_final

WHERE alertas_qualidade IS NOT NULL

GROUP BY

    destino,
    alertas_qualidade;

-- =====================================================
-- 06. AUDITORIA DA PADRONIZACAO DAS UFS
-- =====================================================

SELECT

    estado_original,

    estado,

    COUNT(*) AS quantidade_corrigida

FROM nexo_staging.vw_sacados_final

WHERE estado_corrigido = 1

GROUP BY

    estado_original,
    estado

ORDER BY quantidade_corrigida DESC;

-- =====================================================
-- 07. INTEGRIDADE REFERENCIAL
-- =====================================================

WITH sacados_validos AS (

    SELECT DISTINCT sacado_id

    FROM nexo_staging.vw_sacados_final

    WHERE destino = 'STAGING'

),

recebiveis AS (

    SELECT

        nexo_utils.fn_tratar_identificador(
            sacado_ficticio_id
        ) AS sacado_id

    FROM nexo_raw.recebiveis

)

SELECT

    COUNT(*) AS total_recebiveis,

    SUM(r.sacado_id IS NULL)
        AS referencias_ausentes,

    SUM(s.sacado_id IS NOT NULL)
        AS referencias_validas,

    SUM(
        r.sacado_id IS NOT NULL
        AND s.sacado_id IS NULL
    ) AS referencias_orfas,

    ROUND(

        SUM(s.sacado_id IS NOT NULL)
        / NULLIF(COUNT(*), 0) * 100,

        2

    ) AS percentual_validas

FROM recebiveis r

LEFT JOIN sacados_validos s

    ON r.sacado_id = s.sacado_id;

-- =====================================================
-- 08. AMOSTRA DOS REGISTROS TRANSFORMADOS
-- =====================================================

SELECT

    sacado_id,
    razao_social,
    cnpj_original,
    cnpj_ficticio,
    cidade,
    estado_original,
    estado,
    estado_corrigido,
    destino

FROM nexo_staging.vw_sacados_final

ORDER BY sacado_id

LIMIT 15;


-- =====================================================
-- FIM DA VALIDACAO DA TRANSFORMACAO
-- =====================================================



-- =====================================================
-- CRIACAO DA TABELA FISICA STAGING
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_staging.sacados (

    sacado_id CHAR(7) NOT NULL,

    razao_social VARCHAR(150) NOT NULL,

    cnpj_ficticio CHAR(14) NOT NULL,

    cnpj_original VARCHAR(100) NOT NULL,

    cidade VARCHAR(100) NULL,

    estado_original TEXT NOT NULL,

    estado CHAR(2) NOT NULL,

    nome_estado VARCHAR(30) NOT NULL,

    estado_corrigido BOOLEAN NOT NULL,

    alertas_qualidade VARCHAR(255) NULL,


    -- CHAVE PRIMARIA

    PRIMARY KEY (sacado_id),


    -- RESTRICAO DE UNICIDADE

    CONSTRAINT uk_sacados_cnpj

        UNIQUE (cnpj_ficticio),


    -- INDICES

    INDEX idx_sacados_estado (estado),

    INDEX idx_sacados_nome_estado (nome_estado),

    INDEX idx_sacados_cidade_estado (cidade, estado),


    -- VALIDACAO DO IDENTIFICADOR

    CONSTRAINT chk_sacados_id

        CHECK (
            sacado_id REGEXP '^SAC[0-9]{4}$'
        ),


    -- VALIDACAO DO CNPJ FICTICIO

    CONSTRAINT chk_sacados_cnpj

        CHECK (
            cnpj_ficticio REGEXP '^[0-9]{14}$'
        ),


    -- VALIDACAO DAS UNIDADES FEDERATIVAS

    CONSTRAINT chk_sacados_uf

        CHECK (

            estado IN (

                'AC', 'AL', 'AP', 'AM',
                'BA', 'CE', 'DF', 'ES',
                'GO', 'MA', 'MT', 'MS',
                'MG', 'PA', 'PB', 'PR',
                'PE', 'PI', 'RJ', 'RN',
                'RS', 'RO', 'RR', 'SC',
                'SP', 'SE', 'TO'

            )

        ),


    -- CONTROLE DA CORRECAO

    CONSTRAINT chk_sacados_estado_corrigido

        CHECK (
            estado_corrigido IN (0, 1)
        )

)

ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

-- =====================================================
-- CRIACAO DA TABELA FISICA QUARANTINE
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_quarantine.sacados (

    quarentena_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    sacado_id TEXT NULL,

    razao_social TEXT NULL,

    cnpj_ficticio TEXT NULL,

    cnpj_original TEXT NULL,

    cidade TEXT NULL,

    estado_original TEXT NULL,

    estado VARCHAR(50) NULL,

    nome_estado VARCHAR(30) NULL,

    estado_corrigido BOOLEAN NOT NULL,


    -- CONTROLE DE QUALIDADE

    quantidade_id BIGINT UNSIGNED NOT NULL,

    quantidade_cnpj BIGINT UNSIGNED NOT NULL,

    quantidade_razao_social BIGINT UNSIGNED NOT NULL,

    diagnostico_qualidade TEXT NOT NULL,

    alertas_qualidade TEXT NULL,


    -- RASTREABILIDADE

    data_quarentena DATETIME NOT NULL

        DEFAULT CURRENT_TIMESTAMP,


    -- CHAVE PRIMARIA

    PRIMARY KEY (quarentena_id),


    -- INDICE

    INDEX idx_sacados_quarantine_id (sacado_id(50))

)

ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

-- =====================================================
-- CRIACAO DA TABELA STAGING
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_staging.sacados (

    sacado_id CHAR(7) NOT NULL,

    razao_social VARCHAR(150) NOT NULL,

    cnpj_ficticio CHAR(14) NOT NULL,

    cnpj_original VARCHAR(100) NOT NULL,

    cidade VARCHAR(100) NULL,

    estado_original TEXT NOT NULL,

    estado CHAR(2) NOT NULL,

    nome_estado VARCHAR(30) NOT NULL,

    estado_corrigido BOOLEAN NOT NULL,

    alertas_qualidade VARCHAR(255) NULL,

    PRIMARY KEY (sacado_id),

    UNIQUE KEY uk_sacados_cnpj (cnpj_ficticio),

    INDEX idx_sacados_estado (estado),

    CONSTRAINT chk_sacados_estado_corrigido
        CHECK (estado_corrigido IN (0, 1))

)

ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;


-- =====================================================
-- CRIACAO DA TABELA QUARANTINE
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_quarantine.sacados (

    quarentena_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    sacado_id TEXT NULL,

    razao_social TEXT NULL,

    cnpj_ficticio TEXT NULL,

    cnpj_original TEXT NULL,

    cidade TEXT NULL,

    estado_original TEXT NULL,

    estado VARCHAR(50) NULL,

    nome_estado VARCHAR(30) NULL,

    estado_corrigido BOOLEAN NOT NULL,

    quantidade_id BIGINT UNSIGNED NOT NULL,

    quantidade_cnpj BIGINT UNSIGNED NOT NULL,

    quantidade_razao_social BIGINT UNSIGNED NOT NULL,

    diagnostico_qualidade TEXT NOT NULL,

    alertas_qualidade TEXT NULL,

    data_quarentena DATETIME NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (quarentena_id),

    INDEX idx_sacados_quarantine_id (sacado_id(50))

)

ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;
