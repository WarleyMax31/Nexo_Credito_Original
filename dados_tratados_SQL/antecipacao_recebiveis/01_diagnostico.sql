-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: ANTECIPACAO_RECEBIVEIS
-- ETAPA 01: DIAGNOSTICO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- =====================================================
-- 01. DIAGNOSTICO ESTRUTURAL
-- =====================================================

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw',
    'antecipacao_recebiveis'
);


-- =====================================================
-- 02. VERIFICACAO DE VALORES AUSENTES
-- =====================================================

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw',
    'antecipacao_recebiveis'
);


-- =====================================================
-- 03. VIEW PRELIMINAR DE TRATAMENTO
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_antecipacao_recebiveis_tratados AS

SELECT

    nexo_utils.fn_tratar_identificador(
        antecipacao_id
    ) AS antecipacao_id,

    nexo_utils.fn_tratar_identificador(
        recebivel_id
    ) AS recebivel_id

FROM nexo_raw.antecipacao_recebiveis;


-- =====================================================
-- 04. AMOSTRA DOS DADOS TRATADOS
-- =====================================================

SELECT *

FROM nexo_staging.vw_antecipacao_recebiveis_tratados

LIMIT 20;


-- =====================================================
-- 05. COMPLETUDE APOS PADRONIZACAO
-- =====================================================

CALL nexo_utils.sp_verificar_nulos(
    'nexo_staging',
    'vw_antecipacao_recebiveis_tratados'
);


-- =====================================================
-- 06. DIAGNOSTICO DOS IDENTIFICADORES
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    COUNT(DISTINCT antecipacao_id)
        AS antecipacoes_distintas,

    COUNT(DISTINCT recebivel_id)
        AS recebiveis_distintos,

    MIN(CHAR_LENGTH(antecipacao_id))
        AS tamanho_minimo_antecipacao,

    MAX(CHAR_LENGTH(antecipacao_id))
        AS tamanho_maximo_antecipacao,

    MIN(CHAR_LENGTH(recebivel_id))
        AS tamanho_minimo_recebivel,

    MAX(CHAR_LENGTH(recebivel_id))
        AS tamanho_maximo_recebivel,

    SUM(antecipacao_id IS NULL)
        AS antecipacoes_ausentes,

    SUM(recebivel_id IS NULL)
        AS recebiveis_ausentes,

    SUM(

        antecipacao_id IS NOT NULL

        AND antecipacao_id
            NOT REGEXP '^ANT[0-9]{4}$'

    ) AS antecipacoes_formato_invalido,

    SUM(

        recebivel_id IS NOT NULL

        AND recebivel_id
            NOT REGEXP '^REC[0-9]{6}$'

    ) AS recebiveis_formato_invalido

FROM nexo_staging.vw_antecipacao_recebiveis_tratados;


-- =====================================================
-- 07. DIAGNOSTICO DA CHAVE COMPOSTA
-- =====================================================

WITH pares AS (

    SELECT

        antecipacao_id,

        recebivel_id,

        COUNT(*) AS quantidade

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados

    GROUP BY

        antecipacao_id,

        recebivel_id

)

SELECT

    COUNT(*) AS pares_distintos,

    SUM(quantidade)
        AS total_registros,

    SUM(quantidade > 1)
        AS pares_duplicados,

    SUM(

        CASE

            WHEN quantidade > 1

                THEN quantidade

            ELSE 0

        END

    ) AS registros_envolvidos,

    SUM(quantidade - 1)
        AS registros_excedentes

FROM pares;


-- =====================================================
-- 08. DETALHAMENTO DAS DUPLICIDADES
-- =====================================================

SELECT

    antecipacao_id,

    recebivel_id,

    COUNT(*) AS quantidade,

    COUNT(*) - 1 AS registros_excedentes

FROM nexo_staging.vw_antecipacao_recebiveis_tratados

GROUP BY

    antecipacao_id,

    recebivel_id

HAVING COUNT(*) > 1

ORDER BY

    quantidade DESC,

    antecipacao_id,

    recebivel_id;


