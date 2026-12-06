-- Verificando duplicidades no identificador da empresa
SELECT
    empresa_id,
    COUNT(*) AS quantidade
FROM nexo_raw.empresas
GROUP BY empresa_id
HAVING COUNT(*) > 1
ORDER BY quantidade DESC;

SELECT
    COUNT(*) AS total_registros,
    COUNT(DISTINCT empresa_id) AS ids_unicos,
    COUNT(empresa_id) - COUNT(DISTINCT empresa_id) AS duplicidades
FROM nexo_raw.empresas;

-- Visualizar os registros com IDs duplicados (Realizando uma consulta dentro
-- de outra consulta)
SELECT *
FROM nexo_raw.empresas
WHERE empresa_id IN (
    SELECT empresa_id
    FROM nexo_raw.empresas
    GROUP BY empresa_id
    HAVING COUNT(*) > 1
)
ORDER BY empresa_id;

-- Verificando duplicidades completas 
SELECT
    COUNT(*) AS total_registros,
    (
        SELECT COUNT(*)
        FROM (
            SELECT DISTINCT *
            FROM nexo_raw.empresas
        ) AS registros_distintos
    ) AS registros_unicos
FROM nexo_raw.empresas;

-- Identificando IDs duplicados com informações divergentes

WITH empresas_distintas AS (
    SELECT DISTINCT *
    FROM nexo_raw.empresas
)

SELECT
    empresa_id,
    COUNT(*) AS quantidade
FROM empresas_distintas
GROUP BY empresa_id
HAVING COUNT(*) > 1
ORDER BY quantidade DESC;

-- Analisando empresas com informações divergentes

WITH empresas_distintas AS (
    SELECT DISTINCT *
    FROM nexo_raw.empresas
)

SELECT *
FROM empresas_distintas
WHERE empresa_id IN (
    SELECT empresa_id
    FROM empresas_distintas
    GROUP BY empresa_id
    HAVING COUNT(*) > 1
)
ORDER BY empresa_id;

-- Identificando divergências entre registros com o mesmo ID

SELECT
    empresa_id,
    COUNT(*) AS quantidade,
    COUNT(DISTINCT BINARY razao_social) AS razao_social,
    COUNT(DISTINCT BINARY nome_fantasia) AS nome_fantasia,
    COUNT(DISTINCT BINARY cnpj_ficticio) AS cnpj_ficticio,
    COUNT(DISTINCT BINARY setor_economico) AS setor_economico,
    COUNT(DISTINCT BINARY porte_empresa) AS porte_empresa,
    COUNT(DISTINCT BINARY cidade) AS cidade,
    COUNT(DISTINCT BINARY estado) AS estado,
    COUNT(DISTINCT BINARY data_abertura) AS data_abertura,
    COUNT(DISTINCT BINARY faturamento_anual) AS faturamento_anual,
    COUNT(DISTINCT BINARY quantidade_funcionarios) AS quantidade_funcionarios,
    COUNT(DISTINCT BINARY situacao_cadastral) AS situacao_cadastral,
    COUNT(DISTINCT BINARY data_cadastro) AS data_cadastro
FROM nexo_raw.empresas
GROUP BY empresa_id
HAVING COUNT(*) > 1
ORDER BY empresa_id;

-- Verificando valores nulos e vazios no identificador
SELECT
    COUNT(*) AS total_registros,

    SUM(CASE
        WHEN empresa_id IS NULL THEN 1
        ELSE 0
    END) AS valores_nulos,

    SUM(CASE
        WHEN TRIM(empresa_id) = '' THEN 1
        ELSE 0
    END) AS valores_vazios
FROM nexo_raw.empresas;

-- Verificando valores nulos e vazios em todas as colunas

SELECT
    COUNT(*) AS total_registros,

    SUM(NULLIF(TRIM(empresa_id), '') IS NULL)
        AS empresa_id,

    SUM(NULLIF(TRIM(razao_social), '') IS NULL)
        AS razao_social,

    SUM(NULLIF(TRIM(nome_fantasia), '') IS NULL)
        AS nome_fantasia,

    SUM(NULLIF(TRIM(cnpj_ficticio), '') IS NULL)
        AS cnpj_ficticio,

    SUM(NULLIF(TRIM(setor_economico), '') IS NULL)
        AS setor_economico,

    SUM(NULLIF(TRIM(porte_empresa), '') IS NULL)
        AS porte_empresa,

    SUM(NULLIF(TRIM(cidade), '') IS NULL)
        AS cidade,

    SUM(NULLIF(TRIM(estado), '') IS NULL)
        AS estado,

    SUM(NULLIF(TRIM(data_abertura), '') IS NULL)
        AS data_abertura,

    SUM(NULLIF(TRIM(faturamento_anual), '') IS NULL)
        AS faturamento_anual,

    SUM(NULLIF(TRIM(quantidade_funcionarios), '') IS NULL)
        AS quantidade_funcionarios,

    SUM(NULLIF(TRIM(situacao_cadastral), '') IS NULL)
        AS situacao_cadastral,

    SUM(NULLIF(TRIM(data_cadastro), '') IS NULL)
        AS data_cadastro

