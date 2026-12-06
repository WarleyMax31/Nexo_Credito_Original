-- =====================================================
-- PROJETO: NEXO CREDITO
-- CAMADA: NEXO_UTILS
-- PROCEDURES DE DIAGNOSTICO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

USE nexo_utils;

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_diagnosticar_tabela$$

CREATE PROCEDURE sp_diagnosticar_tabela(

    IN p_schema VARCHAR(64),
    IN p_tabela VARCHAR(64)

)
SQL SECURITY INVOKER
READS SQL DATA

BEGIN

    -- Validar a existencia da tabela

    IF NOT EXISTS (

        SELECT 1
        FROM information_schema.TABLES

        WHERE TABLE_SCHEMA = p_schema
            AND TABLE_NAME = p_tabela

    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tabela inexistente';

    END IF;


    -- Quantidade de registros

    SET @sql_diagnostico = CONCAT(

        'SELECT COUNT(*) AS total_registros FROM `',

        REPLACE(p_schema, '`', '``'),

        '`.`',

        REPLACE(p_tabela, '`', '``'),

        '`'

    );

    PREPARE stmt FROM @sql_diagnostico;

    EXECUTE stmt;

    DEALLOCATE PREPARE stmt;


    -- Resumo estrutural

    SELECT

        TABLE_SCHEMA AS banco,
        TABLE_NAME AS tabela,
        COUNT(*) AS total_colunas

    FROM information_schema.COLUMNS

    WHERE TABLE_SCHEMA = p_schema
        AND TABLE_NAME = p_tabela

    GROUP BY TABLE_SCHEMA, TABLE_NAME;


    -- Estrutura detalhada

    SELECT

        ORDINAL_POSITION AS posicao,
        COLUMN_NAME AS coluna,
        COLUMN_TYPE AS tipo_dado,
        IS_NULLABLE AS permite_nulo,
        COLUMN_KEY AS chave

    FROM information_schema.COLUMNS

    WHERE TABLE_SCHEMA = p_schema
        AND TABLE_NAME = p_tabela

    ORDER BY ORDINAL_POSITION;

END$$

DELIMITER ;


-- =====================================================
-- PROCEDURE: VALORES AUSENTES
-- =====================================================

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_verificar_nulos$$

CREATE PROCEDURE sp_verificar_nulos(

    IN p_schema VARCHAR(64),
    IN p_tabela VARCHAR(64)

)
SQL SECURITY INVOKER
READS SQL DATA

BEGIN

    DECLARE v_fim BOOLEAN DEFAULT FALSE;
    DECLARE v_coluna VARCHAR(64);
    DECLARE v_tipo VARCHAR(64);
    DECLARE v_campo VARCHAR(140);
    DECLARE v_condicao TEXT;
    DECLARE v_sql LONGTEXT DEFAULT '';

    DECLARE cursor_colunas CURSOR FOR

        SELECT COLUMN_NAME, DATA_TYPE

        FROM information_schema.COLUMNS

        WHERE TABLE_SCHEMA = p_schema
            AND TABLE_NAME = p_tabela

        ORDER BY ORDINAL_POSITION;

    DECLARE CONTINUE HANDLER FOR NOT FOUND
        SET v_fim = TRUE;


    IF NOT EXISTS (

        SELECT 1
        FROM information_schema.TABLES

        WHERE TABLE_SCHEMA = p_schema
            AND TABLE_NAME = p_tabela

    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tabela inexistente';

    END IF;


    OPEN cursor_colunas;

    leitura: LOOP

        FETCH cursor_colunas
        INTO v_coluna, v_tipo;

        IF v_fim THEN
            LEAVE leitura;
        END IF;

        SET v_campo = CONCAT(
            '`',
            REPLACE(v_coluna, '`', '``'),
            '`'
        );

        IF v_tipo IN (

            'char', 'varchar',
            'tinytext', 'text',
            'mediumtext', 'longtext'

        ) THEN

            SET v_condicao = CONCAT(

                '(',
                v_campo,
                ' IS NULL OR TRIM(',
                v_campo,
                ') = '''')'

            );

        ELSE

            SET v_condicao = CONCAT(
                v_campo,
                ' IS NULL'
            );

        END IF;


        SET v_sql = CONCAT(

            v_sql,

            IF(v_sql = '', '', ' UNION ALL '),

            'SELECT ',

            'CONVERT(0x',
            HEX(v_coluna),
            ' USING utf8mb4) AS coluna, ',

            'COUNT(*) AS total_registros, ',

            'COALESCE(SUM(',
            v_condicao,
            '), 0) AS valores_ausentes, ',

            'ROUND(100.0 * COALESCE(SUM(',
            v_condicao,
            '), 0) / NULLIF(COUNT(*), 0), 2) ',
            'AS percentual_ausente ',

            'FROM `',
            REPLACE(p_schema, '`', '``'),
            '`.`',
            REPLACE(p_tabela, '`', '``'),
            '`'

        );

    END LOOP;

    CLOSE cursor_colunas;


    SET @sql_nulos = v_sql;

    PREPARE stmt FROM @sql_nulos;

    EXECUTE stmt;

    DEALLOCATE PREPARE stmt;

END$$

DELIMITER ;

-- =====================================================
-- PROCEDURE: DUPLICIDADES DE IDENTIFICADORES
-- =====================================================

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_verificar_duplicidades$$

CREATE PROCEDURE sp_verificar_duplicidades(

    IN p_schema VARCHAR(64),
    IN p_tabela VARCHAR(64),
    IN p_coluna VARCHAR(64)

)
SQL SECURITY INVOKER
READS SQL DATA

BEGIN

    DECLARE v_tabela VARCHAR(270);
    DECLARE v_coluna VARCHAR(140);

    IF NOT EXISTS (

        SELECT 1

        FROM information_schema.COLUMNS

        WHERE TABLE_SCHEMA = p_schema
            AND TABLE_NAME = p_tabela
            AND COLUMN_NAME = p_coluna

    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tabela ou coluna inexistente';

    END IF;


    SET v_tabela = CONCAT(

        '`',
        REPLACE(p_schema, '`', '``'),
        '`.`',
        REPLACE(p_tabela, '`', '``'),
        '`'

    );

    SET v_coluna = CONCAT(

        '`',
        REPLACE(p_coluna, '`', '``'),
        '`'

    );


    -- Resumo das duplicidades

    SET @sql_duplicidades = CONCAT(

        'SELECT ',

        'COUNT(*) AS ids_duplicados, ',

        'COALESCE(SUM(quantidade - 1), 0) ',
        'AS registros_excedentes, ',

        'COALESCE(SUM(quantidade), 0) ',
        'AS registros_envolvidos ',

        'FROM (',

        'SELECT nexo_utils.fn_tratar_identificador(',
        v_coluna,
        ') AS identificador, ',

        'COUNT(*) AS quantidade ',

        'FROM ',
        v_tabela,

        ' GROUP BY identificador ',

        'HAVING identificador IS NOT NULL ',
        'AND COUNT(*) > 1',

        ') AS duplicidades'

    );

    PREPARE stmt FROM @sql_duplicidades;

    EXECUTE stmt;

    DEALLOCATE PREPARE stmt;


    -- Identificadores duplicados

    SET @sql_detalhes = CONCAT(

        'SELECT nexo_utils.fn_tratar_identificador(',
        v_coluna,
        ') AS identificador, ',

        'COUNT(*) AS quantidade ',

        'FROM ',
        v_tabela,

        ' GROUP BY identificador ',

        'HAVING identificador IS NOT NULL ',
        'AND COUNT(*) > 1 ',

        'ORDER BY quantidade DESC, identificador'

    );

    PREPARE stmt FROM @sql_detalhes;

    EXECUTE stmt;

    DEALLOCATE PREPARE stmt;

END$$

DELIMITER ;