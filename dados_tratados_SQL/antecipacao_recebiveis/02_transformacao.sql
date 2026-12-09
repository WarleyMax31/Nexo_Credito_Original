-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: ANTECIPACAO_RECEBIVEIS
-- ETAPA 02: TRANSFORMACAO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- =====================================================
-- 01. VIEW DEFINITIVA
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_antecipacao_recebiveis_final AS

WITH base AS (

    SELECT

        v.*,

        COUNT(*) OVER (

            PARTITION BY
                antecipacao_id,
                recebivel_id

        ) AS quantidade_registros_par,

        ROW_NUMBER() OVER (

            PARTITION BY
                antecipacao_id,
                recebivel_id

            ORDER BY
                antecipacao_id,
                recebivel_id

        ) AS ordem_registro

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados v

),


-- =====================================================
-- 02. CONTROLE DAS REFERENCIAS EM QUARENTENA
-- =====================================================

antecipacoes_quarantine AS (

    SELECT DISTINCT

        antecipacao_id

    FROM nexo_quarantine.antecipacoes

    WHERE antecipacao_id IS NOT NULL

),

recebiveis_quarantine AS (

    SELECT DISTINCT

        recebivel_id

    FROM nexo_quarantine.recebiveis

    WHERE recebivel_id IS NOT NULL

),


-- =====================================================
-- 03. CONTROLE DE MULTIPLAS ANTECIPACOES
-- =====================================================

controle_recebiveis AS (

    SELECT

        recebivel_id,

        COUNT(DISTINCT antecipacao_id)
            AS quantidade_antecipacoes

    FROM
        nexo_staging.vw_antecipacao_recebiveis_tratados

    WHERE recebivel_id IS NOT NULL

        AND antecipacao_id IS NOT NULL

    GROUP BY recebivel_id

),


-- =====================================================
-- 04. INTEGRIDADE REFERENCIAL
-- =====================================================

referencias AS (

    SELECT

        b.*,

        CASE

            WHEN b.antecipacao_id IS NULL

                THEN 'AUSENTE'

            WHEN a.antecipacao_id IS NOT NULL

                THEN 'STAGING'

            WHEN aq.antecipacao_id IS NOT NULL

                THEN 'QUARANTINE'

            ELSE 'INEXISTENTE'

        END AS origem_antecipacao,

        CASE

            WHEN b.recebivel_id IS NULL

                THEN 'AUSENTE'

            WHEN r.recebivel_id IS NOT NULL

                THEN 'STAGING'

            WHEN rq.recebivel_id IS NOT NULL

                THEN 'QUARANTINE'

            ELSE 'INEXISTENTE'

        END AS origem_recebivel,

        COALESCE(

            cr.quantidade_antecipacoes,

            0

        ) AS quantidade_antecipacoes,

        a.empresa_id AS empresa_antecipacao,

        r.empresa_id AS empresa_recebivel,

        a.data_operacao,

        r.data_emissao,

        r.data_vencimento,

        a.status_antecipacao,

        r.status_recebivel,

        r.valor_antecipado,

        r.valor_desconto,

        r.valor_liquido,

        r.taxa_desconto AS taxa_desconto_original,

        a.taxa_antecipacao

    FROM base b

    LEFT JOIN nexo_staging.antecipacoes a

        ON b.antecipacao_id = a.antecipacao_id

    LEFT JOIN antecipacoes_quarantine aq

        ON b.antecipacao_id = aq.antecipacao_id

    LEFT JOIN nexo_staging.recebiveis r

        ON b.recebivel_id = r.recebivel_id

    LEFT JOIN recebiveis_quarantine rq

        ON b.recebivel_id = rq.recebivel_id

    LEFT JOIN controle_recebiveis cr

        ON b.recebivel_id = cr.recebivel_id

),


-- =====================================================
-- 05. INDICADORES DE QUALIDADE DOS VINCULOS
-- =====================================================

