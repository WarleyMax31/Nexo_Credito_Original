-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: ANTECIPACOES
-- ETAPA 02: TRANSFORMACAO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- =====================================================
-- 01. VIEW DEFINITIVA
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_antecipacoes_final AS

WITH base AS (

    SELECT

        a.*,

        COUNT(*) OVER (
            PARTITION BY antecipacao_id
        ) AS quantidade_registros_id

    FROM nexo_staging.vw_antecipacoes_tratadas a

),


-- =====================================================
-- 02. PADRONIZACAO DOS RELACIONAMENTOS
-- =====================================================

relacionamentos AS (

    SELECT

        nexo_utils.fn_tratar_identificador(
            antecipacao_id
        ) AS antecipacao_id,

        nexo_utils.fn_tratar_identificador(
            recebivel_id
        ) AS recebivel_id

    FROM nexo_raw.antecipacao_recebiveis

),

relacionamentos_unicos AS (

    SELECT DISTINCT

        antecipacao_id,

        recebivel_id

    FROM relacionamentos

),


-- =====================================================
-- 03. CONTROLE QUANTITATIVO DOS VINCULOS
-- =====================================================

controle_vinculos AS (

    SELECT

        antecipacao_id,

        COUNT(*) AS quantidade_vinculos_raw,

        COUNT(DISTINCT recebivel_id)
            AS quantidade_recebiveis_distintos,

        SUM(recebivel_id IS NULL)
            AS quantidade_vinculos_ausentes

    FROM relacionamentos

    GROUP BY antecipacao_id

),


-- =====================================================
-- 04. CONTROLE DOS RECEBIVEIS APROVADOS
-- =====================================================

controle_titulos AS (

    SELECT

        rel.antecipacao_id,

        COUNT(r.recebivel_id)
            AS quantidade_recebiveis_validos,

        COUNT(r.valor_antecipado)
            AS quantidade_titulos_antecipados,

        SUM(r.valor_original)
            AS soma_valor_original_titulos,

        SUM(r.valor_antecipado)
            AS soma_valor_antecipado_titulos,

        SUM(r.valor_desconto)
            AS soma_valor_desconto_titulos,

        SUM(r.valor_liquido)
            AS soma_valor_liquido_titulos

    FROM relacionamentos_unicos rel

    LEFT JOIN nexo_staging.recebiveis r

        ON rel.recebivel_id = r.recebivel_id

    GROUP BY rel.antecipacao_id

),


-- =====================================================
-- 05. INDICADORES OPERACIONAIS E FINANCEIROS
-- =====================================================

indicadores AS (

    SELECT

        b.*,

        CASE

            WHEN e.empresa_id IS NOT NULL
                THEN 1

            ELSE 0

        END AS empresa_valida,

        COALESCE(
            cv.quantidade_vinculos_raw, 0
        ) AS quantidade_vinculos_raw,

        COALESCE(
            cv.quantidade_recebiveis_distintos, 0
        ) AS quantidade_recebiveis_distintos,

        COALESCE(
            cv.quantidade_vinculos_ausentes, 0
        ) AS quantidade_vinculos_ausentes,

        COALESCE(
            ct.quantidade_recebiveis_validos, 0
        ) AS quantidade_recebiveis_validos,

        COALESCE(
            ct.quantidade_titulos_antecipados, 0
        ) AS quantidade_titulos_antecipados,

        ct.soma_valor_original_titulos,

        ct.soma_valor_antecipado_titulos,

        ct.soma_valor_desconto_titulos,

        ct.soma_valor_liquido_titulos,

        ROUND(

            b.valor_bruto
                - b.valor_desconto
                - b.tarifas,

            2

        ) AS valor_liquido_calculado,

        ROUND(

            b.valor_liquido_liberado
                - (
                    b.valor_bruto
                    - b.valor_desconto
                    - b.tarifas
                ),

            2

        ) AS diferenca_valor_liquido,

        ROUND(

            b.valor_desconto + b.tarifas,

            2

        ) AS custo_total_antecipacao,

        ROUND(

            b.valor_desconto
                / NULLIF(b.valor_bruto, 0)
                * 100,

            4

        ) AS percentual_desconto_efetivo,

        ROUND(

            b.tarifas
                / NULLIF(b.valor_bruto, 0)
                * 100,

            4

        ) AS percentual_tarifas,

        ROUND(

            (b.valor_desconto + b.tarifas)
                / NULLIF(b.valor_bruto, 0)
                * 100,

            4

        ) AS percentual_custo_total,

        ROUND(

            b.valor_bruto
                / NULLIF(b.quantidade_recebiveis, 0),

            2

        ) AS ticket_medio_recebivel

    FROM base b

    LEFT JOIN nexo_staging.empresas e

        ON b.empresa_id = e.empresa_id

    LEFT JOIN controle_vinculos cv

        ON b.antecipacao_id = cv.antecipacao_id

    LEFT JOIN controle_titulos ct

        ON b.antecipacao_id = ct.antecipacao_id

),


