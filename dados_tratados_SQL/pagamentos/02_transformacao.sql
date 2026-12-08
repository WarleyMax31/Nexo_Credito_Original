-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: PAGAMENTOS
-- ETAPA 02: TRANSFORMACAO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE OR REPLACE VIEW
    nexo_staging.vw_pagamentos_tratados AS

SELECT

    nexo_utils.fn_tratar_identificador(
        pagamento_id
    ) AS pagamento_id,

    nexo_utils.fn_tratar_identificador(
        parcela_id
    ) AS parcela_id,

    nexo_utils.fn_tratar_data(
        data_pagamento
    ) AS data_pagamento,

    nexo_utils.fn_tratar_monetario(
        valor_pago
    ) AS valor_pago,

    nexo_utils.fn_tratar_monetario(
        valor_multa
    ) AS valor_multa,

    nexo_utils.fn_tratar_monetario(
        valor_juros_atraso
    ) AS valor_juros_atraso,

    nexo_utils.fn_tratar_monetario(
        desconto_concedido
    ) AS desconto_concedido,

    nexo_utils.fn_tratar_texto(
        forma_pagamento
    ) AS forma_pagamento,

    nexo_utils.fn_tratar_texto(
        status_pagamento
    ) AS status_pagamento

FROM nexo_raw.pagamentos;

-- =====================================================
-- CLASSIFICACAO DAS DUPLICIDADES
-- =====================================================

WITH versoes AS (

    SELECT DISTINCT *

    FROM nexo_staging.vw_pagamentos_tratados

),

contagem AS (

    SELECT
        pagamento_id,
        COUNT(*) AS quantidade_registros

    FROM nexo_staging.vw_pagamentos_tratados

    GROUP BY pagamento_id

    HAVING COUNT(*) > 1

)

SELECT

    c.pagamento_id,

    c.quantidade_registros,

    COUNT(*) AS quantidade_versoes,

    CASE

        WHEN COUNT(*) = 1
            THEN 'DUPLICIDADE_IDENTICA'

        ELSE 'DUPLICIDADE_DIVERGENTE'

    END AS classificacao

FROM contagem AS c

INNER JOIN versoes AS v

    ON c.pagamento_id = v.pagamento_id

GROUP BY
    c.pagamento_id,
    c.quantidade_registros;

-- =====================================================
-- RELACIONAMENTO PAGAMENTOS E PARCELAS
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_pagamentos_relacionados AS

WITH pagamentos AS (

    SELECT

        p.*,

        COUNT(*) OVER (
            PARTITION BY pagamento_id
        ) AS quantidade_versoes_id

    FROM nexo_staging.vw_pagamentos_tratados AS p

)

SELECT

    pg.*,

    p.contrato_id,

    p.data_vencimento,

    p.valor_parcela,

    p.status_parcela,

    p.dias_atraso AS dias_atraso_original,

    p.divergencia_status_atraso,

    DATEDIFF(
        pg.data_pagamento,
        p.data_vencimento
    ) AS diferenca_dias_pagamento,

    CASE

        WHEN p.parcela_id IS NOT NULL
            THEN 'STAGING'

        WHEN EXISTS (

            SELECT 1

            FROM nexo_quarantine.parcelas AS q

            WHERE q.parcela_id = pg.parcela_id

        ) THEN 'QUARANTINE'

        ELSE 'INEXISTENTE'

    END AS origem_parcela

FROM pagamentos AS pg

LEFT JOIN nexo_staging.parcelas AS p

    ON pg.parcela_id = p.parcela_id;

-- =====================================================
-- DIAGNOSTICO DAS DATAS AUSENTES
-- =====================================================

SELECT

    origem_parcela,

    status_pagamento,

    COUNT(*) AS total_registros,

    SUM(data_pagamento IS NULL)
        AS datas_ausentes,

    SUM(
        data_pagamento IS NULL
        AND quantidade_versoes_id > 1
    ) AS ausentes_com_id_duplicado,

    SUM(

        CASE
            WHEN data_pagamento IS NULL
                THEN valor_pago
            ELSE 0
        END

    ) AS valor_sem_data

FROM nexo_staging.vw_pagamentos_relacionados

GROUP BY
    origem_parcela,
    status_pagamento

ORDER BY
    origem_parcela,
    status_pagamento;

-- =====================================================
-- VALIDACAO DA COMPOSICAO DO VALOR PAGO
-- =====================================================

WITH pagamentos AS (

    SELECT

        p.*,

        COUNT(*) OVER (
            PARTITION BY parcela_id
        ) AS pagamentos_por_parcela

    FROM nexo_staging.vw_pagamentos_relacionados AS p

)

