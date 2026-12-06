-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- TABELA: OPERACOES_CREDITO
-- MODELAGEM E CARREGAMENTO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS nexo_staging.operacoes_credito (

    operacao_id CHAR(7) NOT NULL,
    empresa_id CHAR(7) NOT NULL,
    analise_id CHAR(7) NOT NULL,

    tipo_operacao VARCHAR(100) NOT NULL,

    data_solicitacao DATE NOT NULL,
    data_aprovacao DATE NULL,
    data_liberacao DATE NULL,

    valor_solicitado DECIMAL(18,2) NOT NULL,
    valor_aprovado DECIMAL(18,2) NULL,
    taxa_juros_mensal DECIMAL(12,6) NULL,

    prazo_meses SMALLINT UNSIGNED NOT NULL,
    valor_total_contratado DECIMAL(18,2) NULL,

    status_operacao VARCHAR(30) NOT NULL,

    -- Rastreabilidade das recuperações

    empresa_id_original CHAR(7) NULL,
    status_original VARCHAR(30) NULL,

    empresa_recuperada BOOLEAN NOT NULL DEFAULT FALSE,
    status_recuperado BOOLEAN NOT NULL DEFAULT FALSE,

    data_status_historico DATE NULL,
    alertas_qualidade VARCHAR(255) NULL,

    PRIMARY KEY (operacao_id),

    CONSTRAINT fk_operacao_empresa
        FOREIGN KEY (empresa_id)
        REFERENCES nexo_staging.empresas(empresa_id),

    CONSTRAINT fk_operacao_analise
        FOREIGN KEY (analise_id)
        REFERENCES nexo_staging.analises_credito(analise_id),

    CONSTRAINT chk_operacao_valor_solicitado
        CHECK (valor_solicitado > 0),

    CONSTRAINT chk_operacao_valor_aprovado
        CHECK (
            valor_aprovado >= 0
            AND valor_aprovado <= valor_solicitado
        ),

    CONSTRAINT chk_operacao_valor_contratado
        CHECK (
            valor_total_contratado >= 0
            AND valor_total_contratado >= valor_aprovado
        ),

    CONSTRAINT chk_operacao_taxa
        CHECK (taxa_juros_mensal >= 0),

    CONSTRAINT chk_operacao_prazo
        CHECK (prazo_meses > 0),

    CONSTRAINT chk_operacao_data_aprovacao
        CHECK (
            data_aprovacao >= data_solicitacao
        ),

    CONSTRAINT chk_operacao_data_liberacao
        CHECK (
            data_liberacao IS NULL
            OR (
                data_aprovacao IS NOT NULL
                AND data_liberacao >= data_aprovacao
            )
        ),

    CONSTRAINT chk_operacao_status
        CHECK (
            status_operacao IN (
                'LIBERADA',
                'APROVADA',
                'REPROVADA',
                'CANCELADA',
                'EM ANÁLISE'
            )
        ),

    CONSTRAINT chk_operacao_liberada
        CHECK (
            status_operacao <> 'LIBERADA'
            OR (
                data_liberacao IS NOT NULL
                AND valor_aprovado IS NOT NULL
                AND valor_aprovado > 0
                AND valor_total_contratado IS NOT NULL
                AND taxa_juros_mensal IS NOT NULL
            )
        ),

    CONSTRAINT chk_operacao_em_analise
        CHECK (
            status_operacao <> 'EM ANÁLISE'
            OR (
                data_aprovacao IS NULL
                AND data_liberacao IS NULL
            )
        )

)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