-- =====================================================
-- 09. INTEGRIDADE REFERENCIAL - ANTECIPACOES RAW
-- =====================================================

CALL nexo_utils.sp_validar_referencias(

    'nexo_raw',

    'antecipacao_recebiveis',

    'antecipacao_id',

    'nexo_raw',

    'antecipacoes',

    'antecipacao_id'

);


-- =====================================================
-- 10. INTEGRIDADE REFERENCIAL - ANTECIPACOES STAGING
-- =====================================================

CALL nexo_utils.sp_validar_referencias(

    'nexo_raw',

    'antecipacao_recebiveis',

    'antecipacao_id',

    'nexo_staging',

    'antecipacoes',

    'antecipacao_id'

);


-- =====================================================
-- 11. INTEGRIDADE REFERENCIAL - RECEBIVEIS RAW
-- =====================================================

CALL nexo_utils.sp_validar_referencias(

    'nexo_raw',

    'antecipacao_recebiveis',

    'recebivel_id',

    'nexo_raw',

    'recebiveis',

    'recebivel_id'

);


-- =====================================================
-- 12. INTEGRIDADE REFERENCIAL - RECEBIVEIS STAGING
-- =====================================================

CALL nexo_utils.sp_validar_referencias(

    'nexo_raw',

    'antecipacao_recebiveis',

    'recebivel_id',

    'nexo_staging',

    'recebiveis',

    'recebivel_id'

);


-- =====================================================
-- 13. CLASSIFICACAO DA ORIGEM DAS REFERENCIAS
-- =====================================================

WITH antecipacoes_quarantine AS (

    SELECT DISTINCT antecipacao_id

    FROM nexo_quarantine.antecipacoes

    WHERE antecipacao_id IS NOT NULL

),

recebiveis_quarantine AS (

    SELECT DISTINCT recebivel_id

    FROM nexo_quarantine.recebiveis

    WHERE recebivel_id IS NOT NULL

),

classificacao AS (

    SELECT

        rel.*,

        CASE

            WHEN rel.antecipacao_id IS NULL
                THEN 'AUSENTE'

            WHEN a.antecipacao_id IS NOT NULL
                THEN 'STAGING'

            WHEN aq.antecipacao_id IS NOT NULL
                THEN 'QUARANTINE'

            ELSE 'INEXISTENTE'

        END AS origem_antecipacao,

        CASE

            WHEN rel.recebivel_id IS NULL
                THEN 'AUSENTE'

            WHEN r.recebivel_id IS NOT NULL
                THEN 'STAGING'

            WHEN rq.recebivel_id IS NOT NULL
                THEN 'QUARANTINE'

            ELSE 'INEXISTENTE'

        END AS origem_recebivel

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados rel

    LEFT JOIN nexo_staging.antecipacoes a

        ON rel.antecipacao_id = a.antecipacao_id

    LEFT JOIN antecipacoes_quarantine aq

        ON rel.antecipacao_id = aq.antecipacao_id

    LEFT JOIN nexo_staging.recebiveis r

        ON rel.recebivel_id = r.recebivel_id

    LEFT JOIN recebiveis_quarantine rq

        ON rel.recebivel_id = rq.recebivel_id

)

SELECT

    origem_antecipacao,

    origem_recebivel,

    COUNT(*) AS quantidade

FROM classificacao

GROUP BY

    origem_antecipacao,

    origem_recebivel

ORDER BY quantidade DESC;


-- =====================================================
-- 14. MOTIVOS DE QUARENTENA DOS PAIS RELACIONADOS
-- =====================================================

WITH vinculos AS (

    SELECT DISTINCT

        antecipacao_id,

        recebivel_id

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados

),

