-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: GARANTIAS
-- ETAPA 01: DIAGNOSTICO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- Estrutura

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw', 'garantias'
);


-- Valores ausentes

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw', 'garantias'
);


-- Duplicidades

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw',
    'garantias',
    'garantia_id'
);


-- Integridade referencial RAW

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'garantias', 'operacao_id',
    'nexo_raw', 'operacoes_credito', 'operacao_id'
);


-- Integridade referencial STAGING

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'garantias', 'operacao_id',
    'nexo_staging', 'operacoes_credito', 'operacao_id'
);


-- Integridade referencial QUARANTINE

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'garantias', 'operacao_id',
    'nexo_quarantine', 'operacoes_credito', 'operacao_id'
);


-- Tipos de garantia

SELECT
    nexo_utils.fn_tratar_texto(tipo_garantia)
        AS tipo_garantia,

    COUNT(*) AS quantidade

FROM nexo_raw.garantias

GROUP BY 1
ORDER BY quantidade DESC;


-- Status das garantias

SELECT
    nexo_utils.fn_tratar_texto(status_garantia)
        AS status_garantia,

    COUNT(*) AS quantidade

FROM nexo_raw.garantias

GROUP BY 1
ORDER BY quantidade DESC;


-- Amostra

SELECT *
FROM nexo_raw.garantias
LIMIT 15;

CREATE OR REPLACE VIEW
    nexo_staging.vw_garantias_tratadas AS

SELECT

    nexo_utils.fn_tratar_identificador(
        garantia_id
    ) AS garantia_id,

    nexo_utils.fn_tratar_identificador(
        operacao_id
    ) AS operacao_id,

    nexo_utils.fn_tratar_texto(
        tipo_garantia
    ) AS tipo_garantia,

    nexo_utils.fn_tratar_texto(
        descricao_ficticia
    ) AS descricao_ficticia,

    nexo_utils.fn_tratar_monetario(
        valor_estimado
    ) AS valor_estimado,

    nexo_utils.fn_tratar_data(
        data_avaliacao
    ) AS data_avaliacao,

    nexo_utils.fn_tratar_percentual(
        percentual_cobertura
    ) AS percentual_cobertura,

    nexo_utils.fn_tratar_texto(
        status_garantia
    ) AS status_garantia

FROM nexo_raw.garantias;

SELECT

    COUNT(*) AS total_registros,

    SUM(valor_estimado IS NULL)
        AS valores_ausentes,

    SUM(data_avaliacao IS NULL)
        AS datas_ausentes,

    SUM(percentual_cobertura IS NULL)
        AS coberturas_ausentes,

    SUM(valor_estimado < 0)
        AS valores_negativos,

    SUM(valor_estimado = 0)
        AS valores_zerados,

    SUM(percentual_cobertura < 0)
        AS coberturas_negativas,

    SUM(percentual_cobertura = 0)
        AS coberturas_zeradas,

    SUM(percentual_cobertura > 100)
        AS coberturas_acima_100,

    SUM(valor_estimado)
        AS valor_total_garantias,

    MIN(valor_estimado)
        AS menor_valor,

    MAX(valor_estimado)
        AS maior_valor,

    MIN(percentual_cobertura)
        AS menor_cobertura,

    MAX(percentual_cobertura)
        AS maior_cobertura,

    AVG(percentual_cobertura)
        AS media_cobertura

FROM nexo_staging.vw_garantias_tratadas\G

WITH versoes AS (

    SELECT DISTINCT *
    FROM nexo_staging.vw_garantias_tratadas

),

contagem AS (

    SELECT
        garantia_id,
        COUNT(*) AS quantidade_registros

    FROM nexo_staging.vw_garantias_tratadas

    GROUP BY garantia_id

    HAVING COUNT(*) > 1

)

SELECT

    c.garantia_id,
    c.quantidade_registros,

    COUNT(*) AS quantidade_versoes,

    CASE
        WHEN COUNT(*) = 1
            THEN 'DUPLICIDADE_IDENTICA'
        ELSE 'DUPLICIDADE_DIVERGENTE'
    END AS classificacao

FROM contagem AS c

INNER JOIN versoes AS v
    ON c.garantia_id = v.garantia_id

GROUP BY
    c.garantia_id,
    c.quantidade_registros;

WITH garantias AS (

    SELECT

        operacao_id,

        COUNT(*) AS quantidade_garantias

    FROM nexo_staging.vw_garantias_tratadas

    GROUP BY operacao_id

)

SELECT

    COUNT(*) AS operacoes_com_garantias,

    SUM(quantidade_garantias = 1)
        AS garantia_unica,

    SUM(quantidade_garantias > 1)
        AS multiplas_garantias,

    MAX(quantidade_garantias)
        AS maior_quantidade

FROM garantias\G

WITH cobertura AS (

    SELECT

        g.garantia_id,
        g.operacao_id,
        g.percentual_cobertura,

        ROUND(
            g.valor_estimado
            / NULLIF(o.valor_solicitado, 0) * 100,
            2
        ) AS cobertura_solicitado,

        ROUND(
            g.valor_estimado
            / NULLIF(o.valor_aprovado, 0) * 100,
            2
        ) AS cobertura_aprovado,

        ROUND(
            g.valor_estimado
            / NULLIF(o.valor_total_contratado, 0) * 100,
            2
        ) AS cobertura_contratado

    FROM nexo_staging.vw_garantias_tratadas AS g

    INNER JOIN nexo_staging.operacoes_credito AS o

        ON g.operacao_id = o.operacao_id

)

SELECT

    COUNT(*) AS registros_analisados,

    SUM(
        ABS(
            percentual_cobertura - cobertura_solicitado
        ) <= 0.01
    ) AS corresponde_solicitado,

    SUM(
        ABS(
            percentual_cobertura - cobertura_aprovado
        ) <= 0.01
    ) AS corresponde_aprovado,

    SUM(
        ABS(
            percentual_cobertura - cobertura_contratado
        ) <= 0.01
    ) AS corresponde_contratado

FROM cobertura\G

SELECT

    o.status_operacao,
    g.status_garantia,

    COUNT(*) AS quantidade,

    SUM(
        g.data_avaliacao < o.data_solicitacao
    ) AS avaliadas_antes_solicitacao,

    SUM(
        g.data_avaliacao > o.data_liberacao
    ) AS avaliadas_apos_liberacao,

    SUM(o.data_liberacao IS NULL)
        AS operacoes_sem_data_liberacao,

    SUM(g.valor_estimado)
        AS total_garantias

FROM nexo_staging.vw_garantias_tratadas AS g

INNER JOIN nexo_staging.operacoes_credito AS o

    ON g.operacao_id = o.operacao_id

GROUP BY
    o.status_operacao,
    g.status_garantia;

