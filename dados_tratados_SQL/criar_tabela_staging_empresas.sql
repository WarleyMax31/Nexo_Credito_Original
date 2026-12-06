-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- CAMADA: STAGING
-- TABELA: EMPRESAS
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_staging.empresas (

    empresa_id CHAR(7) NOT NULL,
    razao_social VARCHAR(150) NOT NULL,
    nome_fantasia VARCHAR(100) NOT NULL,
    cnpj_ficticio CHAR(14) NOT NULL,
    setor_economico VARCHAR(100) NOT NULL,
    porte_empresa VARCHAR(20) NOT NULL,
    cidade VARCHAR(100) NULL,
    estado CHAR(2) NOT NULL,
    data_abertura DATE NOT NULL,
    faturamento_anual DECIMAL(18,2) NULL,
    quantidade_funcionarios SMALLINT UNSIGNED NOT NULL,
    situacao_cadastral VARCHAR(20) NOT NULL,
    data_cadastro DATE NOT NULL,

    PRIMARY KEY (empresa_id)

)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;