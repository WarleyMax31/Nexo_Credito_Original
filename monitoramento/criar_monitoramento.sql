-- =====================================================
-- PROJETO: NEXO CREDITO
-- CAMADA DE MONITORAMENTO ELT
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE DATABASE IF NOT EXISTS nexo_monitoramento

    DEFAULT CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;

USE nexo_monitoramento;

CREATE TABLE IF NOT EXISTS controle_processamento (

    processamento_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    nome_tabela VARCHAR(64) NOT NULL,

    data_inicio DATETIME(6) NOT NULL
        DEFAULT CURRENT_TIMESTAMP(6),

    data_fim DATETIME(6) NULL,

    status_processamento ENUM(
        'EM_EXECUCAO',
        'CONCLUIDO',
        'FALHA',
        'CANCELADO'
    ) NOT NULL DEFAULT 'EM_EXECUCAO',

    registros_raw BIGINT UNSIGNED NULL,

    registros_staging BIGINT UNSIGNED NULL,

    registros_quarantine BIGINT UNSIGNED NULL,

    registros_consolidados BIGINT UNSIGNED NULL,

    registros_recuperados BIGINT UNSIGNED NULL,

    observacao TEXT NULL,

    PRIMARY KEY (processamento_id),

    INDEX idx_processamento_tabela (nome_tabela),

    INDEX idx_processamento_status (
        status_processamento
    ),

    INDEX idx_processamento_data (data_inicio)

)
ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS auditoria_qualidade (

    auditoria_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    processamento_id BIGINT UNSIGNED NOT NULL,

    tipo_auditoria ENUM(
        'QUANTITATIVA',
        'FINANCEIRA',
        'REFERENCIAL',
        'DUPLICIDADE',
        'COMPLETUDE',
        'REGRA_NEGOCIO'
    ) NOT NULL,

    nome_validacao VARCHAR(150) NOT NULL,

    coluna_validada VARCHAR(64) NULL,

    valor_esperado DECIMAL(38,6) NULL,

    valor_encontrado DECIMAL(38,6) NULL,

    diferenca DECIMAL(38,6) NULL,

    resultado ENUM(
        'APROVADO',
        'REPROVADO',
        'ALERTA'
    ) NOT NULL,

    detalhes TEXT NULL,

    data_auditoria DATETIME(6) NOT NULL
        DEFAULT CURRENT_TIMESTAMP(6),

    PRIMARY KEY (auditoria_id),

    CONSTRAINT fk_auditoria_processamento

        FOREIGN KEY (processamento_id)

        REFERENCES controle_processamento (
            processamento_id
        ),

    INDEX idx_auditoria_resultado (resultado)

)
ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS log_erros (

    erro_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    processamento_id BIGINT UNSIGNED NOT NULL,

    etapa VARCHAR(100) NOT NULL,

    codigo_erro VARCHAR(30) NULL,

    mensagem_erro TEXT NOT NULL,

    arquivo_origem VARCHAR(255) NULL,

    data_erro DATETIME(6) NOT NULL
        DEFAULT CURRENT_TIMESTAMP(6),

    PRIMARY KEY (erro_id),

    CONSTRAINT fk_erro_processamento

        FOREIGN KEY (processamento_id)

        REFERENCES controle_processamento (
            processamento_id
        )

)
ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS regras_qualidade (

    regra_id BIGINT UNSIGNED
        NOT NULL AUTO_INCREMENT,

    codigo_regra VARCHAR(50) NOT NULL,

    nome_tabela VARCHAR(64) NOT NULL,

    coluna_validada VARCHAR(64) NULL,

    nome_regra VARCHAR(150) NOT NULL,

    descricao_regra TEXT NOT NULL,

    severidade ENUM(
        'INFORMATIVA',
        'ALERTA',
        'CRITICA'
    ) NOT NULL,

    acao ENUM(
        'REGISTRAR',
        'SINALIZAR',
        'QUARENTENA',
        'BLOQUEAR_CARGA'
    ) NOT NULL,

    ativa BOOLEAN NOT NULL DEFAULT TRUE,

    data_criacao DATETIME NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (regra_id),

    UNIQUE KEY uk_codigo_regra (codigo_regra),

    INDEX idx_regra_tabela (nome_tabela)

)
ENGINE = InnoDB;

-- =====================================================
-- VIEW DE MONITORAMENTO DO PIPELINE
-- =====================================================

CREATE OR REPLACE VIEW vw_monitoramento_processamento AS

SELECT

    processamento_id,

    nome_tabela,

    data_inicio,

    data_fim,

    status_processamento,

    registros_raw,

    registros_staging,

    registros_quarantine,

    registros_consolidados,

    registros_recuperados,

    registros_staging
        + registros_quarantine
        + registros_consolidados
        AS total_processado,

    registros_raw - (

        registros_staging
        + registros_quarantine
        + registros_consolidados

    ) AS diferenca_registros,

    ROUND(
        100.0 * registros_staging
        / NULLIF(registros_raw, 0),
        2
    ) AS percentual_staging,

    ROUND(
        100.0 * registros_quarantine
        / NULLIF(registros_raw, 0),
        2
    ) AS percentual_quarantine,

    ROUND(

        TIMESTAMPDIFF(
            MICROSECOND,
            data_inicio,
            data_fim
        ) / 1000000.0,

        3

    ) AS tempo_processamento_segundos,

    observacao

FROM nexo_monitoramento.controle_processamento;