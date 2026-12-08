-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: ANTECIPACOES
-- ETAPA 01: DIAGNOSTICO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- =====================================================
-- 01. DIAGNOSTICO ESTRUTURAL
-- =====================================================

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw',
    'antecipacoes'
);


-- =====================================================
-- 02. VERIFICACAO DE VALORES AUSENTES
-- =====================================================

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw',
    'antecipacoes'
);


-- =====================================================
-- 03. VERIFICACAO DE DUPLICIDADES
-- =====================================================

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw',
    'antecipacoes',
    'antecipacao_id'
);


-- =====================================================
-- 04. INTEGRIDADE REFERENCIAL - EMPRESAS
-- =====================================================

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw',
    'antecipacoes',
    'empresa_id',
    'nexo_staging',
    'empresas',
    'empresa_id'
);


-- =====================================================
-- 05. VIEW PRELIMINAR DE TRATAMENTO
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_antecipacoes_tratadas AS

SELECT

    nexo_utils.fn_tratar_identificador(
        antecipacao_id
    ) AS antecipacao_id,

    nexo_utils.fn_tratar_identificador(
        empresa_id
    ) AS empresa_id,

    nexo_utils.fn_tratar_data(
        data_operacao
    ) AS data_operacao,

    nexo_utils.fn_tratar_inteiro(
        quantidade_recebiveis
    ) AS quantidade_recebiveis,

    nexo_utils.fn_tratar_monetario(
        valor_bruto
    ) AS valor_bruto,

    nexo_utils.fn_tratar_percentual(
        taxa_antecipacao
    ) AS taxa_antecipacao,

    nexo_utils.fn_tratar_monetario(
        valor_desconto
    ) AS valor_desconto,

    nexo_utils.fn_tratar_monetario(
        tarifas
    ) AS tarifas,

    nexo_utils.fn_tratar_monetario(
        valor_liquido_liberado
    ) AS valor_liquido_liberado,

    nexo_utils.fn_tratar_texto(
        status_antecipacao
    ) AS status_antecipacao

FROM nexo_raw.antecipacoes;


-- =====================================================
-- 06. AMOSTRA DOS DADOS TRATADOS
-- =====================================================

SELECT *

FROM nexo_staging.vw_antecipacoes_tratadas

LIMIT 10;


-- =====================================================
-- 07. VALIDACAO DAS CONVERSOES
-- =====================================================

CALL nexo_utils.sp_verificar_nulos(
    'nexo_staging',
    'vw_antecipacoes_tratadas'
);


-- =====================================================
-- 08. VALIDACAO DOS IDENTIFICADORES
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    COUNT(DISTINCT antecipacao_id)
        AS antecipacoes_distintas,

    COUNT(DISTINCT empresa_id)
        AS empresas_distintas,

    MIN(CHAR_LENGTH(antecipacao_id))
        AS tamanho_minimo_id,

    MAX(CHAR_LENGTH(antecipacao_id))
        AS tamanho_maximo_id

FROM nexo_staging.vw_antecipacoes_tratadas;


-- =====================================================
-- 09. CLASSIFICACAO DAS DUPLICIDADES
-- =====================================================

WITH versoes AS (

    SELECT DISTINCT *

    FROM nexo_staging.vw_antecipacoes_tratadas

),

controle AS (

    SELECT

        antecipacao_id,

        COUNT(*) AS quantidade_registros

    FROM nexo_staging.vw_antecipacoes_tratadas

    GROUP BY antecipacao_id

    HAVING COUNT(*) > 1

),

variacoes AS (

    SELECT

        antecipacao_id,

        COUNT(*) AS quantidade_versoes

    FROM versoes

    GROUP BY antecipacao_id

)

SELECT

    CASE

        WHEN v.quantidade_versoes = 1

            THEN 'DUPLICIDADE IDENTICA'

        ELSE 'DUPLICIDADE DIVERGENTE'

    END AS classificacao,

    COUNT(*) AS quantidade_ids,

    SUM(c.quantidade_registros)
        AS registros_envolvidos,

    SUM(c.quantidade_registros - 1)
        AS registros_excedentes

FROM controle c

INNER JOIN variacoes v

    ON c.antecipacao_id <=> v.antecipacao_id

GROUP BY classificacao;


-- =====================================================
-- 10. DISTRIBUICAO DOS STATUS
-- =====================================================

