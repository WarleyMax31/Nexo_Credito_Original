-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- ETAPA 03: DATA QUALITY
-- =====================================================

-- 1. Diagnóstico das duplicidades

WITH duplicidades AS (

    SELECT
        operacao_id,

        COUNT(*) AS quantidade,

        COUNT(DISTINCT SHA2(
            JSON_ARRAY(
                empresa_id,
                analise_id,
                tipo_operacao,
                data_solicitacao,
                data_aprovacao,
                data_liberacao,
                valor_solicitado,
                valor_aprovado,
                taxa_juros_mensal,
                prazo_meses,
                valor_total_contratado,
                status_operacao
            ),
            256
        )) AS versoes_distintas

    FROM nexo_staging.vw_operacoes_credito_tratadas

    GROUP BY operacao_id

    HAVING COUNT(*) > 1
)

SELECT

    COUNT(*) AS ids_duplicados,

    SUM(quantidade - 1)
        AS registros_excedentes,

    SUM(versoes_distintas = 1)
        AS duplicidades_identicas,

    SUM(versoes_distintas > 1)
        AS duplicidades_divergentes

FROM duplicidades\G


-- 2. Formato dos identificadores

SELECT

    SUM(
        operacao_id IS NULL
        OR operacao_id NOT REGEXP '^OPE[0-9]{4}$'
    ) AS operacoes_invalidas,

    SUM(empresa_id IS NULL)
        AS empresas_nao_informadas,

    SUM(
        empresa_id IS NOT NULL
        AND empresa_id NOT REGEXP '^EMP[0-9]{4}$'
    ) AS empresas_com_id_invalido,

    SUM(
        analise_id IS NULL
        OR analise_id NOT REGEXP '^ANA[0-9]{4}$'
    ) AS analises_com_id_invalido

FROM nexo_staging.vw_operacoes_credito_tratadas\G


-- 3. Integridade referencial consolidada

SELECT

    COUNT(*) AS total_registros,

    SUM(o.empresa_id IS NULL)
        AS empresas_nao_informadas,

    SUM(
        o.empresa_id IS NOT NULL
        AND e.empresa_id IS NULL
    ) AS empresas_inexistentes,

    SUM(e.empresa_id IS NOT NULL)
        AS empresas_encontradas,

    SUM(a.analise_id IS NOT NULL)
        AS analises_na_staging,

    SUM(q.analise_id IS NOT NULL)
        AS analises_na_quarentena,

    SUM(
        a.analise_id IS NULL
        AND q.analise_id IS NULL
    ) AS analises_nao_encontradas,

    SUM(
        a.analise_id IS NOT NULL
        AND o.empresa_id IS NOT NULL
        AND o.empresa_id <> a.empresa_id
    ) AS empresas_divergentes_da_analise

FROM nexo_staging.vw_operacoes_credito_tratadas AS o

LEFT JOIN nexo_staging.empresas AS e
    ON o.empresa_id = e.empresa_id

LEFT JOIN nexo_staging.analises_credito AS a
    ON o.analise_id = a.analise_id

LEFT JOIN nexo_quarantine.analises_credito AS q
    ON o.analise_id = q.analise_id\G


    -- 4. Coerência das datas

SELECT

    MIN(data_solicitacao)
        AS primeira_solicitacao,

    MAX(data_solicitacao)
        AS ultima_solicitacao,

    SUM(data_solicitacao > CURDATE())
        AS solicitacoes_futuras,

    SUM(data_aprovacao > CURDATE())
        AS aprovacoes_futuras,

    SUM(data_liberacao > CURDATE())
        AS liberacoes_futuras,

    SUM(data_aprovacao < data_solicitacao)
        AS aprovacoes_antes_solicitacao,

    SUM(data_liberacao < data_aprovacao)
        AS liberacoes_antes_aprovacao,

    SUM(data_liberacao < data_solicitacao)
        AS liberacoes_antes_solicitacao,

    SUM(
        data_liberacao IS NOT NULL
        AND data_aprovacao IS NULL
    ) AS liberacoes_sem_aprovacao

FROM nexo_staging.vw_operacoes_credito_tratadas\G


-- 5. Coerência financeira

SELECT

    SUM(valor_solicitado <= 0)
        AS solicitacoes_invalidas,

    SUM(valor_aprovado < 0)
        AS aprovacoes_negativas,

    SUM(valor_aprovado > valor_solicitado)
        AS aprovado_maior_solicitado,

    SUM(valor_total_contratado < 0)
        AS contratos_negativos,

    SUM(valor_total_contratado < valor_aprovado)
        AS contratado_menor_aprovado,

    SUM(taxa_juros_mensal < 0)
        AS taxas_negativas,

    MIN(taxa_juros_mensal)
        AS taxa_minima,

    MAX(taxa_juros_mensal)
        AS taxa_maxima,

    ROUND(AVG(taxa_juros_mensal), 4)
        AS taxa_media,

    SUM(prazo_meses <= 0)
        AS prazos_invalidos,

    MIN(prazo_meses)
        AS prazo_minimo,

    MAX(prazo_meses)
        AS prazo_maximo

FROM nexo_staging.vw_operacoes_credito_tratadas\G


-- 6. Diagnóstico das regras de negócio

SELECT

    SUM(status_operacao IS NULL)
        AS status_nao_informado,

    SUM(
        status_operacao = 'LIBERADA'
        AND data_liberacao IS NULL
    ) AS liberadas_sem_data,

    SUM(
        status_operacao = 'LIBERADA'
        AND data_aprovacao IS NULL
    ) AS liberadas_sem_aprovacao,

    SUM(
        status_operacao = 'LIBERADA'
        AND (
            valor_aprovado IS NULL
            OR valor_aprovado <= 0
        )
    ) AS liberadas_sem_valor_aprovado,

    SUM(
        status_operacao = 'LIBERADA'
        AND valor_total_contratado IS NULL
    ) AS liberadas_sem_valor_contratado,

    SUM(
        status_operacao = 'LIBERADA'
        AND taxa_juros_mensal IS NULL
    ) AS liberadas_sem_taxa,

    SUM(
        status_operacao = 'REPROVADA'
        AND valor_aprovado > 0
    ) AS reprovadas_com_valor_aprovado,

    SUM(
        status_operacao = 'REPROVADA'
        AND data_liberacao IS NOT NULL
    ) AS reprovadas_com_liberacao,

    SUM(
        status_operacao = 'APROVADA'
        AND (
            valor_aprovado IS NULL
            OR valor_aprovado <= 0
        )
    ) AS aprovadas_sem_valor,

    SUM(
        status_operacao = 'CANCELADA'
        AND data_liberacao IS NOT NULL
    ) AS canceladas_com_liberacao

FROM nexo_staging.vw_operacoes_credito_tratadas\G


-- 7. Distribuição financeira por status

SELECT

    status_operacao,

    COUNT(*) AS quantidade,

    COUNT(data_aprovacao)
        AS com_data_aprovacao,

    COUNT(data_liberacao)
        AS com_data_liberacao,

    COUNT(taxa_juros_mensal)
        AS com_taxa_informada,

    SUM(valor_solicitado)
        AS total_solicitado,

    SUM(valor_aprovado)
        AS total_aprovado,

    SUM(valor_total_contratado)
        AS total_contratado

FROM nexo_staging.vw_operacoes_credito_tratadas

GROUP BY status_operacao

ORDER BY quantidade DESC;