FROM nexo_raw.empresas;

-- Identificando empresas sem cidade informada

SELECT
    empresa_id,
    razao_social,
    cidade,
    estado
FROM nexo_raw.empresas
WHERE NULLIF(TRIM(cidade), '') IS NULL;

-- Identificando empresas sem faturamento informado

SELECT
    empresa_id,
    razao_social,
    porte_empresa,
    setor_economico,
    faturamento_anual
FROM nexo_raw.empresas
WHERE NULLIF(TRIM(faturamento_anual), '') IS NULL;

-- Verificando possibilidade de recuperar dados ausentes

SELECT
    empresa_id,

    SUM(NULLIF(TRIM(cidade), '') IS NULL)
        AS cidade_ausente,

    SUM(NULLIF(TRIM(cidade), '') IS NOT NULL)
        AS cidade_informada,

    SUM(NULLIF(TRIM(faturamento_anual), '') IS NULL)
        AS faturamento_ausente,

    SUM(NULLIF(TRIM(faturamento_anual), '') IS NOT NULL)
        AS faturamento_informado

FROM nexo_raw.empresas
GROUP BY empresa_id

HAVING
    (cidade_ausente > 0 AND cidade_informada > 0)
    OR
    (faturamento_ausente > 0 AND faturamento_informado > 0);

-- Identificando espaços desnecessários nas colunas

