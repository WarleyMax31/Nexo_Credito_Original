-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: METAS_MENSAIS
-- DIAGNOSTICO CONSOLIDADO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- 01. DIAGNOSTICO PADRAO

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw', 'metas_mensais'
);

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw', 'metas_mensais'
);

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw', 'metas_mensais', 'meta_id'
);


-- 02. PADRONIZACAO PRELIMINAR

CREATE OR REPLACE VIEW
    nexo_staging.vw_metas_mensais_tratados AS

SELECT

    nexo_utils.fn_tratar_identificador(meta_id)
        AS meta_id,

    mes_referencia AS mes_referencia_original,

    CASE

        WHEN TRIM(mes_referencia)
            REGEXP '^[0-9]{4}-(0[1-9]|1[0-2])$'

        THEN nexo_utils.fn_tratar_data(
            CONCAT(TRIM(mes_referencia), '-01')
        )

        WHEN TRIM(mes_referencia)
            REGEXP '^(0[1-9]|1[0-2])/[0-9]{4}$'

        THEN nexo_utils.fn_tratar_data(
            CONCAT('01/', TRIM(mes_referencia))
        )

        ELSE nexo_utils.fn_tratar_data(
            mes_referencia
        )

    END AS mes_referencia,

    nexo_utils.fn_tratar_texto(indicador)
        AS indicador,

    meta_valor AS meta_valor_original,

    resultado_valor AS resultado_valor_original,

    nexo_utils.fn_tratar_monetario(meta_valor)
        AS meta_valor,

    nexo_utils.fn_tratar_monetario(resultado_valor)
        AS resultado_valor,

    nexo_utils.fn_tratar_texto(unidade_medida)
        AS unidade_medida

FROM nexo_raw.metas_mensais;


-- 03. PERFIL CONSOLIDADO

SELECT

    COUNT(*) AS total_registros,

    COUNT(DISTINCT meta_id)
        AS metas_distintas,

    COUNT(DISTINCT indicador)
        AS indicadores_distintos,

    COUNT(DISTINCT unidade_medida)
        AS unidades_distintas,

    COUNT(
        DISTINCT DATE_FORMAT(
            mes_referencia, '%Y-%m'
        )
    ) AS meses_distintos,

    MIN(CHAR_LENGTH(meta_id))
        AS tamanho_minimo_id,

    MAX(CHAR_LENGTH(meta_id))
        AS tamanho_maximo_id,

    SUM(meta_id IS NULL)
        AS ids_ausentes,

    SUM(mes_referencia IS NULL)
        AS meses_invalidos,

    SUM(DAY(mes_referencia) <> 1)
        AS datas_fora_inicio_mes,

    SUM(indicador IS NULL)
        AS indicadores_ausentes,

    SUM(meta_valor IS NULL)
        AS metas_ausentes,

    SUM(resultado_valor IS NULL)
        AS resultados_ausentes,

    SUM(unidade_medida IS NULL)
        AS unidades_ausentes,

    MIN(mes_referencia)
        AS primeiro_periodo,

    MAX(mes_referencia)
        AS ultimo_periodo

FROM nexo_staging.vw_metas_mensais_tratados;


-- 04. DISTRIBUICAO POR INDICADOR E UNIDADE

SELECT

    indicador,

    unidade_medida,

    COUNT(*) AS quantidade,

    MIN(meta_valor)
        AS menor_meta,

    MAX(meta_valor)
        AS maior_meta,

    ROUND(AVG(meta_valor), 4)
        AS media_meta,

    MIN(resultado_valor)
        AS menor_resultado,

    MAX(resultado_valor)
        AS maior_resultado,

    ROUND(AVG(resultado_valor), 4)
        AS media_resultado,

    SUM(meta_valor < 0)
        AS metas_negativas,

    SUM(meta_valor = 0)
        AS metas_zeradas,

    SUM(resultado_valor < 0)
        AS resultados_negativos,

    SUM(resultado_valor = 0)
        AS resultados_zerados,

    SUM(resultado_valor > meta_valor)
        AS resultados_acima_meta,

    SUM(resultado_valor = meta_valor)
        AS resultados_iguais_meta,

    SUM(resultado_valor < meta_valor)
        AS resultados_abaixo_meta