indicadores AS (

    SELECT

        ref.*,

        CASE

            WHEN ordem_registro > 1

                THEN 1

            ELSE 0

        END AS duplicidade_excedente,

        CASE

            WHEN origem_antecipacao = 'STAGING'

                AND origem_recebivel = 'STAGING'

            THEN empresa_antecipacao =
                empresa_recebivel

            ELSE NULL

        END AS empresas_consistentes,

        CASE

            WHEN origem_antecipacao = 'STAGING'

                AND origem_recebivel = 'STAGING'

            THEN data_operacao BETWEEN

                data_emissao

                AND data_vencimento

            ELSE NULL

        END AS datas_consistentes,

        DATEDIFF(

            data_vencimento,

            data_operacao

        ) AS prazo_real_dias

    FROM referencias ref

),


-- =====================================================
-- 06. INVESTIGACAO FINANCEIRA DAS TAXAS
-- =====================================================

calculos AS (

    SELECT

        i.*,

        CASE

            WHEN empresas_consistentes = 1

                AND datas_consistentes = 1

                AND valor_antecipado > 0

            THEN ROUND(

                valor_antecipado

                * taxa_desconto_original / 100

                * prazo_real_dias / 30,

                2

            )

        END AS desconto_calculado_taxa_original,

        CASE

            WHEN empresas_consistentes = 1

                AND datas_consistentes = 1

                AND valor_antecipado > 0

            THEN ROUND(

                valor_antecipado

                * taxa_antecipacao / 100

                * prazo_real_dias / 30,

                2

            )

        END AS desconto_calculado_taxa_antecipacao

    FROM indicadores i

),

diferencas AS (

    SELECT

        c.*,

        ROUND(

            valor_desconto

            - desconto_calculado_taxa_original,

            2

        ) AS diferenca_desconto_original,

        ROUND(

            valor_desconto

            - desconto_calculado_taxa_antecipacao,

            2

        ) AS diferenca_desconto_antecipacao

    FROM calculos c

),


-- =====================================================
-- 07. CLASSIFICACAO DAS TAXAS
-- =====================================================

classificacao AS (

    SELECT

        d.*,

        CASE

            WHEN quantidade_antecipacoes = 1

                AND ABS(
                    diferenca_desconto_original
                ) > 0.01

                AND ABS(
                    diferenca_desconto_antecipacao
                ) <= 0.01

                AND taxa_antecipacao BETWEEN 0 AND 100

                AND taxa_desconto_original <>
                    taxa_antecipacao

            THEN 1

            ELSE 0

        END AS taxa_candidata_recuperacao,

        CASE

            WHEN diferenca_desconto_original IS NULL

                THEN 'NAO AVALIAVEL'

            WHEN ABS(
                diferenca_desconto_original
            ) <= 0.01

                THEN 'TAXA ORIGINAL CONSISTENTE'

            WHEN ABS(
                diferenca_desconto_antecipacao
            ) <= 0.01

                THEN 'TAXA CANDIDATA CONSISTENTE'

            ELSE 'DIVERGENCIA DE DESCONTO'

        END AS classificacao_taxa

    FROM diferencas d

),


