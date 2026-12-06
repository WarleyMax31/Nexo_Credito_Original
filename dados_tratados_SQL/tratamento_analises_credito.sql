-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- TABELA: ANALISES_CREDITO
-- ETAPA: ANÁLISE EXPLORATÓRIA
-- =====================================================

-- Verificando a estrutura da tabela

DESCRIBE nexo_raw.analises_credito;

-- Verificando a quantidade de registros

SELECT COUNT(*) AS total_registros
FROM nexo_raw.analises_credito;

-- Visualizando os primeiros registros

SELECT *
FROM nexo_raw.analises_credito
LIMIT 5;

-- Identificando duplicidades na chave

SELECT
    COUNT(*) AS total_registros,

    COUNT(DISTINCT analise_id)
        AS analises_unicas,

    COUNT(*) - COUNT(DISTINCT analise_id)
        AS duplicidades

FROM nexo_raw.analises_credito;



-- =====================================================
-- ETAPA 02: IDENTIFICAÇÃO DE VALORES AUSENTES
-- =====================================================

SELECT
    COUNT(*) AS total_registros,

    SUM(NULLIF(TRIM(analise_id), '') IS NULL)
        AS analise_id,

    SUM(NULLIF(TRIM(empresa_id), '') IS NULL)
        AS empresa_id,

    SUM(NULLIF(TRIM(data_analise), '') IS NULL)
        AS data_analise,

    SUM(NULLIF(TRIM(faturamento_analisado), '') IS NULL)
        AS faturamento_analisado,

    SUM(NULLIF(TRIM(endividamento_total), '') IS NULL)
        AS endividamento_total,

    SUM(NULLIF(TRIM(score_credito), '') IS NULL)
        AS score_credito,

    SUM(NULLIF(TRIM(risco_credito), '') IS NULL)
        AS risco_credito,

    SUM(NULLIF(TRIM(limite_solicitado), '') IS NULL)
        AS limite_solicitado,

    SUM(NULLIF(TRIM(limite_aprovado), '') IS NULL)
        AS limite_aprovado,

    SUM(NULLIF(TRIM(status_analise), '') IS NULL)
        AS status_analise,

    SUM(NULLIF(TRIM(motivo_reprovacao), '') IS NULL)
        AS motivo_reprovacao

FROM nexo_raw.analises_credito\G


-- =====================================================
-- ETAPA 03: VALIDAÇÃO DA INTEGRIDADE REFERENCIAL
-- =====================================================

SELECT
    COUNT(*) AS total_analises,

    COUNT(DISTINCT UPPER(TRIM(a.empresa_id)))
        AS empresas_analisadas,

    COUNT(e.empresa_id)
        AS analises_com_empresa,

    SUM(e.empresa_id IS NULL)
        AS analises_sem_empresa

FROM nexo_raw.analises_credito AS a

LEFT JOIN nexo_staging.empresas AS e
    ON UPPER(TRIM(a.empresa_id)) = e.empresa_id;

    -- =====================================================
-- ETAPA 04: INVESTIGAÇÃO DOS REGISTROS ÓRFÃOS
-- =====================================================

SELECT
    a.empresa_id,

    COUNT(*) AS quantidade_analises,

    GROUP_CONCAT(
        a.analise_id
        ORDER BY a.analise_id
        SEPARATOR ', '
    ) AS analises_afetadas

FROM nexo_raw.analises_credito AS a

LEFT JOIN nexo_staging.empresas AS e
    ON UPPER(TRIM(a.empresa_id)) = e.empresa_id

WHERE e.empresa_id IS NULL

GROUP BY a.empresa_id

ORDER BY quantidade_analises DESC;


-- Verificando a origem da inconsistência

SELECT DISTINCT
    a.empresa_id,

    CASE

        WHEN EXISTS (
            SELECT 1
            FROM nexo_raw.empresas AS r
            WHERE UPPER(TRIM(r.empresa_id)) =
                  UPPER(TRIM(a.empresa_id))
        )
        THEN 'EXISTE NA RAW'

        ELSE 'NAO EXISTE NA RAW'

    END AS diagnostico