SELECT

    COUNT(*) AS registros_analisados,

    SUM(

        ABS(
            valor_pago - valor_parcela
        ) <= 0.01

    ) AS pagamento_igual_parcela,

    SUM(

        ABS(

            valor_pago - (

                valor_parcela
                + valor_multa
                + valor_juros_atraso
                - desconto_concedido

            )

        ) <= 0.01

    ) AS pagamento_com_encargos_liquidos,

    SUM(

        ABS(

            valor_pago - (

                valor_parcela
                + valor_multa
                + valor_juros_atraso
                - desconto_concedido

            )

        ) > 0.01

    ) AS divergencia_composicao

FROM pagamentos

WHERE origem_parcela = 'STAGING'

    AND status_pagamento = 'CONFIRMADO'

    AND status_parcela IN (
        'PAGA',
        'PAGA COM ATRASO'
    )

    AND quantidade_versoes_id = 1

    AND pagamentos_por_parcela = 1

    AND (
        valor_multa > 0
        OR valor_juros_atraso > 0
        OR desconto_concedido > 0
    )\G

-- =====================================================
-- VALIDACAO DOS ALERTAS DE ATRASO
-- =====================================================

WITH pagamentos AS (

    SELECT

        p.*,

        COUNT(*) OVER (
            PARTITION BY parcela_id
        ) AS pagamentos_por_parcela

    FROM nexo_staging.vw_pagamentos_relacionados AS p

)

SELECT

    p.parcela_id,

    p.data_vencimento,

    p.dias_atraso AS atraso_original,

    pg.pagamento_id,

    pg.data_pagamento,

    pg.status_pagamento,

    pg.diferenca_dias_pagamento,

    CASE

        WHEN pg.pagamento_id IS NULL
            THEN 'SEM_PAGAMENTO'

        WHEN pg.quantidade_versoes_id > 1
            THEN 'PAGAMENTO_DUPLICADO'

        WHEN pg.pagamentos_por_parcela > 1
            THEN 'MULTIPLOS_PAGAMENTOS'

        WHEN pg.status_pagamento <> 'CONFIRMADO'
            THEN 'PAGAMENTO_NAO_CONFIRMADO'

        WHEN pg.data_pagamento IS NULL
            THEN 'DATA_AUSENTE'

        WHEN pg.diferenca_dias_pagamento <= 0
            THEN 'EVIDENCIA_PAGAMENTO_SEM_ATRASO'

        WHEN pg.diferenca_dias_pagamento =
            p.dias_atraso
            THEN 'EVIDENCIA_STATUS_INCONSISTENTE'

        ELSE 'DIVERGENCIA_DIAS_ATRASO'

    END AS diagnostico

FROM nexo_staging.parcelas AS p

LEFT JOIN pagamentos AS pg

    ON p.parcela_id = pg.parcela_id

WHERE p.divergencia_status_atraso = 1

ORDER BY p.parcela_id;

-- =====================================================
-- CONSOLIDACAO FINAL DOS PAGAMENTOS
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_pagamentos_final AS

WITH versoes AS (

    SELECT DISTINCT *

    FROM nexo_staging.vw_pagamentos_tratados

),

contagem_versoes AS (

    SELECT

        pagamento_id,

        COUNT(*) AS versoes_distintas

    FROM versoes

    GROUP BY pagamento_id

),

pagamentos_por_parcela AS (

    SELECT

        parcela_id,

        COUNT(DISTINCT pagamento_id)
            AS quantidade_pagamentos

    FROM nexo_staging.vw_pagamentos_tratados

    GROUP BY parcela_id

),

classificacao AS (

    SELECT

        p.*,

        v.versoes_distintas,

        pp.quantidade_pagamentos,

        ROW_NUMBER() OVER (

            PARTITION BY p.pagamento_id

            ORDER BY
                p.parcela_id,
                p.data_pagamento,
                p.valor_pago,
                p.valor_multa,
                p.valor_juros_atraso,
                p.desconto_concedido,
                p.forma_pagamento,
                p.status_pagamento

        ) AS ordem_registro,

        CAST(

            p.valor_parcela
            + p.valor_multa
            + p.valor_juros_atraso
            - p.desconto_concedido

            AS DECIMAL(18,2)

        ) AS valor_integral_esperado

    FROM nexo_staging.vw_pagamentos_relacionados AS p

    LEFT JOIN contagem_versoes AS v

        ON p.pagamento_id = v.pagamento_id

    LEFT JOIN pagamentos_por_parcela AS pp

        ON p.parcela_id = pp.parcela_id

),

