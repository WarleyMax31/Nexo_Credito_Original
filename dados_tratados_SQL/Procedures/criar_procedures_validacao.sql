-- =====================================================
-- PROJETO: NEXO CREDITO
-- PROCEDURE: INTEGRIDADE REFERENCIAL
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

USE nexo_utils;

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_validar_referencias$$

CREATE PROCEDURE sp_validar_referencias(

    IN p_schema_origem VARCHAR(64),
    IN p_tabela_origem VARCHAR(64),
    IN p_coluna_origem VARCHAR(64),

    IN p_schema_destino VARCHAR(64),
    IN p_tabela_destino VARCHAR(64),
    IN p_coluna_destino VARCHAR(64)

)
SQL SECURITY INVOKER
READS SQL DATA

BEGIN

    DECLARE v_origem VARCHAR(270);
    DECLARE v_destino VARCHAR(270);
    DECLARE v_coluna_origem VARCHAR(140);
    DECLARE v_coluna_destino VARCHAR(140);

    -- Validar coluna de origem

    IF NOT EXISTS (

        SELECT 1
        FROM information_schema.COLUMNS

        WHERE TABLE_SCHEMA = p_schema_origem
            AND TABLE_NAME = p_tabela_origem
            AND COLUMN_NAME = p_coluna_origem

    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Tabela ou coluna de origem inexistente';

    END IF;


    -- Validar coluna de destino

    IF NOT EXISTS (

        SELECT 1
        FROM information_schema.COLUMNS

        WHERE TABLE_SCHEMA = p_schema_destino
            AND TABLE_NAME = p_tabela_destino
            AND COLUMN_NAME = p_coluna_destino

    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Tabela ou coluna de destino inexistente';

    END IF;


    -- Preparar identificadores

    SET v_origem = CONCAT(

        '`', REPLACE(p_schema_origem, '`', '``'),
        '`.`', REPLACE(p_tabela_origem, '`', '``'),
        '`'

    );

    SET v_destino = CONCAT(

        '`', REPLACE(p_schema_destino, '`', '``'),
        '`.`', REPLACE(p_tabela_destino, '`', '``'),
        '`'

    );

    SET v_coluna_origem = CONCAT(
        '`',
        REPLACE(p_coluna_origem, '`', '``'),
        '`'
    );

    SET v_coluna_destino = CONCAT(
        '`',
        REPLACE(p_coluna_destino, '`', '``'),
        '`'
    );


    -- Construir consulta dinamica

    SET @sql_referencias = CONCAT(

        'WITH origem AS (',

            'SELECT ',
            'nexo_utils.fn_tratar_identificador(',
            v_coluna_origem,
            ') AS identificador ',

            'FROM ', v_origem,

        '), destino AS (',

            'SELECT DISTINCT ',
            'nexo_utils.fn_tratar_identificador(',
            v_coluna_destino,
            ') AS identificador ',

            'FROM ', v_destino,

        ') ',

        'SELECT ',

            'COUNT(*) AS total_registros, ',

            'COALESCE(SUM(o.identificador IS NULL), 0) ',
            'AS referencias_ausentes, ',

            'COALESCE(SUM(d.identificador IS NOT NULL), 0) ',
            'AS referencias_validas, ',

            'COALESCE(SUM(',
                'o.identificador IS NOT NULL ',
                'AND d.identificador IS NULL',
            '), 0) AS referencias_orfas, ',

            'ROUND(100.0 * ',
                'SUM(d.identificador IS NOT NULL) ',
                '/ NULLIF(COUNT(*), 0), 2',
            ') AS percentual_validas ',

        'FROM origem AS o ',

        'LEFT JOIN destino AS d ',
            'ON o.identificador = d.identificador'

    );


    PREPARE stmt FROM @sql_referencias;

    EXECUTE stmt;

    DEALLOCATE PREPARE stmt;

END$$

DELIMITER ;