SELECT

    status_antecipacao,

    COUNT(*) AS quantidade,

    SUM(quantidade_recebiveis)
        AS quantidade_titulos,

    ROUND(SUM(valor_bruto), 2)
        AS total_bruto,

    ROUND(SUM(valor_desconto), 2)
        AS total_desconto,

    ROUND(SUM(tarifas), 2)
        AS total_tarifas,

    ROUND(SUM(valor_liquido_liberado), 2)
        AS total_liquido,

    ROUND(AVG(taxa_antecipacao), 4)
        AS taxa_media

FROM nexo_staging.vw_antecipacoes_tratadas

GROUP BY status_antecipacao

ORDER BY quantidade DESC;


-- =====================================================
-- 11. DIAGNOSTICO DAS DATAS
-- =====================================================

SELECT

    MIN(data_operacao)
        AS primeira_operacao,

    MAX(data_operacao)
        AS ultima_operacao,

    SUM(data_operacao IS NULL)
        AS datas_invalidas_ou_ausentes,

    COUNT(DISTINCT YEAR(data_operacao))
        AS anos_distintos

FROM nexo_staging.vw_antecipacoes_tratadas;


-- =====================================================
-- 12. DIAGNOSTICO FINANCEIRO
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    SUM(quantidade_recebiveis)
        AS total_recebiveis_informados,

    ROUND(SUM(valor_bruto), 2)
        AS total_bruto,

    ROUND(SUM(valor_desconto), 2)
        AS total_desconto,

    ROUND(SUM(tarifas), 2)
        AS total_tarifas,

    ROUND(SUM(valor_liquido_liberado), 2)
        AS total_liquido,

    MIN(valor_bruto)
        AS menor_operacao,

    MAX(valor_bruto)
        AS maior_operacao,

    ROUND(AVG(valor_bruto), 2)
        AS ticket_medio,

    MIN(taxa_antecipacao)
        AS menor_taxa,

    MAX(taxa_antecipacao)
        AS maior_taxa,

    ROUND(AVG(taxa_antecipacao), 4)
        AS taxa_media

FROM nexo_staging.vw_antecipacoes_tratadas;


-- =====================================================
-- 13. DIAGNOSTICO DA QUANTIDADE DE RECEBIVEIS
-- =====================================================

SELECT

    quantidade_recebiveis,

    COUNT(*) AS quantidade_operacoes,

    ROUND(SUM(valor_bruto), 2)
        AS valor_bruto

FROM nexo_staging.vw_antecipacoes_tratadas

GROUP BY quantidade_recebiveis

ORDER BY quantidade_recebiveis;


-- =====================================================
-- 14. INCONSISTENCIAS FINANCEIRAS
-- =====================================================

SELECT

    SUM(quantidade_recebiveis IS NULL)
        AS quantidades_ausentes,

    SUM(quantidade_recebiveis <= 0)
        AS quantidades_invalidas,

    SUM(valor_bruto <= 0)
        AS valores_brutos_invalidos,

    SUM(taxa_antecipacao < 0)
        AS taxas_negativas,

    SUM(taxa_antecipacao > 100)
        AS taxas_superiores_100,

    SUM(valor_desconto < 0)
        AS descontos_negativos,

    SUM(tarifas < 0)
        AS tarifas_negativas,

    SUM(valor_liquido_liberado < 0)
        AS valores_liquidos_negativos,

    SUM(valor_desconto > valor_bruto)
        AS descontos_superiores_bruto,

    SUM(valor_liquido_liberado > valor_bruto)
        AS liquidos_superiores_bruto,

    SUM(valor_desconto + tarifas > valor_bruto)
        AS custos_superiores_bruto

FROM nexo_staging.vw_antecipacoes_tratadas;


-- =====================================================
-- 15. COMPLETUDE FINANCEIRA POR STATUS
-- =====================================================

SELECT

    status_antecipacao,

    COUNT(*) AS quantidade,

    SUM(valor_bruto IS NULL)
        AS bruto_ausente,

    SUM(taxa_antecipacao IS NULL)
        AS taxa_ausente,

    SUM(valor_desconto IS NULL)
        AS desconto_ausente,

    SUM(tarifas IS NULL)
        AS tarifas_ausentes,

    SUM(valor_liquido_liberado IS NULL)
        AS liquido_ausente

FROM nexo_staging.vw_antecipacoes_tratadas

GROUP BY status_antecipacao;


-- =====================================================
-- 16. INVESTIGACAO DA FORMULA DO VALOR LIQUIDO
-- =====================================================