-- =====================================================
-- 08. REGRAS DE QUALIDADE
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

                    THEN 'ANTECIPACAO_ID_INVALIDO'

                END,

                CASE

                    WHEN recebivel_id IS NULL

                        OR recebivel_id
                            NOT REGEXP '^REC[0-9]{6}$'

                    THEN 'RECEBIVEL_ID_INVALIDO'

                END,

                CASE

                    WHEN duplicidade_excedente = 1

                    THEN 'VINCULO_DUPLICADO_EXCEDENTE'

                END,

                CASE

                    WHEN origem_antecipacao = 'QUARANTINE'

                    THEN 'ANTECIPACAO_EM_QUARENTENA'

                END,

                CASE

                    WHEN origem_antecipacao = 'INEXISTENTE'

                    THEN 'ANTECIPACAO_INEXISTENTE'

                END,

                CASE

                    WHEN origem_recebivel = 'QUARANTINE'

                    THEN 'RECEBIVEL_EM_QUARENTENA'

                END,

                CASE

                    WHEN origem_recebivel = 'INEXISTENTE'

                    THEN 'RECEBIVEL_INEXISTENTE'

                END,

                CASE

                    WHEN quantidade_antecipacoes > 1

                    THEN 'RECEBIVEL_COM_MULTIPLAS_ANTECIPACOES'

                END,

                CASE

                    WHEN empresas_consistentes = 0

                    THEN 'EMPRESAS_DIVERGENTES'

                END,

                CASE

                    WHEN datas_consistentes = 0

                    THEN 'DATA_OPERACAO_INCOMPATIVEL'

                END,

                CASE

                    WHEN origem_recebivel = 'STAGING'

                        AND (

                            valor_antecipado IS NULL

                            OR valor_antecipado <= 0

                            OR valor_desconto IS NULL

                            OR valor_liquido IS NULL

                        )

                    THEN 'INFORMACAO_FINANCEIRA_INVALIDA'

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

                    WHEN taxa_candidata_recuperacao = 1

                    THEN 'TAXA_DESCONTO_CANDIDATA_RECUPERACAO'

                END,

                CASE

                    WHEN classificacao_taxa =
                        'DIVERGENCIA DE DESCONTO'

                    THEN 'DIVERGENCIA_DESCONTO_NAO_RESOLVIDA'

                END,

                CASE

                    WHEN quantidade_registros_par > 1

                        AND duplicidade_excedente = 0

                    THEN 'VINCULO_DUPLICADO_CONSOLIDADO'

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

    (
        SELECT COUNT(*)

        FROM nexo_raw.antecipacao_recebiveis

    ) AS total_raw,

    COUNT(*) AS total_processado,

    SUM(destino = 'STAGING')
        AS total_staging,

    SUM(destino = 'QUARANTINE')
        AS total_quarantine,

    CAST(

        (
            SELECT COUNT(*)

            FROM nexo_raw.antecipacao_recebiveis

        ) AS SIGNED

    ) - CAST(COUNT(*) AS SIGNED)

        AS diferenca_registros

FROM nexo_staging.vw_antecipacao_recebiveis_final;


-- =====================================================
-- 10. CLASSIFICACAO DOS MOTIVOS DE QUARENTENA
-- =====================================================

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_antecipacao_recebiveis_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade

ORDER BY quantidade DESC;


-- =====================================================
-- 11. INTEGRIDADE DA CHAVE COMPOSTA
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    COUNT(

        DISTINCT antecipacao_id,
        recebivel_id

    ) AS pares_distintos,

    COUNT(*) - COUNT(

        DISTINCT antecipacao_id,
        recebivel_id

    ) AS duplicidades

FROM nexo_staging.vw_antecipacao_recebiveis_final

WHERE destino = 'STAGING';


-- =====================================================
-- 12. VALIDACAO DOS VINCULOS APROVADOS
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    SUM(origem_antecipacao <> 'STAGING')
        AS antecipacoes_invalidas,

    SUM(origem_recebivel <> 'STAGING')
        AS recebiveis_invalidos,

    SUM(empresas_consistentes <> 1)
        AS empresas_divergentes,

    SUM(datas_consistentes <> 1)
        AS datas_inconsistentes,

    SUM(duplicidade_excedente = 1)
        AS duplicidades_excedentes,

    SUM(quantidade_antecipacoes > 1)
        AS multiplas_antecipacoes,

    SUM(diagnostico_qualidade IS NOT NULL)
        AS registros_inconsistentes,

    SUM(alertas_qualidade IS NOT NULL)
        AS registros_com_alertas

FROM nexo_staging.vw_antecipacao_recebiveis_final

WHERE destino = 'STAGING';


-- =====================================================
-- 13. CLASSIFICACAO DAS TAXAS POR CAMADA
-- =====================================================

