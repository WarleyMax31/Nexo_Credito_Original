-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: RECEBIVEIS
-- ETAPA 02: TRANSFORMACAO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- =====================================================
-- 01. VIEW DEFINITIVA
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_recebiveis_final AS

WITH base AS (

    SELECT *

    FROM nexo_staging.vw_recebiveis_tratados

),


-- =====================================================
-- 02. CONTROLE DAS VERSOES POR IDENTIFICADOR
-- =====================================================

versoes_id AS (

    SELECT DISTINCT *

    FROM base

),

controle_id AS (

    SELECT

        recebivel_id,

        COUNT(*) AS quantidade_versoes_id

    FROM versoes_id

    GROUP BY recebivel_id

),


-- =====================================================
-- 03. CONTROLE DOS DOCUMENTOS
-- =====================================================

versoes_documento AS (

    SELECT DISTINCT

        empresa_id,
        sacado_ficticio_id,
        numero_documento_ficticio,
        data_emissao,
        data_vencimento,
        valor_original,
        valor_antecipado,
        taxa_desconto,
        valor_desconto,
        valor_liquido,
        status_recebivel

    FROM base

),

controle_documento AS (

    SELECT

        empresa_id,

        sacado_ficticio_id,

        numero_documento_ficticio,

        COUNT(*) AS quantidade_versoes_documento

    FROM versoes_documento

    GROUP BY

        empresa_id,
        sacado_ficticio_id,
        numero_documento_ficticio

),

identificadores_documento AS (

    SELECT

        empresa_id,

        sacado_ficticio_id,

        numero_documento_ficticio,

        COUNT(DISTINCT recebivel_id)
            AS quantidade_ids_documento,

        MIN(recebivel_id)
            AS recebivel_id_referencia

    FROM base

    GROUP BY

        empresa_id,
        sacado_ficticio_id,
        numero_documento_ficticio

),


-- =====================================================
-- 04. CANDIDATOS A RECUPERACAO DA EMPRESA
-- =====================================================

relacionamentos AS (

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

),

candidatos AS (

    SELECT

        r.recebivel_id,

        COUNT(DISTINCT r.empresa_candidata)
            AS quantidade_empresas_candidatas,

        CASE

            WHEN COUNT(
                DISTINCT r.empresa_candidata
            ) = 1

            AND COUNT(DISTINCT e.empresa_id) = 1

            THEN MAX(e.empresa_id)

            ELSE NULL

        END AS empresa_candidata

    FROM relacionamentos r

    LEFT JOIN nexo_staging.empresas e

        ON r.empresa_candidata = e.empresa_id

    GROUP BY r.recebivel_id

),


-- =====================================================
-- 05. RELACIONAMENTOS E INDICADORES
-- =====================================================