-- =====================================================
-- 06. CONCILIACAO ENTRE AS TABELAS
-- =====================================================

conciliacao AS (

    SELECT

        i.*,

        CAST(
            quantidade_recebiveis AS SIGNED
        )

        - CAST(
            quantidade_recebiveis_distintos AS SIGNED
        )

            AS diferenca_quantidade_recebiveis,

        CAST(
            quantidade_recebiveis_distintos AS SIGNED
        )

        - CAST(
            quantidade_recebiveis_validos AS SIGNED
        )

            AS quantidade_recebiveis_nao_aprovados,

        CAST(
            quantidade_vinculos_raw AS SIGNED
        )

        - CAST(
            quantidade_vinculos_ausentes AS SIGNED
        )

        - CAST(
            quantidade_recebiveis_distintos AS SIGNED
        )

            AS quantidade_vinculos_duplicados,

        CASE

            WHEN quantidade_recebiveis > 0

                AND quantidade_recebiveis =
                    quantidade_recebiveis_distintos

                AND quantidade_recebiveis_distintos =
                    quantidade_recebiveis_validos

                AND quantidade_recebiveis_validos =
                    quantidade_titulos_antecipados

                AND quantidade_vinculos_ausentes = 0

            THEN 1

            ELSE 0

        END AS conciliacao_titulos_avaliavel

    FROM indicadores i

),

diferencas AS (

    SELECT

        c.*,

        CASE

            WHEN conciliacao_titulos_avaliavel = 1

            THEN ROUND(

                valor_bruto
                    - soma_valor_antecipado_titulos,

                2

            )

            ELSE NULL

        END AS diferenca_bruto_titulos,

        CASE

            WHEN conciliacao_titulos_avaliavel = 1

            THEN ROUND(

                valor_desconto
                    - soma_valor_desconto_titulos,

                2

            )

            ELSE NULL

        END AS diferenca_desconto_titulos,

        CASE

            WHEN conciliacao_titulos_avaliavel = 1

            THEN ROUND(

                valor_liquido_liberado
                    - (
                        soma_valor_liquido_titulos
                        - tarifas
                    ),

                2

            )

            ELSE NULL

        END AS diferenca_liquido_titulos

    FROM conciliacao c

),


-- =====================================================
-- 07. CLASSIFICACAO DA CONCILIACAO
-- =====================================================

classificacao AS (

    SELECT

        d.*,

        CASE

            WHEN quantidade_recebiveis_distintos = 0

                THEN 'SEM TITULOS IDENTIFICADOS'

            WHEN conciliacao_titulos_avaliavel = 0

                THEN 'CONCILIACAO INCOMPLETA'

            WHEN diferenca_bruto_titulos IS NULL

                OR diferenca_desconto_titulos IS NULL

                OR diferenca_liquido_titulos IS NULL

                THEN 'CONCILIACAO INCOMPLETA'

            WHEN ABS(diferenca_bruto_titulos) <= 0.01

                AND ABS(diferenca_desconto_titulos) <= 0.01

                AND ABS(diferenca_liquido_titulos) <= 0.01

                THEN 'CONCILIADO'

            ELSE 'DIVERGENCIA FINANCEIRA'

        END AS classificacao_conciliacao

    FROM diferencas d

),


-- =====================================================
-- 08. REGRAS IMPEDITIVAS DE QUALIDADE
-- =====================================================