motivos AS (

    SELECT DISTINCT

        'ANTECIPACOES' AS tabela_pai,

        v.antecipacao_id,

        v.recebivel_id,

        q.diagnostico_qualidade

    FROM vinculos v

    INNER JOIN nexo_quarantine.antecipacoes q

        ON v.antecipacao_id = q.antecipacao_id

    LEFT JOIN nexo_staging.antecipacoes a

        ON v.antecipacao_id = a.antecipacao_id

    WHERE a.antecipacao_id IS NULL

    UNION ALL

    SELECT DISTINCT

        'RECEBIVEIS' AS tabela_pai,

        v.antecipacao_id,

        v.recebivel_id,

        q.diagnostico_qualidade

    FROM vinculos v

    INNER JOIN nexo_quarantine.recebiveis q

        ON v.recebivel_id = q.recebivel_id

    LEFT JOIN nexo_staging.recebiveis r

        ON v.recebivel_id = r.recebivel_id

    WHERE r.recebivel_id IS NULL

)

SELECT

    tabela_pai,

    diagnostico_qualidade,

    COUNT(*) AS vinculos_por_motivo

FROM motivos

GROUP BY

    tabela_pai,

    diagnostico_qualidade

ORDER BY

    tabela_pai,

    vinculos_por_motivo DESC;


-- =====================================================
-- 15. RECEBIVEIS ASSOCIADOS A MULTIPLAS ANTECIPACOES
-- =====================================================

SELECT

    recebivel_id,

    COUNT(DISTINCT antecipacao_id)
        AS quantidade_antecipacoes,

    GROUP_CONCAT(

        DISTINCT antecipacao_id

        ORDER BY antecipacao_id

        SEPARATOR ', '

    ) AS antecipacoes_relacionadas

FROM nexo_staging.vw_antecipacao_recebiveis_tratados

WHERE recebivel_id IS NOT NULL

    AND antecipacao_id IS NOT NULL

GROUP BY recebivel_id

HAVING COUNT(DISTINCT antecipacao_id) > 1

ORDER BY quantidade_antecipacoes DESC;


-- =====================================================
-- 16. COERENCIA CADASTRAL E TEMPORAL
-- =====================================================

WITH vinculos AS (

    SELECT DISTINCT

        antecipacao_id,

        recebivel_id

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados

)

SELECT

    COUNT(*) AS vinculos_avaliados,

    SUM(a.empresa_id = r.empresa_id)
        AS empresas_consistentes,

    SUM(a.empresa_id <> r.empresa_id)
        AS empresas_divergentes,

    SUM(a.data_operacao < r.data_emissao)
        AS operacoes_anteriores_emissao,

    SUM(a.data_operacao > r.data_vencimento)
        AS operacoes_posteriores_vencimento,

    SUM(

        a.data_operacao BETWEEN

            r.data_emissao AND r.data_vencimento

    ) AS datas_consistentes,

    SUM(r.valor_antecipado IS NULL)
        AS recebiveis_sem_antecipacao_informada

FROM vinculos v

INNER JOIN nexo_staging.antecipacoes a

    ON v.antecipacao_id = a.antecipacao_id

INNER JOIN nexo_staging.recebiveis r

    ON v.recebivel_id = r.recebivel_id;


-- =====================================================
-- 17. COMPATIBILIDADE DOS STATUS
-- =====================================================

WITH vinculos AS (

    SELECT DISTINCT

        antecipacao_id,

        recebivel_id

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados

)

SELECT

    a.status_antecipacao,

    r.status_recebivel,

    COUNT(*) AS quantidade_vinculos,

    ROUND(SUM(r.valor_antecipado), 2)
        AS valor_antecipado,

    ROUND(SUM(r.valor_desconto), 2)
        AS valor_desconto

FROM vinculos v

INNER JOIN nexo_staging.antecipacoes a

    ON v.antecipacao_id = a.antecipacao_id

INNER JOIN nexo_staging.recebiveis r

    ON v.recebivel_id = r.recebivel_id

GROUP BY

    a.status_antecipacao,

    r.status_recebivel

ORDER BY

    a.status_antecipacao,

    quantidade_vinculos DESC;


-- =====================================================
-- 18. CANDIDATOS A RECUPERACAO POR DOCUMENTO DUPLICADO
-- =====================================================

WITH vinculos AS (

    SELECT DISTINCT

        antecipacao_id,

        recebivel_id

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados

),