WITH conciliacao AS (

    SELECT

        antecipacao_id,

        status_antecipacao,

        valor_bruto,

        valor_desconto,

        tarifas,

        valor_liquido_liberado,

        ROUND(

            valor_bruto
            - valor_desconto
            - tarifas,

            2

        ) AS liquido_calculado

    FROM nexo_staging.vw_antecipacoes_tratadas

)

SELECT

    status_antecipacao,

    COUNT(*) AS quantidade,

    SUM(

        valor_liquido_liberado = liquido_calculado

    ) AS valores_consistentes,

    SUM(

        valor_liquido_liberado <> liquido_calculado

    ) AS valores_divergentes,

    SUM(

        valor_liquido_liberado IS NULL

        OR liquido_calculado IS NULL

    ) AS registros_nao_avaliaveis,

    ROUND(

        SUM(
            valor_liquido_liberado
            - liquido_calculado
        ),

        2

    ) AS diferenca_financeira

FROM conciliacao

GROUP BY status_antecipacao;


-- =====================================================
-- 17. INVESTIGACAO DA TAXA DE ANTECIPACAO
-- =====================================================

WITH calculos AS (

    SELECT

        antecipacao_id,

        status_antecipacao,

        valor_bruto,

        taxa_antecipacao,

        valor_desconto,

        ROUND(

            valor_bruto * taxa_antecipacao / 100,

            2

        ) AS desconto_calculado,

        ROUND(

            valor_desconto
            / NULLIF(valor_bruto, 0)
            * 100,

            4

        ) AS desconto_efetivo

    FROM nexo_staging.vw_antecipacoes_tratadas

    WHERE valor_bruto > 0

        AND taxa_antecipacao IS NOT NULL

        AND valor_desconto IS NOT NULL

)

SELECT

    status_antecipacao,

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

    ROUND(AVG(desconto_efetivo), 4)
        AS desconto_efetivo_medio,

    ROUND(

        SUM(valor_desconto - desconto_calculado),

        2

    ) AS diferenca_financeira

FROM calculos

GROUP BY status_antecipacao;


-- =====================================================
-- 18. REFERENCIAS INVALIDAS DE EMPRESAS
-- =====================================================

SELECT

    a.empresa_id,

    COUNT(*) AS quantidade,

    ROUND(SUM(a.valor_bruto), 2)
        AS valor_bruto

FROM nexo_staging.vw_antecipacoes_tratadas a

LEFT JOIN nexo_staging.empresas e

    ON a.empresa_id = e.empresa_id

WHERE e.empresa_id IS NULL

GROUP BY a.empresa_id;


-- =====================================================
-- 19. INTEGRIDADE DA TABELA DE RELACIONAMENTO
-- =====================================================

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw',
    'antecipacao_recebiveis',
    'antecipacao_id',
    'nexo_raw',
    'antecipacoes',
    'antecipacao_id'
);

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw',
    'antecipacao_recebiveis',
    'recebivel_id',
    'nexo_raw',
    'recebiveis',
    'recebivel_id'
);

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw',
    'antecipacao_recebiveis',
    'recebivel_id',
    'nexo_staging',
    'recebiveis',
    'recebivel_id'
);


-- =====================================================
-- 20. DUPLICIDADES NA TABELA DE RELACIONAMENTO
-- =====================================================

WITH relacionamentos AS (

    SELECT

        nexo_utils.fn_tratar_identificador(
            antecipacao_id
        ) AS antecipacao_id,

        nexo_utils.fn_tratar_identificador(
            recebivel_id
        ) AS recebivel_id

    FROM nexo_raw.antecipacao_recebiveis

)

SELECT

    antecipacao_id,

    recebivel_id,

    COUNT(*) AS quantidade

FROM relacionamentos

GROUP BY

    antecipacao_id,

    recebivel_id

HAVING COUNT(*) > 1

ORDER BY quantidade DESC;


-- =====================================================
-- 21. CONCILIACAO DA QUANTIDADE DE RECEBIVEIS
-- =====================================================

WITH relacionamentos AS (

    SELECT

        nexo_utils.fn_tratar_identificador(
            antecipacao_id
        ) AS antecipacao_id,

        nexo_utils.fn_tratar_identificador(
            recebivel_id
        ) AS recebivel_id

    FROM nexo_raw.antecipacao_recebiveis

),

