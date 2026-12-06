-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- TABELA: CONTRATOS
-- MODELAGEM, CARREGAMENTO E AUDITORIA
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS nexo_staging.contratos (

    contrato_id CHAR(7) NOT NULL,
    operacao_id CHAR(7) NOT NULL,

    numero_contrato_ficticio VARCHAR(15) NOT NULL,

    data_assinatura DATE NOT NULL,
    data_inicio DATE NOT NULL,
    data_vencimento_final DATE NOT NULL,

    valor_contratado DECIMAL(18,2) NOT NULL,
    taxa_mensal DECIMAL(12,6) NOT NULL,

    quantidade_parcelas SMALLINT UNSIGNED NOT NULL,

    status_contrato VARCHAR(30) NOT NULL,

    -- Rastreabilidade das transformações

    taxa_mensal_original DECIMAL(12,6) NULL,
    taxa_operacao DECIMAL(12,6) NULL,

    taxa_recuperada BOOLEAN NOT NULL DEFAULT FALSE,

    alertas_qualidade VARCHAR(255) NULL,

    PRIMARY KEY (contrato_id),

    UNIQUE KEY uk_numero_contrato (
        numero_contrato_ficticio
    ),

    INDEX idx_contrato_operacao (operacao_id),

    CONSTRAINT fk_contrato_operacao
        FOREIGN KEY (operacao_id)
        REFERENCES nexo_staging.operacoes_credito(
            operacao_id
        ),

    CONSTRAINT chk_contrato_valor
        CHECK (valor_contratado > 0),

    CONSTRAINT chk_contrato_taxa
        CHECK (taxa_mensal >= 0),

    CONSTRAINT chk_contrato_parcelas
        CHECK (quantidade_parcelas > 0),

    CONSTRAINT chk_contrato_data_inicio
        CHECK (data_inicio >= data_assinatura),

    CONSTRAINT chk_contrato_vencimento
        CHECK (data_vencimento_final >= data_inicio),

    CONSTRAINT chk_contrato_status
        CHECK (
            status_contrato IN (
                'ATIVO',
                'LIQUIDADO',
                'RENEGOCIADO',
                'INADIMPLENTE'
            )
        )

)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

-- =====================================================
-- CRIAÇÃO DA TABELA QUARANTINE
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_quarantine.contratos (

    quarentena_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    contrato_id VARCHAR(50) NULL,
    operacao_id VARCHAR(50) NULL,

    numero_contrato_ficticio VARCHAR(100) NULL,

    data_assinatura DATE NULL,
    data_inicio DATE NULL,
    data_vencimento_final DATE NULL,

    valor_contratado DECIMAL(18,2) NULL,
    taxa_mensal DECIMAL(12,6) NULL,

    quantidade_parcelas BIGINT NULL,

    status_contrato VARCHAR(100) NULL,

    taxa_mensal_original DECIMAL(12,6) NULL,
    taxa_operacao DECIMAL(12,6) NULL,

    taxa_recuperada BOOLEAN NOT NULL,

    origem_operacao VARCHAR(20) NOT NULL,

    diagnostico_qualidade TEXT NOT NULL,
    alertas_qualidade VARCHAR(255) NULL,

    data_quarentena DATETIME NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (quarentena_id),

    INDEX idx_quarantine_contrato (contrato_id),

    INDEX idx_quarantine_operacao (operacao_id)

)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

-- =====================================================
-- CARREGAMENTO TRANSACIONAL
-- =====================================================

START TRANSACTION;

-- Registros consistentes

INSERT INTO nexo_staging.contratos (

    contrato_id,
    operacao_id,
    numero_contrato_ficticio,
    data_assinatura,
    data_inicio,
    data_vencimento_final,
    valor_contratado,
    taxa_mensal,
    quantidade_parcelas,
    status_contrato,
    taxa_mensal_original,
    taxa_operacao,
    taxa_recuperada,
    alertas_qualidade

)

SELECT

    contrato_id,
    operacao_id,
    numero_contrato_ficticio,
    data_assinatura,
    data_inicio,
    data_vencimento_final,
    valor_contratado,
    taxa_mensal_final,
    quantidade_parcelas,
    status_contrato,
    taxa_mensal_original,
    taxa_operacao,
    taxa_recuperada,
    NULLIF(alertas_qualidade, '')

FROM nexo_staging.vw_contratos_final

WHERE destino_final = 'STAGING';


-- Registros inconsistentes

INSERT INTO nexo_quarantine.contratos (

    contrato_id,
    operacao_id,
    numero_contrato_ficticio,
    data_assinatura,
    data_inicio,
    data_vencimento_final,
    valor_contratado,
    taxa_mensal,
    quantidade_parcelas,
    status_contrato,
    taxa_mensal_original,
    taxa_operacao,
    taxa_recuperada,
    origem_operacao,
    diagnostico_qualidade,
    alertas_qualidade

)

SELECT

    contrato_id,
    operacao_id,
    numero_contrato_ficticio,
    data_assinatura,
    data_inicio,
    data_vencimento_final,
    valor_contratado,
    taxa_mensal_final,
    quantidade_parcelas,
    status_contrato,
    taxa_mensal_original,
    taxa_operacao,
    taxa_recuperada,
    origem_operacao,
    diagnostico_final,
    NULLIF(alertas_qualidade, '')

