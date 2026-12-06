-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- CAMADA: STAGING
-- TABELA: ANALISES_CREDITO
-- ETAPA 23: CRIAÇÃO DA TABELA
-- =====================================================

CREATE TABLE IF NOT EXISTS nexo_staging.analises_credito (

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

    -- Chave primária
    PRIMARY KEY (analise_id),

    -- Integridade referencial
    CONSTRAINT fk_analise_empresa
        FOREIGN KEY (empresa_id)
        REFERENCES nexo_staging.empresas(empresa_id),

    -- Validação do score
    CONSTRAINT chk_analise_score
        CHECK (score_credito BETWEEN 0 AND 1000),

    -- Validação do faturamento
    CONSTRAINT chk_analise_faturamento
        CHECK (faturamento_analisado > 0),

    -- Validação do endividamento
    CONSTRAINT chk_analise_endividamento
        CHECK (endividamento_total >= 0),

    -- Validação do limite solicitado
    CONSTRAINT chk_analise_limite_solicitado
        CHECK (limite_solicitado > 0),

    -- Validação do limite aprovado
    CONSTRAINT chk_analise_limite_aprovado
        CHECK (
            limite_aprovado >= 0
            AND limite_aprovado <= limite_solicitado
        ),

    -- Categorias de risco permitidas
    CONSTRAINT chk_analise_risco
        CHECK (
            risco_credito IN (
                'BAIXO',
                'MÉDIO',
                'ALTO',
                'MUITO ALTO'
            )
        ),

    -- Status permitidos
    CONSTRAINT chk_analise_status
        CHECK (
            status_analise IN (
                'APROVADA',
                'REPROVADA',
                'EM ANÁLISE'
            )
        ),

    -- Coerência entre status e limite aprovado
    CONSTRAINT chk_analise_coerencia_financeira
        CHECK (

            (
                status_analise = 'APROVADA'
                AND limite_aprovado IS NOT NULL
                AND limite_aprovado > 0
            )

            OR

            (
                status_analise = 'REPROVADA'
                AND limite_aprovado IS NOT NULL
                AND limite_aprovado = 0
            )

            OR

            (
                status_analise = 'EM ANÁLISE'
                AND limite_aprovado IS NULL
            )
        ),

    -- Coerência dos motivos de reprovação
    CONSTRAINT chk_analise_motivo_reprovacao
        CHECK (

            (
                status_analise = 'REPROVADA'
                AND motivo_reprovacao IS NOT NULL
                AND CHAR_LENGTH(TRIM(motivo_reprovacao)) > 0
            )

            OR

            (
                status_analise IN (
                    'APROVADA',
                    'EM ANÁLISE'
                )
                AND motivo_reprovacao IS NULL
            )
        )

)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_0900_ai_ci;