qualidade AS (

    SELECT

        c.*,

        NULLIF(

            CONCAT_WS('; ',

                CASE

                    WHEN antecipacao_id IS NULL

                        OR antecipacao_id
                            NOT REGEXP '^ANT[0-9]{4}$'

                    THEN 'ID_INVALIDO_OU_AUSENTE'

                END,

                CASE

                    WHEN quantidade_registros_id > 1

                    THEN 'ID_DUPLICADO'

                END,

                CASE

                    WHEN empresa_valida = 0

                    THEN 'EMPRESA_INVALIDA_OU_AUSENTE'

                END,

                CASE

                    WHEN data_operacao IS NULL

                    THEN 'DATA_INVALIDA_OU_AUSENTE'

                END,

                CASE

                    WHEN quantidade_recebiveis IS NULL

                        OR quantidade_recebiveis <= 0

                    THEN 'QUANTIDADE_RECEBIVEIS_INVALIDA'

                END,

                CASE

                    WHEN valor_bruto IS NULL

                        OR valor_bruto <= 0

                    THEN 'VALOR_BRUTO_INVALIDO'

                END,

                CASE

                    WHEN taxa_antecipacao IS NULL

                        OR taxa_antecipacao < 0

                        OR taxa_antecipacao > 100

                    THEN 'TAXA_INVALIDA'

                END,

                CASE

                    WHEN valor_desconto IS NULL

                        OR valor_desconto < 0

                        OR valor_desconto > valor_bruto

                    THEN 'DESCONTO_INVALIDO'

                END,

                CASE

                    WHEN tarifas IS NULL

                        OR tarifas < 0

                    THEN 'TARIFAS_INVALIDAS'

                END,

                CASE

                    WHEN custo_total_antecipacao >
                        valor_bruto

                    THEN 'CUSTO_SUPERIOR_VALOR_BRUTO'

                END,

                CASE

                    WHEN valor_liquido_liberado IS NULL

                        OR valor_liquido_liberado < 0

                        OR valor_liquido_liberado >
                            valor_bruto

                    THEN 'VALOR_LIQUIDO_INVALIDO'

                END,

                CASE

                    WHEN diferenca_valor_liquido <> 0

                    THEN 'DIVERGENCIA_VALOR_LIQUIDO'

                END,

                CASE

                    WHEN status_antecipacao IS NULL

                        OR status_antecipacao NOT IN (

                            'LIQUIDADA',
                            'INADIMPLENTE',
                            'EM ABERTO'

                        )

                    THEN 'STATUS_INVALIDO'

                END

            ),

            ''

        ) AS diagnostico_qualidade,


        -- =============================================
        -- ALERTAS NAO IMPEDITIVOS
        -- =============================================

        NULLIF(

            CONCAT_WS('; ',

                CASE

                    WHEN quantidade_vinculos_duplicados > 0

                    THEN 'VINCULOS_DUPLICADOS'

                END,

                CASE

                    WHEN quantidade_vinculos_ausentes > 0

                    THEN 'VINCULOS_SEM_RECEBIVEL'

                END,

                CASE

                    WHEN quantidade_recebiveis_distintos = 0

                    THEN 'SEM_TITULOS_IDENTIFICADOS'

                END,

                CASE

                    WHEN diferenca_quantidade_recebiveis <> 0

                    THEN 'DIVERGENCIA_QUANTIDADE_RECEBIVEIS'

                END,

                CASE

                    WHEN quantidade_recebiveis_nao_aprovados > 0

                    THEN 'RECEBIVEIS_NAO_APROVADOS'

                END,

                CASE

                    WHEN quantidade_recebiveis_validos >
                        quantidade_titulos_antecipados

                    THEN 'TITULOS_SEM_VALOR_ANTECIPADO'

                END,

                CASE

                    WHEN classificacao_conciliacao =
                        'DIVERGENCIA FINANCEIRA'

                    THEN 'DIVERGENCIA_FINANCEIRA_TITULOS'

                END

            ),

            ''

        ) AS alertas_qualidade

    FROM classificacao c

)

SELECT

    q.*,

    CASE

        WHEN diagnostico_qualidade IS NULL

            THEN 'STAGING'

        ELSE 'QUARANTINE'

    END AS destino

FROM qualidade q;


-- =====================================================
-- 09. CONCILIACAO QUANTITATIVA
-- =====================================================

SELECT

    (SELECT COUNT(*)
     FROM nexo_raw.antecipacoes)
        AS total_raw,

    COUNT(*) AS total_processado,

    SUM(destino = 'STAGING')
        AS total_staging,

    SUM(destino = 'QUARANTINE')
        AS total_quarantine,

    CAST(

        (SELECT COUNT(*)
         FROM nexo_raw.antecipacoes)

        AS SIGNED

    ) - CAST(COUNT(*) AS SIGNED)

        AS diferenca_registros