candidatos AS (

    SELECT DISTINCT

        v.antecipacao_id,

        v.recebivel_id AS recebivel_id_original,

        q.recebivel_id_referencia,

        q.classificacao_duplicidade,

        q.diagnostico_qualidade,

        a.empresa_id AS empresa_antecipacao,

        r.empresa_id AS empresa_referencia,

        a.data_operacao,

        r.data_emissao,

        r.data_vencimento,

        q.valor_original AS valor_original_quarantine,

        r.valor_original AS valor_original_staging,

        CASE

            WHEN a.empresa_id = r.empresa_id

                AND a.data_operacao BETWEEN

                    r.data_emissao
                    AND r.data_vencimento

                AND q.empresa_id = r.empresa_id

                AND q.sacado_ficticio_id =
                    r.sacado_ficticio_id

                AND q.numero_documento_ficticio =
                    r.numero_documento_ficticio

                AND q.data_emissao = r.data_emissao

                AND q.data_vencimento =
                    r.data_vencimento

                AND q.valor_original =
                    r.valor_original

                AND (
                    q.valor_antecipado
                    <=> r.valor_antecipado
                )

                AND (
                    q.taxa_desconto
                    <=> r.taxa_desconto
                )

                AND (
                    q.valor_desconto
                    <=> r.valor_desconto
                )

                AND (
                    q.valor_liquido
                    <=> r.valor_liquido
                )

                AND q.status_recebivel =
                    r.status_recebivel

            THEN 'CANDIDATO CONSISTENTE'

            ELSE 'CANDIDATO INCONSISTENTE'

        END AS validacao_recuperacao

    FROM vinculos v

    INNER JOIN nexo_staging.antecipacoes a

        ON v.antecipacao_id = a.antecipacao_id

    INNER JOIN nexo_quarantine.recebiveis q

        ON v.recebivel_id = q.recebivel_id

    INNER JOIN nexo_staging.recebiveis r

        ON q.recebivel_id_referencia = r.recebivel_id

    LEFT JOIN nexo_staging.recebiveis original

        ON v.recebivel_id = original.recebivel_id

    WHERE original.recebivel_id IS NULL

        AND q.recebivel_id <>
            q.recebivel_id_referencia

        AND q.diagnostico_qualidade =
            'DOCUMENTO_DUPLICADO_EXCEDENTE'

)

SELECT *

FROM candidatos

ORDER BY

    antecipacao_id,

    recebivel_id_original;


-- =====================================================
-- 19. RISCO DE COLISAO APOS RECUPERACAO
-- =====================================================

WITH vinculos AS (

    SELECT DISTINCT

        antecipacao_id,

        recebivel_id

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados

),

referencias AS (

    SELECT

        recebivel_id,

        MIN(recebivel_id_referencia)
            AS recebivel_id_referencia

    FROM nexo_quarantine.recebiveis

    WHERE diagnostico_qualidade =
        'DOCUMENTO_DUPLICADO_EXCEDENTE'

    GROUP BY recebivel_id

    HAVING COUNT(DISTINCT recebivel_id_referencia) = 1

),

mapeamento AS (

    SELECT

        v.antecipacao_id,

        v.recebivel_id AS recebivel_id_original,

        CASE

            WHEN original.recebivel_id IS NOT NULL

                THEN original.recebivel_id

            WHEN destino.recebivel_id IS NOT NULL

                THEN destino.recebivel_id

            ELSE v.recebivel_id

        END AS recebivel_id_candidato

    FROM vinculos v

    LEFT JOIN nexo_staging.recebiveis original

        ON v.recebivel_id = original.recebivel_id

    LEFT JOIN referencias ref

        ON v.recebivel_id = ref.recebivel_id

    LEFT JOIN nexo_staging.recebiveis destino

        ON ref.recebivel_id_referencia =
            destino.recebivel_id

    WHERE v.antecipacao_id IS NOT NULL

        AND v.recebivel_id IS NOT NULL

)

