-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: METAS_MENSAIS
-- TRANSFORMACAO E ESTRUTURA FISICA
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- 01. VIEW DEFINITIVA

CREATE OR REPLACE VIEW
    nexo_staging.vw_metas_mensais_final AS

WITH base AS (

    SELECT

        *,

        COUNT(*) OVER (
            PARTITION BY meta_id
        ) AS quantidade_registros_id,

        COUNT(*) OVER (
            PARTITION BY
                mes_referencia,
                indicador
        ) AS quantidade_metas_indicador_mes,

        CASE

            WHEN indicador =
                'INADIMPLÊNCIA DE PARCELAS (VALOR)'

            THEN 'MENOR_MELHOR'

            WHEN indicador IN (

                'OPERAÇÕES LIBERADAS',

                'RECEITA FINANCEIRA LÍQUIDA',

                'TAXA DE APROVAÇÃO',

                'VOLUME LIBERADO'

            )

            THEN 'MAIOR_MELHOR'

        END AS direcao_indicador,

        CASE

            WHEN indicador IN (

                'INADIMPLÊNCIA DE PARCELAS (VALOR)',

                'TAXA DE APROVAÇÃO'

            )

            THEN '%'

            WHEN indicador = 'OPERAÇÕES LIBERADAS'

            THEN 'QTD'

            WHEN indicador IN (

                'RECEITA FINANCEIRA LÍQUIDA',

                'VOLUME LIBERADO'

            )

            THEN 'BRL'

        END AS unidade_esperada,

        CASE

            WHEN unidade_medida IN ('%', 'QTD')

                AND (

                    INSTR(meta_valor_original, 'R$') > 0

                    OR INSTR(
                        resultado_valor_original, 'R$'
                    ) > 0

                )

            THEN 1

            ELSE 0

        END AS formato_monetario_incompativel,

        CASE

            WHEN unidade_medida = 'QTD'

                AND meta_valor <> FLOOR(meta_valor)

            THEN 1

            ELSE 0

        END AS meta_quantitativa_fracionada

    FROM nexo_staging.vw_metas_mensais_tratados

),

qualidade AS (

    SELECT

        *,

        NULLIF(

            CONCAT_WS(
                ' | ',

                CASE

                    WHEN meta_id IS NULL
                        OR CHAR_LENGTH(meta_id) <> 6

                    THEN 'IDENTIFICADOR INVALIDO'

                END,

                CASE

                    WHEN quantidade_registros_id > 1

                    THEN 'IDENTIFICADOR DUPLICADO'

                END,

                CASE

                    WHEN quantidade_metas_indicador_mes > 1

                    THEN 'META MENSAL DUPLICADA'

                END,

                CASE

                    WHEN mes_referencia IS NULL

                        OR DAY(mes_referencia) <> 1

                    THEN 'MES REFERENCIA INVALIDO'

                END,

                CASE

                    WHEN indicador IS NULL

                        OR direcao_indicador IS NULL

                    THEN 'INDICADOR INVALIDO'

                END,

                CASE

                    WHEN unidade_medida IS NULL

                        OR unidade_esperada IS NULL

                        OR unidade_medida <> unidade_esperada

                    THEN 'UNIDADE INCOMPATIVEL'

                END,

                CASE

                    WHEN meta_valor IS NULL

                    THEN 'META AUSENTE OU INVALIDA'

                    WHEN meta_valor < 0

                    THEN 'META NEGATIVA'

                END,

                CASE

                    WHEN resultado_valor IS NULL

                    THEN 'RESULTADO AUSENTE OU INVALIDO'

                    WHEN resultado_valor < 0

                    THEN 'RESULTADO NEGATIVO'

                END,

                CASE

                    WHEN unidade_medida = '%'

                        AND (

                            meta_valor > 100

                            OR resultado_valor > 100

                        )

                    THEN 'PERCENTUAL FORA DO INTERVALO'

                END,

                CASE

                    WHEN unidade_medida = 'QTD'

                        AND resultado_valor <>
                            FLOOR(resultado_valor)

                    THEN 'RESULTADO QUANTITATIVO FRACIONADO'

                END

            ),

            ''

        ) AS diagnostico_qualidade

    FROM base

),

desempenho AS (

    SELECT

        *,

        resultado_valor - meta_valor
            AS variacao_absoluta,

        ROUND(

            (
                resultado_valor - meta_valor
            ) / NULLIF(meta_valor, 0) * 100,

            4

        ) AS variacao_percentual,

        CASE

            WHEN diagnostico_qualidade IS NOT NULL

            THEN NULL

            WHEN direcao_indicador = 'MAIOR_MELHOR'

            THEN resultado_valor - meta_valor

            WHEN direcao_indicador = 'MENOR_MELHOR'

            THEN meta_valor - resultado_valor

        END AS desvio_favoravel,

        CASE

            WHEN diagnostico_qualidade IS NOT NULL

            THEN NULL

            WHEN direcao_indicador = 'MAIOR_MELHOR'

            THEN ROUND(

                resultado_valor /
                    NULLIF(meta_valor, 0) * 100,

                4

            )

            WHEN direcao_indicador = 'MENOR_MELHOR'

            THEN ROUND(

                meta_valor /
                    NULLIF(resultado_valor, 0) * 100,

                4

            )

        END AS percentual_atingimento,

        CASE

            WHEN diagnostico_qualidade IS NOT NULL

            THEN 'NAO AVALIADA'

            WHEN resultado_valor = meta_valor

            THEN 'META ATINGIDA'

            WHEN direcao_indicador = 'MAIOR_MELHOR'

                AND resultado_valor > meta_valor

            THEN 'META SUPERADA'

            WHEN direcao_indicador = 'MENOR_MELHOR'

                AND resultado_valor < meta_valor

            THEN 'META SUPERADA'

            ELSE 'META NAO ATINGIDA'

        END AS classificacao_desempenho

    FROM qualidade

)