SELECT
    SUM(razao_social REGEXP '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS razao_social,

    SUM(nome_fantasia REGEXP '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS nome_fantasia,

    SUM(setor_economico REGEXP '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS setor_economico,

    SUM(porte_empresa REGEXP '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS porte_empresa,

    SUM(cidade REGEXP '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS cidade,

    SUM(estado REGEXP '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS estado,

    SUM(situacao_cadastral REGEXP '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}')
        AS situacao_cadastral

FROM nexo_raw.empresas;

-- Tratamento de espaços em branco

SELECT
    empresa_id,

    TRIM(REGEXP_REPLACE(razao_social, '[[:space:]]+', ' '))
        AS razao_social,

    TRIM(REGEXP_REPLACE(nome_fantasia, '[[:space:]]+', ' '))
        AS nome_fantasia,

    TRIM(REGEXP_REPLACE(setor_economico, '[[:space:]]+', ' '))
        AS setor_economico,

    TRIM(REGEXP_REPLACE(porte_empresa, '[[:space:]]+', ' '))
        AS porte_empresa,

    TRIM(REGEXP_REPLACE(estado, '[[:space:]]+', ' '))
        AS estado,

    TRIM(REGEXP_REPLACE(situacao_cadastral, '[[:space:]]+', ' '))
        AS situacao_cadastral

FROM nexo_raw.empresas;

-- Comparando os dados antes e depois do tratamento

SELECT
    empresa_id,

    razao_social AS valor_original,

    TRIM(REGEXP_REPLACE(razao_social, '[[:space:]]+', ' '))
        AS valor_tratado

FROM nexo_raw.empresas

WHERE razao_social REGEXP
    '^[[:space:]]|[[:space:]]$|[[:space:]]{2,}';

-- Padronização de espaços e letras maiúsculas

SELECT
    UPPER(TRIM(empresa_id))
        AS empresa_id,

    UPPER(TRIM(REGEXP_REPLACE(razao_social, '[[:space:]]+', ' ')))
        AS razao_social,

    UPPER(TRIM(REGEXP_REPLACE(nome_fantasia, '[[:space:]]+', ' ')))
        AS nome_fantasia,

    UPPER(TRIM(REGEXP_REPLACE(setor_economico, '[[:space:]]+', ' ')))
        AS setor_economico,

    UPPER(TRIM(REGEXP_REPLACE(porte_empresa, '[[:space:]]+', ' ')))
        AS porte_empresa,

    NULLIF(UPPER(TRIM(REGEXP_REPLACE(cidade, '[[:space:]]+', ' '))), '')
        AS cidade,

    UPPER(TRIM(REGEXP_REPLACE(estado, '[[:space:]]+', ' ')))
        AS estado,

    UPPER(TRIM(REGEXP_REPLACE(situacao_cadastral, '[[:space:]]+', ' ')))
        AS situacao_cadastral

FROM nexo_raw.empresas
LIMIT 10;

-- Identificando variações na coluna estado

SELECT
    CAST(estado AS BINARY) AS estado_original,
    COUNT(*) AS quantidade
FROM nexo_raw.empresas
GROUP BY CAST(estado AS BINARY)
ORDER BY quantidade DESC;


-- Padronização das siglas dos estados

SELECT
    empresa_id,
    estado AS estado_original,

    CASE UPPER(TRIM(estado))

        WHEN 'PARANÁ' THEN 'PR'
        WHEN 'RIO DE JANEIRO' THEN 'RJ'
        WHEN 'SÃO PAULO' THEN 'SP'
        WHEN 'RIO GRANDE DO SUL' THEN 'RS'
        WHEN 'ESPÍRITO SANTO' THEN 'ES'
        WHEN 'GOIÁS' THEN 'GO'
        WHEN 'MATO GROSSO DO SUL' THEN 'MS'
        WHEN 'AMAZONAS' THEN 'AM'

        ELSE UPPER(TRIM(estado))

    END AS estado_tratado

FROM nexo_raw.empresas;

-- Validando a padronização dos estados

WITH estados_tratados AS (

    SELECT
        CASE UPPER(TRIM(estado))

            WHEN 'PARANÁ' THEN 'PR'
            WHEN 'RIO DE JANEIRO' THEN 'RJ'
            WHEN 'SÃO PAULO' THEN 'SP'
            WHEN 'RIO GRANDE DO SUL' THEN 'RS'
            WHEN 'ESPÍRITO SANTO' THEN 'ES'
            WHEN 'GOIÁS' THEN 'GO'
            WHEN 'MATO GROSSO DO SUL' THEN 'MS'
            WHEN 'AMAZONAS' THEN 'AM'

            ELSE UPPER(TRIM(estado))

        END AS estado

    FROM nexo_raw.empresas
)

SELECT
    estado,
    COUNT(*) AS quantidade
FROM estados_tratados
GROUP BY estado
ORDER BY quantidade DESC;


-- Identificando cidades e suas variações

SELECT
    cidade COLLATE utf8mb4_0900_bin AS cidade_original,
    COUNT(*) AS quantidade
FROM nexo_raw.empresas
GROUP BY cidade_original
ORDER BY quantidade DESC;

-- Padronização e validação das cidades

WITH cidades_tratadas AS (
    SELECT
        NULLIF(
            UPPER(
                TRIM(
                    REGEXP_REPLACE(cidade, '[[:space:]]+', ' ')
                )
            ),
            ''
        ) AS cidade
    FROM nexo_raw.empresas
)

SELECT
    COUNT(*) AS total_registros,
    COUNT(cidade) AS cidades_informadas,
    COUNT(DISTINCT cidade) AS cidades_distintas,
    SUM(cidade IS NULL) AS cidades_ausentes
FROM cidades_tratadas;


-- Identificando os formatos de data_abertura

SELECT
    CASE
        WHEN data_abertura REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
            THEN 'YYYY-MM-DD'

        WHEN data_abertura REGEXP '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
            THEN 'DD/MM/YYYY'

        WHEN data_abertura REGEXP '^[0-9]{2}-[0-9]{2}-[0-9]{4}$'
            THEN 'DD-MM-YYYY'

        WHEN data_abertura REGEXP '^[0-9]{2}/[0-9]{2}/[0-9]{2}$'
            THEN 'DD/MM/YY'

        WHEN data_abertura REGEXP '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
            THEN 'DD-MM-YY'

        ELSE 'Formato desconhecido'

    END AS formato_data,

    COUNT(*) AS quantidade

FROM nexo_raw.empresas
GROUP BY formato_data
ORDER BY quantidade DESC;

-- Identificando os formatos de data_cadastro

SELECT
    CASE
        WHEN data_cadastro REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
            THEN 'YYYY-MM-DD'

        WHEN data_cadastro REGEXP '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
            THEN 'DD/MM/YYYY'

        WHEN data_cadastro REGEXP '^[0-9]{2}-[0-9]{2}-[0-9]{4}$'
            THEN 'DD-MM-YYYY'

        WHEN data_cadastro REGEXP '^[0-9]{2}/[0-9]{2}/[0-9]{2}$'
            THEN 'DD/MM/YY'

        WHEN data_cadastro REGEXP '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
            THEN 'DD-MM-YY'

        ELSE 'Formato desconhecido'

    END AS formato_data,

    COUNT(*) AS quantidade

FROM nexo_raw.empresas
GROUP BY formato_data
ORDER BY quantidade DESC;

-- Padronização da data de abertura

SELECT
    empresa_id,
    data_abertura AS data_original,

    CASE

        WHEN data_abertura REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
            THEN STR_TO_DATE(data_abertura, '%Y-%m-%d')

        WHEN data_abertura REGEXP '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
            THEN STR_TO_DATE(data_abertura, '%d/%m/%Y')

        WHEN data_abertura REGEXP '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
            THEN STR_TO_DATE(data_abertura, '%d-%m-%y')

        ELSE NULL

    END AS data_tratada

FROM nexo_raw.empresas

WHERE data_abertura NOT REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$';

-- Padronização da data de cadastro

SELECT
    empresa_id,
    data_cadastro AS data_original,

    CASE

        WHEN data_cadastro REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
            THEN STR_TO_DATE(data_cadastro, '%Y-%m-%d')

        WHEN data_cadastro REGEXP '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
            THEN STR_TO_DATE(data_cadastro, '%d/%m/%Y')

        WHEN data_cadastro REGEXP '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
            THEN STR_TO_DATE(data_cadastro, '%d-%m-%y')

        ELSE NULL

    END AS data_tratada

FROM nexo_raw.empresas

WHERE data_cadastro NOT REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$';

-- Validando a consistência das datas

WITH datas_tratadas AS (

    SELECT
        empresa_id,

        CASE
            WHEN data_abertura REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(data_abertura, '%Y-%m-%d')

            WHEN data_abertura REGEXP '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
                THEN STR_TO_DATE(data_abertura, '%d/%m/%Y')

            WHEN data_abertura REGEXP '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(data_abertura, '%d-%m-%y')

            ELSE NULL
        END AS data_abertura,

        CASE
            WHEN data_cadastro REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(data_cadastro, '%Y-%m-%d')

            WHEN data_cadastro REGEXP '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
                THEN STR_TO_DATE(data_cadastro, '%d/%m/%Y')

            WHEN data_cadastro REGEXP '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(data_cadastro, '%d-%m-%y')

            ELSE NULL
        END AS data_cadastro

    FROM nexo_raw.empresas
)

SELECT
    COUNT(*) AS total_registros,

    SUM(data_abertura IS NULL)
        AS abertura_nula,

    SUM(data_cadastro IS NULL)
        AS cadastro_nulo,

    SUM(data_abertura > CURDATE())
        AS abertura_futura,

    SUM(data_cadastro > CURDATE())
        AS cadastro_futuro,

    SUM(data_cadastro < data_abertura)
        AS cadastro_anterior_abertura,

    MIN(data_abertura)
        AS abertura_mais_antiga,

    MAX(data_abertura)
        AS abertura_mais_recente,

    MIN(data_cadastro)
        AS cadastro_mais_antigo,

    MAX(data_cadastro)
        AS cadastro_mais_recente

FROM datas_tratadas\G


-- Identificando formatos monetários

SELECT
    CASE
        WHEN NULLIF(TRIM(faturamento_anual), '') IS NULL
            THEN 'Não informado'

        WHEN TRIM(faturamento_anual) REGEXP '^[0-9]+$'
            THEN 'Número inteiro'

        WHEN TRIM(faturamento_anual) REGEXP '^[0-9]+[.][0-9]{1,2}$'
            THEN 'Decimal com ponto'

        WHEN TRIM(faturamento_anual) REGEXP '^[0-9]+,[0-9]{1,2}$'
            THEN 'Decimal com vírgula'

        WHEN TRIM(faturamento_anual) REGEXP '^[0-9]{1,3}([.][0-9]{3})+,[0-9]{2}$'
            THEN 'Formato brasileiro'

        WHEN TRIM(faturamento_anual) REGEXP '^[0-9]{1,3}(,[0-9]{3})+[.][0-9]{2}$'
            THEN 'Formato americano'

        ELSE 'Formato desconhecido'

    END AS formato_monetario,

    COUNT(*) AS quantidade

FROM nexo_raw.empresas
GROUP BY formato_monetario
ORDER BY quantidade DESC;

