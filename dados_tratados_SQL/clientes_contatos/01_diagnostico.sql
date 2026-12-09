-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: CLIENTES_CONTATOS
-- DIAGNOSTICO CONSOLIDADO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

-- 01. DIAGNOSTICO PADRAO

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw', 'clientes_contatos'
);

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw', 'clientes_contatos'
);

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw', 'clientes_contatos', 'contato_id'
);

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'clientes_contatos', 'empresa_id',
    'nexo_staging', 'empresas', 'empresa_id'
);


-- 02. PADRONIZACAO PRELIMINAR

CREATE OR REPLACE VIEW
    nexo_staging.vw_clientes_contatos_tratados AS

SELECT
    nexo_utils.fn_tratar_identificador(contato_id)
        AS contato_id,

    nexo_utils.fn_tratar_identificador(empresa_id)
        AS empresa_id,

    nexo_utils.fn_tratar_texto(tipo_contato)
        AS tipo_contato,

    NULLIF(LOWER(TRIM(email_ficticio)), '')
        AS email_ficticio,

    NULLIF(
        REGEXP_REPLACE(telefone_ficticio, '[^0-9]', ''),
        ''
    ) AS telefone_ficticio,

    nexo_utils.fn_tratar_texto(cidade)
        AS cidade,

    estado AS estado_original,

    nexo_utils.fn_tratar_uf(estado)
        AS estado,

    nexo_utils.fn_tratar_nome_estado(estado)
        AS nome_estado,

    nexo_utils.fn_tratar_data(data_atualizacao)
        AS data_atualizacao

FROM nexo_raw.clientes_contatos;


-- 03. PERFIL CONSOLIDADO

SELECT
    COUNT(*) AS total_registros,

    COUNT(DISTINCT contato_id)
        AS contatos_distintos,

    COUNT(DISTINCT empresa_id)
        AS empresas_distintas,

    MIN(CHAR_LENGTH(contato_id))
        AS tamanho_minimo_id,

    MAX(CHAR_LENGTH(contato_id))
        AS tamanho_maximo_id,

    SUM(email_ficticio IS NULL)
        AS emails_ausentes,

    SUM(telefone_ficticio IS NULL)
        AS telefones_ausentes,

    SUM(
        email_ficticio IS NOT NULL
        AND email_ficticio NOT REGEXP
        '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
    ) AS emails_invalidos,

    SUM(
        telefone_ficticio IS NOT NULL
        AND CHAR_LENGTH(telefone_ficticio) NOT IN (10, 11)
    ) AS telefones_invalidos,

    SUM(
        email_ficticio IS NULL
        AND telefone_ficticio IS NULL
    ) AS contatos_sem_comunicacao,

    SUM(cidade IS NULL)
        AS cidades_ausentes,

    SUM(estado IS NULL)
        AS estados_nao_identificados,

    SUM(data_atualizacao IS NULL)
        AS datas_nao_identificadas,

    MIN(data_atualizacao)
        AS primeira_atualizacao,

    MAX(data_atualizacao)
        AS ultima_atualizacao

FROM nexo_staging.vw_clientes_contatos_tratados;


-- 04. TIPOS DE CONTATO

SELECT
    tipo_contato,
    COUNT(*) AS quantidade

FROM nexo_staging.vw_clientes_contatos_tratados

GROUP BY tipo_contato

ORDER BY quantidade DESC;


-- 05. DUPLICIDADES E VERSOES

WITH registros AS (

    SELECT
        contato_id,
        COUNT(*) AS quantidade_registros

    FROM nexo_staging.vw_clientes_contatos_tratados

    GROUP BY contato_id

),

versoes AS (

    SELECT DISTINCT
        contato_id,
        empresa_id,
        tipo_contato,
        email_ficticio,
        telefone_ficticio,
        cidade,
        estado,
        data_atualizacao

    FROM nexo_staging.vw_clientes_contatos_tratados

),

controle AS (

    SELECT
        contato_id,
        COUNT(*) AS quantidade_versoes

    FROM versoes

    GROUP BY contato_id

)

SELECT
    r.contato_id,
    r.quantidade_registros,
    c.quantidade_versoes

FROM registros r

INNER JOIN controle c
    ON r.contato_id = c.contato_id

WHERE r.quantidade_registros > 1;


-- 06. CONTATOS COMPARTILHADOS

SELECT
    'EMAIL' AS tipo,
    email_ficticio AS identificador,
    COUNT(DISTINCT empresa_id) AS empresas

FROM nexo_staging.vw_clientes_contatos_tratados

WHERE email_ficticio IS NOT NULL

GROUP BY email_ficticio

HAVING COUNT(DISTINCT empresa_id) > 1

UNION ALL

SELECT
    'TELEFONE',
    telefone_ficticio,
    COUNT(DISTINCT empresa_id)

FROM nexo_staging.vw_clientes_contatos_tratados

WHERE telefone_ficticio IS NOT NULL

GROUP BY telefone_ficticio

HAVING COUNT(DISTINCT empresa_id) > 1;


-- 07. COERENCIA COM O CADASTRO DE EMPRESAS

SELECT
    COUNT(*) AS total_contatos,

    SUM(e.empresa_id IS NULL)
        AS empresas_invalidas,

    SUM(c.cidade IS NULL AND e.cidade IS NOT NULL)
        AS cidades_candidatas_recuperacao,

    SUM(c.estado IS NULL AND e.estado IS NOT NULL)
        AS estados_candidatos_recuperacao,

    SUM(c.cidade <> e.cidade)
        AS cidades_divergentes,

    SUM(c.estado <> e.estado)
        AS estados_divergentes

FROM nexo_staging.vw_clientes_contatos_tratados c

LEFT JOIN nexo_staging.empresas e
    ON c.empresa_id = e.empresa_id;


-- 08. INCONSISTENCIAS RELEVANTES

SELECT
    c.*,
    e.cidade AS cidade_empresa,
    e.estado AS estado_empresa

FROM nexo_staging.vw_clientes_contatos_tratados c

LEFT JOIN nexo_staging.empresas e
    ON c.empresa_id = e.empresa_id

WHERE
    c.contato_id IS NULL

    OR e.empresa_id IS NULL

    OR c.email_ficticio IS NULL

    OR c.telefone_ficticio IS NULL

    OR c.cidade IS NULL

    OR c.estado IS NULL

    OR c.data_atualizacao IS NULL

    OR c.email_ficticio NOT REGEXP
       '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'

    OR CHAR_LENGTH(c.telefone_ficticio) NOT IN (10, 11)

LIMIT 50;

-- FIM DO DIAGNOSTICO

