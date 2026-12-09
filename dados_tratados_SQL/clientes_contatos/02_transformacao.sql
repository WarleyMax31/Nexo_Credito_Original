-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: CLIENTES_CONTATOS
-- TRANSFORMACAO E ESTRUTURA FISICA
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- =====================================================
-- 01. VIEW DEFINITIVA
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_clientes_contatos_final AS

WITH base AS (

    SELECT

        c.*,

        COUNT(*) OVER (
            PARTITION BY c.contato_id
        ) AS quantidade_registros_id,

        e.empresa_id AS empresa_referencia,

        e.cidade AS cidade_empresa,

        e.estado AS estado_empresa

    FROM nexo_staging.vw_clientes_contatos_tratados c

    LEFT JOIN nexo_staging.empresas e
        ON c.empresa_id = e.empresa_id

),

tratamento AS (

    SELECT

        contato_id,
        empresa_id,
        tipo_contato,
        email_ficticio,
        telefone_ficticio,

        cidade AS cidade_original,

        CASE

            WHEN cidade IS NULL
                AND cidade_empresa IS NOT NULL
                AND estado = estado_empresa

            THEN cidade_empresa

            ELSE cidade

        END AS cidade,

        estado_original,
        estado,
        nome_estado,
        data_atualizacao,

        cidade_empresa,
        estado_empresa,
        empresa_referencia,
        quantidade_registros_id,

        CASE

            WHEN cidade IS NULL
                AND cidade_empresa IS NOT NULL
                AND estado = estado_empresa

            THEN 1

            ELSE 0

        END AS cidade_recuperada,

        CASE

            WHEN estado IS NOT NULL
                AND BINARY estado_original <> BINARY estado
            THEN 1

            ELSE 0

        END AS estado_corrigido,

        CASE

            WHEN email_ficticio REGEXP
                '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'

            THEN 1

            ELSE 0

        END AS email_valido,

        CASE

            WHEN telefone_ficticio REGEXP
                '^[0-9]{10,11}$'

            THEN 1

            ELSE 0

        END AS telefone_valido

    FROM base

),