indicadores AS (

    SELECT

        b.*,

        ci.quantidade_versoes_id,

        cd.quantidade_versoes_documento,

        idoc.quantidade_ids_documento,

        idoc.recebivel_id_referencia,

        COUNT(*) OVER (

            PARTITION BY b.recebivel_id

        ) AS quantidade_registros_id,

        ROW_NUMBER() OVER (

            PARTITION BY b.recebivel_id

            ORDER BY

                b.numero_documento_ficticio,
                b.empresa_id,
                b.sacado_ficticio_id,
                b.data_emissao,
                b.data_vencimento,
                b.valor_original,
                b.valor_antecipado,
                b.taxa_desconto,
                b.valor_desconto,
                b.valor_liquido,
                b.status_recebivel

        ) AS ordem_registro,

        CASE

            WHEN e.empresa_id IS NOT NULL
                THEN 1

            ELSE 0

        END AS empresa_valida,

        CASE

            WHEN s.sacado_id IS NOT NULL
                THEN 1

            ELSE 0

        END AS sacado_valido,

        CASE

            WHEN b.empresa_id IS NULL

                THEN c.empresa_candidata

            ELSE NULL

        END AS empresa_candidata,

        DATEDIFF(

            b.data_vencimento,
            b.data_emissao

        ) AS prazo_dias,

        (

            (b.valor_antecipado IS NOT NULL)

            + (b.taxa_desconto IS NOT NULL)

            + (b.valor_desconto IS NOT NULL)

            + (b.valor_liquido IS NOT NULL)

        ) AS campos_antecipacao_preenchidos,

        ROUND(

            b.valor_antecipado
                - b.valor_desconto,

            2

        ) AS valor_liquido_calculado,

        ROUND(

            b.valor_liquido
                - (
                    b.valor_antecipado
                    - b.valor_desconto
                ),

            2

        ) AS diferenca_valor_liquido,

        ROUND(

            b.valor_antecipado
                / NULLIF(b.valor_original, 0)
                * 100,

            4

        ) AS percentual_antecipado,

        ROUND(

            b.valor_desconto
                / NULLIF(b.valor_antecipado, 0)
                * 100,

            4

        ) AS percentual_desconto_efetivo

    FROM base b

    LEFT JOIN controle_id ci

        ON b.recebivel_id <=> ci.recebivel_id

    LEFT JOIN controle_documento cd

        ON b.empresa_id <=> cd.empresa_id

        AND b.sacado_ficticio_id
            <=> cd.sacado_ficticio_id

        AND b.numero_documento_ficticio
            <=> cd.numero_documento_ficticio

    LEFT JOIN identificadores_documento idoc

        ON b.empresa_id <=> idoc.empresa_id

        AND b.sacado_ficticio_id
            <=> idoc.sacado_ficticio_id

        AND b.numero_documento_ficticio
            <=> idoc.numero_documento_ficticio

    LEFT JOIN nexo_staging.empresas e

        ON b.empresa_id = e.empresa_id

    LEFT JOIN nexo_staging.sacados s

        ON b.sacado_ficticio_id = s.sacado_id

    LEFT JOIN candidatos c

        ON b.recebivel_id = c.recebivel_id

),


-- =====================================================
-- 06. CLASSIFICACAO DOS REGISTROS
-- =====================================================

classificacao AS (

    SELECT

        i.*,

        CASE

            WHEN campos_antecipacao_preenchidos = 0

                THEN 'SEM INFORMACAO DE ANTECIPACAO'

            WHEN campos_antecipacao_preenchidos = 4

                THEN 'ANTECIPACAO INFORMADA'

            ELSE 'ANTECIPACAO INCOMPLETA'

        END AS classificacao_antecipacao,

        CASE

            WHEN quantidade_versoes_id > 1

                THEN 'ID DIVERGENTE'

            WHEN quantidade_ids_documento > 1

                AND quantidade_versoes_documento > 1

                THEN 'DOCUMENTO DIVERGENTE'

            WHEN quantidade_registros_id > 1

                AND ordem_registro > 1

                THEN 'ID EXCEDENTE'

            WHEN quantidade_ids_documento > 1

                AND recebivel_id <>
                    recebivel_id_referencia

                THEN 'DOCUMENTO EXCEDENTE'

            ELSE 'REGISTRO REPRESENTATIVO'

        END AS classificacao_duplicidade

    FROM indicadores i

),


-- =====================================================
-- 07. REGRAS DE QUALIDADE
-- =====================================================