-- =====================================================
-- CRIAÇÃO DA TABELA QUARANTINE
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_quarantine.operacoes_credito (

    quarentena_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,

    operacao_id CHAR(7) NOT NULL,
    empresa_id CHAR(7) NULL,
    analise_id CHAR(7) NULL,

    tipo_operacao VARCHAR(100) NULL,

    data_solicitacao DATE NULL,
    data_aprovacao DATE NULL,
    data_liberacao DATE NULL,

    valor_solicitado DECIMAL(18,2) NULL,
    valor_aprovado DECIMAL(18,2) NULL,
    taxa_juros_mensal DECIMAL(12,6) NULL,

    prazo_meses INT NULL,
    valor_total_contratado DECIMAL(18,2) NULL,

    status_operacao VARCHAR(30) NULL,

    empresa_id_original CHAR(7) NULL,
    status_original VARCHAR(30) NULL,

    empresa_recuperada BOOLEAN NOT NULL,
    status_recuperado BOOLEAN NOT NULL,

    data_status_historico DATE NULL,

    quantidade_versoes INT NOT NULL,
    origem_analise VARCHAR(20) NOT NULL,

    diagnostico_qualidade TEXT NOT NULL,
    alertas_qualidade VARCHAR(255) NULL,

    data_quarentena DATETIME NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (quarentena_id),

    INDEX idx_quarantine_operacao (operacao_id),

    INDEX idx_quarantine_analise (analise_id)

)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;

-- =====================================================
-- CARREGAMENTO TRANSACIONAL
-- =====================================================

START TRANSACTION;

-- Registros consistentes

INSERT INTO nexo_staging.operacoes_credito (

    operacao_id,
    empresa_id,
    analise_id,
    tipo_operacao,
    data_solicitacao,
    data_aprovacao,
    data_liberacao,
    valor_solicitado,
    valor_aprovado,
    taxa_juros_mensal,
    prazo_meses,
    valor_total_contratado,
    status_operacao,
    empresa_id_original,
    status_original,
    empresa_recuperada,
    status_recuperado,
    data_status_historico,
    alertas_qualidade

)

SELECT

    operacao_id,
    empresa_id_recuperada,
    analise_id,
    tipo_operacao,
    data_solicitacao,
    data_aprovacao,
    data_liberacao,
    valor_solicitado,
    valor_aprovado,
    taxa_juros_mensal,
    prazo_meses,
    valor_total_contratado,
    status_final,
    empresa_id_original,
    status_operacao,
    empresa_recuperada,
    status_foi_recuperado,
    data_status_historico,
    NULLIF(alertas_qualidade, '')

FROM nexo_staging.vw_operacoes_credito_final

WHERE destino_final = 'STAGING';


-- Registros inconsistentes

INSERT INTO nexo_quarantine.operacoes_credito (

    operacao_id,
    empresa_id,
    analise_id,
    tipo_operacao,
    data_solicitacao,
    data_aprovacao,
    data_liberacao,
    valor_solicitado,
    valor_aprovado,
    taxa_juros_mensal,
    prazo_meses,
    valor_total_contratado,
    status_operacao,
    empresa_id_original,
    status_original,
    empresa_recuperada,
    status_recuperado,
    data_status_historico,
    quantidade_versoes,
    origem_analise,
    diagnostico_qualidade,
    alertas_qualidade

)

SELECT

    operacao_id,
    empresa_id_recuperada,
    analise_id,
    tipo_operacao,
    data_solicitacao,
    data_aprovacao,
    data_liberacao,
    valor_solicitado,
    valor_aprovado,
    taxa_juros_mensal,
    prazo_meses,
    valor_total_contratado,
    status_final,
    empresa_id_original,
    status_operacao,
    empresa_recuperada,
    status_foi_recuperado,
    data_status_historico,
    quantidade_versoes,
    origem_analise,
    diagnostico_final,
    NULLIF(alertas_qualidade, '')

FROM nexo_staging.vw_operacoes_credito_final

WHERE destino_final = 'QUARANTINE';

-- =====================================================
-- AUDITORIA QUANTITATIVA E FINANCEIRA
-- =====================================================