qualidade AS (

    SELECT

        *,

        NULLIF(

            CONCAT_WS(
                ' | ',

                CASE

                    WHEN contato_id IS NULL
                        OR contato_id NOT REGEXP
                            '^CTO[0-9]{4}$'

                    THEN 'IDENTIFICADOR INVALIDO'

                END,

                CASE

                    WHEN quantidade_registros_id > 1

                    THEN 'IDENTIFICADOR DUPLICADO'

                END,

                CASE

                    WHEN empresa_referencia IS NULL

                    THEN 'EMPRESA NAO APROVADA'

                END,

                CASE

                    WHEN tipo_contato IS NULL

                        OR tipo_contato NOT IN (
                            'FINANCEIRO',
                            'DIRETORIA',
                            'COMERCIAL',
                            'JURÍDICO'
                        )

                    THEN 'TIPO CONTATO INVALIDO'

                END,

                CASE

                    WHEN email_valido = 0

                    THEN 'EMAIL INVALIDO OU AUSENTE'

                END,

                CASE

                    WHEN telefone_valido = 0

                    THEN 'TELEFONE INVALIDO OU AUSENTE'

                END,

                CASE

                    WHEN estado IS NULL

                    THEN 'ESTADO INVALIDO'

                END,

                CASE

                    WHEN data_atualizacao IS NULL

                    THEN 'DATA INVALIDA'

                END

            ),

            ''

        ) AS diagnostico_qualidade,

        NULLIF(

            CONCAT_WS(
                ' | ',

                CASE

                    WHEN cidade_recuperada = 1

                    THEN 'CIDADE INFERIDA PELO CADASTRO DA EMPRESA'

                END,

                CASE

                    WHEN cidade IS NULL

                    THEN 'CIDADE NAO INFORMADA'

                END,

                CASE

                    WHEN estado_corrigido = 1

                    THEN 'ESTADO PADRONIZADO'

                END,

                CASE

                    WHEN cidade_original IS NOT NULL

                        AND cidade_empresa IS NOT NULL

                        AND cidade_original <> cidade_empresa

                    THEN 'CIDADE DIVERGENTE DA EMPRESA'

                END,

                CASE

                    WHEN estado_empresa IS NOT NULL

                        AND estado <> estado_empresa

                    THEN 'ESTADO DIVERGENTE DA EMPRESA'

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


-- =====================================================
-- 02. ESTRUTURA FISICA STAGING
-- =====================================================

CREATE TABLE IF NOT EXISTS
    nexo_staging.clientes_contatos (

    contato_id CHAR(7) NOT NULL,

    empresa_id CHAR(7) NOT NULL,

    tipo_contato VARCHAR(30) NOT NULL,

    email_ficticio VARCHAR(254) NOT NULL,

    telefone_ficticio VARCHAR(11) NOT NULL,

    cidade_original VARCHAR(150),

    cidade VARCHAR(150),

    estado_original VARCHAR(100),

    estado CHAR(2) NOT NULL,

    nome_estado VARCHAR(30) NOT NULL,

    data_atualizacao DATE NOT NULL,

    cidade_recuperada BOOLEAN NOT NULL,

    estado_corrigido BOOLEAN NOT NULL,

    email_valido BOOLEAN NOT NULL,

    telefone_valido BOOLEAN NOT NULL,

    alertas_qualidade VARCHAR(500),

    PRIMARY KEY (contato_id),

    CONSTRAINT fk_contatos_empresa

        FOREIGN KEY (empresa_id)

        REFERENCES nexo_staging.empresas (
            empresa_id
        ),

    CONSTRAINT ck_contatos_tipo

        CHECK (
            tipo_contato IN (
                'FINANCEIRO',
                'DIRETORIA',
                'COMERCIAL',
                'JURÍDICO'
            )
        ),

    CONSTRAINT ck_contatos_telefone

        CHECK (
            CHAR_LENGTH(telefone_ficticio)
                IN (10, 11)
        ),

    CONSTRAINT ck_contatos_email_valido

        CHECK (email_valido = 1),

    CONSTRAINT ck_contatos_telefone_valido

        CHECK (telefone_valido = 1),

    CONSTRAINT ck_contatos_estado

        CHECK (
            estado IN (
                'AC','AL','AP','AM','BA','CE',
                'DF','ES','GO','MA','MT','MS',
                'MG','PA','PB','PR','PE','PI',
                'RJ','RN','RS','RO','RR','SC',
                'SP','SE','TO'
            )
        ),

    CONSTRAINT ck_contatos_cidade_recuperada

        CHECK (

            cidade_recuperada IN (0, 1)

            AND (

                cidade_recuperada = 0

                OR (

                    cidade_original IS NULL

                    AND cidade IS NOT NULL

                )

            )

        ),

    CONSTRAINT ck_contatos_estado_corrigido

        CHECK (
            estado_corrigido IN (0, 1)
        )

)

ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;


-- =====================================================
-- 03. ESTRUTURA FISICA QUARANTINE
-- =====================================================

CREATE TABLE IF NOT EXISTS
    nexo_quarantine.clientes_contatos (

    quarentena_id BIGINT UNSIGNED
        AUTO_INCREMENT PRIMARY KEY,

    contato_id TEXT,

    empresa_id TEXT,

    tipo_contato TEXT,

    email_ficticio TEXT,

    telefone_ficticio TEXT,

    cidade_original TEXT,

    cidade TEXT,

    estado_original TEXT,

    estado CHAR(2),

    nome_estado VARCHAR(30),

    data_atualizacao DATE,

    cidade_recuperada BOOLEAN NOT NULL,

    estado_corrigido BOOLEAN NOT NULL,

    email_valido BOOLEAN NOT NULL,

    telefone_valido BOOLEAN NOT NULL,

    quantidade_registros_id BIGINT UNSIGNED,

    diagnostico_qualidade TEXT NOT NULL,

    alertas_qualidade TEXT,

    data_quarentena DATETIME
        DEFAULT CURRENT_TIMESTAMP

)

ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;


-- =====================================================
-- 04. RESUMO CONSOLIDADO DA TRANSFORMACAO
-- =====================================================

SELECT

    destino,

    COUNT(*) AS quantidade,

    SUM(cidade_recuperada)
        AS cidades_recuperadas,

    SUM(cidade IS NULL)
        AS cidades_ausentes,

    SUM(estado_corrigido)
        AS estados_corrigidos,

    SUM(email_valido)
        AS emails_validos,

    SUM(telefone_valido)
        AS telefones_validos

FROM nexo_staging.vw_clientes_contatos_final

GROUP BY destino;


-- FIM DA TRANSFORMACAO