qualidade AS (

    SELECT

        c.*,

        CASE

            WHEN versoes_distintas = 1
                AND ordem_registro > 1

            THEN 1

            ELSE 0

        END AS duplicidade_excedente,


        CASE

            WHEN origem_parcela = 'STAGING'

                AND status_pagamento = 'CONFIRMADO'

                AND status_parcela IN (
                    'PAGA',
                    'PAGA COM ATRASO'
                )

                AND quantidade_pagamentos = 1

                AND versoes_distintas = 1

            THEN CAST(

                valor_pago - valor_integral_esperado

                AS DECIMAL(18,2)

            )

            ELSE NULL

        END AS diferenca_financeira

    FROM classificacao AS c

),

diagnostico AS (

    SELECT

        q.*,

        NULLIF(

            CONCAT_WS('; ',

                CASE

                    WHEN duplicidade_excedente = 1

                    THEN 'DUPLICIDADE_IDENTICA_EXCEDENTE'

                END,

                CASE

                    WHEN versoes_distintas > 1

                    THEN 'DUPLICIDADE_DIVERGENTE'

                END,

                CASE

                    WHEN origem_parcela = 'QUARANTINE'

                    THEN 'PARCELA_EM_QUARENTENA'

                END,

                CASE

                    WHEN origem_parcela = 'INEXISTENTE'

                    THEN 'PARCELA_INEXISTENTE'

                END,

                CASE

                    WHEN data_pagamento IS NULL

                    THEN 'DATA_PAGAMENTO_AUSENTE'

                END,

                CASE

                    WHEN pagamento_id IS NULL

                        OR parcela_id IS NULL

                        OR valor_pago IS NULL

                        OR valor_multa IS NULL

                        OR valor_juros_atraso IS NULL

                        OR desconto_concedido IS NULL

                        OR status_pagamento IS NULL

                        OR forma_pagamento IS NULL

                    THEN 'CAMPO_OBRIGATORIO_INVALIDO'

                END,

                CASE

                    WHEN valor_pago <= 0

                        OR valor_multa < 0

                        OR valor_juros_atraso < 0

                        OR desconto_concedido < 0

                    THEN 'VALOR_FINANCEIRO_INVALIDO'

                END,

                CASE

                    WHEN ABS(diferenca_financeira) > 0.01

                    THEN 'DIVERGENCIA_COMPOSICAO_FINANCEIRA'

                END,

                CASE

                    WHEN status_pagamento NOT IN (

                        'CONFIRMADO',
                        'PARCIAL',
                        'ESTORNADO',
                        'PENDENTE'

                    )

                    THEN 'STATUS_INVALIDO'

                END,

                CASE

                    WHEN forma_pagamento NOT IN (

                        'BOLETO',
                        'PIX',
                        'TED',
                        'DÉBITO EM CONTA'

                    )

                    THEN 'FORMA_PAGAMENTO_INVALIDA'

                END

            ),

            ''

        ) AS diagnostico_qualidade

    FROM qualidade AS q

)

SELECT

    d.*,

    CASE

        WHEN diagnostico_qualidade IS NULL

        THEN 'STAGING'

        ELSE 'QUARANTINE'

    END AS destino,


    CASE

        WHEN diagnostico_qualidade IS NULL

            AND status_pagamento = 'CONFIRMADO'

        THEN valor_pago

        ELSE 0

    END AS valor_recebimento_confirmado,


    CASE

        WHEN diagnostico_qualidade IS NULL

            AND status_pagamento = 'PARCIAL'

        THEN valor_pago

        ELSE 0

    END AS valor_pagamento_parcial,


    NULLIF(

        CONCAT_WS('; ',

            CASE

                WHEN quantidade_pagamentos > 1

                THEN 'MULTIPLOS_PAGAMENTOS_NA_PARCELA'

            END,

            CASE

                WHEN status_pagamento = 'ESTORNADO'

                THEN 'PAGAMENTO_ESTORNADO'

            END,

            CASE

                WHEN status_pagamento = 'PENDENTE'

                THEN 'PAGAMENTO_PENDENTE'

            END

        ),

        ''

    ) AS alertas_qualidade

FROM diagnostico AS d;

SELECT

    destino,

    COUNT(*) AS total_registros,

    COUNT(DISTINCT pagamento_id)
        AS ids_distintos,

    SUM(duplicidade_excedente)
        AS duplicidades_excedentes,

    SUM(data_pagamento IS NULL)
        AS datas_ausentes,

    SUM(
        ABS(diferenca_financeira) > 0.01
    ) AS divergencias_financeiras,

    ROUND(

        100.0 * COUNT(*)

        / SUM(COUNT(*)) OVER (),

        2

    ) AS percentual

