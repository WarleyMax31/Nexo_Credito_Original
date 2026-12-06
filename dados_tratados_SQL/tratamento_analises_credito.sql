-- =====================================================
-- PROJETO: NEXO CRÉDITO
-- TABELA: ANALISES_CREDITO
-- ETAPA: ANÁLISE EXPLORATÓRIA
-- =====================================================

-- Verificando a estrutura da tabela

DESCRIBE nexo_raw.analises_credito;

-- Verificando a quantidade de registros

SELECT COUNT(*) AS total_registros
FROM nexo_raw.analises_credito;

-- Visualizando os primeiros registros

SELECT *
FROM nexo_raw.analises_credito
LIMIT 5;

-- Identificando duplicidades na chave

SELECT
    COUNT(*) AS total_registros,

    COUNT(DISTINCT analise_id)
        AS analises_unicas,

    COUNT(*) - COUNT(DISTINCT analise_id)
        AS duplicidades

FROM nexo_raw.analises_credito;