quantidades AS (

    SELECT

        antecipacao_id,

        COUNT(*) AS registros_relacionados,

        COUNT(DISTINCT recebivel_id)
            AS recebiveis_distintos

    FROM relacionamentos

    GROUP BY antecipacao_id

),

conciliacao AS (

    SELECT

        a.antecipacao_id,

        a.status_antecipacao,

        a.quantidade_recebiveis,

        COALESCE(
            q.registros_relacionados, 0
        ) AS registros_relacionados,

        COALESCE(
            q.recebiveis_distintos, 0
        ) AS recebiveis_distintos

    FROM nexo_staging.vw_antecipacoes_tratadas a

    LEFT JOIN quantidades q

        ON a.antecipacao_id = q.antecipacao_id

)

SELECT

    status_antecipacao,

    COUNT(*) AS quantidade_registros,

    SUM(quantidade_recebiveis)
        AS recebiveis_informados,

    SUM(registros_relacionados)
        AS registros_relacionados,

    SUM(recebiveis_distintos)
        AS recebiveis_distintos_por_operacao,

    SUM(

        quantidade_recebiveis = recebiveis_distintos

    ) AS quantidades_consistentes,

    SUM(

        quantidade_recebiveis <> recebiveis_distintos

    ) AS quantidades_divergentes,

    SUM(quantidade_recebiveis IS NULL)
        AS quantidades_nao_avaliaveis,

    SUM(recebiveis_distintos = 0)
        AS operacoes_sem_relacionamento

FROM conciliacao

GROUP BY status_antecipacao;


-- =====================================================
-- 22. CONCILIACAO FINANCEIRA COM OS RECEBIVEIS
-- =====================================================

WITH relacionamentos AS (

    SELECT DISTINCT

        nexo_utils.fn_tratar_identificador(
            antecipacao_id
        ) AS antecipacao_id,

        nexo_utils.fn_tratar_identificador(
            recebivel_id
        ) AS recebivel_id

    FROM nexo_raw.antecipacao_recebiveis

    WHERE nexo_utils.fn_tratar_identificador(
        recebivel_id
    ) IS NOT NULL

),

titulos AS (

    SELECT

        rel.antecipacao_id,

        COUNT(*) AS recebiveis_relacionados,

        COUNT(r.recebivel_id)
            AS recebiveis_validos,

        COUNT(r.valor_antecipado)
            AS recebiveis_com_antecipacao,

        SUM(r.valor_original)
            AS soma_valor_original,

        SUM(r.valor_antecipado)
            AS soma_valor_antecipado,

        SUM(r.valor_desconto)
            AS soma_valor_desconto

    FROM relacionamentos rel

    LEFT JOIN nexo_staging.recebiveis r

        ON rel.recebivel_id = r.recebivel_id

    GROUP BY rel.antecipacao_id

)

SELECT

    a.status_antecipacao,

    COUNT(*) AS quantidade_registros,

    SUM(

        t.recebiveis_relacionados =
        t.recebiveis_validos

        AND t.recebiveis_validos > 0

    ) AS operacoes_com_titulos_validos,

    SUM(

        t.recebiveis_relacionados >
        t.recebiveis_validos

    ) AS operacoes_com_titulos_nao_aprovados,

    SUM(

        CASE

            WHEN t.recebiveis_validos > 0

                AND t.recebiveis_relacionados =
                    t.recebiveis_validos

                AND t.recebiveis_validos =
                    t.recebiveis_com_antecipacao

                AND a.valor_bruto IS NOT NULL

            THEN 1

            ELSE 0

        END

    ) AS operacoes_avaliaveis,

    SUM(

        CASE

            WHEN t.recebiveis_validos > 0

                AND t.recebiveis_relacionados =
                    t.recebiveis_validos

                AND t.recebiveis_validos =
                    t.recebiveis_com_antecipacao

                AND ABS(

                    a.valor_bruto
                    - t.soma_valor_antecipado

                ) <= 0.01

            THEN 1

            ELSE 0

        END

    ) AS bruto_consistente_com_titulos,

    SUM(

        CASE

            WHEN t.recebiveis_validos > 0

                AND t.recebiveis_relacionados =
                    t.recebiveis_validos

                AND t.recebiveis_validos =
                    t.recebiveis_com_antecipacao

                AND ABS(

                    a.valor_desconto
                    - t.soma_valor_desconto

                ) <= 0.01

            THEN 1

            ELSE 0

        END

    ) AS desconto_consistente_com_titulos

