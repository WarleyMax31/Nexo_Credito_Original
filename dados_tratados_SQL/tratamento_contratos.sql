-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- TABELA: CONTRATOS
-- ETL/ELT OTIMIZADO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

USE nexo_raw;

-- Verificar persistência da carga anterior

SELECT 'STAGING OPERACOES' AS camada, COUNT(*) AS quantidade
FROM nexo_staging.operacoes_credito

UNION ALL

SELECT 'QUARANTINE OPERACOES', COUNT(*)
FROM nexo_quarantine.operacoes_credito;


-- Quantidade e unicidade

SELECT
    COUNT(*) AS total_registros,

    COUNT(DISTINCT
        nexo_utils.fn_tratar_identificador(contrato_id)
    ) AS contratos_unicos,

    COUNT(DISTINCT
        nexo_utils.fn_tratar_identificador(operacao_id)
    ) AS operacoes_distintas,

    COUNT(DISTINCT
        nexo_utils.fn_tratar_identificador(
            numero_contrato_ficticio
        )
    ) AS numeros_contratos_distintos

FROM nexo_raw.contratos\G


-- Valores ausentes

SELECT

    SUM(NULLIF(TRIM(contrato_id), '') IS NULL)
        AS contrato_id,

    SUM(NULLIF(TRIM(operacao_id), '') IS NULL)
        AS operacao_id,

    SUM(NULLIF(TRIM(numero_contrato_ficticio), '') IS NULL)
        AS numero_contrato_ficticio,

    SUM(NULLIF(TRIM(data_assinatura), '') IS NULL)
        AS data_assinatura,

    SUM(NULLIF(TRIM(data_inicio), '') IS NULL)
        AS data_inicio,

    SUM(NULLIF(TRIM(data_vencimento_final), '') IS NULL)
        AS data_vencimento_final,

    SUM(NULLIF(TRIM(valor_contratado), '') IS NULL)
        AS valor_contratado,

    SUM(NULLIF(TRIM(taxa_mensal), '') IS NULL)
        AS taxa_mensal,

    SUM(NULLIF(TRIM(quantidade_parcelas), '') IS NULL)
        AS quantidade_parcelas,

    SUM(NULLIF(TRIM(status_contrato), '') IS NULL)
        AS status_contrato

FROM nexo_raw.contratos\G

-- =====================================================
-- TRANSFORMAÇÃO PADRONIZADA
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_contratos_tratados AS

SELECT

    nexo_utils.fn_tratar_identificador(contrato_id)
        AS contrato_id,

    nexo_utils.fn_tratar_identificador(operacao_id)
        AS operacao_id,

    nexo_utils.fn_tratar_identificador(
        numero_contrato_ficticio
    ) AS numero_contrato_ficticio,

    nexo_utils.fn_tratar_data(data_assinatura)
        AS data_assinatura,

    nexo_utils.fn_tratar_data(data_inicio)
        AS data_inicio,

    nexo_utils.fn_tratar_data(data_vencimento_final)
        AS data_vencimento_final,

    nexo_utils.fn_tratar_monetario(valor_contratado)
        AS valor_contratado,

    nexo_utils.fn_tratar_percentual(taxa_mensal)
        AS taxa_mensal,

    nexo_utils.fn_tratar_inteiro(quantidade_parcelas)
        AS quantidade_parcelas,

    nexo_utils.fn_tratar_texto(status_contrato)
        AS status_contrato

FROM nexo_raw.contratos;


-- Amostra dos dados tratados

SELECT *
FROM nexo_staging.vw_contratos_tratados
LIMIT 3\G


-- Validação das conversões

SELECT
    COUNT(*) AS total_registros,
    COUNT(data_assinatura) AS assinaturas_convertidas,
    COUNT(data_inicio) AS inicios_convertidos,
    COUNT(data_vencimento_final) AS vencimentos_convertidos,
    COUNT(valor_contratado) AS valores_convertidos,
    COUNT(taxa_mensal) AS taxas_convertidas,
    COUNT(quantidade_parcelas) AS parcelas_convertidas,
    COUNT(status_contrato) AS status_informados

FROM nexo_staging.vw_contratos_tratados\G

-- =====================================================
-- VALIDAÇÃO DAS DUPLICIDADES
-- =====================================================

WITH duplicidades AS (

    SELECT

        contrato_id,

        COUNT(*) AS quantidade,

        COUNT(DISTINCT SHA2(
            JSON_ARRAY(
                operacao_id,
                numero_contrato_ficticio,
                data_assinatura,
                data_inicio,
                data_vencimento_final,
                valor_contratado,
                taxa_mensal,
                quantidade_parcelas,
                status_contrato
            ), 256
        )) AS versoes_distintas

    FROM nexo_staging.vw_contratos_tratados

    GROUP BY contrato_id

    HAVING COUNT(*) > 1

)

SELECT

    COUNT(*) AS ids_duplicados,

    COALESCE(SUM(quantidade - 1), 0)
        AS registros_excedentes,

    COALESCE(SUM(versoes_distintas = 1), 0)
        AS duplicidades_identicas,

    COALESCE(SUM(versoes_distintas > 1), 0)
        AS duplicidades_divergentes

FROM duplicidades\G


-- Duplicidade do número do contrato

SELECT
    numero_contrato_ficticio,
    COUNT(*) AS quantidade,
    COUNT(DISTINCT contrato_id) AS contratos_distintos