SELECT

    antecipacao_id,

    recebivel_id_candidato,

    COUNT(*) AS vinculos_resultantes,

    GROUP_CONCAT(

        recebivel_id_original

        ORDER BY recebivel_id_original

        SEPARATOR ', '

    ) AS ids_originais

FROM mapeamento

GROUP BY

    antecipacao_id,

    recebivel_id_candidato

HAVING COUNT(*) > 1;


-- =====================================================
-- 20. MULTIPLAS ANTECIPACOES APOS MAPEAMENTO HIPOTETICO
-- =====================================================

WITH referencias AS (

    SELECT

        recebivel_id,

        MIN(recebivel_id_referencia)
            AS recebivel_id_referencia

    FROM nexo_quarantine.recebiveis

    WHERE diagnostico_qualidade =
        'DOCUMENTO_DUPLICADO_EXCEDENTE'

    GROUP BY recebivel_id

    HAVING COUNT(DISTINCT recebivel_id_referencia) = 1

),

mapeamento AS (

    SELECT DISTINCT

        v.antecipacao_id,

        CASE

            WHEN original.recebivel_id IS NOT NULL

                THEN original.recebivel_id

            WHEN destino.recebivel_id IS NOT NULL

                THEN destino.recebivel_id

            ELSE v.recebivel_id

        END AS recebivel_id_candidato

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados v

    LEFT JOIN nexo_staging.recebiveis original

        ON v.recebivel_id = original.recebivel_id

    LEFT JOIN referencias ref

        ON v.recebivel_id = ref.recebivel_id

    LEFT JOIN nexo_staging.recebiveis destino

        ON ref.recebivel_id_referencia =
            destino.recebivel_id

    WHERE v.antecipacao_id IS NOT NULL

        AND v.recebivel_id IS NOT NULL

)

SELECT

    recebivel_id_candidato,

    COUNT(DISTINCT antecipacao_id)
        AS quantidade_antecipacoes,

    GROUP_CONCAT(

        DISTINCT antecipacao_id

        ORDER BY antecipacao_id

        SEPARATOR ', '

    ) AS antecipacoes_relacionadas

FROM mapeamento

GROUP BY recebivel_id_candidato

HAVING COUNT(DISTINCT antecipacao_id) > 1;


-- =====================================================
-- 21. CONCILIACAO COM OS PAIS APROVADOS
-- =====================================================

WITH vinculos AS (

    SELECT DISTINCT

        antecipacao_id,

        recebivel_id

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados

),

controle AS (

    SELECT

        v.antecipacao_id,

        COUNT(DISTINCT v.recebivel_id)
            AS recebiveis_informados_raw,

        SUM(

            CASE

                WHEN a.empresa_id = r.empresa_id

                    AND a.data_operacao BETWEEN

                        r.data_emissao
                        AND r.data_vencimento

                    AND r.valor_antecipado IS NOT NULL

                    AND r.valor_desconto IS NOT NULL

                    AND r.valor_liquido IS NOT NULL

                THEN 1

                ELSE 0

            END

        ) AS quantidade_vinculos_consistentes,

        SUM(

            CASE

                WHEN a.empresa_id = r.empresa_id

                    AND a.data_operacao BETWEEN

                        r.data_emissao
                        AND r.data_vencimento

                    AND r.valor_antecipado IS NOT NULL

                    AND r.valor_desconto IS NOT NULL

                    AND r.valor_liquido IS NOT NULL

                THEN r.valor_antecipado

            END

        ) AS soma_antecipado,

        SUM(

            CASE

                WHEN a.empresa_id = r.empresa_id

                    AND a.data_operacao BETWEEN

                        r.data_emissao
                        AND r.data_vencimento

                    AND r.valor_antecipado IS NOT NULL

                    AND r.valor_desconto IS NOT NULL

                    AND r.valor_liquido IS NOT NULL

                THEN r.valor_desconto

            END

        ) AS soma_desconto,

        SUM(

            CASE

                WHEN a.empresa_id = r.empresa_id

                    AND a.data_operacao BETWEEN

                        r.data_emissao
                        AND r.data_vencimento

                    AND r.valor_antecipado IS NOT NULL

                    AND r.valor_desconto IS NOT NULL

                    AND r.valor_liquido IS NOT NULL

                THEN r.valor_liquido

            END

        ) AS soma_liquido

    FROM vinculos v

    INNER JOIN nexo_staging.antecipacoes a

        ON v.antecipacao_id = a.antecipacao_id

    LEFT JOIN nexo_staging.recebiveis r

        ON v.recebivel_id = r.recebivel_id

    GROUP BY v.antecipacao_id

),