FROM nexo_staging.vw_metas_mensais_tratados

GROUP BY
    indicador,
    unidade_medida

ORDER BY indicador;


-- 05. CONTROLE DAS UNIDADES DE MEDIDA

SELECT

    indicador,

    COUNT(DISTINCT unidade_medida)
        AS quantidade_unidades,

    GROUP_CONCAT(
        DISTINCT unidade_medida
        ORDER BY unidade_medida
        SEPARATOR ' | '
    ) AS unidades_encontradas

FROM nexo_staging.vw_metas_mensais_tratados

GROUP BY indicador;


-- 06. GRANULARIDADE MENSAL

SELECT

    DATE_FORMAT(
        mes_referencia, '%Y-%m'
    ) AS periodo,

    COUNT(*) AS quantidade_metas,

    COUNT(DISTINCT indicador)
        AS indicadores_distintos,

    GROUP_CONCAT(
        DISTINCT indicador
        ORDER BY indicador
        SEPARATOR ' | '
    ) AS indicadores_disponiveis

FROM nexo_staging.vw_metas_mensais_tratados

GROUP BY
    DATE_FORMAT(mes_referencia, '%Y-%m')

ORDER BY periodo;


-- 07. DUPLICIDADES NA CHAVE DE NEGOCIO

SELECT

    DATE_FORMAT(
        mes_referencia, '%Y-%m'
    ) AS periodo,

    indicador,

    COUNT(*) AS quantidade_registros,

    COUNT(DISTINCT meta_id)
        AS identificadores_distintos,

    COUNT(DISTINCT meta_valor)
        AS metas_distintas,

    COUNT(DISTINCT resultado_valor)
        AS resultados_distintos,

    COUNT(DISTINCT unidade_medida)
        AS unidades_distintas

FROM nexo_staging.vw_metas_mensais_tratados

GROUP BY

    DATE_FORMAT(mes_referencia, '%Y-%m'),

    indicador

HAVING COUNT(*) > 1

ORDER BY quantidade_registros DESC;


-- 08. COBERTURA TEMPORAL POR INDICADOR

SELECT

    indicador,

    COUNT(
        DISTINCT DATE_FORMAT(
            mes_referencia, '%Y-%m'
        )
    ) AS meses_disponiveis,

    MIN(mes_referencia)
        AS primeiro_mes,

    MAX(mes_referencia)
        AS ultimo_mes,

    TIMESTAMPDIFF(

        MONTH,

        CAST(
            DATE_FORMAT(
                MIN(mes_referencia), '%Y-%m-01'
            ) AS DATE
        ),

        CAST(
            DATE_FORMAT(
                MAX(mes_referencia), '%Y-%m-01'
            ) AS DATE
        )

    ) + 1 AS meses_esperados

FROM nexo_staging.vw_metas_mensais_tratados

WHERE mes_referencia IS NOT NULL

GROUP BY indicador;


-- 09. AMOSTRA DOS FORMATOS ORIGINAIS

SELECT DISTINCT

    indicador,

    unidade_medida,

    mes_referencia_original,

    mes_referencia,

    meta_valor_original,

    resultado_valor_original,

    meta_valor,

    resultado_valor

FROM nexo_staging.vw_metas_mensais_tratados

ORDER BY
    indicador,
    mes_referencia

LIMIT 30;


-- 10. AMOSTRA DAS INCONSISTENCIAS

SELECT *

FROM nexo_staging.vw_metas_mensais_tratados

WHERE

    meta_id IS NULL

    OR mes_referencia IS NULL

    OR indicador IS NULL

    OR unidade_medida IS NULL

    OR meta_valor IS NULL

    OR resultado_valor IS NULL

    OR meta_valor <= 0

    OR resultado_valor < 0

LIMIT 30;


-- FIM DO DIAGNOSTICO

