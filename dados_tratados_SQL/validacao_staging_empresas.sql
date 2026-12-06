-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- ETAPA: VALIDAÇÃO FINAL DA CAMADA STAGING
-- TABELA: EMPRESAS
-- =====================================================

SELECT
    COUNT(*) AS total_registros,

    COUNT(DISTINCT empresa_id)
        AS empresas_unicas,

    COUNT(*) - COUNT(DISTINCT empresa_id)
        AS duplicidades,

    COUNT(DISTINCT cnpj_ficticio)
        AS cnpjs_distintos,

    SUM(cidade IS NULL)
        AS cidades_ausentes,

    SUM(faturamento_anual IS NULL)
        AS faturamentos_ausentes,

    SUM(CHAR_LENGTH(cnpj_ficticio) <> 14)
        AS cnpjs_invalidos_formato,

    SUM(estado NOT IN (
        'AC', 'AL', 'AP', 'AM', 'BA', 'CE',
        'DF', 'ES', 'GO', 'MA', 'MT', 'MS',
        'MG', 'PA', 'PB', 'PR', 'PE', 'PI',
        'RJ', 'RN', 'RS', 'RO', 'RR', 'SC',
        'SP', 'SE', 'TO'
    )) AS estados_invalidos,

    SUM(data_cadastro < data_abertura)
        AS datas_inconsistentes,

    SUM(faturamento_anual <= 0)
        AS faturamentos_invalidos,

    SUM(quantidade_funcionarios = 0)
        AS funcionarios_zerados

FROM nexo_staging.empresas\G

-- Estatísticas financeiras da carteira de empresas

SELECT
    COUNT(*) AS total_empresas,

    COUNT(faturamento_anual)
        AS empresas_com_faturamento,

    SUM(faturamento_anual)
        AS faturamento_total,

    ROUND(AVG(faturamento_anual), 2)
        AS faturamento_medio,

    MIN(faturamento_anual)
        AS faturamento_minimo,

    MAX(faturamento_anual)
        AS faturamento_maximo,

    SUM(quantidade_funcionarios)
        AS total_funcionarios,

    ROUND(AVG(quantidade_funcionarios), 2)
        AS media_funcionarios

FROM nexo_staging.empresas\G