qualidade AS (

    SELECT

        c.*,

        NULLIF(

            CONCAT_WS('; ',

                CASE

                    WHEN recebivel_id IS NULL

                    THEN 'ID_AUSENTE'

                END,

                CASE

                    WHEN recebivel_id
                        NOT REGEXP '^REC[0-9]{6}$'

                    THEN 'ID_INVALIDO'

                END,

                CASE

                    WHEN quantidade_versoes_id > 1

                    THEN 'ID_DUPLICADO_DIVERGENTE'

                END,

                CASE

                    WHEN quantidade_versoes_id = 1

                        AND ordem_registro > 1

                    THEN 'ID_DUPLICADO_EXCEDENTE'

                END,

                CASE

                    WHEN numero_documento_ficticio
                        IS NULL

                    THEN 'DOCUMENTO_AUSENTE'

                END,

                CASE

                    WHEN quantidade_ids_documento > 1

                        AND quantidade_versoes_documento > 1

                    THEN 'DOCUMENTO_DUPLICADO_DIVERGENTE'

                END,

                CASE

                    WHEN quantidade_ids_documento > 1

                        AND quantidade_versoes_documento = 1

                        AND recebivel_id <>
                            recebivel_id_referencia

                    THEN 'DOCUMENTO_DUPLICADO_EXCEDENTE'

                END,

                CASE

                    WHEN empresa_id IS NULL

                    THEN 'EMPRESA_AUSENTE'

                END,

                CASE

                    WHEN empresa_id IS NOT NULL

                        AND empresa_valida = 0

                    THEN 'EMPRESA_INVALIDA'

                END,

                CASE

                    WHEN sacado_valido = 0

                    THEN 'SACADO_INVALIDO_OU_AUSENTE'

                END,

                CASE

                    WHEN data_emissao IS NULL

                        OR data_vencimento IS NULL

                    THEN 'DATA_INVALIDA_OU_AUSENTE'

                END,

                CASE

                    WHEN prazo_dias < 0

                    THEN 'VENCIMENTO_ANTERIOR_EMISSAO'

                END,

                CASE

                    WHEN valor_original IS NULL

                        OR valor_original <= 0

                    THEN 'VALOR_ORIGINAL_INVALIDO'

                END,

                CASE

                    WHEN valor_antecipado < 0

                        OR valor_antecipado > valor_original

                    THEN 'VALOR_ANTECIPADO_INVALIDO'

                END,

                CASE

                    WHEN valor_desconto < 0

                        OR valor_desconto > valor_antecipado

                    THEN 'VALOR_DESCONTO_INVALIDO'

                END,

                CASE

                    WHEN taxa_desconto < 0

                        OR taxa_desconto > 100

                    THEN 'TAXA_DESCONTO_INVALIDA'

                END,

                CASE

                    WHEN valor_liquido < 0

                        OR valor_liquido > valor_antecipado

                    THEN 'VALOR_LIQUIDO_INVALIDO'

                END,

                CASE

                    WHEN campos_antecipacao_preenchidos
                        BETWEEN 1 AND 3

                    THEN 'ANTECIPACAO_INCOMPLETA'

                END,

                CASE

                    WHEN campos_antecipacao_preenchidos = 4

                        AND diferenca_valor_liquido <> 0

                    THEN 'DIVERGENCIA_VALOR_LIQUIDO'

                END,

                CASE

                    WHEN status_recebivel IS NULL

                        OR status_recebivel NOT IN (

                            'LIQUIDADO',
                            'VENCIDO',
                            'EM ABERTO',
                            'ANTECIPADO',
                            'RECOMPRADO'

                        )

                    THEN 'STATUS_INVALIDO'

                END,

                CASE

                    WHEN status_recebivel IN (

                        'ANTECIPADO',
                        'RECOMPRADO'

                    )

                    AND campos_antecipacao_preenchidos <> 4

                    THEN 'STATUS_SEM_DADOS_ANTECIPACAO'

                END

            ),

            ''

        ) AS diagnostico_qualidade,

        NULLIF(

            CONCAT_WS('; ',

                CASE

                    WHEN empresa_id IS NULL

                        AND empresa_candidata IS NOT NULL

                    THEN 'EMPRESA_CANDIDATA_PENDENTE_VALIDACAO'

                END,

                CASE

                    WHEN status_recebivel = 'EM ABERTO'

                        AND campos_antecipacao_preenchidos = 4

                    THEN 'STATUS_EM_ABERTO_COM_ANTECIPACAO'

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
-- 08. CONCILIACAO QUANTITATIVA
-- =====================================================

SELECT

    (SELECT COUNT(*)
     FROM nexo_raw.recebiveis)
        AS total_raw,

    COUNT(*) AS total_processado,

    SUM(destino = 'STAGING')
        AS total_staging,

    SUM(destino = 'QUARANTINE')
        AS total_quarantine,

    CAST(

        (SELECT COUNT(*)
         FROM nexo_raw.recebiveis)

        AS SIGNED

    ) - CAST(COUNT(*) AS SIGNED)

        AS diferenca_registros

FROM nexo_staging.vw_recebiveis_final;


-- =====================================================
-- 09. CLASSIFICACAO DAS DUPLICIDADES
-- =====================================================

SELECT

    classificacao_duplicidade,

    destino,

    COUNT(*) AS quantidade,

    ROUND(SUM(valor_original), 2)
        AS valor_original

FROM nexo_staging.vw_recebiveis_final

GROUP BY

    classificacao_duplicidade,
    destino

ORDER BY classificacao_duplicidade;


-- =====================================================
-- 10. MOTIVOS DE QUARENTENA
-- =====================================================

SELECT

    diagnostico_qualidade,

    COUNT(*) AS quantidade,

    ROUND(SUM(valor_original), 2)
        AS valor_original,

    ROUND(SUM(valor_antecipado), 2)
        AS valor_antecipado

FROM nexo_staging.vw_recebiveis_final

WHERE destino = 'QUARANTINE'

GROUP BY diagnostico_qualidade

ORDER BY quantidade DESC;


-- =====================================================
-- 11. CONCILIACAO FINANCEIRA POR CAMADA
-- =====================================================

SELECT

    destino,

    COUNT(*) AS quantidade,

    ROUND(SUM(valor_original), 2)
        AS valor_original,

    ROUND(SUM(valor_antecipado), 2)
        AS valor_antecipado,

    ROUND(SUM(valor_desconto), 2)
        AS valor_desconto,

    ROUND(SUM(valor_liquido), 2)
        AS valor_liquido,

    ROUND(SUM(valor_liquido_calculado), 2)
        AS liquido_calculado,

    ROUND(SUM(diferenca_valor_liquido), 2)
        AS diferenca_liquido

FROM nexo_staging.vw_recebiveis_final

GROUP BY destino;


-- =====================================================
-- 12. PRESERVACAO DOS VALORES FINANCEIROS
-- =====================================================

WITH origem AS (

    SELECT

        SUM(valor_original) AS original,

        SUM(valor_antecipado) AS antecipado,

        SUM(valor_desconto) AS desconto,

        SUM(valor_liquido) AS liquido

    FROM nexo_staging.vw_recebiveis_tratados

),

destino AS (

    SELECT

        SUM(valor_original) AS original,

        SUM(valor_antecipado) AS antecipado,

        SUM(valor_desconto) AS desconto,

        SUM(valor_liquido) AS liquido

    FROM nexo_staging.vw_recebiveis_final

)

SELECT

    ROUND(o.original - d.original, 2)
        AS diferenca_original,

    ROUND(o.antecipado - d.antecipado, 2)
        AS diferenca_antecipado,

    ROUND(o.desconto - d.desconto, 2)
        AS diferenca_desconto,

    ROUND(o.liquido - d.liquido, 2)
        AS diferenca_liquido

FROM origem o

CROSS JOIN destino d;


-- =====================================================
-- 13. VALIDACAO DA STAGING
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    COUNT(DISTINCT recebivel_id)
        AS ids_distintos,

    COUNT(

        DISTINCT empresa_id,
        sacado_ficticio_id,
        numero_documento_ficticio

    ) AS documentos_distintos,

    SUM(empresa_valida = 0)
        AS empresas_invalidas,

    SUM(sacado_valido = 0)
        AS sacados_invalidos,

    SUM(prazo_dias < 0)
        AS prazos_invalidos,

    SUM(

        COALESCE(diferenca_valor_liquido, 0) <> 0

    ) AS divergencias_financeiras,

    SUM(diagnostico_qualidade IS NOT NULL)
        AS registros_inconsistentes

FROM nexo_staging.vw_recebiveis_final

WHERE destino = 'STAGING';


-- =====================================================
-- 14. EMPRESAS CANDIDATAS A RECUPERACAO
-- =====================================================

SELECT

    recebivel_id,

    empresa_id,

    empresa_candidata,

    valor_original,

    diagnostico_qualidade,

    destino

FROM nexo_staging.vw_recebiveis_final

WHERE empresa_id IS NULL

    AND empresa_candidata IS NOT NULL

ORDER BY recebivel_id;


-- =====================================================
-- 15. INDICADORES PRELIMINARES DA CARTEIRA
-- =====================================================

SELECT

    status_recebivel,

    classificacao_antecipacao,

    COUNT(*) AS quantidade,

    ROUND(SUM(valor_original), 2)
        AS valor_original,

    ROUND(SUM(valor_antecipado), 2)
        AS valor_antecipado,

    ROUND(SUM(valor_liquido), 2)
        AS valor_liquido,

    ROUND(AVG(prazo_dias), 2)
        AS prazo_medio_dias,

    ROUND(AVG(valor_original), 2)
        AS ticket_medio,

    ROUND(

        SUM(valor_desconto)
            / NULLIF(SUM(valor_antecipado), 0)
            * 100,

        4

    ) AS desconto_efetivo_ponderado

FROM nexo_staging.vw_recebiveis_final

WHERE destino = 'STAGING'

GROUP BY

    status_recebivel,
    classificacao_antecipacao

ORDER BY quantidade DESC;


-- =====================================================
-- FIM DA TRANSFORMACAO E VALIDACAO
-- =====================================================

-- =====================================================
-- 16. CRIACAO DA TABELA FISICA - STAGING
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_staging.recebiveis (

    recebivel_id CHAR(9) NOT NULL,

    empresa_id CHAR(7) NOT NULL,

    sacado_ficticio_id CHAR(7) NOT NULL,

    numero_documento_ficticio VARCHAR(30) NOT NULL,

    data_emissao DATE NOT NULL,

    data_vencimento DATE NOT NULL,

    valor_original DECIMAL(18,2) NOT NULL,

    valor_antecipado DECIMAL(18,2) NULL,

    taxa_desconto DECIMAL(12,6) NULL,

    valor_desconto DECIMAL(18,2) NULL,

    valor_liquido DECIMAL(18,2) NULL,

    status_recebivel VARCHAR(30) NOT NULL,


    -- =================================================
    -- INDICADORES DERIVADOS
    -- =================================================

    recebivel_id_referencia CHAR(9) NOT NULL,

    quantidade_registros_id BIGINT UNSIGNED NOT NULL,

    quantidade_ids_documento BIGINT UNSIGNED NOT NULL,

    classificacao_duplicidade VARCHAR(40) NOT NULL,

    prazo_dias INT UNSIGNED NOT NULL,

    classificacao_antecipacao VARCHAR(40) NOT NULL,

    valor_liquido_calculado DECIMAL(18,2) NULL,

    diferenca_valor_liquido DECIMAL(20,2) NULL,

    percentual_antecipado DECIMAL(24,4) NULL,

    percentual_desconto_efetivo DECIMAL(24,4) NULL,

    alertas_qualidade VARCHAR(255) NULL,


    -- =================================================
    -- CHAVE PRIMARIA
    -- =================================================

    PRIMARY KEY (recebivel_id),


    -- =================================================
    -- UNICIDADE DO DOCUMENTO
    -- =================================================

    CONSTRAINT uq_recebiveis_documento

        UNIQUE (

            empresa_id,

            sacado_ficticio_id,

            numero_documento_ficticio

        ),


    -- =================================================
    -- INTEGRIDADE REFERENCIAL
    -- =================================================

    CONSTRAINT fk_recebiveis_empresa

        FOREIGN KEY (empresa_id)

        REFERENCES nexo_staging.empresas (empresa_id),


    CONSTRAINT fk_recebiveis_sacado

        FOREIGN KEY (sacado_ficticio_id)

        REFERENCES nexo_staging.sacados (sacado_id),


    -- =================================================
    -- RESTRICOES DE QUALIDADE
    -- =================================================

    CONSTRAINT chk_recebiveis_id

        CHECK (
            recebivel_id REGEXP '^REC[0-9]{6}$'
        ),


    CONSTRAINT chk_recebiveis_datas

        CHECK (
            data_vencimento >= data_emissao
        ),


    CONSTRAINT chk_recebiveis_prazo

        CHECK (

            prazo_dias = DATEDIFF(
                data_vencimento,
                data_emissao
            )

        ),


    CONSTRAINT chk_recebiveis_valor_original

        CHECK (valor_original > 0),


    CONSTRAINT chk_recebiveis_valor_antecipado

        CHECK (

            valor_antecipado IS NULL

            OR valor_antecipado BETWEEN 0
                AND valor_original

        ),


    CONSTRAINT chk_recebiveis_taxa

        CHECK (

            taxa_desconto IS NULL

            OR taxa_desconto BETWEEN 0 AND 100

        ),


    CONSTRAINT chk_recebiveis_desconto

        CHECK (

            valor_desconto IS NULL

            OR valor_desconto BETWEEN 0
                AND valor_antecipado

        ),


    CONSTRAINT chk_recebiveis_valor_liquido

        CHECK (

            valor_liquido IS NULL

            OR (

                valor_liquido >= 0

                AND valor_liquido =
                    valor_antecipado - valor_desconto

            )

        ),


    CONSTRAINT chk_recebiveis_completude

        CHECK (

            (

                valor_antecipado IS NULL

                AND taxa_desconto IS NULL

                AND valor_desconto IS NULL

                AND valor_liquido IS NULL

            )

            OR

            (

                valor_antecipado IS NOT NULL

                AND taxa_desconto IS NOT NULL

                AND valor_desconto IS NOT NULL

                AND valor_liquido IS NOT NULL

            )

        ),


    CONSTRAINT chk_recebiveis_status

        CHECK (

            status_recebivel IN (

                'LIQUIDADO',

                'VENCIDO',

                'EM ABERTO',

                'ANTECIPADO',

                'RECOMPRADO'

            )

        ),


    CONSTRAINT chk_recebiveis_status_antecipacao

        CHECK (

            status_recebivel NOT IN (
                'ANTECIPADO',
                'RECOMPRADO'
            )

            OR valor_antecipado IS NOT NULL

        ),


    CONSTRAINT chk_recebiveis_conciliacao

        CHECK (

            diferenca_valor_liquido IS NULL

            OR diferenca_valor_liquido = 0

        ),


    -- =================================================
    -- INDICES ANALITICOS
    -- =================================================

    INDEX idx_recebiveis_empresa (empresa_id),

    INDEX idx_recebiveis_sacado (sacado_ficticio_id),

    INDEX idx_recebiveis_status (status_recebivel),

    INDEX idx_recebiveis_emissao (data_emissao),

    INDEX idx_recebiveis_vencimento (data_vencimento),

    INDEX idx_recebiveis_status_vencimento (

        status_recebivel,

        data_vencimento

    )

) ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;



-- =====================================================
-- 17. CRIACAO DA TABELA FISICA - QUARANTINE
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_quarantine.recebiveis (

    quarentena_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    recebivel_id TEXT NULL,

    empresa_id TEXT NULL,

    sacado_ficticio_id TEXT NULL,

    numero_documento_ficticio TEXT NULL,

    data_emissao DATE NULL,

    data_vencimento DATE NULL,

    valor_original DECIMAL(18,2) NULL,

    valor_antecipado DECIMAL(18,2) NULL,

    taxa_desconto DECIMAL(12,6) NULL,

    valor_desconto DECIMAL(18,2) NULL,

    valor_liquido DECIMAL(18,2) NULL,

    status_recebivel TEXT NULL,


    -- =================================================
    -- CONTROLE DE DUPLICIDADES
    -- =================================================

    recebivel_id_referencia TEXT NULL,

    quantidade_registros_id BIGINT UNSIGNED NOT NULL,

    quantidade_versoes_id BIGINT UNSIGNED NOT NULL,

    quantidade_ids_documento BIGINT UNSIGNED NOT NULL,

    quantidade_versoes_documento
        BIGINT UNSIGNED NOT NULL,

    ordem_registro BIGINT UNSIGNED NOT NULL,

    classificacao_duplicidade VARCHAR(40) NOT NULL,


    -- =================================================
    -- CONTROLE REFERENCIAL
    -- =================================================

    empresa_valida BOOLEAN NOT NULL,

    sacado_valido BOOLEAN NOT NULL,

    empresa_candidata CHAR(7) NULL,


    -- =================================================
    -- INDICADORES FINANCEIROS
    -- =================================================

    prazo_dias INT NULL,

    campos_antecipacao_preenchidos
        TINYINT UNSIGNED NOT NULL,

    classificacao_antecipacao VARCHAR(40) NOT NULL,

    valor_liquido_calculado DECIMAL(18,2) NULL,

    diferenca_valor_liquido DECIMAL(20,2) NULL,

    percentual_antecipado DECIMAL(24,4) NULL,

    percentual_desconto_efetivo DECIMAL(24,4) NULL,


    -- =================================================
    -- CONTROLE DE QUALIDADE
    -- =================================================

    diagnostico_qualidade TEXT NOT NULL,

    alertas_qualidade TEXT NULL,

    data_quarentena DATETIME NOT NULL

        DEFAULT CURRENT_TIMESTAMP,


    -- =================================================
    -- CHAVE PRIMARIA E INDICES
    -- =================================================

    PRIMARY KEY (quarentena_id),

    INDEX idx_quarantine_recebivel (
        recebivel_id(50)
    ),

    INDEX idx_quarantine_empresa (
        empresa_id(50)
    ),

    INDEX idx_quarantine_sacado (
        sacado_ficticio_id(50)
    ),

    INDEX idx_quarantine_classificacao (
        classificacao_duplicidade
    ),

    INDEX idx_quarantine_data (
        data_quarentena
    )

) ENGINE = InnoDB

DEFAULT CHARSET = utf8mb4

COLLATE = utf8mb4_0900_ai_ci;



-- =====================================================
-- 18. VALIDACAO DAS ESTRUTURAS FISICAS
-- =====================================================

SHOW CREATE TABLE nexo_staging.recebiveis;

SHOW CREATE TABLE nexo_quarantine.recebiveis;


SELECT

    table_schema AS banco,

    table_name AS tabela,

    COUNT(*) AS quantidade_colunas

FROM information_schema.columns

WHERE table_schema IN (

    'nexo_staging',

    'nexo_quarantine'

)

AND table_name = 'recebiveis'

GROUP BY

    table_schema,

    table_name;


-- =====================================================
-- 19. VERIFICACAO ANTES DO CARREGAMENTO
-- =====================================================

SELECT

    'STAGING' AS camada,

    COUNT(*) AS quantidade

FROM nexo_staging.recebiveis

UNION ALL

SELECT

    'QUARANTINE' AS camada,

    COUNT(*) AS quantidade

FROM nexo_quarantine.recebiveis;


-- =====================================================
-- FIM DA ETAPA 02
-- =====================================================

