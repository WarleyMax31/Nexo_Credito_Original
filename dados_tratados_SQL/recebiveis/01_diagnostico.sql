-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: RECEBIVEIS
-- ETAPA 01: DIAGNOSTICO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- =====================================================
-- 01. DIAGNOSTICO ESTRUTURAL
-- =====================================================

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw',
    'recebiveis'
);


-- =====================================================
-- 02. VERIFICACAO DE VALORES NULOS
-- =====================================================

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw',
    'recebiveis'
);


-- =====================================================
-- 03. VERIFICACAO DE DUPLICIDADES
-- =====================================================

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw',
    'recebiveis',
    'recebivel_id'
);

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw',
    'recebiveis',
    'numero_documento_ficticio'
);


-- =====================================================
-- 04. INTEGRIDADE REFERENCIAL - EMPRESAS
-- =====================================================

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw',
    'recebiveis',
    'empresa_id',
    'nexo_staging',
    'empresas',
    'empresa_id'
);


-- =====================================================
-- 05. INTEGRIDADE REFERENCIAL - SACADOS
-- =====================================================

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw',
    'recebiveis',
    'sacado_ficticio_id',
    'nexo_staging',
    'sacados',
    'sacado_id'
);


-- =====================================================
-- 06. VIEW PRELIMINAR DE TRATAMENTO
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_recebiveis_tratados AS

SELECT

    nexo_utils.fn_tratar_identificador(
        recebivel_id
    ) AS recebivel_id,

    nexo_utils.fn_tratar_identificador(
        empresa_id
    ) AS empresa_id,

    nexo_utils.fn_tratar_identificador(
        sacado_ficticio_id
    ) AS sacado_ficticio_id,

    nexo_utils.fn_tratar_identificador(
        numero_documento_ficticio
    ) AS numero_documento_ficticio,

    nexo_utils.fn_tratar_data(
        data_emissao
    ) AS data_emissao,

    nexo_utils.fn_tratar_data(
        data_vencimento
    ) AS data_vencimento,

    nexo_utils.fn_tratar_monetario(
        valor_original
    ) AS valor_original,

    nexo_utils.fn_tratar_monetario(
        valor_antecipado
    ) AS valor_antecipado,

    nexo_utils.fn_tratar_percentual(
        taxa_desconto
    ) AS taxa_desconto,

    nexo_utils.fn_tratar_monetario(
        valor_desconto
    ) AS valor_desconto,

    nexo_utils.fn_tratar_monetario(
        valor_liquido
    ) AS valor_liquido,

    nexo_utils.fn_tratar_texto(
        status_recebivel
    ) AS status_recebivel

FROM nexo_raw.recebiveis;


-- =====================================================
-- 07. AMOSTRA DOS DADOS TRATADOS
-- =====================================================

SELECT *

FROM nexo_staging.vw_recebiveis_tratados

LIMIT 10;


-- =====================================================
-- 08. VALIDACAO DAS CONVERSOES
-- =====================================================

CALL nexo_utils.sp_verificar_nulos(
    'nexo_staging',
    'vw_recebiveis_tratados'
);


-- =====================================================
-- 09. VALIDACAO DOS IDENTIFICADORES
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    COUNT(DISTINCT recebivel_id)
        AS recebiveis_distintos,

    COUNT(DISTINCT empresa_id)
        AS empresas_distintas,

    COUNT(DISTINCT sacado_ficticio_id)
        AS sacados_distintos,

    COUNT(DISTINCT numero_documento_ficticio)
        AS documentos_distintos,

    MIN(CHAR_LENGTH(recebivel_id))
        AS tamanho_minimo_id,

    MAX(CHAR_LENGTH(recebivel_id))
        AS tamanho_maximo_id

FROM nexo_staging.vw_recebiveis_tratados;


-- =====================================================
-- 10. DOCUMENTOS REPETIDOS POR EMPRESA E SACADO
-- =====================================================

SELECT

    empresa_id,

    sacado_ficticio_id,

    numero_documento_ficticio,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_recebiveis_tratados

GROUP BY

    empresa_id,

    sacado_ficticio_id,

    numero_documento_ficticio

HAVING COUNT(*) > 1

ORDER BY quantidade DESC;


-- =====================================================
-- 11. DISTRIBUICAO DOS STATUS
-- =====================================================

SELECT

    status_recebivel,

    COUNT(*) AS quantidade,

    ROUND(
        SUM(valor_original), 2
    ) AS total_original,

    ROUND(
        SUM(valor_antecipado), 2
    ) AS total_antecipado,

    ROUND(
        SUM(valor_desconto), 2
    ) AS total_desconto,

    ROUND(
        SUM(valor_liquido), 2
    ) AS total_liquido

FROM nexo_staging.vw_recebiveis_tratados

