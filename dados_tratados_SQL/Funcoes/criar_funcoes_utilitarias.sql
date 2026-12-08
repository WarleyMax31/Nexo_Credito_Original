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


-- =====================================================
-- FUNCAO 07: PADRONIZACAO DE UNIDADES FEDERATIVAS
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

DELIMITER $$

DROP FUNCTION IF EXISTS nexo_utils.fn_tratar_uf$$

CREATE FUNCTION nexo_utils.fn_tratar_uf(
    valor TEXT CHARACTER SET utf8mb4
)

RETURNS CHAR(2) CHARACTER SET utf8mb4

DETERMINISTIC
NO SQL

BEGIN

    DECLARE uf TEXT CHARACTER SET utf8mb4;

    SET uf = nexo_utils.fn_tratar_texto(valor);

    RETURN CASE

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('AC', 'ACRE') THEN 'AC'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('AL', 'ALAGOAS') THEN 'AL'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('AP', 'AMAPÁ') THEN 'AP'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('AM', 'AMAZONAS') THEN 'AM'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('BA', 'BAHIA') THEN 'BA'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('CE', 'CEARÁ') THEN 'CE'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('DF', 'DISTRITO FEDERAL') THEN 'DF'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('ES', 'ESPÍRITO SANTO') THEN 'ES'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('GO', 'GOIÁS') THEN 'GO'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('MA', 'MARANHÃO') THEN 'MA'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('MT', 'MATO GROSSO') THEN 'MT'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('MS', 'MATO GROSSO DO SUL') THEN 'MS'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('MG', 'MINAS GERAIS') THEN 'MG'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('PA', 'PARÁ') THEN 'PA'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('PB', 'PARAÍBA') THEN 'PB'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('PR', 'PARANÁ') THEN 'PR'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('PE', 'PERNAMBUCO') THEN 'PE'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('PI', 'PIAUÍ') THEN 'PI'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('RJ', 'RIO DE JANEIRO') THEN 'RJ'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('RN', 'RIO GRANDE DO NORTE') THEN 'RN'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('RS', 'RIO GRANDE DO SUL') THEN 'RS'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('RO', 'RONDÔNIA') THEN 'RO'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('RR', 'RORAIMA') THEN 'RR'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('SC', 'SANTA CATARINA') THEN 'SC'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('SP', 'SÃO PAULO') THEN 'SP'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('SE', 'SERGIPE') THEN 'SE'

        WHEN uf COLLATE utf8mb4_0900_ai_ci
            IN ('TO', 'TOCANTINS') THEN 'TO'

        ELSE NULL

    END;

END$$

DELIMITER ;

-- =====================================================
-- FUNCAO 08: NOME COMPLETO DA UNIDADE FEDERATIVA
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

DELIMITER $$

DROP FUNCTION IF EXISTS nexo_utils.fn_tratar_nome_estado$$

CREATE FUNCTION nexo_utils.fn_tratar_nome_estado(
    valor TEXT CHARACTER SET utf8mb4
)

RETURNS VARCHAR(30) CHARACTER SET utf8mb4

DETERMINISTIC
NO SQL

BEGIN

    DECLARE uf CHAR(2) CHARACTER SET utf8mb4;

    SET uf = nexo_utils.fn_tratar_uf(valor);

    RETURN CASE uf

        WHEN 'AC' THEN 'ACRE'
        WHEN 'AL' THEN 'ALAGOAS'
        WHEN 'AP' THEN 'AMAPÁ'
        WHEN 'AM' THEN 'AMAZONAS'
        WHEN 'BA' THEN 'BAHIA'
        WHEN 'CE' THEN 'CEARÁ'
        WHEN 'DF' THEN 'DISTRITO FEDERAL'
        WHEN 'ES' THEN 'ESPÍRITO SANTO'
        WHEN 'GO' THEN 'GOIÁS'
        WHEN 'MA' THEN 'MARANHÃO'
        WHEN 'MT' THEN 'MATO GROSSO'
        WHEN 'MS' THEN 'MATO GROSSO DO SUL'
        WHEN 'MG' THEN 'MINAS GERAIS'
        WHEN 'PA' THEN 'PARÁ'
        WHEN 'PB' THEN 'PARAÍBA'
        WHEN 'PR' THEN 'PARANÁ'
        WHEN 'PE' THEN 'PERNAMBUCO'
        WHEN 'PI' THEN 'PIAUÍ'
        WHEN 'RJ' THEN 'RIO DE JANEIRO'
        WHEN 'RN' THEN 'RIO GRANDE DO NORTE'
        WHEN 'RS' THEN 'RIO GRANDE DO SUL'
        WHEN 'RO' THEN 'RONDÔNIA'
        WHEN 'RR' THEN 'RORAIMA'
        WHEN 'SC' THEN 'SANTA CATARINA'
        WHEN 'SP' THEN 'SÃO PAULO'
        WHEN 'SE' THEN 'SERGIPE'
        WHEN 'TO' THEN 'TOCANTINS'

        ELSE NULL

    END;

END$$

DELIMITER ;