FROM nexo_staging.vw_antecipacoes_tratadas a

LEFT JOIN titulos t

    ON a.antecipacao_id = t.antecipacao_id

GROUP BY a.status_antecipacao;


-- =====================================================
-- 23. RECEBIVEIS ASSOCIADOS A MAIS DE UMA ANTECIPACAO
-- =====================================================

WITH relacionamentos AS (

    SELECT DISTINCT

        nexo_utils.fn_tratar_identificador(
            antecipacao_id
        ) AS antecipacao_id,

        nexo_utils.fn_tratar_identificador(
            recebivel_id
        ) AS recebivel_id

    FROM nexo_raw.antecipacao_recebiveis

)

SELECT

    recebivel_id,

    COUNT(DISTINCT antecipacao_id)
        AS quantidade_antecipacoes,

    GROUP_CONCAT(

        DISTINCT antecipacao_id

        ORDER BY antecipacao_id

        SEPARATOR ', '

    ) AS antecipacoes_relacionadas

FROM relacionamentos

GROUP BY recebivel_id

HAVING COUNT(DISTINCT antecipacao_id) > 1

ORDER BY quantidade_antecipacoes DESC;


-- =====================================================
-- 24. COERENCIA DAS EMPRESAS RELACIONADAS
-- =====================================================

WITH relacionamentos AS (

    SELECT DISTINCT

        nexo_utils.fn_tratar_identificador(
            antecipacao_id
        ) AS antecipacao_id,

        nexo_utils.fn_tratar_identificador(
            recebivel_id
        ) AS recebivel_id

    FROM nexo_raw.antecipacao_recebiveis

)

SELECT

    a.antecipacao_id,

    a.empresa_id AS empresa_antecipacao,

    r.recebivel_id,

    r.empresa_id AS empresa_recebivel,

    a.status_antecipacao,

    r.status_recebivel

FROM relacionamentos rel

INNER JOIN nexo_staging.vw_antecipacoes_tratadas a

    ON rel.antecipacao_id = a.antecipacao_id

INNER JOIN nexo_staging.recebiveis r

    ON rel.recebivel_id = r.recebivel_id

WHERE NOT (a.empresa_id <=> r.empresa_id)

ORDER BY a.antecipacao_id, r.recebivel_id;


-- =====================================================
-- 25. COERENCIA TEMPORAL DAS ANTECIPACOES
-- =====================================================

WITH relacionamentos AS (

    SELECT DISTINCT

        nexo_utils.fn_tratar_identificador(
            antecipacao_id
        ) AS antecipacao_id,

        nexo_utils.fn_tratar_identificador(
            recebivel_id
        ) AS recebivel_id

    FROM nexo_raw.antecipacao_recebiveis

)

SELECT

    a.status_antecipacao,

    COUNT(*) AS vinculos_avaliados,

    SUM(
        a.data_operacao < r.data_emissao
    ) AS antecipacoes_anteriores_emissao,

    SUM(
        a.data_operacao > r.data_vencimento
    ) AS antecipacoes_posteriores_vencimento,

    SUM(

        a.data_operacao BETWEEN

            r.data_emissao AND r.data_vencimento

    ) AS antecipacoes_no_periodo_do_titulo,

    SUM(a.data_operacao IS NULL)
        AS datas_operacao_ausentes

FROM relacionamentos rel

INNER JOIN nexo_staging.vw_antecipacoes_tratadas a

    ON rel.antecipacao_id = a.antecipacao_id

INNER JOIN nexo_staging.recebiveis r

    ON rel.recebivel_id = r.recebivel_id

GROUP BY a.status_antecipacao;


-- =====================================================
-- 26. INVESTIGACAO DOS CANDIDATOS A RECUPERACAO
-- =====================================================

WITH relacionamentos AS (

    SELECT DISTINCT

        nexo_utils.fn_tratar_identificador(
            antecipacao_id
        ) AS antecipacao_id,

        nexo_utils.fn_tratar_identificador(
            recebivel_id
        ) AS recebivel_id

    FROM nexo_raw.antecipacao_recebiveis

)