SELECT

    destino,

    classificacao_taxa,

    COUNT(*) AS quantidade,

    SUM(taxa_candidata_recuperacao)
        AS candidatos_recuperacao

FROM nexo_staging.vw_antecipacao_recebiveis_final

GROUP BY

    destino,

    classificacao_taxa

ORDER BY destino, quantidade DESC;


-- =====================================================
-- 14. CANDIDATOS A RECUPERACAO DAS TAXAS
-- =====================================================

SELECT

    antecipacao_id,

    recebivel_id,

    empresa_recebivel,

    taxa_desconto_original,

    taxa_antecipacao,

    prazo_real_dias,

    valor_desconto,

    desconto_calculado_taxa_original,

    desconto_calculado_taxa_antecipacao,

    diferenca_desconto_original,

    diferenca_desconto_antecipacao,

    classificacao_taxa

FROM nexo_staging.vw_antecipacao_recebiveis_final

WHERE destino = 'STAGING'

    AND taxa_candidata_recuperacao = 1

ORDER BY ABS(diferenca_desconto_original) DESC;


-- =====================================================
-- 15. CONCILIACAO FINANCEIRA DOS VINCULOS APROVADOS
-- =====================================================

SELECT

    COUNT(*) AS total_vinculos,

    COUNT(DISTINCT antecipacao_id)
        AS antecipacoes_relacionadas,

    COUNT(DISTINCT recebivel_id)
        AS recebiveis_relacionados,

    ROUND(SUM(valor_antecipado), 2)
        AS total_antecipado,

    ROUND(SUM(valor_desconto), 2)
        AS total_desconto,

    ROUND(SUM(valor_liquido), 2)
        AS total_liquido,

    ROUND(

        SUM(

            valor_liquido

            - (valor_antecipado - valor_desconto)

        ),

        2

    ) AS diferenca_financeira

FROM nexo_staging.vw_antecipacao_recebiveis_final

WHERE destino = 'STAGING';


-- =====================================================
-- 16. DISTRIBUICAO DOS ALERTAS
-- =====================================================

SELECT

    alertas_qualidade,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_antecipacao_recebiveis_final

WHERE destino = 'STAGING'

GROUP BY alertas_qualidade

ORDER BY quantidade DESC;


-- =====================================================
-- 17. CONCILIACAO DAS OPERACOES DE ANTECIPACAO
-- =====================================================

WITH vinculos_aprovados AS (

    SELECT

        antecipacao_id,

        COUNT(*) AS quantidade_vinculos,

        SUM(valor_antecipado)
            AS soma_antecipado,

        SUM(valor_desconto)
            AS soma_desconto,

        SUM(valor_liquido)
            AS soma_liquido

    FROM
        nexo_staging.vw_antecipacao_recebiveis_final

    WHERE destino = 'STAGING'

    GROUP BY antecipacao_id

),

