-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: HISTORICO_STATUS
-- DIAGNOSTICO CONSOLIDADO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- 01. DIAGNOSTICO PADRAO

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw', 'historico_status'
);

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw', 'historico_status'
);

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw', 'historico_status', 'historico_id'
);


-- 02. PADRONIZACAO PRELIMINAR

CREATE OR REPLACE VIEW
    nexo_staging.vw_historico_status_tratados AS

SELECT

    nexo_utils.fn_tratar_identificador(historico_id)
        AS historico_id,

    nexo_utils.fn_tratar_texto(tipo_registro)
        AS tipo_registro,

    nexo_utils.fn_tratar_identificador(registro_id)
        AS registro_id,

    nexo_utils.fn_tratar_texto(status_anterior)
        AS status_anterior,

    nexo_utils.fn_tratar_texto(status_novo)
        AS status_novo,

    data_alteracao AS data_alteracao_original,

    nexo_utils.fn_tratar_data(data_alteracao)
        AS data_alteracao,

    nexo_utils.fn_tratar_texto(motivo_alteracao)
        AS motivo_alteracao

FROM nexo_raw.historico_status;


-- 03. PERFIL CONSOLIDADO

SELECT

    COUNT(*) AS total_registros,

    COUNT(DISTINCT historico_id)
        AS historicos_distintos,

    COUNT(DISTINCT tipo_registro)
        AS tipos_registro,

    MIN(CHAR_LENGTH(historico_id))
        AS tamanho_minimo_id,

    MAX(CHAR_LENGTH(historico_id))
        AS tamanho_maximo_id,

    SUM(historico_id IS NULL)
        AS ids_ausentes,

    SUM(registro_id IS NULL)
        AS referencias_ausentes,

    SUM(status_anterior IS NULL)
        AS status_anteriores_ausentes,

    SUM(status_novo IS NULL)
        AS status_novos_ausentes,

    SUM(status_anterior = status_novo)
        AS status_sem_alteracao,

    SUM(data_alteracao IS NULL)
        AS datas_nao_convertidas,

    SUM(motivo_alteracao IS NULL)
        AS motivos_ausentes,

    MIN(data_alteracao)
        AS primeira_alteracao,

    MAX(data_alteracao)
        AS ultima_alteracao

FROM nexo_staging.vw_historico_status_tratados;


-- 04. DISTRIBUICAO DAS ENTIDADES

SELECT

    tipo_registro,

    LEFT(registro_id, 3) AS prefixo_identificador,

    COUNT(*) AS quantidade_eventos,

    COUNT(DISTINCT registro_id)
        AS registros_distintos

FROM nexo_staging.vw_historico_status_tratados

GROUP BY
    tipo_registro,
    LEFT(registro_id, 3)

ORDER BY quantidade_eventos DESC;


-- 05. TRANSICOES DE STATUS

SELECT

    tipo_registro,

    status_anterior,

    status_novo,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_historico_status_tratados

GROUP BY
    tipo_registro,
    status_anterior,
    status_novo

ORDER BY
    tipo_registro,
    quantidade DESC;


-- 06. EVENTOS REPETIDOS

SELECT

    tipo_registro,

    registro_id,

    status_anterior,

    status_novo,

    data_alteracao_original,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_historico_status_tratados

GROUP BY
    tipo_registro,
    registro_id,
    status_anterior,
    status_novo,
    data_alteracao_original

HAVING COUNT(*) > 1

ORDER BY quantidade DESC

LIMIT 30;


-- 07. EVENTOS NA MESMA DATA

WITH eventos AS (

    SELECT

        tipo_registro,

        registro_id,

        data_alteracao,

        COUNT(*) AS quantidade_eventos

    FROM nexo_staging.vw_historico_status_tratados

    WHERE data_alteracao IS NOT NULL

        AND registro_id IS NOT NULL

    GROUP BY
        tipo_registro,
        registro_id,
        data_alteracao

)

SELECT

    tipo_registro,

    COUNT(*) AS grupos_mesma_data,

    SUM(quantidade_eventos)
        AS eventos_envolvidos

FROM eventos

WHERE quantidade_eventos > 1

GROUP BY tipo_registro;


-- 08. AMOSTRA DOS FORMATOS DE DATA

SELECT

    data_alteracao_original,

    data_alteracao,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_historico_status_tratados

GROUP BY
    data_alteracao_original,
    data_alteracao

ORDER BY
    (data_alteracao IS NULL) DESC,
    quantidade DESC

LIMIT 15;


-- 09. AMOSTRA DE INCONSISTENCIAS

SELECT *

FROM nexo_staging.vw_historico_status_tratados

WHERE

    historico_id IS NULL

    OR registro_id IS NULL

    OR tipo_registro IS NULL

    OR status_novo IS NULL

    OR data_alteracao IS NULL

    OR status_anterior = status_novo

LIMIT 20;


-- FIM DO DIAGNOSTICO