FROM nexo_raw.analises_credito AS a

LEFT JOIN nexo_staging.empresas AS e
    ON UPPER(TRIM(a.empresa_id)) = e.empresa_id

WHERE e.empresa_id IS NULL

ORDER BY a.empresa_id;


-- =====================================================
-- ETAPA 05: VALIDAÇÃO DOS MOTIVOS DE REPROVAÇÃO
-- =====================================================

SELECT
    UPPER(TRIM(status_analise)) AS status_analise,

    COUNT(*) AS total_analises,

    SUM(
        NULLIF(TRIM(motivo_reprovacao), '') IS NULL
    ) AS motivos_ausentes,

    SUM(
        NULLIF(TRIM(motivo_reprovacao), '') IS NOT NULL
    ) AS motivos_informados

FROM nexo_raw.analises_credito

GROUP BY UPPER(TRIM(status_analise))

ORDER BY total_analises DESC;



SELECT *
FROM nexo_raw.analises_credito

WHERE NULLIF(TRIM(limite_aprovado), '') IS NULL\G


-- =====================================================
-- ETAPA 06: IDENTIFICAÇÃO DE ESPAÇOS EM BRANCO
-- =====================================================

SELECT
    COUNT(*) AS total_registros,

    SUM(analise_id REGEXP
        '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS analise_id,

    SUM(empresa_id REGEXP
        '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS empresa_id,

    SUM(risco_credito REGEXP
        '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS risco_credito,

    SUM(status_analise REGEXP
        '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS status_analise,

    SUM(motivo_reprovacao REGEXP
        '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS motivo_reprovacao

FROM nexo_raw.analises_credito\G

SELECT
    risco_credito,
    COUNT(*) AS quantidade
FROM nexo_raw.analises_credito
GROUP BY risco_credito
ORDER BY quantidade DESC;

SELECT
    status_analise,
    COUNT(*) AS quantidade
FROM nexo_raw.analises_credito
GROUP BY status_analise
ORDER BY quantidade DESC;

SELECT
    motivo_reprovacao,
    COUNT(*) AS quantidade
FROM nexo_raw.analises_credito
GROUP BY motivo_reprovacao
ORDER BY quantidade DESC;


-- =====================================================
-- ETAPA 07: PADRONIZAÇÃO TEXTUAL
-- =====================================================

SELECT
    analise_id,

    risco_credito AS risco_original,

    UPPER(TRIM(REGEXP_REPLACE(
        risco_credito, '[[:space:]]+', ' '
    ))) AS risco_tratado,

    status_analise AS status_original,

    UPPER(TRIM(REGEXP_REPLACE(
        status_analise, '[[:space:]]+', ' '
    ))) AS status_tratado,

    motivo_reprovacao AS motivo_original,

    NULLIF(
        UPPER(TRIM(REGEXP_REPLACE(
            motivo_reprovacao, '[[:space:]]+', ' '
        ))), ''
    ) AS motivo_tratado

FROM nexo_raw.analises_credito

LIMIT 20;

-- Validando as categorias de risco

SELECT
    UPPER(TRIM(REGEXP_REPLACE(
        risco_credito, '[[:space:]]+', ' '
    ))) AS risco_padronizado,

    COUNT(*) AS quantidade,

    ROUND(
        COUNT(*) * 100.0 /
        (SELECT COUNT(*) FROM nexo_raw.analises_credito),
        2
    ) AS percentual

FROM nexo_raw.analises_credito

GROUP BY risco_padronizado

ORDER BY quantidade DESC;


-- Validando as categorias de status

SELECT
    UPPER(TRIM(REGEXP_REPLACE(
        status_analise, '[[:space:]]+', ' '
    ))) AS status_padronizado,

    COUNT(*) AS quantidade

FROM nexo_raw.analises_credito

GROUP BY status_padronizado

ORDER BY quantidade DESC;


-- Validando os motivos de reprovação

SELECT
    NULLIF(
        UPPER(TRIM(REGEXP_REPLACE(
            motivo_reprovacao, '[[:space:]]+', ' '
        ))), ''
    ) AS motivo_padronizado,

    COUNT(*) AS quantidade

FROM nexo_raw.analises_credito

GROUP BY motivo_padronizado

ORDER BY quantidade DESC;


-- Padronizando os identificadores

SELECT
    analise_id AS analise_original,

    UPPER(TRIM(analise_id))
        AS analise_tratada,

    empresa_id AS empresa_original,

    UPPER(TRIM(empresa_id))
        AS empresa_tratada

FROM nexo_raw.analises_credito

LIMIT 20;


-- =====================================================
-- ETAPA 08: IDENTIFICAÇÃO DOS FORMATOS DE DATAS
-- =====================================================

SELECT
    CASE

        WHEN NULLIF(TRIM(data_analise), '') IS NULL
            THEN 'Data ausente'

        WHEN TRIM(data_analise) REGEXP
            '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
            THEN 'YYYY-MM-DD'

        WHEN TRIM(data_analise) REGEXP
            '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
            THEN 'DD/MM/YYYY'

        WHEN TRIM(data_analise) REGEXP
            '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
            THEN 'DD-MM-YY'

        ELSE 'Formato desconhecido'

    END AS formato_data,

    COUNT(*) AS quantidade

FROM nexo_raw.analises_credito

GROUP BY formato_data

ORDER BY quantidade DESC;

-- Visualizando as datas originais e tratadas

SELECT
    analise_id,

    data_analise AS data_original,

    CASE

        WHEN TRIM(data_analise) REGEXP
            '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
            THEN STR_TO_DATE(
                TRIM(data_analise), '%Y-%m-%d'
            )

        WHEN TRIM(data_analise) REGEXP
            '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
            THEN STR_TO_DATE(
                TRIM(data_analise), '%d/%m/%Y'
            )

        WHEN TRIM(data_analise) REGEXP
            '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
            THEN STR_TO_DATE(
                TRIM(data_analise), '%d-%m-%y'
            )

        ELSE NULL

    END AS data_tratada

FROM nexo_raw.analises_credito

LIMIT 20;


-- =====================================================
-- ETAPA 09: VALIDAÇÃO DAS DATAS CONVERTIDAS
-- =====================================================

WITH datas_tratadas AS (

    SELECT
        analise_id,

        CASE

            WHEN TRIM(data_analise) REGEXP
                '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(
                    TRIM(data_analise), '%Y-%m-%d'
                )

            WHEN TRIM(data_analise) REGEXP
                '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
                THEN STR_TO_DATE(
                    TRIM(data_analise), '%d/%m/%Y'
                )

            WHEN TRIM(data_analise) REGEXP
                '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(
                    TRIM(data_analise), '%d-%m-%y'
                )

            ELSE NULL

        END AS data_tratada

    FROM nexo_raw.analises_credito
)

SELECT
    COUNT(*) AS total_registros,

    COUNT(data_tratada)
        AS datas_convertidas,

    SUM(data_tratada IS NULL)
        AS datas_nulas,

    SUM(data_tratada > CURRENT_DATE())
        AS datas_futuras,

    MIN(data_tratada)
        AS data_mais_antiga,

    MAX(data_tratada)
        AS data_mais_recente

FROM datas_tratadas\G

-- =====================================================
-- ETAPA 10: VALIDAÇÃO DA COERÊNCIA CRONOLÓGICA
-- =====================================================

WITH datas_tratadas AS (

    SELECT
        analise_id,
        UPPER(TRIM(empresa_id)) AS empresa_id,

        CASE

            WHEN TRIM(data_analise) REGEXP
                '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(
                    TRIM(data_analise), '%Y-%m-%d'
                )

            WHEN TRIM(data_analise) REGEXP
                '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
                THEN STR_TO_DATE(
                    TRIM(data_analise), '%d/%m/%Y'
                )

            WHEN TRIM(data_analise) REGEXP
                '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(
                    TRIM(data_analise), '%d-%m-%y'
                )

            ELSE NULL

        END AS data_analise

    FROM nexo_raw.analises_credito
)

SELECT
    a.analise_id,
    a.empresa_id,
    e.razao_social,
    e.data_abertura,
    a.data_analise

FROM datas_tratadas AS a

INNER JOIN nexo_staging.empresas AS e
    ON a.empresa_id = e.empresa_id

WHERE a.data_analise < e.data_abertura;


-- =====================================================
-- ETAPA 11: IDENTIFICAÇÃO DOS FORMATOS MONETÁRIOS
-- =====================================================

WITH valores_monetarios AS (

    SELECT
        'faturamento_analisado' AS coluna,
        faturamento_analisado AS valor
    FROM nexo_raw.analises_credito

    UNION ALL

    SELECT
        'endividamento_total',
        endividamento_total
    FROM nexo_raw.analises_credito

    UNION ALL

    SELECT
        'limite_solicitado',
        limite_solicitado
    FROM nexo_raw.analises_credito

    UNION ALL

    SELECT
        'limite_aprovado',
        limite_aprovado
    FROM nexo_raw.analises_credito
)

SELECT
    coluna,

    CASE

        WHEN NULLIF(TRIM(valor), '') IS NULL
            THEN 'Não informado'

        WHEN TRIM(valor) REGEXP
            '^-?[0-9]+$'
            THEN 'Número inteiro'

        WHEN TRIM(valor) REGEXP
            '^-?[0-9]+[.][0-9]{1,2}$'
            THEN 'Decimal com ponto'

        WHEN TRIM(valor) REGEXP
            '^-?[0-9]+,[0-9]{1,2}$'
            THEN 'Decimal com vírgula'

        WHEN TRIM(valor) REGEXP
            '^-?[0-9]{1,3}([.][0-9]{3})+,[0-9]{2}$'
            THEN 'Formato brasileiro'

        WHEN TRIM(valor) REGEXP
            '^R[$][[:space:]]*-?[0-9]{1,3}([.][0-9]{3})+,[0-9]{2}$'
            THEN 'Formato brasileiro com R$'

        ELSE 'Formato desconhecido'

    END AS formato,

    COUNT(*) AS quantidade

FROM valores_monetarios

GROUP BY coluna, formato

ORDER BY coluna, quantidade DESC;


-- =====================================================
-- ETAPA 12: INVESTIGAÇÃO DOS FORMATOS DESCONHECIDOS
-- =====================================================

SELECT
    analise_id,
    empresa_id,
    limite_solicitado,
    limite_aprovado,
    status_analise,

    CHAR_LENGTH(limite_aprovado)
        AS quantidade_caracteres,

    HEX(limite_aprovado)
        AS representacao_hexadecimal

FROM nexo_raw.analises_credito

WHERE NULLIF(TRIM(limite_aprovado), '') IS NOT NULL

    AND TRIM(limite_aprovado) NOT REGEXP
        '^-?[0-9]+$'

    AND TRIM(limite_aprovado) NOT REGEXP
        '^-?[0-9]+[.][0-9]{1,2}$'

    AND TRIM(limite_aprovado) NOT REGEXP
        '^-?[0-9]+,[0-9]{1,2}$'

    AND TRIM(limite_aprovado) NOT REGEXP
        '^-?[0-9]{1,3}([.][0-9]{3})+,[0-9]{2}$'

    AND TRIM(limite_aprovado) NOT REGEXP
        '^R[$][[:space:]]*-?[0-9]{1,3}([.][0-9]{3})+,[0-9]{2}$';


-- =====================================================
-- ETAPA 13: TRATAMENTO DOS VALORES MONETÁRIOS
-- =====================================================

WITH valores_monetarios AS (

    SELECT
        analise_id,
        'faturamento_analisado' AS coluna,
        faturamento_analisado AS valor_original
    FROM nexo_raw.analises_credito

    UNION ALL

    SELECT
        analise_id,
        'endividamento_total',
        endividamento_total
    FROM nexo_raw.analises_credito

    UNION ALL

    SELECT
        analise_id,
        'limite_solicitado',
        limite_solicitado
    FROM nexo_raw.analises_credito

    UNION ALL

    SELECT
        analise_id,
        'limite_aprovado',
        limite_aprovado
    FROM nexo_raw.analises_credito
),

valores_tratados AS (

    SELECT
        analise_id,
        coluna,
        valor_original,

        CASE

            -- Valores ausentes
            WHEN NULLIF(TRIM(valor_original), '') IS NULL
                THEN NULL

            -- Inteiros ou decimais com ponto
            WHEN TRIM(valor_original) REGEXP
                '^-?[0-9]+([.][0-9]{1,2})?$'
                THEN CAST(
                    TRIM(valor_original)
                    AS DECIMAL(18,2)
                )

            -- Decimal com vírgula
            WHEN TRIM(valor_original) REGEXP
                '^-?[0-9]+,[0-9]{1,2}$'
                THEN CAST(
                    REPLACE(valor_original, ',', '.')
                    AS DECIMAL(18,2)
                )

            -- Formato brasileiro
            WHEN TRIM(valor_original) REGEXP
                '^-?[0-9]{1,3}([.][0-9]{3})+,[0-9]{2}$'
                THEN CAST(
                    REPLACE(
                        REPLACE(valor_original, '.', ''),
                        ',', '.'
                    ) AS DECIMAL(18,2)
                )

            -- Formato brasileiro com R$
            WHEN TRIM(valor_original) REGEXP
                '^R[$][[:space:]]*-?([0-9]+|[0-9]{1,3}([.][0-9]{3})+),[0-9]{2}$'
                THEN CAST(
                    REPLACE(
                        REPLACE(
                            TRIM(
                                REPLACE(valor_original, 'R$', '')
                            ),
                            '.', ''
                        ),
                        ',', '.'
                    ) AS DECIMAL(18,2)
                )

            ELSE NULL

        END AS valor_tratado

    FROM valores_monetarios
)

SELECT
    coluna,

    COUNT(*) AS total_registros,

    COUNT(valor_tratado)
        AS valores_convertidos,

    SUM(
        NULLIF(TRIM(valor_original), '') IS NULL
    ) AS valores_ausentes,

    SUM(
        NULLIF(TRIM(valor_original), '') IS NOT NULL
        AND valor_tratado IS NULL
    ) AS falhas_conversao,

    SUM(valor_tratado < 0)
        AS valores_negativos,

    SUM(valor_tratado = 0)
        AS valores_zerados,

    MIN(valor_tratado)
        AS valor_minimo,

    MAX(valor_tratado)
        AS valor_maximo,

    ROUND(AVG(valor_tratado), 2)
        AS valor_medio,

    SUM(valor_tratado)
        AS valor_total

FROM valores_tratados

GROUP BY coluna

ORDER BY coluna\G


-- =====================================================
-- ETAPA 15: VALIDAÇÃO DA COERÊNCIA FINANCEIRA
-- =====================================================

WITH limites_originais AS (

    SELECT
        analise_id,
        empresa_id,

        UPPER(TRIM(REGEXP_REPLACE(
            status_analise, '[[:space:]]+', ' '
        ))) AS status_analise,

        TRIM(REPLACE(limite_solicitado, 'R$', ''))
            AS solicitado,

        TRIM(REPLACE(limite_aprovado, 'R$', ''))
            AS aprovado

    FROM nexo_raw.analises_credito
),

limites_tratados AS (

    SELECT
        analise_id,
        empresa_id,
        status_analise,

        CAST(
            CASE

                WHEN NULLIF(solicitado, '') IS NULL
                    THEN NULL

                WHEN solicitado LIKE '%,%'
                    THEN REPLACE(
                        REPLACE(solicitado, '.', ''),
                        ',', '.'
                    )

                ELSE solicitado

            END AS DECIMAL(18,2)
        ) AS limite_solicitado,

        CAST(
            CASE

                WHEN NULLIF(aprovado, '') IS NULL
                    THEN NULL

                WHEN aprovado LIKE '%,%'
                    THEN REPLACE(
                        REPLACE(aprovado, '.', ''),
                        ',', '.'
                    )

                ELSE aprovado

            END AS DECIMAL(18,2)
        ) AS limite_aprovado

    FROM limites_originais
)

SELECT
    COUNT(*) AS total_analises,

    SUM(limite_aprovado > limite_solicitado)
        AS aprovado_maior_solicitado,

    SUM(
        status_analise = 'REPROVADA'
        AND limite_aprovado > 0
    ) AS reprovadas_com_limite,

    SUM(
        status_analise = 'APROVADA'
        AND limite_aprovado = 0
    ) AS aprovadas_com_limite_zero,

    SUM(
        status_analise = 'APROVADA'
        AND limite_aprovado IS NULL
    ) AS aprovadas_sem_limite,

    SUM(
        status_analise = 'REPROVADA'
        AND limite_aprovado IS NULL
    ) AS reprovadas_sem_limite,

    SUM(
        status_analise = 'EM ANÁLISE'
        AND limite_aprovado IS NOT NULL
    ) AS pendentes_com_limite,

    SUM(limite_solicitado <= 0)
        AS solicitacoes_invalidas

FROM limites_tratados\G


-- =====================================================
-- ETAPA 16: INVESTIGAÇÃO DAS INCONSISTÊNCIAS FINANCEIRAS
-- =====================================================

WITH limites_originais AS (

    SELECT
        analise_id,
        UPPER(TRIM(empresa_id)) AS empresa_id,
        score_credito,

        UPPER(TRIM(REGEXP_REPLACE(
            risco_credito, '[[:space:]]+', ' '
        ))) AS risco_credito,

        UPPER(TRIM(REGEXP_REPLACE(
            status_analise, '[[:space:]]+', ' '
        ))) AS status_analise,

        NULLIF(
            UPPER(TRIM(REGEXP_REPLACE(
                motivo_reprovacao, '[[:space:]]+', ' '
            ))), ''
        ) AS motivo_reprovacao,

        TRIM(REPLACE(limite_solicitado, 'R$', ''))
            AS solicitado,

        TRIM(REPLACE(limite_aprovado, 'R$', ''))
            AS aprovado

    FROM nexo_raw.analises_credito
),

limites_tratados AS (

    SELECT
        analise_id,
        empresa_id,
        score_credito,
        risco_credito,
        status_analise,
        motivo_reprovacao,

        CAST(
            CASE
                WHEN NULLIF(solicitado, '') IS NULL
                    THEN NULL

                WHEN solicitado LIKE '%,%'
                    THEN REPLACE(
                        REPLACE(solicitado, '.', ''),
                        ',', '.'
                    )

                ELSE solicitado

            END AS DECIMAL(18,2)
        ) AS limite_solicitado,

        CAST(
            CASE
                WHEN NULLIF(aprovado, '') IS NULL
                    THEN NULL

                WHEN aprovado LIKE '%,%'
                    THEN REPLACE(
                        REPLACE(aprovado, '.', ''),
                        ',', '.'
                    )

                ELSE aprovado

            END AS DECIMAL(18,2)
        ) AS limite_aprovado

    FROM limites_originais
),

inconsistencias AS (

    SELECT
        *,

        CASE
            WHEN status_analise = 'REPROVADA'
                AND limite_aprovado > 0
                THEN 'REPROVADA COM LIMITE POSITIVO'

            WHEN status_analise = 'APROVADA'
                AND limite_aprovado = 0
                THEN 'APROVADA COM LIMITE ZERO'

            ELSE 'CONSISTENTE'

        END AS diagnostico

    FROM limites_tratados
)

SELECT
    i.diagnostico,

    COUNT(*) AS total_inconsistencias,

    COUNT(e.empresa_id)
        AS empresas_encontradas,

    SUM(e.empresa_id IS NULL)
        AS registros_orfaos

FROM inconsistencias AS i

LEFT JOIN nexo_staging.empresas AS e
    ON i.empresa_id = e.empresa_id

WHERE i.diagnostico <> 'CONSISTENTE'

GROUP BY i.diagnostico;

-- =====================================================
-- ETAPA 17: IDENTIFICAÇÃO DOS FORMATOS DO SCORE
-- =====================================================

SELECT
    CASE

        WHEN NULLIF(TRIM(score_credito), '') IS NULL
            THEN 'Não informado'

        WHEN TRIM(score_credito) REGEXP '^[0-9]+$'
            THEN 'Número inteiro'

        WHEN TRIM(score_credito) REGEXP '^-[0-9]+$'
            THEN 'Número negativo'

        ELSE 'Formato desconhecido'

    END AS formato_score,

    COUNT(*) AS quantidade

FROM nexo_raw.analises_credito

GROUP BY formato_score

ORDER BY quantidade DESC;


-- =====================================================
-- ETAPA 18: VALIDAÇÃO DO SCORE DE CRÉDITO
-- =====================================================

WITH scores_tratados AS (

    SELECT
        analise_id,
        empresa_id,
        score_credito AS score_original,

        CASE

            WHEN TRIM(score_credito) REGEXP '^-?[0-9]+$'
                THEN CAST(
                    TRIM(score_credito) AS SIGNED
                )

            ELSE NULL

        END AS score_tratado

    FROM nexo_raw.analises_credito
)

SELECT
    COUNT(*) AS total_registros,

    COUNT(score_tratado)
        AS scores_convertidos,

    SUM(score_tratado IS NULL)
        AS scores_nulos,

    SUM(score_tratado < 0)
        AS scores_negativos,

    SUM(score_tratado = 0)
        AS scores_zerados,

    SUM(score_tratado > 1000)
        AS scores_acima_limite,

    SUM(score_tratado BETWEEN 0 AND 1000)
        AS scores_validos,

    MIN(score_tratado)
        AS score_minimo,

    MAX(score_tratado)
        AS score_maximo,

    ROUND(AVG(score_tratado), 2)
        AS score_medio

FROM scores_tratados\G

-- =====================================================
-- ETAPA 19: VALIDAÇÃO DOS IDENTIFICADORES
-- =====================================================

SELECT
    COUNT(*) AS total_registros,

    COUNT(DISTINCT UPPER(TRIM(analise_id)))
        AS analises_unicas,

    COUNT(DISTINCT UPPER(TRIM(empresa_id)))
        AS empresas_distintas,

    SUM(
        UPPER(TRIM(analise_id))
        NOT REGEXP '^ANA[0-9]{4}$'
    ) AS analise_id_invalido,

    SUM(
        UPPER(TRIM(empresa_id))
        NOT REGEXP '^EMP[0-9]{4}$'
    ) AS empresa_id_invalido,

    MIN(CHAR_LENGTH(TRIM(analise_id)))
        AS tamanho_minimo_analise_id,

    MAX(CHAR_LENGTH(TRIM(analise_id)))
        AS tamanho_maximo_analise_id,

    MIN(CHAR_LENGTH(TRIM(empresa_id)))
        AS tamanho_minimo_empresa_id,

    MAX(CHAR_LENGTH(TRIM(empresa_id)))
        AS tamanho_maximo_empresa_id

FROM nexo_raw.analises_credito\G