GROUP BY status_recebivel

ORDER BY quantidade DESC;


-- =====================================================
-- 12. DIAGNOSTICO DAS DATAS
-- =====================================================

SELECT

    MIN(data_emissao)
        AS primeira_emissao,

    MAX(data_emissao)
        AS ultima_emissao,

    MIN(data_vencimento)
        AS primeiro_vencimento,

    MAX(data_vencimento)
        AS ultimo_vencimento,

    SUM(data_emissao IS NULL)
        AS emissoes_invalidas_ou_ausentes,

    SUM(data_vencimento IS NULL)
        AS vencimentos_invalidos_ou_ausentes,

    SUM(data_vencimento < data_emissao)
        AS vencimentos_anteriores_emissao,

    SUM(data_vencimento = data_emissao)
        AS vencimentos_no_mesmo_dia,

    MIN(
        DATEDIFF(data_vencimento, data_emissao)
    ) AS prazo_minimo_dias,

    MAX(
        DATEDIFF(data_vencimento, data_emissao)
    ) AS prazo_maximo_dias,

    ROUND(
        AVG(
            DATEDIFF(
                data_vencimento,
                data_emissao
            )
        ), 2
    ) AS prazo_medio_dias

FROM nexo_staging.vw_recebiveis_tratados;


-- =====================================================
-- 13. DIAGNOSTICO FINANCEIRO
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    ROUND(SUM(valor_original), 2)
        AS total_original,

    ROUND(SUM(valor_antecipado), 2)
        AS total_antecipado,

    ROUND(SUM(valor_desconto), 2)
        AS total_desconto,

    ROUND(SUM(valor_liquido), 2)
        AS total_liquido,

    MIN(valor_original)
        AS menor_valor_original,

    MAX(valor_original)
        AS maior_valor_original,

    ROUND(AVG(valor_original), 2)
        AS ticket_medio,

    MIN(taxa_desconto)
        AS menor_taxa,

    MAX(taxa_desconto)
        AS maior_taxa,

    ROUND(AVG(taxa_desconto), 4)
        AS taxa_media

FROM nexo_staging.vw_recebiveis_tratados;


-- =====================================================
-- 14. IDENTIFICACAO DE INCONSISTENCIAS FINANCEIRAS
-- =====================================================

SELECT

    SUM(valor_original <= 0)
        AS valor_original_nao_positivo,

    SUM(valor_antecipado < 0)
        AS antecipacoes_negativas,

    SUM(valor_desconto < 0)
        AS descontos_negativos,

    SUM(valor_liquido < 0)
        AS valores_liquidos_negativos,

    SUM(taxa_desconto < 0)
        AS taxas_negativas,

    SUM(taxa_desconto > 100)
        AS taxas_superiores_100,

    SUM(valor_antecipado > valor_original)
        AS antecipacoes_superiores_original,

    SUM(valor_desconto > valor_antecipado)
        AS descontos_superiores_antecipado,

    SUM(valor_liquido > valor_antecipado)
        AS liquidos_superiores_antecipado

FROM nexo_staging.vw_recebiveis_tratados;


-- =====================================================
-- 15. INVESTIGACAO DA FORMULA DO VALOR LIQUIDO
-- =====================================================

WITH conciliacao AS (

    SELECT

        recebivel_id,

        status_recebivel,

        valor_antecipado,

        valor_desconto,

        valor_liquido,

        ROUND(
            valor_antecipado - valor_desconto,
            2
        ) AS liquido_calculado

    FROM nexo_staging.vw_recebiveis_tratados

)

SELECT

    status_recebivel,

    COUNT(*) AS quantidade,

    SUM(
        valor_liquido = liquido_calculado
    ) AS valores_consistentes,

    SUM(
        valor_liquido <> liquido_calculado
    ) AS valores_divergentes,

    SUM(
        valor_liquido IS NULL
        OR liquido_calculado IS NULL
    ) AS registros_nao_avaliaveis,

    ROUND(
        SUM(valor_liquido - liquido_calculado),
        2
    ) AS diferenca_financeira

FROM conciliacao

GROUP BY status_recebivel;


-- =====================================================
-- 16. INVESTIGACAO DA BASE DE CALCULO DO DESCONTO
-- =====================================================

WITH calculos AS (

    SELECT

        recebivel_id,

        status_recebivel,

        valor_original,

        valor_antecipado,

        taxa_desconto,

        valor_desconto,

        ROUND(
            valor_original * taxa_desconto / 100,
            2
        ) AS desconto_sobre_original,

        ROUND(
            valor_antecipado * taxa_desconto / 100,
            2
        ) AS desconto_sobre_antecipado

    FROM nexo_staging.vw_recebiveis_tratados

    WHERE valor_antecipado > 0

)

