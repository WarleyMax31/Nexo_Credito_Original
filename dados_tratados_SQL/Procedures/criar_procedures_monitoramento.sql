-- =====================================================
-- PROJETO: NEXO CREDITO
-- PROCEDURES DE MONITORAMENTO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

USE nexo_utils;

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_iniciar_processamento$$

CREATE PROCEDURE sp_iniciar_processamento(

    IN p_tabela VARCHAR(64),
    IN p_observacao TEXT,

    OUT p_processamento_id BIGINT UNSIGNED

)
SQL SECURITY INVOKER
MODIFIES SQL DATA

BEGIN

    IF NOT EXISTS (

        SELECT 1
        FROM information_schema.TABLES

        WHERE TABLE_SCHEMA = 'nexo_raw'
            AND TABLE_NAME = p_tabela

    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tabela RAW inexistente';

    END IF;


    INSERT INTO nexo_monitoramento.controle_processamento (

        nome_tabela,
        status_processamento,
        observacao

    )

    VALUES (

        p_tabela,
        'EM_EXECUCAO',
        p_observacao

    );


    SET p_processamento_id = LAST_INSERT_ID();

END$$

DELIMITER ;

-- =====================================================
-- FINALIZACAO DO PROCESSAMENTO
-- =====================================================

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_finalizar_processamento$$

CREATE PROCEDURE sp_finalizar_processamento(

    IN p_processamento_id BIGINT UNSIGNED,

    IN p_status VARCHAR(20),

    IN p_raw BIGINT UNSIGNED,
    IN p_staging BIGINT UNSIGNED,
    IN p_quarantine BIGINT UNSIGNED,
    IN p_consolidados BIGINT UNSIGNED,
    IN p_recuperados BIGINT UNSIGNED,

    IN p_observacao TEXT

)
SQL SECURITY INVOKER
MODIFIES SQL DATA

BEGIN

    IF p_status IS NULL
        OR p_status NOT IN (
            'CONCLUIDO',
            'FALHA',
            'CANCELADO'
        )
    THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Status final invalido';

    END IF;


    IF p_status = 'CONCLUIDO' THEN

        IF p_raw IS NULL
            OR p_staging IS NULL
            OR p_quarantine IS NULL
            OR p_consolidados IS NULL
            OR p_recuperados IS NULL
            OR p_raw <> (
                p_staging
                + p_quarantine
                + p_consolidados
            )
            OR p_recuperados > (
                p_staging + p_quarantine
            )
        THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'Contagens invalidas para finalizacao';

        END IF;

    END IF;


    UPDATE nexo_monitoramento.controle_processamento

    SET

        data_fim = CURRENT_TIMESTAMP(6),

        status_processamento = p_status,

        registros_raw = p_raw,

        registros_staging = p_staging,

        registros_quarantine = p_quarantine,

        registros_consolidados = p_consolidados,

        registros_recuperados = p_recuperados,

        observacao = COALESCE(
            p_observacao,
            observacao
        )

    WHERE processamento_id = p_processamento_id

        AND status_processamento = 'EM_EXECUCAO';


    IF ROW_COUNT() <> 1 THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Processamento inexistente ou ja finalizado';

    END IF;

END$$

DELIMITER ;

-- =====================================================
-- REGISTRO DE ERROS
-- =====================================================

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_registrar_erro$$

CREATE PROCEDURE sp_registrar_erro(

    IN p_processamento_id BIGINT UNSIGNED,

    IN p_etapa VARCHAR(100),

    IN p_codigo_erro VARCHAR(30),

    IN p_mensagem_erro TEXT,

    IN p_arquivo_origem VARCHAR(255)

)
SQL SECURITY INVOKER
MODIFIES SQL DATA

BEGIN

    INSERT INTO nexo_monitoramento.log_erros (

        processamento_id,
        etapa,
        codigo_erro,
        mensagem_erro,
        arquivo_origem

    )

    VALUES (

        p_processamento_id,
        p_etapa,
        p_codigo_erro,
        p_mensagem_erro,
        p_arquivo_origem

    );

END$$

DELIMITER ;

