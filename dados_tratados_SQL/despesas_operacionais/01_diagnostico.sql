-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: DESPESAS_OPERACIONAIS
-- DIAGNOSTICO CONSOLIDADO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- 01. DIAGNOSTICO PADRAO

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw', 'despesas_operacionais'
);

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw', 'despesas_operacionais'
);

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw', 'despesas_operacionais', 'despesa_id'
);


-- 02. PADRONIZACAO PRELIMINAR

CREATE OR REPLACE VIEW
    nexo_staging.vw_despesas_operacionais_tratados AS

SELECT
    nexo_utils.fn_tratar_identificador(despesa_id)
        AS despesa_id,

    nexo_utils.fn_tratar_data(data_despesa)
        AS data_despesa,

    nexo_utils.fn_tratar_texto(categoria_despesa)
        AS categoria_despesa,

    nexo_utils.fn_tratar_texto(descricao)
        AS descricao,

    nexo_utils.fn_tratar_texto(departamento)
        AS departamento,

    nexo_utils.fn_tratar_monetario(valor_despesa)
        AS valor_despesa,

    nexo_utils.fn_tratar_texto(status_pagamento)
        AS status_pagamento

FROM nexo_raw.despesas_operacionais;


-- 03. PERFIL E QUALIDADE DOS DADOS

SELECT
    COUNT(*) AS total_registros,

    COUNT(DISTINCT despesa_id)
        AS despesas_distintas,

    COUNT(DISTINCT categoria_despesa)
        AS categorias_distintas,

    COUNT(DISTINCT departamento)
        AS departamentos_distintos,

    MIN(CHAR_LENGTH(despesa_id))
        AS tamanho_minimo_id,

    MAX(CHAR_LENGTH(despesa_id))
        AS tamanho_maximo_id,

    SUM(despesa_id IS NULL)
        AS ids_ausentes,

    SUM(data_despesa IS NULL)
        AS datas_invalidas,

    SUM(categoria_despesa IS NULL)
        AS categorias_ausentes,

    SUM(descricao IS NULL)
        AS descricoes_ausentes,

    SUM(departamento IS NULL)
        AS departamentos_ausentes,

    SUM(valor_despesa IS NULL)
        AS valores_ausentes,

    SUM(status_pagamento IS NULL)
        AS status_ausentes,

    MIN(data_despesa)
        AS primeira_despesa,

    MAX(data_despesa)
        AS ultima_despesa

FROM nexo_staging.vw_despesas_operacionais_tratados;


-- 04. DIAGNOSTICO FINANCEIRO

SELECT
    COUNT(*) AS quantidade_despesas,

    SUM(valor_despesa)
        AS total_despesas,

    ROUND(AVG(valor_despesa), 2)
        AS ticket_medio,

    MIN(valor_despesa)
        AS menor_despesa,

    MAX(valor_despesa)
        AS maior_despesa,

    SUM(valor_despesa < 0)
        AS despesas_negativas,

    SUM(valor_despesa = 0)
        AS despesas_zeradas,

    SUM(valor_despesa > 0)
        AS despesas_positivas

FROM nexo_staging.vw_despesas_operacionais_tratados;


-- 05. DISTRIBUICAO POR CATEGORIA E STATUS

SELECT
    categoria_despesa,
    status_pagamento,

    COUNT(*) AS quantidade,

    SUM(valor_despesa)
        AS total_despesas,

    ROUND(AVG(valor_despesa), 2)
        AS ticket_medio

FROM nexo_staging.vw_despesas_operacionais_tratados

GROUP BY
    categoria_despesa,
    status_pagamento

ORDER BY
    categoria_despesa,
    total_despesas DESC;


-- 06. DISTRIBUICAO POR DEPARTAMENTO

SELECT
    departamento,

    COUNT(*) AS quantidade,

    COUNT(DISTINCT categoria_despesa)
        AS categorias_distintas,

    SUM(valor_despesa)
        AS total_despesas,

    ROUND(AVG(valor_despesa), 2)
        AS ticket_medio

FROM nexo_staging.vw_despesas_operacionais_tratados

GROUP BY departamento

ORDER BY total_despesas DESC;


-- 07. DUPLICIDADES POR IDENTIFICADOR

WITH registros AS (

    SELECT
        despesa_id,
        COUNT(*) AS quantidade_registros

    FROM nexo_staging.vw_despesas_operacionais_tratados

    WHERE despesa_id IS NOT NULL

    GROUP BY despesa_id

    HAVING COUNT(*) > 1

),

versoes AS (

    SELECT DISTINCT
        despesa_id,
        data_despesa,
        categoria_despesa,
        descricao,
        departamento,
        valor_despesa,
        status_pagamento

    FROM nexo_staging.vw_despesas_operacionais_tratados

),

controle AS (

    SELECT
        despesa_id,
        COUNT(*) AS quantidade_versoes

    FROM versoes

    GROUP BY despesa_id

)

SELECT
    r.despesa_id,
    r.quantidade_registros,
    c.quantidade_versoes,

    CASE
        WHEN c.quantidade_versoes = 1
            THEN 'IDENTICA'
        ELSE 'DIVERGENTE'
    END AS classificacao

FROM registros r

INNER JOIN controle c
    ON r.despesa_id = c.despesa_id;


-- 08. POSSIVEIS LANCAMENTOS DUPLICADOS

SELECT
    data_despesa,
    categoria_despesa,
    descricao,
    departamento,
    valor_despesa,
    status_pagamento,

    COUNT(*) AS quantidade_registros,

    COUNT(DISTINCT despesa_id)
        AS identificadores_distintos

FROM nexo_staging.vw_despesas_operacionais_tratados

GROUP BY
    data_despesa,
    categoria_despesa,
    descricao,
    departamento,
    valor_despesa,
    status_pagamento

HAVING COUNT(DISTINCT despesa_id) > 1

ORDER BY quantidade_registros DESC

LIMIT 20;


-- 09. EVIDENCIAS PARA RECUPERACAO CADASTRAL

SELECT
    descricao,
    categoria_despesa,

    COUNT(*) AS quantidade_evidencias,

    COUNT(DISTINCT departamento)
        AS departamentos_distintos,

    MIN(departamento)
        AS departamento_candidato

FROM nexo_staging.vw_despesas_operacionais_tratados

WHERE descricao IS NOT NULL
    AND categoria_despesa IS NOT NULL
    AND departamento IS NOT NULL

GROUP BY
    descricao,
    categoria_despesa

HAVING COUNT(DISTINCT departamento) = 1
    AND COUNT(*) >= 2

    AND EXISTS (

        SELECT 1

        FROM nexo_staging.vw_despesas_operacionais_tratados d

        WHERE d.departamento IS NULL

            AND d.descricao =
                vw_despesas_operacionais_tratados.descricao

            AND d.categoria_despesa =
                vw_despesas_operacionais_tratados.categoria_despesa

    );


-- 10. AMOSTRA DAS INCONSISTENCIAS

SELECT *

FROM nexo_staging.vw_despesas_operacionais_tratados

WHERE
    despesa_id IS NULL

    OR data_despesa IS NULL

    OR categoria_despesa IS NULL

    OR descricao IS NULL

    OR departamento IS NULL

    OR valor_despesa IS NULL

    OR valor_despesa <= 0

    OR status_pagamento IS NULL

LIMIT 30;


-- FIM DO DIAGNOSTICO