SELECT

    *,

    CASE

        WHEN diagnostico_qualidade IS NOT NULL

        THEN NULL

        WHEN classificacao_desempenho IN (

            'META ATINGIDA',

            'META SUPERADA'

        )

        THEN 1

        ELSE 0

    END AS meta_alcancada,

    NULLIF(

        CONCAT_WS(
            ' | ',

            CASE

                WHEN formato_monetario_incompativel = 1

                THEN 'PREFIXO MONETARIO INCOMPATIVEL'

            END,

            CASE

                WHEN meta_quantitativa_fracionada = 1

                THEN 'META QUANTITATIVA FRACIONADA'

            END,

            CASE

                WHEN meta_valor = 0

                THEN 'META ZERADA'

            END,

            CASE

                WHEN direcao_indicador = 'MENOR_MELHOR'

                    AND resultado_valor = 0

                THEN 'ATINGIMENTO SEM RAZAO FINITA'

            END

        ),

        ''

    ) AS alertas_qualidade,

    CASE

        WHEN diagnostico_qualidade IS NULL

        THEN 'STAGING'

        ELSE 'QUARANTINE'

    END AS destino

FROM desempenho;


-- 02. ESTRUTURA FISICA STAGING

CREATE TABLE IF NOT EXISTS
    nexo_staging.metas_mensais (

    meta_id CHAR(6) NOT NULL,

    mes_referencia_original TEXT NOT NULL,

    mes_referencia DATE NOT NULL,

    indicador VARCHAR(100) NOT NULL,

    meta_valor_original TEXT NOT NULL,

    resultado_valor_original TEXT NOT NULL,

    meta_valor DECIMAL(18,2) NOT NULL,

    resultado_valor DECIMAL(18,2) NOT NULL,

    unidade_medida VARCHAR(10) NOT NULL,

    quantidade_registros_id
        BIGINT UNSIGNED NOT NULL,

    quantidade_metas_indicador_mes
        BIGINT UNSIGNED NOT NULL,

    direcao_indicador VARCHAR(20) NOT NULL,

    unidade_esperada VARCHAR(10) NOT NULL,

    formato_monetario_incompativel
        BOOLEAN NOT NULL,

    meta_quantitativa_fracionada
        BOOLEAN NOT NULL,

    variacao_absoluta DECIMAL(20,2) NOT NULL,

    variacao_percentual DECIMAL(26,4),

    desvio_favoravel DECIMAL(20,2) NOT NULL,

    percentual_atingimento DECIMAL(26,4),

    classificacao_desempenho
        VARCHAR(30) NOT NULL,

    meta_alcancada BOOLEAN NOT NULL,

    alertas_qualidade VARCHAR(500),

    PRIMARY KEY (meta_id),

    CONSTRAINT uk_metas_indicador_mes

        UNIQUE (
            mes_referencia,
            indicador
        ),

    CONSTRAINT ck_metas_mes

        CHECK (
            DAY(mes_referencia) = 1
        ),

    CONSTRAINT ck_metas_valores

        CHECK (

            meta_valor >= 0

            AND resultado_valor >= 0

        ),

    CONSTRAINT ck_metas_unidade

        CHECK (

            unidade_medida = unidade_esperada

            AND (

                (
                    indicador IN (

                        'INADIMPLÊNCIA DE PARCELAS (VALOR)',

                        'TAXA DE APROVAÇÃO'

                    )

                    AND unidade_medida = '%'
                )

                OR

                (
                    indicador = 'OPERAÇÕES LIBERADAS'

                    AND unidade_medida = 'QTD'
                )

                OR

                (
                    indicador IN (

                        'RECEITA FINANCEIRA LÍQUIDA',

                        'VOLUME LIBERADO'

                    )

                    AND unidade_medida = 'BRL'
                )

            )

        ),

    CONSTRAINT ck_metas_percentuais

        CHECK (

            unidade_medida <> '%'

            OR (

                meta_valor BETWEEN 0 AND 100

                AND resultado_valor BETWEEN 0 AND 100

            )

        ),

    CONSTRAINT ck_metas_quantidade

        CHECK (

            unidade_medida <> 'QTD'

            OR resultado_valor = FLOOR(resultado_valor)

        ),

    CONSTRAINT ck_metas_unicidade

        CHECK (

            quantidade_registros_id = 1

            AND quantidade_metas_indicador_mes = 1

        ),

    CONSTRAINT ck_metas_direcao

        CHECK (

            (

                indicador =
                    'INADIMPLÊNCIA DE PARCELAS (VALOR)'

                AND direcao_indicador = 'MENOR_MELHOR'

            )

            OR

            (

                indicador IN (

                    'OPERAÇÕES LIBERADAS',

                    'RECEITA FINANCEIRA LÍQUIDA',

                    'TAXA DE APROVAÇÃO',

                    'VOLUME LIBERADO'

                )

                AND direcao_indicador = 'MAIOR_MELHOR'

            )

        ),

    CONSTRAINT ck_metas_variacao

        CHECK (

            variacao_absoluta =
                resultado_valor - meta_valor

            AND desvio_favoravel =

                CASE

                    WHEN direcao_indicador = 'MAIOR_MELHOR'

                    THEN resultado_valor - meta_valor

                    ELSE meta_valor - resultado_valor

                END

        ),

    CONSTRAINT ck_metas_desempenho

        CHECK (

            (

                desvio_favoravel = 0

                AND classificacao_desempenho =
                    'META ATINGIDA'

                AND meta_alcancada = 1

            )

            OR

            (

                desvio_favoravel > 0

                AND classificacao_desempenho =
                    'META SUPERADA'

                AND meta_alcancada = 1

            )

            OR

            (

                desvio_favoravel < 0

                AND classificacao_desempenho =
                    'META NAO ATINGIDA'

                AND meta_alcancada = 0

            )

        ),

    CONSTRAINT ck_metas_flags

        CHECK (

            formato_monetario_incompativel IN (0, 1)

            AND meta_quantitativa_fracionada IN (0, 1)

            AND meta_alcancada IN (0, 1)

        )

)

ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;


