-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- TABELA: EMPRESAS
-- ETAPA: CONSOLIDAÇÃO DAS TRANSFORMAÇÕES
-- ORIGEM: nexo_raw.empresas
-- =====================================================

WITH empresas_tratadas AS (

    SELECT

        -- Identificador da empresa
        UPPER(TRIM(empresa_id))
            AS empresa_id,

        -- Padronização da razão social
        UPPER(TRIM(REGEXP_REPLACE(
            razao_social, '[[:space:]]+', ' '
        ))) AS razao_social,

        -- Padronização do nome fantasia
        UPPER(TRIM(REGEXP_REPLACE(
            nome_fantasia, '[[:space:]]+', ' '
        ))) AS nome_fantasia,

        -- Remoção das pontuações do CNPJ
        REGEXP_REPLACE(cnpj_ficticio, '[^0-9]', '')
            AS cnpj_ficticio,

        -- Padronização do setor econômico
        UPPER(TRIM(REGEXP_REPLACE(
            setor_economico, '[[:space:]]+', ' '
        ))) AS setor_economico,

        -- Padronização do porte empresarial
        UPPER(TRIM(REGEXP_REPLACE(
            porte_empresa, '[[:space:]]+', ' '
        ))) AS porte_empresa,

        -- Padronização das cidades
        NULLIF(
            UPPER(TRIM(REGEXP_REPLACE(
                cidade, '[[:space:]]+', ' '
            ))), ''
        ) AS cidade,

        -- Padronização das unidades federativas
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

        END AS estado,

        -- Conversão da data de abertura
        CASE

            WHEN data_abertura REGEXP
                '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(data_abertura, '%Y-%m-%d')

            WHEN data_abertura REGEXP
                '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
                THEN STR_TO_DATE(data_abertura, '%d/%m/%Y')

            WHEN data_abertura REGEXP
                '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(data_abertura, '%d-%m-%y')

            ELSE NULL

        END AS data_abertura,

        -- Conversão do faturamento anual
        CASE

            WHEN NULLIF(TRIM(faturamento_anual), '') IS NULL
                THEN NULL

            WHEN TRIM(faturamento_anual)
                REGEXP '^[0-9]+[.][0-9]{1,2}$'
                THEN CAST(
                    faturamento_anual AS DECIMAL(18,2)
                )

            WHEN TRIM(faturamento_anual)
                REGEXP '^[0-9]{1,3}([.][0-9]{3})+,[0-9]{2}$'
                THEN CAST(
                    REPLACE(
                        REPLACE(faturamento_anual, '.', ''),
                        ',', '.'
                    ) AS DECIMAL(18,2)
                )

            WHEN TRIM(faturamento_anual)
                REGEXP '^R[$][[:space:]]*[0-9]{1,3}([.][0-9]{3})+,[0-9]{2}$'
                THEN CAST(
                    REPLACE(
                        REPLACE(
                            TRIM(REPLACE(faturamento_anual, 'R$', '')),
                            '.', ''
                        ),
                        ',', '.'
                    ) AS DECIMAL(18,2)
                )

            ELSE NULL

        END AS faturamento_anual,

        -- Conversão da quantidade de funcionários
        CAST(TRIM(quantidade_funcionarios) AS UNSIGNED)
            AS quantidade_funcionarios,

        -- Padronização da situação cadastral
        UPPER(TRIM(REGEXP_REPLACE(
            situacao_cadastral, '[[:space:]]+', ' '
        ))) AS situacao_cadastral,

        -- Conversão da data de cadastro
        CASE

            WHEN data_cadastro REGEXP
                '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(data_cadastro, '%Y-%m-%d')

            WHEN data_cadastro REGEXP
                '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
                THEN STR_TO_DATE(data_cadastro, '%d/%m/%Y')

            WHEN data_cadastro REGEXP
                '^[0-9]{2}-[0-9]{2}-[0-9]{2}$'
                THEN STR_TO_DATE(data_cadastro, '%d-%m-%y')

            ELSE NULL

        END AS data_cadastro

    FROM nexo_raw.empresas

)

-- Validação binária das duplicidades

SELECT COUNT(*) AS registros_distintos_binarios
FROM (
    SELECT DISTINCT
        CAST(empresa_id AS BINARY),
        CAST(razao_social AS BINARY),
        CAST(nome_fantasia AS BINARY),
        CAST(cnpj_ficticio AS BINARY),
        CAST(setor_economico AS BINARY),
        CAST(porte_empresa AS BINARY),
        CAST(cidade AS BINARY),
        CAST(estado AS BINARY),
        data_abertura,
        faturamento_anual,
        quantidade_funcionarios,
        CAST(situacao_cadastral AS BINARY),
        data_cadastro
    FROM empresas_tratadas
) AS registros_unicos;