FROM nexo_staging.vw_pagamentos_final

GROUP BY destino;

SELECT

    destino,

    COUNT(*) AS registros,

    SUM(valor_pago)
        AS total_pago,

    SUM(valor_multa)
        AS total_multas,

    SUM(valor_juros_atraso)
        AS total_juros,

    SUM(desconto_concedido)
        AS total_descontos,

    SUM(valor_recebimento_confirmado)
        AS recebimentos_confirmados,

    SUM(valor_pagamento_parcial)
        AS pagamentos_parciais

FROM nexo_staging.vw_pagamentos_final

GROUP BY destino;

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade,

    SUM(valor_pago) AS valor_envolvido

FROM nexo_staging.vw_pagamentos_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade

ORDER BY quantidade DESC;

SELECT

    pagamento_id,

    parcela_id,

    status_pagamento,

    valor_parcela,

    valor_pago,

    valor_multa,

    valor_juros_atraso,

    desconto_concedido,

    valor_integral_esperado,

    diferenca_financeira,

    destino

FROM nexo_staging.vw_pagamentos_final

WHERE ABS(diferenca_financeira) > 0.01

ORDER BY ABS(diferenca_financeira) DESC;

-- =====================================================
-- TABELA STAGING
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_staging.pagamentos (

    pagamento_id CHAR(9) NOT NULL,

    parcela_id CHAR(9) NOT NULL,

    data_pagamento DATE NOT NULL,

    valor_pago DECIMAL(18,2) NOT NULL,

    valor_multa DECIMAL(18,2) NOT NULL,

    valor_juros_atraso DECIMAL(18,2) NOT NULL,

    desconto_concedido DECIMAL(18,2) NOT NULL,

    forma_pagamento VARCHAR(30) NOT NULL,

    status_pagamento VARCHAR(20) NOT NULL,

    quantidade_pagamentos INT UNSIGNED NOT NULL,

    valor_integral_esperado DECIMAL(18,2) NULL,

    diferenca_financeira DECIMAL(18,2) NULL,

    duplicidade_excedente BOOLEAN NOT NULL,

    valor_recebimento_confirmado DECIMAL(18,2) NOT NULL,

    valor_pagamento_parcial DECIMAL(18,2) NOT NULL,

    alertas_qualidade VARCHAR(255) NULL,

    PRIMARY KEY (pagamento_id),

    CONSTRAINT fk_pagamentos_parcelas

        FOREIGN KEY (parcela_id)

        REFERENCES nexo_staging.parcelas (
            parcela_id
        ),

    CHECK (valor_pago > 0),

    CHECK (valor_multa >= 0),

    CHECK (valor_juros_atraso >= 0),

    CHECK (desconto_concedido >= 0),

    CHECK (duplicidade_excedente = 0),

    CHECK (
        status_pagamento IN (
            'CONFIRMADO',
            'PARCIAL',
            'ESTORNADO',
            'PENDENTE'
        )
    )

)
ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS nexo_quarantine.pagamentos (

    quarentena_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    pagamento_id VARCHAR(50) NULL,

    parcela_id VARCHAR(50) NULL,

    data_pagamento DATE NULL,

    valor_pago DECIMAL(18,2) NULL,

    valor_multa DECIMAL(18,2) NULL,

    valor_juros_atraso DECIMAL(18,2) NULL,

    desconto_concedido DECIMAL(18,2) NULL,

    forma_pagamento VARCHAR(100) NULL,

    status_pagamento VARCHAR(100) NULL,

    quantidade_pagamentos BIGINT NULL,

    valor_integral_esperado DECIMAL(18,2) NULL,

    diferenca_financeira DECIMAL(18,2) NULL,

    duplicidade_excedente BOOLEAN NOT NULL,

    valor_recebimento_confirmado DECIMAL(18,2) NOT NULL,

    valor_pagamento_parcial DECIMAL(18,2) NOT NULL,

    origem_parcela VARCHAR(20) NOT NULL,

    diagnostico_qualidade TEXT NOT NULL,

    alertas_qualidade VARCHAR(255) NULL,

    data_quarentena DATETIME NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (quarentena_id),

    INDEX idx_pagamento_id (pagamento_id),

    INDEX idx_parcela_id (parcela_id)

)
ENGINE = InnoDB
DEFAULT CHARSET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