WITH destino AS (

    SELECT
        operacao_id,
        valor_solicitado,
        valor_aprovado,
        valor_total_contratado,
        taxa_juros_mensal,
        prazo_meses

    FROM nexo_staging.operacoes_credito

    UNION ALL

    SELECT
        operacao_id,
        valor_solicitado,
        valor_aprovado,
        valor_total_contratado,
        taxa_juros_mensal,
        prazo_meses

    FROM nexo_quarantine.operacoes_credito

),

origem AS (

    SELECT
        COUNT(*) AS quantidade,
        COUNT(DISTINCT operacao_id) AS operacoes,
        SUM(valor_solicitado) AS solicitado,
        SUM(valor_aprovado) AS aprovado,
        SUM(valor_total_contratado) AS contratado,
        SUM(taxa_juros_mensal) AS taxas,
        SUM(prazo_meses) AS prazos

    FROM nexo_staging.vw_operacoes_credito_final

)

SELECT

    o.quantidade - COUNT(*)
        AS diferenca_registros,

    o.operacoes - COUNT(DISTINCT d.operacao_id)
        AS diferenca_operacoes,

    o.solicitado - SUM(d.valor_solicitado)
        AS diferenca_solicitado,

    o.aprovado - SUM(d.valor_aprovado)
        AS diferenca_aprovado,

    o.contratado - SUM(d.valor_total_contratado)
        AS diferenca_contratado,

    o.taxas - SUM(d.taxa_juros_mensal)
        AS diferenca_taxas,

    o.prazos - SUM(d.prazo_meses)
        AS diferenca_prazos

FROM destino AS d

CROSS JOIN origem AS o

GROUP BY
    o.quantidade,
    o.operacoes,
    o.solicitado,
    o.aprovado,
    o.contratado,
    o.taxas,
    o.prazos\G


-- Distribuição dos registros físicos

SELECT
    'RAW' AS camada,
    COUNT(*) AS registros,
    COUNT(DISTINCT TRIM(UPPER(operacao_id)))
        AS operacoes_distintas

FROM nexo_raw.operacoes_credito

UNION ALL

SELECT
    'STAGING',
    COUNT(*),
    COUNT(DISTINCT operacao_id)

FROM nexo_staging.operacoes_credito

UNION ALL

SELECT
    'QUARANTINE',
    COUNT(*),
    COUNT(DISTINCT operacao_id)

FROM nexo_quarantine.operacoes_credito;


-- Verificação de sobreposição entre as camadas

SELECT COUNT(*) AS registros_em_ambas

FROM nexo_staging.operacoes_credito AS s

INNER JOIN nexo_quarantine.operacoes_credito AS q
    ON s.operacao_id = q.operacao_id;


-- Conciliação individual por identificador

WITH origem AS (

    SELECT
        operacao_id,
        COUNT(*) AS quantidade

    FROM nexo_staging.vw_operacoes_credito_final
    GROUP BY operacao_id

),

destinos AS (

    SELECT operacao_id
    FROM nexo_staging.operacoes_credito

    UNION ALL

    SELECT operacao_id
    FROM nexo_quarantine.operacoes_credito

),

resumo_destinos AS (

    SELECT
        operacao_id,
        COUNT(*) AS quantidade

    FROM destinos
    GROUP BY operacao_id

)

SELECT COUNT(*) AS identificadores_divergentes

FROM origem AS o

LEFT JOIN resumo_destinos AS d
    ON o.operacao_id = d.operacao_id

WHERE o.quantidade <> COALESCE(d.quantidade, 0);


-- Validação da empresa associada à análise

SELECT COUNT(*) AS empresas_divergentes

FROM nexo_staging.operacoes_credito AS o

INNER JOIN nexo_staging.analises_credito AS a
    ON o.analise_id = a.analise_id

WHERE o.empresa_id <> a.empresa_id;


-- Validação dos dados recuperados

SELECT
    SUM(empresa_recuperada) AS empresas_recuperadas,
    SUM(status_recuperado) AS status_recuperados

FROM nexo_staging.operacoes_credito;