FROM nexo_staging.vw_contratos_tratados

WHERE numero_contrato_ficticio IS NOT NULL

GROUP BY numero_contrato_ficticio

HAVING COUNT(DISTINCT contrato_id) > 1;

-- =====================================================
-- INTEGRIDADE REFERENCIAL
-- =====================================================

WITH operacoes_quarentena AS (

    SELECT DISTINCT operacao_id

    FROM nexo_quarantine.operacoes_credito

)

SELECT

    COUNT(*) AS total_contratos,

    SUM(c.operacao_id IS NULL)
        AS operacoes_nao_informadas,

    SUM(o.operacao_id IS NOT NULL)
        AS operacoes_na_staging,

    SUM(q.operacao_id IS NOT NULL)
        AS operacoes_na_quarentena,

    SUM(
        c.operacao_id IS NOT NULL
        AND o.operacao_id IS NULL
        AND q.operacao_id IS NULL
    ) AS operacoes_inexistentes,

    SUM(
        o.operacao_id IS NOT NULL
        AND o.status_operacao <> 'LIBERADA'
    ) AS contratos_com_operacao_nao_liberada

FROM nexo_staging.vw_contratos_tratados AS c

LEFT JOIN nexo_staging.operacoes_credito AS o
    ON c.operacao_id = o.operacao_id

LEFT JOIN operacoes_quarentena AS q
    ON c.operacao_id = q.operacao_id\G

-- =====================================================
-- VALIDAÇÃO CRONOLÓGICA E FINANCEIRA
-- =====================================================

SELECT

    MIN(data_assinatura)
        AS primeira_assinatura,

    MAX(data_assinatura)
        AS ultima_assinatura,

    SUM(data_assinatura > CURDATE())
        AS assinaturas_futuras,

    SUM(data_inicio < data_assinatura)
        AS inicio_antes_assinatura,

    SUM(data_vencimento_final < data_inicio)
        AS vencimento_antes_inicio,

    SUM(data_vencimento_final < data_assinatura)
        AS vencimento_antes_assinatura,

    SUM(valor_contratado <= 0)
        AS valores_invalidos,

    SUM(taxa_mensal < 0)
        AS taxas_negativas,

    SUM(taxa_mensal = 0)
        AS taxas_zeradas,

    SUM(taxa_mensal > 10)
        AS taxas_elevadas,

    MIN(taxa_mensal)
        AS taxa_minima,

    MAX(taxa_mensal)
        AS taxa_maxima,

    ROUND(AVG(taxa_mensal), 4)
        AS taxa_media,

    SUM(quantidade_parcelas <= 0)
        AS parcelas_invalidas,

    MIN(quantidade_parcelas)
        AS quantidade_minima_parcelas,

    MAX(quantidade_parcelas)
        AS quantidade_maxima_parcelas,

    SUM(valor_contratado)
        AS total_contratado

FROM nexo_staging.vw_contratos_tratados\G


-- =====================================================
-- COERÊNCIA ENTRE CONTRATOS E OPERAÇÕES
-- =====================================================

SELECT

    COUNT(*) AS contratos_com_operacoes_validas,

    SUM(
        c.valor_contratado <> o.valor_total_contratado
    ) AS valores_divergentes,

    SUM(
        c.valor_contratado IS NULL
        OR o.valor_total_contratado IS NULL
    ) AS comparacoes_valor_indisponiveis,

    SUM(
        c.taxa_mensal <> o.taxa_juros_mensal
    ) AS taxas_divergentes,

    SUM(
        c.taxa_mensal IS NULL
        OR o.taxa_juros_mensal IS NULL
    ) AS comparacoes_taxa_indisponiveis,

    SUM(
        c.quantidade_parcelas <> o.prazo_meses
    ) AS prazos_divergentes,

    SUM(
        c.data_assinatura < o.data_aprovacao
    ) AS assinaturas_antes_aprovacao,

    SUM(
        c.data_inicio < o.data_liberacao
    ) AS inicio_antes_liberacao

FROM nexo_staging.vw_contratos_tratados AS c

INNER JOIN nexo_staging.operacoes_credito AS o
    ON c.operacao_id = o.operacao_id\G

-- =====================================================
-- DISTRIBUIÇÃO POR STATUS
-- =====================================================

SELECT

    status_contrato,

    COUNT(*) AS quantidade,

    SUM(valor_contratado)
        AS total_contratado,

    ROUND(AVG(taxa_mensal), 4)
        AS taxa_media,

    ROUND(AVG(quantidade_parcelas), 2)
        AS media_parcelas

FROM nexo_staging.vw_contratos_tratados

GROUP BY status_contrato

ORDER BY quantidade DESC;


-- Comprimento dos campos textuais

SELECT

    MIN(CHAR_LENGTH(contrato_id))
        AS contrato_id_minimo,

    MAX(CHAR_LENGTH(contrato_id))
        AS contrato_id_maximo,

    MAX(CHAR_LENGTH(operacao_id))
        AS operacao_id_maximo,

    MAX(CHAR_LENGTH(numero_contrato_ficticio))
        AS numero_contrato_maximo,

    MAX(CHAR_LENGTH(status_contrato))
        AS status_contrato_maximo

FROM nexo_staging.vw_contratos_tratados\G

