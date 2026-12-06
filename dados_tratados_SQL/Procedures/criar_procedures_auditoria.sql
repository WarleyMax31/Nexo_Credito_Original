-- =====================================================
-- PROJETO: NEXO CREDITO
-- PROCEDURES DE AUDITORIA
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

USE nexo_utils;

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_auditar_carga$$

CREATE PROCEDURE sp_auditar_carga(

    IN p_tabela VARCHAR(64)

)
SQL SECURITY INVOKER
READS SQL DATA

BEGIN

    DECLARE v_tabela VARCHAR(140);
    DECLARE v_raw BIGINT;
    DECLARE v_staging BIGINT;
    DECLARE v_quarantine BIGINT;

    -- Validar a existencia das tres tabelas

    IF (

        SELECT COUNT(*)

        FROM information_schema.TABLES

        WHERE TABLE_NAME = p_tabela

            AND TABLE_SCHEMA IN (
                'nexo_raw',
                'nexo_staging',
                'nexo_quarantine'
            )

    ) <> 3 THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Tabela ausente em uma das camadas';

    END IF;


    SET v_tabela = CONCAT(
        '`',
        REPLACE(p_tabela, '`', '``'),
        '`'
    );


    -- Contagem automatizada

    SET @sql_auditoria = CONCAT(

        'SELECT ',

        '(SELECT COUNT(*) FROM nexo_raw.',
        v_tabela, '), ',

        '(SELECT COUNT(*) FROM nexo_staging.',
        v_tabela, '), ',

        '(SELECT COUNT(*) FROM nexo_quarantine.',
        v_tabela, ') ',

        'INTO @total_raw, ',
        '@total_staging, @total_quarantine'

    );


    PREPARE stmt FROM @sql_auditoria;

    EXECUTE stmt;

    DEALLOCATE PREPARE stmt;


    SET v_raw = @total_raw;
    SET v_staging = @total_staging;
    SET v_quarantine = @total_quarantine;


    -- Resultado da auditoria

    SELECT

        p_tabela AS tabela,

        v_raw AS registros_raw,

        v_staging AS registros_staging,

        v_quarantine AS registros_quarantine,

        v_staging + v_quarantine
            AS total_processado,

        v_raw - (v_staging + v_quarantine)
            AS diferenca_registros,

        ROUND(
            100.0 * v_staging / NULLIF(v_raw, 0),
            2
        ) AS percentual_staging,

        ROUND(
            100.0 * v_quarantine / NULLIF(v_raw, 0),
            2
        ) AS percentual_quarantine,

        CASE

            WHEN v_raw = v_staging + v_quarantine
                THEN 'APROVADO'

            ELSE 'REPROVADO'

        END AS resultado_quantitativo;

END$$

DELIMITER ;

-- =====================================================
-- PROCEDURE: CONCILIACAO FINANCEIRA
-- =====================================================

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_auditar_valores$$

CREATE PROCEDURE sp_auditar_valores(

    IN p_origem VARCHAR(64),
    IN p_tabela VARCHAR(64),
    IN p_coluna VARCHAR(64)

)
SQL SECURITY INVOKER
READS SQL DATA

BEGIN

    DECLARE v_origem VARCHAR(140);
    DECLARE v_tabela VARCHAR(140);
    DECLARE v_coluna VARCHAR(140);

    -- Validar colunas numericas

    IF (

        SELECT COUNT(*)

        FROM information_schema.COLUMNS

        WHERE COLUMN_NAME = p_coluna

        AND DATA_TYPE IN (
            'decimal', 'numeric',
            'tinyint', 'smallint',
            'mediumint', 'int', 'bigint'
        )

        AND (

            (
                TABLE_SCHEMA = 'nexo_staging'
                AND TABLE_NAME = p_origem
            )

            OR (

                TABLE_SCHEMA IN (
                    'nexo_staging',
                    'nexo_quarantine'
                )

                AND TABLE_NAME = p_tabela

            )

        )

    ) <> 3 THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Coluna numerica ausente ou invalida';

    END IF;


    SET v_origem = CONCAT(
        '`', REPLACE(p_origem, '`', '``'), '`'
    );

    SET v_tabela = CONCAT(
        '`', REPLACE(p_tabela, '`', '``'), '`'
    );

    SET v_coluna = CONCAT(
        '`', REPLACE(p_coluna, '`', '``'), '`'
    );


    SET @sql_valores = CONCAT(

        'WITH origem AS (',

            'SELECT ',
            'COALESCE(SUM(', v_coluna, '), 0) AS total, ',
            'COUNT(', v_coluna, ') AS preenchidos ',
            'FROM nexo_staging.', v_origem,

        '), staging AS (',

            'SELECT ',
            'COALESCE(SUM(', v_coluna, '), 0) AS total, ',
            'COUNT(', v_coluna, ') AS preenchidos ',
            'FROM nexo_staging.', v_tabela,

        '), quarantine AS (',

            'SELECT ',
            'COALESCE(SUM(', v_coluna, '), 0) AS total, ',
            'COUNT(', v_coluna, ') AS preenchidos ',
            'FROM nexo_quarantine.', v_tabela,

        ') ',

        'SELECT ',

            'o.total AS valor_origem, ',

            's.total AS valor_staging, ',

            'q.total AS valor_quarantine, ',

            's.total + q.total AS valor_processado, ',

            'o.total - (s.total + q.total) ',
                'AS diferenca_financeira, ',

            'o.preenchidos - ',
            '(s.preenchidos + q.preenchidos) ',
                'AS diferenca_preenchidos, ',

            'CASE WHEN ',
                'o.total = s.total + q.total ',
                'AND o.preenchidos = ',
                    's.preenchidos + q.preenchidos ',
                'THEN ''APROVADO'' ',
                'ELSE ''REPROVADO'' ',
            'END AS resultado_conciliacao ',

        'FROM origem AS o ',

        'CROSS JOIN staging AS s ',

        'CROSS JOIN quarantine AS q'

    );


    PREPARE stmt FROM @sql_valores;

    EXECUTE stmt;

    DEALLOCATE PREPARE stmt;

END$$

DELIMITER ;