SELECT

    r.recebivel_id,

    r.empresa_candidata,

    a.antecipacao_id,

    a.empresa_id AS empresa_antecipacao,

    a.status_antecipacao,

    r.data_emissao,

    a.data_operacao,

    r.data_vencimento,

    r.valor_original,

    r.valor_antecipado,

    a.valor_bruto,

    CASE

        WHEN a.empresa_id = r.empresa_candidata

        AND e.empresa_id IS NOT NULL

            THEN 'EMPRESA CONSISTENTE'

        ELSE 'EMPRESA NAO CONFIRMADA'

    END AS validacao_empresa,

    CASE

        WHEN a.data_operacao BETWEEN

            r.data_emissao AND r.data_vencimento

            THEN 'DATA CONSISTENTE'

        ELSE 'DATA NAO CONFIRMADA'

    END AS validacao_temporal

FROM nexo_quarantine.recebiveis r

LEFT JOIN relacionamentos rel

    ON r.recebivel_id = rel.recebivel_id

LEFT JOIN nexo_staging.vw_antecipacoes_tratadas a

    ON rel.antecipacao_id = a.antecipacao_id

LEFT JOIN nexo_staging.empresas e

    ON a.empresa_id = e.empresa_id

WHERE r.empresa_id IS NULL

    AND r.empresa_candidata IS NOT NULL

ORDER BY r.recebivel_id;


-- =====================================================
-- 27. INVESTIGACAO DO DESCONTO PELO PRAZO REAL
-- =====================================================

WITH relacionamentos AS (

    SELECT DISTINCT

        nexo_utils.fn_tratar_identificador(
            antecipacao_id
        ) AS antecipacao_id,

        nexo_utils.fn_tratar_identificador(
            recebivel_id
        ) AS recebivel_id

    FROM nexo_raw.antecipacao_recebiveis

),

operacoes_unicas AS (

    SELECT

        recebivel_id,

        MIN(antecipacao_id) AS antecipacao_id

    FROM relacionamentos

    GROUP BY recebivel_id

    HAVING COUNT(DISTINCT antecipacao_id) = 1

),

antecipacoes_unicas AS (

    SELECT DISTINCT *

    FROM nexo_staging.vw_antecipacoes_tratadas

),

controle_antecipacoes AS (

    SELECT antecipacao_id

    FROM antecipacoes_unicas

    GROUP BY antecipacao_id

    HAVING COUNT(*) = 1

),

calculos AS (

    SELECT

        r.recebivel_id,

        r.status_recebivel,

        r.valor_desconto,

        DATEDIFF(

            r.data_vencimento,

            a.data_operacao

        ) AS prazo_real_dias,

        ROUND(

            r.valor_antecipado

            * r.taxa_desconto / 100

            * DATEDIFF(

                r.data_vencimento,

                a.data_operacao

            ) / 30,

            2

        ) AS desconto_calculado

    FROM nexo_staging.recebiveis r

    INNER JOIN operacoes_unicas op

        ON r.recebivel_id = op.recebivel_id

    INNER JOIN antecipacoes_unicas a

        ON op.antecipacao_id = a.antecipacao_id

    INNER JOIN controle_antecipacoes ca

        ON a.antecipacao_id = ca.antecipacao_id

    WHERE a.empresa_id = r.empresa_id

        AND a.data_operacao BETWEEN

            r.data_emissao AND r.data_vencimento

        AND r.valor_antecipado > 0

        AND r.taxa_desconto IS NOT NULL

        AND r.valor_desconto IS NOT NULL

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

    ROUND(AVG(prazo_real_dias), 2)
        AS prazo_real_medio,

    ROUND(

        SUM(valor_desconto - desconto_calculado),

        2

    ) AS diferenca_financeira

FROM calculos

GROUP BY status_recebivel;


-- =====================================================
-- 28. CONCENTRACAO FINANCEIRA POR EMPRESA
-- =====================================================

SELECT

    e.empresa_id,

    e.razao_social,

    COUNT(*) AS quantidade_operacoes,

    ROUND(SUM(a.valor_bruto), 2)
        AS total_bruto,

    ROUND(SUM(a.valor_desconto), 2)
        AS total_desconto,

    ROUND(SUM(a.tarifas), 2)
        AS total_tarifas,

    ROUND(SUM(a.valor_liquido_liberado), 2)
        AS total_liquido

FROM nexo_staging.vw_antecipacoes_tratadas a

INNER JOIN nexo_staging.empresas e

    ON a.empresa_id = e.empresa_id

GROUP BY

    e.empresa_id,

    e.razao_social

ORDER BY total_bruto DESC

LIMIT 10;


-- =====================================================
-- FIM DA ETAPA 01 - DIAGNOSTICO
-- =====================================================