classificacao AS (

    SELECT

        a.antecipacao_id,

        a.valor_bruto,

        a.classificacao_conciliacao
            AS classificacao_anterior,

        CASE

            WHEN COALESCE(

                c.quantidade_vinculos_consistentes, 0

            ) = 0

            THEN 'SEM VINCULOS CONSISTENTES'

            WHEN a.quantidade_recebiveis <>
                c.quantidade_vinculos_consistentes

                OR c.recebiveis_informados_raw <>
                    c.quantidade_vinculos_consistentes

            THEN 'CONCILIACAO INCOMPLETA'

            WHEN ABS(
                a.valor_bruto - c.soma_antecipado
            ) <= 0.01

                AND ABS(
                    a.valor_desconto - c.soma_desconto
                ) <= 0.01

                AND ABS(

                    a.valor_liquido_liberado
                    - (c.soma_liquido - a.tarifas)

                ) <= 0.01

            THEN 'CONCILIADO'

            ELSE 'DIVERGENCIA FINANCEIRA'

        END AS classificacao_atual

    FROM nexo_staging.antecipacoes a

    LEFT JOIN controle c

        ON a.antecipacao_id = c.antecipacao_id

)

SELECT

    classificacao_anterior,

    classificacao_atual,

    COUNT(*) AS quantidade,

    ROUND(SUM(valor_bruto), 2)
        AS valor_bruto

FROM classificacao

GROUP BY

    classificacao_anterior,

    classificacao_atual

ORDER BY quantidade DESC;


-- =====================================================
-- 22. INVESTIGACAO DOS CINCO RECEBIVEIS CANDIDATOS
-- =====================================================

WITH vinculos AS (

    SELECT DISTINCT

        antecipacao_id,

        recebivel_id

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados

),

candidatos AS (

    SELECT

        r.recebivel_id,

        r.empresa_candidata,

        a.antecipacao_id,

        a.empresa_id AS empresa_antecipacao,

        a.quantidade_recebiveis,

        a.quantidade_recebiveis_distintos,

        r.data_emissao,

        a.data_operacao,

        r.data_vencimento,

        r.valor_original,

        r.valor_antecipado,

        r.taxa_desconto,

        r.valor_desconto,

        r.valor_liquido,

        a.valor_bruto,

        a.valor_desconto
            AS desconto_antecipacao,

        a.tarifas,

        a.valor_liquido_liberado,

        a.soma_valor_antecipado_titulos,

        a.soma_valor_desconto_titulos,

        a.soma_valor_liquido_titulos,

        a.quantidade_recebiveis_validos,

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

        ) AS desconto_calculado,

        CASE

            WHEN r.empresa_candidata = a.empresa_id

                AND a.data_operacao BETWEEN

                    r.data_emissao

                    AND r.data_vencimento

            THEN 'CONSISTENTE'

            ELSE 'INCONSISTENTE'

        END AS validacao_cadastral_temporal

    FROM nexo_quarantine.recebiveis r

    INNER JOIN vinculos v

        ON r.recebivel_id = v.recebivel_id

    INNER JOIN nexo_staging.antecipacoes a

        ON v.antecipacao_id = a.antecipacao_id

    WHERE r.empresa_id IS NULL

        AND r.empresa_candidata IS NOT NULL

        AND r.diagnostico_qualidade = 'EMPRESA_AUSENTE'

)

