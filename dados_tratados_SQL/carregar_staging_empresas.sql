-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- ETAPA: CARREGAMENTO STAGING
-- ORIGEM: nexo_raw.empresas
-- DESTINO: nexo_staging.empresas
-- =====================================================

INSERT INTO nexo_staging.empresas (

    empresa_id,
    razao_social,
    nome_fantasia,
    cnpj_ficticio,
    setor_economico,
    porte_empresa,
    cidade,
    estado,
    data_abertura,
    faturamento_anual,
    quantidade_funcionarios,
    situacao_cadastral,
    data_cadastro

)

WITH empresas_tratadas AS (

    SELECT

        -- Identificador
        UPPER(TRIM(empresa_id))
            AS empresa_id,

        -- Razão social
        UPPER(TRIM(REGEXP_REPLACE(
            razao_social, '[[:space:]]+', ' '
        ))) AS razao_social,

        -- Nome fantasia
        UPPER(TRIM(REGEXP_REPLACE(
            nome_fantasia, '[[:space:]]+', ' '
        ))) AS nome_fantasia,

        -- CNPJ fictício
        REGEXP_REPLACE(cnpj_ficticio, '[^0-9]', '')
            AS cnpj_ficticio,

        -- Setor econômico
        UPPER(TRIM(REGEXP_REPLACE(
            setor_economico, '[[:space:]]+', ' '
        ))) AS setor_economico,

        -- Porte empresarial
        UPPER(TRIM(REGEXP_REPLACE(
            porte_empresa, '[[:space:]]+', ' '
        ))) AS porte_empresa,

        -- Cidade
        NULLIF(
            UPPER(TRIM(REGEXP_REPLACE(
                cidade, '[[:space:]]+', ' '
            ))), ''
        ) AS cidade,

        -- Estado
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

        -- Data de abertura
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

        -- Faturamento anual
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

        -- Quantidade de funcionários
        CAST(TRIM(quantidade_funcionarios) AS UNSIGNED)
            AS quantidade_funcionarios,

        -- Situação cadastral
        UPPER(TRIM(REGEXP_REPLACE(
            situacao_cadastral, '[[:space:]]+', ' '
        ))) AS situacao_cadastral,

        -- Data de cadastro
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

SELECT DISTINCT *
FROM empresas_tratadas;