-- 03. ESTRUTURA FISICA QUARANTINE

CREATE TABLE IF NOT EXISTS
    nexo_quarantine.metas_mensais (

    quarentena_id BIGINT UNSIGNED
        AUTO_INCREMENT PRIMARY KEY,

    meta_id TEXT,

    mes_referencia_original TEXT,

    mes_referencia DATE,

    indicador TEXT,

    meta_valor_original TEXT,

    resultado_valor_original TEXT,

    meta_valor DECIMAL(18,2),

    resultado_valor DECIMAL(18,2),

    unidade_medida TEXT,

    quantidade_registros_id BIGINT UNSIGNED,

    quantidade_metas_indicador_mes BIGINT UNSIGNED,

    direcao_indicador VARCHAR(20),

    unidade_esperada VARCHAR(10),

    formato_monetario_incompativel BOOLEAN,

    meta_quantitativa_fracionada BOOLEAN,

    variacao_absoluta DECIMAL(20,2),

    variacao_percentual DECIMAL(26,4),

    desvio_favoravel DECIMAL(20,2),

    percentual_atingimento DECIMAL(26,4),

    classificacao_desempenho VARCHAR(30),

    meta_alcancada BOOLEAN,

    alertas_qualidade TEXT,

    diagnostico_qualidade TEXT NOT NULL,

    data_quarentena DATETIME
        DEFAULT CURRENT_TIMESTAMP

)

ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;


-- 04. RESUMO CONSOLIDADO

SELECT

    destino,

    COUNT(*) AS quantidade,

    COUNT(DISTINCT indicador)
        AS indicadores_distintos,

    COUNT(DISTINCT mes_referencia)
        AS meses_distintos,

    SUM(meta_alcancada = 1)
        AS metas_alcancadas,

    SUM(meta_alcancada = 0)
        AS metas_nao_alcancadas,

    SUM(formato_monetario_incompativel)
        AS formatos_incompativeis,

    SUM(meta_quantitativa_fracionada)
        AS metas_quantitativas_fracionadas

FROM nexo_staging.vw_metas_mensais_final

GROUP BY destino;


-- 05. DESEMPENHO POR INDICADOR

SELECT

    indicador,

    unidade_medida,

    direcao_indicador,

    COUNT(*) AS quantidade_metas,

    SUM(
        classificacao_desempenho = 'META SUPERADA'
    ) AS metas_superadas,

    SUM(
        classificacao_desempenho = 'META ATINGIDA'
    ) AS metas_atingidas,

    SUM(
        classificacao_desempenho = 'META NAO ATINGIDA'
    ) AS metas_nao_atingidas,

    ROUND(
        AVG(meta_alcancada) * 100, 2
    ) AS percentual_meses_alcancados,

    ROUND(
        AVG(percentual_atingimento), 4
    ) AS media_atingimento_mensal

FROM nexo_staging.vw_metas_mensais_final

WHERE destino = 'STAGING'

GROUP BY

    indicador,

    unidade_medida,

    direcao_indicador;


-- 06. ALERTAS DE QUALIDADE

SELECT

    alertas_qualidade,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_metas_mensais_final

WHERE alertas_qualidade IS NOT NULL

GROUP BY alertas_qualidade;


-- 07. MOTIVOS DA QUARENTENA

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_metas_mensais_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade;


-- FIM DA TRANSFORMACAO