SELECT

    recebivel_id,

    antecipacao_id,

    empresa_candidata,

    validacao_cadastral_temporal,

    prazo_real_dias,

    valor_desconto,

    desconto_calculado,

    ROUND(

        valor_desconto - desconto_calculado,

        2

    ) AS diferenca_desconto,

    CASE

        WHEN quantidade_recebiveis =
            quantidade_recebiveis_validos + 1

            AND quantidade_recebiveis =
                quantidade_recebiveis_distintos

            AND valor_antecipado IS NOT NULL

            AND valor_desconto IS NOT NULL

            AND valor_liquido IS NOT NULL

            AND (

                quantidade_recebiveis_validos = 0

                OR (

                    soma_valor_antecipado_titulos
                        IS NOT NULL

                    AND soma_valor_desconto_titulos
                        IS NOT NULL

                    AND soma_valor_liquido_titulos
                        IS NOT NULL

                )

            )

        THEN ROUND(

            valor_bruto

            - (

                COALESCE(
                    soma_valor_antecipado_titulos, 0
                )

                + valor_antecipado

            ),

            2

        )

    END AS diferenca_bruto_simulada,

    ROUND(

        desconto_antecipacao

        - (

            COALESCE(
                soma_valor_desconto_titulos, 0
            )

            + valor_desconto

        ),

        2

    ) AS diferenca_desconto_simulada,

    ROUND(

        valor_liquido_liberado

        - (

            COALESCE(
                soma_valor_liquido_titulos, 0
            )

            + valor_liquido

            - tarifas

        ),

        2

    ) AS diferenca_liquido_simulada

FROM candidatos

ORDER BY recebivel_id;


-- =====================================================
-- 23. INVESTIGACAO DAS DIVERGENCIAS DE DESCONTO
-- =====================================================

WITH vinculos AS (

    SELECT

        recebivel_id,

        MIN(antecipacao_id) AS antecipacao_id

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados

    WHERE recebivel_id IS NOT NULL

    GROUP BY recebivel_id

    HAVING COUNT(DISTINCT antecipacao_id) = 1

),

calculos AS (

    SELECT

        v.antecipacao_id,

        r.recebivel_id,

        r.empresa_id,

        a.status_antecipacao,

        r.status_recebivel,

        r.valor_antecipado,

        a.taxa_antecipacao,

        r.taxa_desconto,

        a.data_operacao,

        r.data_vencimento,

        DATEDIFF(

            r.data_vencimento,

            a.data_operacao

        ) AS prazo_real_dias,

        r.valor_desconto,

        ROUND(

            r.valor_antecipado

            * r.taxa_desconto / 100

            * DATEDIFF(

                r.data_vencimento,

                a.data_operacao

            ) / 30,

            2

        ) AS desconto_calculado,

        ROUND(

            r.valor_antecipado

            * a.taxa_antecipacao / 100

            * DATEDIFF(

                r.data_vencimento,

                a.data_operacao

            ) / 30,

            2

        ) AS desconto_pela_taxa_antecipacao

    FROM vinculos v

    INNER JOIN nexo_staging.antecipacoes a

        ON v.antecipacao_id = a.antecipacao_id

    INNER JOIN nexo_staging.recebiveis r

        ON v.recebivel_id = r.recebivel_id

    WHERE a.empresa_id = r.empresa_id

        AND a.data_operacao BETWEEN

            r.data_emissao

            AND r.data_vencimento

        AND r.valor_antecipado > 0

        AND r.taxa_desconto IS NOT NULL

        AND r.valor_desconto IS NOT NULL

)

SELECT

    calculos.*,

    ROUND(

        valor_desconto - desconto_calculado,

        2

    ) AS diferenca_desconto,

    ROUND(

        valor_desconto
            - desconto_pela_taxa_antecipacao,

        2

    ) AS diferenca_taxa_antecipacao

FROM calculos

WHERE ABS(

    valor_desconto - desconto_calculado

) > 0.01

ORDER BY ABS(diferenca_desconto) DESC;


-- =====================================================
-- FIM DA ETAPA 01 - DIAGNOSTICO
-- =====================================================