FROM nexo_staging.vw_contratos_final

WHERE destino_final = 'QUARANTINE';

-- =====================================================
-- AUDITORIA QUANTITATIVA E FINANCEIRA
-- =====================================================

WITH destino AS (

    SELECT
        contrato_id,
        valor_contratado,
        quantidade_parcelas,
        taxa_mensal,
        taxa_mensal_original,
        taxa_recuperada

    FROM nexo_staging.contratos

    UNION ALL

    SELECT
        contrato_id,
        valor_contratado,
        quantidade_parcelas,
        taxa_mensal,
        taxa_mensal_original,
        taxa_recuperada

    FROM nexo_quarantine.contratos

),

origem AS (

    SELECT

        COUNT(*) AS registros,

        COUNT(DISTINCT contrato_id)
            AS contratos,

        SUM(valor_contratado)
            AS valor_contratado,

        SUM(quantidade_parcelas)
            AS parcelas,

        SUM(taxa_mensal_final)
            AS taxas,

        SUM(taxa_mensal_original)
            AS taxas_originais,

        SUM(taxa_recuperada)
            AS taxas_recuperadas

    FROM nexo_staging.vw_contratos_final

)

SELECT

    o.registros - COUNT(*)
        AS diferenca_registros,

    o.contratos - COUNT(DISTINCT d.contrato_id)
        AS diferenca_contratos,

    o.valor_contratado - SUM(d.valor_contratado)
        AS diferenca_valor_contratado,

    o.parcelas - SUM(d.quantidade_parcelas)
        AS diferenca_parcelas,

    o.taxas - SUM(d.taxa_mensal)
        AS diferenca_taxas,

    o.taxas_originais - SUM(d.taxa_mensal_original)
        AS diferenca_taxas_originais,

    o.taxas_recuperadas - SUM(d.taxa_recuperada)
        AS diferenca_taxas_recuperadas

FROM destino AS d

CROSS JOIN origem AS o

GROUP BY
    o.registros,
    o.contratos,
    o.valor_contratado,
    o.parcelas,
    o.taxas,
    o.taxas_originais,
    o.taxas_recuperadas\G

-- =====================================================
-- DISTRIBUIÇÃO DOS REGISTROS
-- =====================================================

SELECT

    'RAW' AS camada,
    COUNT(*) AS registros

FROM nexo_raw.contratos

UNION ALL

SELECT
    'STAGING',
    COUNT(*)

FROM nexo_staging.contratos

UNION ALL

SELECT
    'QUARANTINE',
    COUNT(*)

FROM nexo_quarantine.contratos;


-- Sobreposição entre as camadas

SELECT COUNT(*) AS registros_em_ambas

FROM nexo_staging.contratos AS s

INNER JOIN nexo_quarantine.contratos AS q
    ON s.contrato_id = q.contrato_id;


-- Conciliação individual dos identificadores

WITH destino AS (

    SELECT contrato_id
    FROM nexo_staging.contratos

    UNION ALL

    SELECT contrato_id
    FROM nexo_quarantine.contratos

),

resumo AS (

    SELECT contrato_id, COUNT(*) AS quantidade

    FROM destino

    GROUP BY contrato_id

)

SELECT COUNT(*) AS identificadores_divergentes

FROM nexo_staging.vw_contratos_tratados AS c

LEFT JOIN resumo AS r
    ON c.contrato_id = r.contrato_id

WHERE COALESCE(r.quantidade, 0) <> 1;


-- Conciliação com os valores originais tratados

SELECT

    (
        SELECT SUM(valor_contratado)
        FROM nexo_staging.vw_contratos_tratados
    ) - (

        (SELECT SUM(valor_contratado)
         FROM nexo_staging.contratos)

        +

        (SELECT SUM(valor_contratado)
         FROM nexo_quarantine.contratos)

    ) AS diferenca_financeira_origem;

-- =====================================================
-- VALIDAÇÃO FINAL DOS CONTRATOS
-- =====================================================

SELECT

    COUNT(*) AS contratos_validados,

    SUM(
        c.valor_contratado <> o.valor_aprovado
        OR o.valor_aprovado IS NULL
    ) AS valores_divergentes,

    SUM(
        c.taxa_mensal <> o.taxa_juros_mensal
        OR o.taxa_juros_mensal IS NULL
    ) AS taxas_divergentes,

    SUM(
        o.status_operacao <> 'LIBERADA'
    ) AS operacoes_nao_liberadas,

    SUM(c.taxa_recuperada)
        AS taxas_recuperadas

FROM nexo_staging.contratos AS c

INNER JOIN nexo_staging.operacoes_credito AS o
    ON c.operacao_id = o.operacao_id\G


-- Distribuição financeira por status

SELECT

    status_contrato,

    COUNT(*) AS quantidade,

    SUM(valor_contratado)
        AS total_contratado,

    ROUND(AVG(taxa_mensal), 4)
        AS taxa_media

FROM nexo_staging.contratos

GROUP BY status_contrato

ORDER BY quantidade DESC;


-- Valores financeiros por camada

SELECT

    'STAGING' AS camada,
    SUM(valor_contratado) AS total_contratado

FROM nexo_staging.contratos

UNION ALL

SELECT

    'QUARANTINE',
    SUM(valor_contratado)

FROM nexo_quarantine.contratos;