SELECT

    status_recebivel,

    COUNT(*) AS quantidade,

    SUM(
        ABS(
            valor_desconto - desconto_sobre_original
        ) <= 0.01
    ) AS desconto_confere_original,

    SUM(
        ABS(
            valor_desconto - desconto_sobre_antecipado
        ) <= 0.01
    ) AS desconto_confere_antecipado

FROM calculos

GROUP BY status_recebivel;


-- =====================================================
-- 17. REFERENCIAS ORFAS - SACADOS
-- =====================================================

SELECT

    r.sacado_ficticio_id,

    COUNT(*) AS quantidade_recebiveis,

    ROUND(SUM(r.valor_original), 2)
        AS valor_original,

    ROUND(SUM(r.valor_antecipado), 2)
        AS valor_antecipado

FROM nexo_staging.vw_recebiveis_tratados r

LEFT JOIN nexo_staging.sacados s

    ON r.sacado_ficticio_id = s.sacado_id

WHERE s.sacado_id IS NULL

GROUP BY r.sacado_ficticio_id

ORDER BY quantidade_recebiveis DESC;


-- =====================================================
-- 18. REFERENCIAS ORFAS - EMPRESAS
-- =====================================================

SELECT

    r.empresa_id,

    COUNT(*) AS quantidade_recebiveis,

    ROUND(SUM(r.valor_original), 2)
        AS valor_original,

    ROUND(SUM(r.valor_antecipado), 2)
        AS valor_antecipado

FROM nexo_staging.vw_recebiveis_tratados r

LEFT JOIN nexo_staging.empresas e

    ON r.empresa_id = e.empresa_id

WHERE e.empresa_id IS NULL

GROUP BY r.empresa_id

ORDER BY quantidade_recebiveis DESC;


-- =====================================================
-- 19. CONCENTRACAO FINANCEIRA POR SACADO
-- =====================================================

SELECT

    s.sacado_id,

    s.razao_social,

    s.estado,

    s.nome_estado,

    COUNT(*) AS quantidade_recebiveis,

    ROUND(SUM(r.valor_original), 2)
        AS total_original,

    ROUND(SUM(r.valor_antecipado), 2)
        AS total_antecipado

FROM nexo_staging.vw_recebiveis_tratados r

INNER JOIN nexo_staging.sacados s

    ON r.sacado_ficticio_id = s.sacado_id

GROUP BY

    s.sacado_id,

    s.razao_social,

    s.estado,

    s.nome_estado

ORDER BY total_original DESC

LIMIT 10;


-- =====================================================
-- 20. CONCENTRACAO FINANCEIRA POR ESTADO
-- =====================================================

SELECT

    s.estado,

    s.nome_estado,

    COUNT(DISTINCT s.sacado_id)
        AS quantidade_sacados,

    COUNT(*) AS quantidade_recebiveis,

    ROUND(SUM(r.valor_original), 2)
        AS total_original,

    ROUND(SUM(r.valor_antecipado), 2)
        AS total_antecipado,

    ROUND(SUM(r.valor_liquido), 2)
        AS total_liquido

FROM nexo_staging.vw_recebiveis_tratados r

INNER JOIN nexo_staging.sacados s

    ON r.sacado_ficticio_id = s.sacado_id

GROUP BY

    s.estado,

    s.nome_estado

ORDER BY total_original DESC;


-- =====================================================
-- FIM DO DIAGNOSTICO
-- =====================================================

-- =====================================================
-- 21. CLASSIFICACAO DAS DUPLICIDADES DE ID
-- =====================================================

WITH versoes AS (

    SELECT DISTINCT *

    FROM nexo_staging.vw_recebiveis_tratados

),

duplicidades AS (

    SELECT

        recebivel_id,

        COUNT(*) AS quantidade_registros

    FROM nexo_staging.vw_recebiveis_tratados

    GROUP BY recebivel_id

    HAVING COUNT(*) > 1

),

variacoes AS (

    SELECT

        recebivel_id,

        COUNT(*) AS quantidade_versoes

    FROM versoes

    GROUP BY recebivel_id

)

SELECT

    CASE

        WHEN v.quantidade_versoes = 1
            THEN 'DUPLICIDADE IDENTICA'

        ELSE 'DUPLICIDADE DIVERGENTE'

    END AS classificacao,

    COUNT(*) AS quantidade_ids,

    SUM(d.quantidade_registros)
        AS registros_envolvidos,

    SUM(d.quantidade_registros - 1)
        AS registros_excedentes

FROM duplicidades d

INNER JOIN variacoes v

    ON d.recebivel_id = v.recebivel_id

GROUP BY classificacao;


-- =====================================================
-- 22. DOCUMENTOS COM IDENTIFICADORES DIFERENTES
-- =====================================================