FROM nexo_staging.vw_antecipacoes_final;


-- =====================================================
-- 10. MOTIVOS DE QUARENTENA
-- =====================================================

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade,

    ROUND(SUM(valor_bruto), 2)
        AS valor_bruto,

    ROUND(SUM(diferenca_valor_liquido), 2)
        AS divergencia_financeira

FROM nexo_staging.vw_antecipacoes_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade

ORDER BY quantidade DESC;


-- =====================================================
-- 11. CONCILIACAO FINANCEIRA POR CAMADA
-- =====================================================

SELECT

    destino,

    COUNT(*) AS quantidade,

    ROUND(SUM(valor_bruto), 2)
        AS valor_bruto,

    ROUND(SUM(valor_desconto), 2)
        AS valor_desconto,

    ROUND(SUM(tarifas), 2)
        AS tarifas,

    ROUND(SUM(valor_liquido_liberado), 2)
        AS liquido_informado,

    ROUND(SUM(valor_liquido_calculado), 2)
        AS liquido_calculado,

    ROUND(SUM(diferenca_valor_liquido), 2)
        AS diferenca_liquido

FROM nexo_staging.vw_antecipacoes_final

GROUP BY destino;


-- =====================================================
-- 12. PRESERVACAO DOS VALORES ORIGINAIS
-- =====================================================

WITH origem AS (

    SELECT

        SUM(valor_bruto) AS bruto,

        SUM(valor_desconto) AS desconto,

        SUM(tarifas) AS tarifas,

        SUM(valor_liquido_liberado) AS liquido

    FROM nexo_staging.vw_antecipacoes_tratadas

),

destino AS (

    SELECT

        SUM(valor_bruto) AS bruto,

        SUM(valor_desconto) AS desconto,

        SUM(tarifas) AS tarifas,

        SUM(valor_liquido_liberado) AS liquido

    FROM nexo_staging.vw_antecipacoes_final

)

SELECT

    ROUND(o.bruto - d.bruto, 2)
        AS diferenca_bruto,

    ROUND(o.desconto - d.desconto, 2)
        AS diferenca_desconto,

    ROUND(o.tarifas - d.tarifas, 2)
        AS diferenca_tarifas,

    ROUND(o.liquido - d.liquido, 2)
        AS diferenca_liquido

FROM origem o

CROSS JOIN destino d;


-- =====================================================
-- 13. INTEGRIDADE DA STAGING
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    COUNT(DISTINCT antecipacao_id)
        AS ids_distintos,

    SUM(empresa_valida = 0)
        AS empresas_invalidas,

    SUM(diferenca_valor_liquido <> 0)
        AS divergencias_financeiras,

    SUM(diagnostico_qualidade IS NOT NULL)
        AS registros_inconsistentes,

    SUM(alertas_qualidade IS NOT NULL)
        AS registros_com_alertas

FROM nexo_staging.vw_antecipacoes_final

WHERE destino = 'STAGING';


-- =====================================================
-- 14. CLASSIFICACAO DA CONCILIACAO DOS TITULOS
-- =====================================================

SELECT

    destino,

    classificacao_conciliacao,

    COUNT(*) AS quantidade,

    ROUND(SUM(valor_bruto), 2)
        AS valor_bruto,

    ROUND(SUM(diferenca_bruto_titulos), 2)
        AS diferenca_bruto,

    ROUND(SUM(diferenca_desconto_titulos), 2)
        AS diferenca_desconto,

    ROUND(SUM(diferenca_liquido_titulos), 2)
        AS diferenca_liquido

FROM nexo_staging.vw_antecipacoes_final

GROUP BY

    destino,
    classificacao_conciliacao

ORDER BY destino, quantidade DESC;


-- =====================================================
-- 15. DISTRIBUICAO DOS ALERTAS
-- =====================================================

SELECT

    alertas_qualidade,

    COUNT(*) AS quantidade,

    ROUND(SUM(valor_bruto), 2)
        AS valor_bruto

FROM nexo_staging.vw_antecipacoes_final

WHERE destino = 'STAGING'

GROUP BY alertas_qualidade

ORDER BY quantidade DESC;


-- =====================================================
-- 16. INDICADORES PRELIMINARES APROVADOS
-- =====================================================

