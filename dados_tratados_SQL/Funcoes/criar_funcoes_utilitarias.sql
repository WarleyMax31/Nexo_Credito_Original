-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- CAMADA: UTILS
-- OBJETIVO: FUNÇÕES REUTILIZÁVEIS DE TRATAMENTO
-- =====================================================

USE nexo_utils;

DELIMITER $$

-- =====================================================
-- FUNÇÃO 01: TRATAMENTO DE TEXTOS
-- =====================================================

DROP FUNCTION IF EXISTS fn_tratar_texto$$

CREATE FUNCTION fn_tratar_texto(valor TEXT)
RETURNS TEXT
DETERMINISTIC
NO SQL
BEGIN

    RETURN NULLIF(
        UPPER(
            TRIM(
                REGEXP_REPLACE(
                    valor,
                    '[[:space:]]+',
                    ' '
                )
            )
        ),
        ''
    );

END$$


-- =====================================================
-- FUNÇÃO 02: TRATAMENTO DE IDENTIFICADORES
-- =====================================================

DROP FUNCTION IF EXISTS fn_tratar_identificador$$

CREATE FUNCTION fn_tratar_identificador(valor TEXT)
RETURNS TEXT
DETERMINISTIC
NO SQL
BEGIN

    RETURN NULLIF(
        UPPER(TRIM(valor)),
        ''
    );

END$$


-- =====================================================
-- FUNÇÃO 03: TRATAMENTO MONETÁRIO
-- =====================================================

DROP FUNCTION IF EXISTS fn_tratar_monetario$$

CREATE FUNCTION fn_tratar_monetario(valor TEXT)
RETURNS DECIMAL(18,2)
DETERMINISTIC
NO SQL
BEGIN

    DECLARE valor_limpo TEXT;

    SET valor_limpo = NULLIF(TRIM(valor), '');

    IF valor_limpo IS NULL THEN

        RETURN NULL;

    ELSEIF valor_limpo REGEXP
        '^-?[0-9]+([.][0-9]{1,2})?$' THEN

        RETURN CAST(valor_limpo AS DECIMAL(18,2));

    ELSEIF valor_limpo REGEXP
        '^-?[0-9]+,[0-9]{1,2}$' THEN

        RETURN CAST(
            REPLACE(valor_limpo, ',', '.')
            AS DECIMAL(18,2)
        );

    ELSEIF valor_limpo REGEXP
        '^-?[0-9]{1,3}([.][0-9]{3})+,[0-9]{2}$' THEN

        RETURN CAST(
            REPLACE(
                REPLACE(valor_limpo, '.', ''),
                ',', '.'
            )
            AS DECIMAL(18,2)
        );

    ELSEIF valor_limpo REGEXP
        '^R[$][[:space:]]*-?([0-9]+|[0-9]{1,3}([.][0-9]{3})+),[0-9]{2}$' THEN

        RETURN CAST(
            REPLACE(
                REPLACE(
                    TRIM(REPLACE(valor_limpo, 'R$', '')),
                    '.', ''
                ),
                ',', '.'
            )
            AS DECIMAL(18,2)
        );

    ELSE

        RETURN NULL;

    END IF;

END$$


-- =====================================================
-- FUNÇÃO 04: TRATAMENTO DE DATAS
-- =====================================================

DROP FUNCTION IF EXISTS fn_tratar_data$$

CREATE FUNCTION fn_tratar_data(valor TEXT)
RETURNS DATE
DETERMINISTIC
NO SQL
BEGIN

    DECLARE valor_limpo TEXT;
    DECLARE data_iso CHAR(10);
    DECLARE ano INT;
    DECLARE mes INT;
    DECLARE dia INT;

    SET valor_limpo = NULLIF(TRIM(valor), '');

    IF valor_limpo IS NULL THEN

        RETURN NULL;

    ELSEIF valor_limpo REGEXP
        '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN

        SET data_iso = valor_limpo;

    ELSEIF valor_limpo REGEXP
        '^[0-9]{2}/[0-9]{2}/[0-9]{4}$' THEN

        SET data_iso = CONCAT(
            RIGHT(valor_limpo, 4), '-',
            SUBSTRING(valor_limpo, 4, 2), '-',
            LEFT(valor_limpo, 2)
        );

    ELSEIF valor_limpo REGEXP
        '^[0-9]{2}-[0-9]{2}-[0-9]{2}$' THEN

        SET data_iso = CONCAT(
            CASE
                WHEN RIGHT(valor_limpo, 2) <= '69'
                    THEN '20'
                ELSE '19'
            END,
            RIGHT(valor_limpo, 2), '-',
            SUBSTRING(valor_limpo, 4, 2), '-',
            LEFT(valor_limpo, 2)
        );

    ELSE

        RETURN NULL;

    END IF;

    SET ano = CAST(LEFT(data_iso, 4) AS UNSIGNED);
    SET mes = CAST(SUBSTRING(data_iso, 6, 2) AS UNSIGNED);
    SET dia = CAST(RIGHT(data_iso, 2) AS UNSIGNED);

    IF ano NOT BETWEEN 1000 AND 9999
        OR mes NOT BETWEEN 1 AND 12
        OR dia NOT BETWEEN 1 AND 31 THEN

        RETURN NULL;

    END IF;

    IF dia > DAY(
        LAST_DAY(CONCAT(LEFT(data_iso, 7), '-01'))
    ) THEN

        RETURN NULL;

    END IF;

    RETURN CAST(data_iso AS DATE);

END$$


-- =====================================================
-- FUNÇÃO 05: TRATAMENTO DE NÚMEROS INTEIROS
-- =====================================================

DROP FUNCTION IF EXISTS fn_tratar_inteiro$$

CREATE FUNCTION fn_tratar_inteiro(valor TEXT)
RETURNS BIGINT
DETERMINISTIC
NO SQL
BEGIN

    IF TRIM(valor) REGEXP '^-?[0-9]{1,18}$' THEN

        RETURN CAST(TRIM(valor) AS SIGNED);

    ELSE

        RETURN NULL;

    END IF;

END$$


-- =====================================================
-- FUNÇÃO 06: TRATAMENTO DE PERCENTUAIS
-- =====================================================

DROP FUNCTION IF EXISTS fn_tratar_percentual$$

CREATE FUNCTION fn_tratar_percentual(valor TEXT)
RETURNS DECIMAL(12,6)
DETERMINISTIC
NO SQL
BEGIN

    DECLARE valor_limpo TEXT;

    SET valor_limpo = NULLIF(TRIM(valor), '');

    IF valor_limpo REGEXP
        '^-?[0-9]{1,6}([.,][0-9]{1,6})?[[:space:]]*%?$' THEN

        RETURN CAST(
            REPLACE(
                TRIM(REPLACE(valor_limpo, '%', '')),
                ',', '.'
            )
            AS DECIMAL(12,6)
        );

    ELSE

        RETURN NULL;

    END IF;

END$$

DELIMITER ;