SELECT

    empresa_id,

    sacado_ficticio_id,

    numero_documento_ficticio,

    COUNT(*) AS quantidade_registros,

    COUNT(DISTINCT recebivel_id)
        AS recebiveis_distintos,

    GROUP_CONCAT(
        DISTINCT recebivel_id
        ORDER BY recebivel_id
        SEPARATOR ', '
    ) AS identificadores,

    COUNT(DISTINCT valor_original)
        AS valores_distintos

FROM nexo_staging.vw_recebiveis_tratados

GROUP BY

    empresa_id,

    sacado_ficticio_id,

    numero_documento_ficticio

HAVING COUNT(DISTINCT recebivel_id) > 1

ORDER BY numero_documento_ficticio;

-- =====================================================
-- 23. COMPLETUDE DOS CAMPOS FINANCEIROS
-- =====================================================

WITH completude AS (

    SELECT

        status_recebivel,

        (
            (valor_antecipado IS NOT NULL)

            + (taxa_desconto IS NOT NULL)

            + (valor_desconto IS NOT NULL)

            + (valor_liquido IS NOT NULL)

        ) AS campos_preenchidos

    FROM nexo_staging.vw_recebiveis_tratados

)

SELECT

    status_recebivel,

    CASE

        WHEN campos_preenchidos = 0
            THEN 'SEM INFORMACAO DE ANTECIPACAO'

        WHEN campos_preenchidos = 4
            THEN 'ANTECIPACAO COMPLETA'

        ELSE 'ANTECIPACAO INCOMPLETA'

    END AS classificacao,

    COUNT(*) AS quantidade

FROM completude

GROUP BY

    status_recebivel,

    classificacao

ORDER BY status_recebivel;

-- =====================================================
-- 24. INVESTIGACAO DA TAXA PROPORCIONAL AO PRAZO
-- =====================================================

WITH calculos AS (

    SELECT

        recebivel_id,

        status_recebivel,

        valor_antecipado,

        taxa_desconto,

        valor_desconto,

        DATEDIFF(
            data_vencimento,
            data_emissao
        ) AS prazo_dias,

        ROUND(

            valor_antecipado
            * taxa_desconto / 100
            * DATEDIFF(
                data_vencimento,
                data_emissao
            ) / 30,

            2

        ) AS desconto_calculado

    FROM nexo_staging.vw_recebiveis_tratados

    WHERE valor_antecipado > 0

        AND taxa_desconto IS NOT NULL

        AND valor_desconto IS NOT NULL

        AND data_vencimento >= data_emissao

)

SELECT

    status_recebivel,

    COUNT(*) AS registros_avaliados,

    SUM(

        ABS(
            valor_desconto - desconto_calculado
        ) <= 0.01

    ) AS descontos_consistentes,

    SUM(

        ABS(
            valor_desconto - desconto_calculado
        ) > 0.01

    ) AS descontos_divergentes,

    ROUND(

        SUM(
            valor_desconto - desconto_calculado
        ),

        2

    ) AS diferenca_financeira

FROM calculos

GROUP BY status_recebivel;

-- =====================================================
-- 25. INVESTIGACAO DE RECUPERACAO DA EMPRESA
-- =====================================================

WITH relacionamentos AS (

    SELECT DISTINCT

        nexo_utils.fn_tratar_identificador(
            ar.recebivel_id
        ) AS recebivel_id,

        nexo_utils.fn_tratar_identificador(
            a.empresa_id
        ) AS empresa_candidata

    FROM nexo_raw.antecipacao_recebiveis ar

    INNER JOIN nexo_raw.antecipacoes a

        ON nexo_utils.fn_tratar_identificador(
            ar.antecipacao_id
        ) = nexo_utils.fn_tratar_identificador(
            a.antecipacao_id
        )

)

SELECT

    r.recebivel_id,

    r.sacado_ficticio_id,

    r.status_recebivel,

    r.valor_original,

    r.valor_antecipado,

    COUNT(DISTINCT rel.empresa_candidata)
        AS empresas_identificadas,

    COUNT(DISTINCT e.empresa_id)
        AS empresas_validas,

    GROUP_CONCAT(
        DISTINCT rel.empresa_candidata
        SEPARATOR ', '
    ) AS empresas_candidatas

FROM nexo_staging.vw_recebiveis_tratados r

LEFT JOIN relacionamentos rel

    ON r.recebivel_id = rel.recebivel_id

LEFT JOIN nexo_staging.empresas e

    ON rel.empresa_candidata = e.empresa_id

WHERE r.empresa_id IS NULL

GROUP BY

    r.recebivel_id,

    r.sacado_ficticio_id,

    r.status_recebivel,

    r.valor_original,

    r.valor_antecipado

ORDER BY r.recebivel_id;