SELECT

    status_antecipacao,

    COUNT(*) AS quantidade_operacoes,

    SUM(quantidade_recebiveis)
        AS quantidade_titulos_informados,

    ROUND(SUM(valor_bruto), 2)
        AS volume_bruto,

    ROUND(SUM(valor_desconto), 2)
        AS total_descontos,

    ROUND(SUM(tarifas), 2)
        AS total_tarifas,

    ROUND(SUM(valor_liquido_liberado), 2)
        AS volume_liquido,

    ROUND(AVG(valor_bruto), 2)
        AS ticket_medio,

    ROUND(

        SUM(valor_desconto)
            / NULLIF(SUM(valor_bruto), 0)
            * 100,

        4

    ) AS desconto_efetivo_ponderado,

    ROUND(

        SUM(custo_total_antecipacao)
            / NULLIF(SUM(valor_bruto), 0)
            * 100,

        4

    ) AS custo_total_ponderado

FROM nexo_staging.vw_antecipacoes_final

WHERE destino = 'STAGING'

GROUP BY status_antecipacao

ORDER BY quantidade_operacoes DESC;


-- =====================================================
-- 17. VALIDACAO DAS CINCO OPERACOES CANDIDATAS
-- =====================================================

SELECT

    antecipacao_id,

    empresa_id,

    status_antecipacao,

    quantidade_recebiveis,

    quantidade_recebiveis_distintos,

    quantidade_recebiveis_validos,

    valor_bruto,

    diferenca_valor_liquido,

    classificacao_conciliacao,

    diagnostico_qualidade,

    alertas_qualidade,

    destino

FROM nexo_staging.vw_antecipacoes_final

WHERE antecipacao_id IN (

    'ANT0149',
    'ANT0191',
    'ANT0411',
    'ANT0518',
    'ANT0777'

)

ORDER BY antecipacao_id;


-- =====================================================
-- FIM DA TRANSFORMACAO E VALIDACAO
-- =====================================================