classificacao AS (

    SELECT

        a.antecipacao_id,

        a.valor_bruto,

        a.classificacao_conciliacao
            AS classificacao_anterior,

        CASE

            WHEN COALESCE(
                v.quantidade_vinculos, 0
            ) = 0

                THEN 'SEM VINCULOS CONSISTENTES'

            WHEN a.quantidade_recebiveis <>
                v.quantidade_vinculos

                THEN 'CONCILIACAO INCOMPLETA'

            WHEN ABS(

                a.valor_bruto - v.soma_antecipado

            ) <= 0.01

                AND ABS(

                    a.valor_desconto - v.soma_desconto

                ) <= 0.01

                AND ABS(

                    a.valor_liquido_liberado

                    - (v.soma_liquido - a.tarifas)

                ) <= 0.01

                THEN 'CONCILIADO'

            ELSE 'DIVERGENCIA FINANCEIRA'

        END AS classificacao_atual

    FROM nexo_staging.antecipacoes a

    LEFT JOIN vinculos_aprovados v

        ON a.antecipacao_id = v.antecipacao_id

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
-- FIM DA TRANSFORMACAO E VALIDACAO
-- =====================================================


-- =====================================================
-- 18. CRIACAO DA TABELA FISICA STAGING
-- =====================================================

CREATE TABLE IF NOT EXISTS
    nexo_staging.antecipacao_recebiveis (

    antecipacao_id CHAR(7) NOT NULL,

    recebivel_id CHAR(9) NOT NULL,


    -- CONTROLE DOS VINCULOS

    quantidade_registros_par INT UNSIGNED NOT NULL,

    ordem_registro INT UNSIGNED NOT NULL,

    origem_antecipacao VARCHAR(20) NOT NULL,

    origem_recebivel VARCHAR(20) NOT NULL,

    quantidade_antecipacoes INT UNSIGNED NOT NULL,


    -- INFORMACOES CADASTRAIS

    empresa_antecipacao CHAR(7) NOT NULL,

    empresa_recebivel CHAR(7) NOT NULL,


    -- INFORMACOES TEMPORAIS

    data_operacao DATE NOT NULL,

    data_emissao DATE NOT NULL,

    data_vencimento DATE NOT NULL,


    -- INFORMACOES OPERACIONAIS

    status_antecipacao VARCHAR(30) NOT NULL,

    status_recebivel VARCHAR(30) NOT NULL,


    -- INFORMACOES FINANCEIRAS

    valor_antecipado DECIMAL(18,2) NOT NULL,

    valor_desconto DECIMAL(18,2) NOT NULL,

    valor_liquido DECIMAL(18,2) NOT NULL,

    taxa_desconto_original DECIMAL(12,6) NULL,

    taxa_antecipacao DECIMAL(12,6) NOT NULL,


    -- INDICADORES DE QUALIDADE

    duplicidade_excedente BOOLEAN NOT NULL,

    empresas_consistentes BOOLEAN NOT NULL,

    datas_consistentes BOOLEAN NOT NULL,

    prazo_real_dias INT UNSIGNED NOT NULL,


    -- CONCILIACAO DAS TAXAS

    desconto_calculado_taxa_original
        DECIMAL(24,2) NULL,

    desconto_calculado_taxa_antecipacao
        DECIMAL(24,2) NULL,

    diferenca_desconto_original
        DECIMAL(24,2) NULL,

    diferenca_desconto_antecipacao
        DECIMAL(24,2) NULL,

    taxa_candidata_recuperacao BOOLEAN NOT NULL,

    classificacao_taxa VARCHAR(40) NOT NULL,

    alertas_qualidade VARCHAR(255) NULL,


    -- CHAVE PRIMARIA COMPOSTA

    PRIMARY KEY (

        antecipacao_id,

        recebivel_id

    ),


    -- INTEGRIDADE REFERENCIAL

    CONSTRAINT fk_ar_antecipacoes

        FOREIGN KEY (antecipacao_id)

        REFERENCES nexo_staging.antecipacoes (
            antecipacao_id
        ),

    CONSTRAINT fk_ar_recebiveis

        FOREIGN KEY (recebivel_id)

        REFERENCES nexo_staging.recebiveis (
            recebivel_id
        ),


    -- RESTRICOES DE UNICIDADE

    CONSTRAINT uk_ar_recebivel

        UNIQUE (recebivel_id),


    -- INDICES COMPLEMENTARES

    INDEX idx_ar_empresa (empresa_recebivel),

    INDEX idx_ar_data_operacao (data_operacao),

    INDEX idx_ar_classificacao_taxa (
        classificacao_taxa
    ),


    -- RESTRICOES DE QUALIDADE

    CHECK (quantidade_registros_par >= 1),

    CHECK (ordem_registro = 1),

    CHECK (quantidade_antecipacoes = 1),

    CHECK (origem_antecipacao = 'STAGING'),

    CHECK (origem_recebivel = 'STAGING'),

    CHECK (duplicidade_excedente = 0),

    CHECK (empresas_consistentes = 1),

    CHECK (datas_consistentes = 1),

    CHECK (
        empresa_antecipacao = empresa_recebivel
    ),

    CHECK (
        data_operacao BETWEEN
            data_emissao AND data_vencimento
    ),

    CHECK (
        prazo_real_dias = DATEDIFF(
            data_vencimento,
            data_operacao
        )
    ),

    CHECK (valor_antecipado > 0),

    CHECK (valor_desconto >= 0),

    CHECK (valor_liquido >= 0),

    CHECK (valor_desconto <= valor_antecipado),

    CHECK (

        ABS(

            valor_liquido
            - (valor_antecipado - valor_desconto)

        ) <= 0.01

    ),

    CHECK (
        taxa_desconto_original BETWEEN 0 AND 100
    ),

    CHECK (
        taxa_antecipacao BETWEEN 0 AND 100
    ),

    CHECK (
        taxa_candidata_recuperacao IN (0,1)
    ),

    CHECK (

        classificacao_taxa IN (

            'NAO AVALIAVEL',

            'TAXA ORIGINAL CONSISTENTE',

            'TAXA CANDIDATA CONSISTENTE',

            'DIVERGENCIA DE DESCONTO'

        )

    ),

    CHECK (

        taxa_candidata_recuperacao = 0

        OR (

            diferenca_desconto_original IS NOT NULL

            AND diferenca_desconto_antecipacao
                IS NOT NULL

            AND ABS(
                diferenca_desconto_original
            ) > 0.01

            AND ABS(
                diferenca_desconto_antecipacao
            ) <= 0.01

            AND classificacao_taxa =
                'TAXA CANDIDATA CONSISTENTE'

        )

    )

)

ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;



-- =====================================================
-- 19. CRIACAO DA TABELA FISICA QUARANTINE
-- =====================================================

CREATE TABLE IF NOT EXISTS
    nexo_quarantine.antecipacao_recebiveis (

    quarentena_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,


    -- IDENTIFICADORES ORIGINAIS NORMALIZADOS

    antecipacao_id VARCHAR(50) NULL,

    recebivel_id VARCHAR(50) NULL,


    -- CONTROLE DOS VINCULOS

    quantidade_registros_par BIGINT UNSIGNED NOT NULL,

    ordem_registro BIGINT UNSIGNED NOT NULL,

    origem_antecipacao VARCHAR(20) NOT NULL,

    origem_recebivel VARCHAR(20) NOT NULL,

    quantidade_antecipacoes BIGINT UNSIGNED NOT NULL,


    -- INFORMACOES CADASTRAIS

    empresa_antecipacao CHAR(7) NULL,

    empresa_recebivel CHAR(7) NULL,


    -- INFORMACOES TEMPORAIS

    data_operacao DATE NULL,

    data_emissao DATE NULL,

    data_vencimento DATE NULL,


    -- INFORMACOES OPERACIONAIS

    status_antecipacao VARCHAR(30) NULL,

    status_recebivel VARCHAR(30) NULL,


    -- INFORMACOES FINANCEIRAS

    valor_antecipado DECIMAL(18,2) NULL,

    valor_desconto DECIMAL(18,2) NULL,

    valor_liquido DECIMAL(18,2) NULL,

    taxa_desconto_original DECIMAL(12,6) NULL,

    taxa_antecipacao DECIMAL(12,6) NULL,


    -- INDICADORES DE QUALIDADE

    duplicidade_excedente BOOLEAN NOT NULL,

    empresas_consistentes BOOLEAN NULL,

    datas_consistentes BOOLEAN NULL,

    prazo_real_dias INT NULL,


    -- CONCILIACAO DAS TAXAS

    desconto_calculado_taxa_original
        DECIMAL(24,2) NULL,

    desconto_calculado_taxa_antecipacao
        DECIMAL(24,2) NULL,

    diferenca_desconto_original
        DECIMAL(24,2) NULL,

    diferenca_desconto_antecipacao
        DECIMAL(24,2) NULL,

    taxa_candidata_recuperacao BOOLEAN NOT NULL,

    classificacao_taxa VARCHAR(40) NOT NULL,


    -- RASTREABILIDADE

    diagnostico_qualidade TEXT NOT NULL,

    alertas_qualidade VARCHAR(255) NULL,

    data_quarentena DATETIME NOT NULL
        DEFAULT CURRENT_TIMESTAMP,


    -- CHAVE PRIMARIA

    PRIMARY KEY (quarentena_id),


    -- INDICES PARA INVESTIGACAO

    INDEX idx_ar_quarantine_par (

        antecipacao_id,

        recebivel_id

    ),

    INDEX idx_ar_quarantine_recebivel (
        recebivel_id
    ),

    INDEX idx_ar_quarantine_origens (

        origem_antecipacao,

        origem_recebivel

    ),

    INDEX idx_ar_quarantine_taxa (
        taxa_candidata_recuperacao
    )

)

ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;



-- =====================================================
-- 20. VALIDACAO DAS ESTRUTURAS FISICAS
-- =====================================================

SELECT

    TABLE_SCHEMA AS camada,

    TABLE_NAME AS tabela,

    COUNT(*) AS quantidade_colunas

FROM information_schema.COLUMNS

WHERE TABLE_SCHEMA IN (

    'nexo_staging',

    'nexo_quarantine'

)

AND TABLE_NAME = 'antecipacao_recebiveis'

GROUP BY

    TABLE_SCHEMA,

    TABLE_NAME;



-- =====================================================
-- 21. VALIDACAO DAS CHAVES E RESTRICOES
-- =====================================================

SELECT

    TABLE_SCHEMA AS camada,

    CONSTRAINT_NAME AS restricao,

    CONSTRAINT_TYPE AS tipo

FROM information_schema.TABLE_CONSTRAINTS

WHERE TABLE_SCHEMA IN (

    'nexo_staging',

    'nexo_quarantine'

)

AND TABLE_NAME = 'antecipacao_recebiveis'

ORDER BY

    TABLE_SCHEMA,

    CONSTRAINT_TYPE,

    CONSTRAINT_NAME;



-- =====================================================
-- 22. VALIDACAO DA CHAVE PRIMARIA COMPOSTA
-- =====================================================

SELECT

    TABLE_SCHEMA AS camada,

    CONSTRAINT_NAME AS restricao,

    COLUMN_NAME AS coluna,

    ORDINAL_POSITION AS posicao

FROM information_schema.KEY_COLUMN_USAGE

WHERE TABLE_SCHEMA = 'nexo_staging'

    AND TABLE_NAME = 'antecipacao_recebiveis'

    AND CONSTRAINT_NAME = 'PRIMARY'

ORDER BY ORDINAL_POSITION;



-- =====================================================
-- 23. VALIDACAO DOS RELACIONAMENTOS
-- =====================================================

SELECT

    CONSTRAINT_NAME AS restricao,

    COLUMN_NAME AS coluna,

    REFERENCED_TABLE_SCHEMA AS camada_referencia,

    REFERENCED_TABLE_NAME AS tabela_referencia,

    REFERENCED_COLUMN_NAME AS coluna_referencia

FROM information_schema.KEY_COLUMN_USAGE

WHERE TABLE_SCHEMA = 'nexo_staging'

    AND TABLE_NAME = 'antecipacao_recebiveis'

    AND REFERENCED_TABLE_NAME IS NOT NULL

ORDER BY COLUMN_NAME;



-- =====================================================
-- 24. VALIDACAO ANTES DO CARREGAMENTO
-- =====================================================

SELECT

    'STAGING' AS camada,

    COUNT(*) AS total_registros

FROM nexo_staging.antecipacao_recebiveis

UNION ALL

SELECT

    'QUARANTINE' AS camada,

    COUNT(*) AS total_registros

FROM nexo_quarantine.antecipacao_recebiveis;



-- =====================================================
-- FIM DA ETAPA 02 - TRANSFORMACAO E ESTRUTURA FISICA
-- =====================================================