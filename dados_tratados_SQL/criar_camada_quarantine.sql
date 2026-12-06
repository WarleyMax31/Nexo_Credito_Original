-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- ETAPA 22: CRIAÇÃO DA CAMADA QUARANTINE
-- =====================================================

CREATE DATABASE IF NOT EXISTS nexo_quarantine

    DEFAULT CHARACTER SET utf8mb4

    COLLATE utf8mb4_0900_ai_ci;

-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- CAMADA: QUARANTINE
-- TABELA: ANALISES_CREDITO
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_quarantine.analises_credito (

    analise_id CHAR(7) NOT NULL,

    empresa_id CHAR(7) NOT NULL,

    data_analise DATE NOT NULL,

    faturamento_analisado DECIMAL(18,2) NULL,

    endividamento_total DECIMAL(18,2) NOT NULL,

    score_credito SMALLINT UNSIGNED NOT NULL,

    risco_credito VARCHAR(20) NOT NULL,

    limite_solicitado DECIMAL(18,2) NOT NULL,

    limite_aprovado DECIMAL(18,2) NULL,

    status_analise VARCHAR(20) NOT NULL,

    motivo_reprovacao VARCHAR(100) NULL,

    diagnostico_qualidade VARCHAR(100) NOT NULL,

    data_quarentena DATETIME NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (analise_id)

)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;