-- =====================================================
-- 18. CRIACAO DA TABELA FISICA - STAGING
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_staging.antecipacoes (

    antecipacao_id CHAR(7) NOT NULL,

    empresa_id CHAR(7) NOT NULL,

    data_operacao DATE NOT NULL,

    quantidade_recebiveis INT UNSIGNED NOT NULL,

    valor_bruto DECIMAL(18,2) NOT NULL,

    taxa_antecipacao DECIMAL(12,6) NOT NULL,

    valor_desconto DECIMAL(18,2) NOT NULL,

    tarifas DECIMAL(18,2) NOT NULL,

    valor_liquido_liberado DECIMAL(18,2) NOT NULL,

    status_antecipacao VARCHAR(30) NOT NULL,


    -- =================================================
    -- CONTROLE DOS RELACIONAMENTOS
    -- =================================================

    quantidade_vinculos_raw
        BIGINT UNSIGNED NOT NULL,

    quantidade_recebiveis_distintos
        BIGINT UNSIGNED NOT NULL,

    quantidade_vinculos_ausentes
        BIGINT UNSIGNED NOT NULL,

    quantidade_recebiveis_validos
        BIGINT UNSIGNED NOT NULL,

    quantidade_titulos_antecipados
        BIGINT UNSIGNED NOT NULL,

    diferenca_quantidade_recebiveis
        BIGINT NOT NULL,

    quantidade_recebiveis_nao_aprovados
        BIGINT UNSIGNED NOT NULL,

    quantidade_vinculos_duplicados
        BIGINT UNSIGNED NOT NULL,


    -- =================================================
    -- VALORES DOS TITULOS RELACIONADOS
    -- =================================================

    soma_valor_original_titulos
        DECIMAL(24,2) NULL,

    soma_valor_antecipado_titulos
        DECIMAL(24,2) NULL,

    soma_valor_desconto_titulos
        DECIMAL(24,2) NULL,

    soma_valor_liquido_titulos
        DECIMAL(24,2) NULL,


    -- =================================================
    -- INDICADORES FINANCEIROS
    -- =================================================

    valor_liquido_calculado
        DECIMAL(18,2) NOT NULL,

    diferenca_valor_liquido
        DECIMAL(20,2) NOT NULL,

    custo_total_antecipacao
        DECIMAL(20,2) NOT NULL,

    percentual_desconto_efetivo
        DECIMAL(24,4) NOT NULL,

    percentual_tarifas
        DECIMAL(24,4) NOT NULL,

    percentual_custo_total
        DECIMAL(24,4) NOT NULL,

    ticket_medio_recebivel
        DECIMAL(18,2) NOT NULL,


    -- =================================================
    -- CONCILIACAO ENTRE TABELAS
    -- =================================================

    conciliacao_titulos_avaliavel
        BOOLEAN NOT NULL,

    diferenca_bruto_titulos
        DECIMAL(26,2) NULL,

    diferenca_desconto_titulos
        DECIMAL(26,2) NULL,

    diferenca_liquido_titulos
        DECIMAL(26,2) NULL,

    classificacao_conciliacao
        VARCHAR(40) NOT NULL,

    alertas_qualidade
        VARCHAR(500) NULL,


    -- =================================================
    -- CHAVE PRIMARIA
    -- =================================================

    PRIMARY KEY (antecipacao_id),


    -- =================================================
    -- INTEGRIDADE REFERENCIAL
    -- =================================================

    CONSTRAINT fk_antecipacoes_empresa

        FOREIGN KEY (empresa_id)

        REFERENCES nexo_staging.empresas (empresa_id),


    -- =================================================
    -- RESTRICOES DE QUALIDADE
    -- =================================================

    CONSTRAINT chk_antecipacoes_id

        CHECK (
            antecipacao_id REGEXP '^ANT[0-9]{4}$'
        ),


    CONSTRAINT chk_antecipacoes_quantidade

        CHECK (quantidade_recebiveis > 0),


    CONSTRAINT chk_antecipacoes_valor_bruto

        CHECK (valor_bruto > 0),


    CONSTRAINT chk_antecipacoes_taxa

        CHECK (
            taxa_antecipacao BETWEEN 0 AND 100
        ),


    CONSTRAINT chk_antecipacoes_desconto

        CHECK (

            valor_desconto BETWEEN 0
                AND valor_bruto

        ),


    CONSTRAINT chk_antecipacoes_tarifas

        CHECK (tarifas >= 0),


    CONSTRAINT chk_antecipacoes_custo

        CHECK (

            custo_total_antecipacao =
                valor_desconto + tarifas

            AND custo_total_antecipacao <= valor_bruto

        ),


    CONSTRAINT chk_antecipacoes_valor_liquido

        CHECK (

            valor_liquido_liberado >= 0

            AND valor_liquido_liberado =

                valor_bruto
                - valor_desconto
                - tarifas

        ),


    CONSTRAINT chk_antecipacoes_liquido_calculado

        CHECK (

            valor_liquido_calculado =
                valor_liquido_liberado

            AND diferenca_valor_liquido = 0

        ),


    CONSTRAINT chk_antecipacoes_status

        CHECK (

            status_antecipacao IN (

                'LIQUIDADA',
                'INADIMPLENTE',
                'EM ABERTO'

            )

        ),


    CONSTRAINT chk_antecipacoes_avaliavel

        CHECK (
            conciliacao_titulos_avaliavel IN (0, 1)
        ),


    CONSTRAINT chk_antecipacoes_classificacao

        CHECK (

            classificacao_conciliacao IN (

                'CONCILIADO',

                'CONCILIACAO INCOMPLETA',

                'SEM TITULOS IDENTIFICADOS',

                'DIVERGENCIA FINANCEIRA'

            )

        ),


    -- =================================================
    -- INDICES ANALITICOS
    -- =================================================

    INDEX idx_antecipacoes_empresa (
        empresa_id
    ),

    INDEX idx_antecipacoes_data (
        data_operacao
    ),

    INDEX idx_antecipacoes_status (
        status_antecipacao
    ),

    INDEX idx_antecipacoes_conciliacao (
        classificacao_conciliacao
    ),

    INDEX idx_antecipacoes_status_data (

        status_antecipacao,

        data_operacao

    )

) ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;



-- =====================================================
-- 19. CRIACAO DA TABELA FISICA - QUARANTINE
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_quarantine.antecipacoes (

    quarentena_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    antecipacao_id TEXT NULL,

    empresa_id TEXT NULL,

    data_operacao DATE NULL,

    quantidade_recebiveis BIGINT NULL,

    valor_bruto DECIMAL(18,2) NULL,

    taxa_antecipacao DECIMAL(12,6) NULL,

    valor_desconto DECIMAL(18,2) NULL,

    tarifas DECIMAL(18,2) NULL,

    valor_liquido_liberado DECIMAL(18,2) NULL,

    status_antecipacao TEXT NULL,


    -- =================================================
    -- CONTROLE DE QUALIDADE CADASTRAL
    -- =================================================

    quantidade_registros_id
        BIGINT UNSIGNED NOT NULL,

    empresa_valida
        BOOLEAN NOT NULL,


    -- =================================================
    -- CONTROLE DOS RELACIONAMENTOS
    -- =================================================

    quantidade_vinculos_raw
        BIGINT UNSIGNED NOT NULL,

    quantidade_recebiveis_distintos
        BIGINT UNSIGNED NOT NULL,

    quantidade_vinculos_ausentes
        BIGINT UNSIGNED NOT NULL,

    quantidade_recebiveis_validos
        BIGINT UNSIGNED NOT NULL,

    quantidade_titulos_antecipados
        BIGINT UNSIGNED NOT NULL,

    diferenca_quantidade_recebiveis
        BIGINT NULL,

    quantidade_recebiveis_nao_aprovados
        BIGINT UNSIGNED NOT NULL,

    quantidade_vinculos_duplicados
        BIGINT UNSIGNED NOT NULL,


    -- =================================================
    -- VALORES DOS TITULOS RELACIONADOS
    -- =================================================

    soma_valor_original_titulos
        DECIMAL(24,2) NULL,

    soma_valor_antecipado_titulos
        DECIMAL(24,2) NULL,

    soma_valor_desconto_titulos
        DECIMAL(24,2) NULL,

    soma_valor_liquido_titulos
        DECIMAL(24,2) NULL,


    -- =================================================
    -- INDICADORES FINANCEIROS
    -- =================================================

    valor_liquido_calculado
        DECIMAL(20,2) NULL,

    diferenca_valor_liquido
        DECIMAL(20,2) NULL,

    custo_total_antecipacao
        DECIMAL(20,2) NULL,

    percentual_desconto_efetivo
        DECIMAL(24,4) NULL,

    percentual_tarifas
        DECIMAL(24,4) NULL,

    percentual_custo_total
        DECIMAL(24,4) NULL,

    ticket_medio_recebivel
        DECIMAL(20,2) NULL,


    -- =================================================
    -- CONCILIACAO ENTRE TABELAS
    -- =================================================

    conciliacao_titulos_avaliavel
        BOOLEAN NOT NULL,

    diferenca_bruto_titulos
        DECIMAL(26,2) NULL,

    diferenca_desconto_titulos
        DECIMAL(26,2) NULL,

    diferenca_liquido_titulos
        DECIMAL(26,2) NULL,

    classificacao_conciliacao
        VARCHAR(40) NOT NULL,


    -- =================================================
    -- RASTREABILIDADE
    -- =================================================

    diagnostico_qualidade TEXT NOT NULL,

    alertas_qualidade TEXT NULL,

    data_quarentena DATETIME NOT NULL

        DEFAULT CURRENT_TIMESTAMP,


    -- =================================================
    -- CHAVE PRIMARIA E INDICES
    -- =================================================

    PRIMARY KEY (quarentena_id),

    INDEX idx_quarantine_antecipacao (
        antecipacao_id(50)
    ),

    INDEX idx_quarantine_empresa (
        empresa_id(50)
    ),

    INDEX idx_quarantine_conciliacao (
        classificacao_conciliacao
    ),

    INDEX idx_quarantine_data (
        data_quarentena
    )

) ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;



-- =====================================================
-- 20. VALIDACAO DAS ESTRUTURAS FISICAS
-- =====================================================

SHOW CREATE TABLE nexo_staging.antecipacoes;

SHOW CREATE TABLE nexo_quarantine.antecipacoes;


SELECT

    table_schema AS banco,

    table_name AS tabela,

    COUNT(*) AS quantidade_colunas

FROM information_schema.columns

WHERE table_schema IN (

    'nexo_staging',

    'nexo_quarantine'

)

AND table_name = 'antecipacoes'

GROUP BY

    table_schema,

    table_name;


-- =====================================================
-- 21. VERIFICACAO ANTES DO CARREGAMENTO
-- =====================================================

SELECT

    'STAGING' AS camada,

    COUNT(*) AS quantidade

FROM nexo_staging.antecipacoes

UNION ALL

SELECT

    'QUARANTINE' AS camada,

    COUNT(*) AS quantidade

FROM nexo_quarantine.antecipacoes;


-- =====================================================
-- FIM DA ETAPA 02
-- =====================================================