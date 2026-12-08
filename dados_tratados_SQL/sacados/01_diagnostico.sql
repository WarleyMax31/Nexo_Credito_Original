-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: SACADOS
-- ETAPA 01: DIAGNOSTICO
-- CAMADA: RAW
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- =====================================================
-- 01. DIAGNOSTICO ESTRUTURAL AUTOMATIZADO
-- =====================================================

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw',
    'sacados'
);


-- =====================================================
-- 02. VERIFICACAO AUTOMATIZADA DE NULOS
-- =====================================================

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw',
    'sacados'
);


-- =====================================================
-- 03. VERIFICACAO AUTOMATIZADA DE DUPLICIDADES
-- =====================================================

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw',
    'sacados',
    'sacado_id'
);


-- =====================================================
-- 04. AMOSTRA DOS REGISTROS ORIGINAIS
-- =====================================================

SELECT *
FROM nexo_raw.sacados
LIMIT 15;


-- =====================================================
-- 05. VIEW DE PADRONIZACAO INICIAL
-- =====================================================

CREATE OR REPLACE VIEW
    nexo_staging.vw_sacados_tratados AS

SELECT

    nexo_utils.fn_tratar_identificador(
        sacado_id
    ) AS sacado_id,

    nexo_utils.fn_tratar_texto(
        razao_social
    ) AS razao_social,

    NULLIF(

        REGEXP_REPLACE(
            cnpj_ficticio,
            '[^0-9]',
            ''
        ),

        ''

    ) AS cnpj_ficticio,

    nexo_utils.fn_tratar_texto(
        cidade
    ) AS cidade,

    nexo_utils.fn_tratar_texto(
        estado
    ) AS estado

FROM nexo_raw.sacados;


-- =====================================================
-- 06. DIAGNOSTICO DE COMPLETUDE E IDENTIFICADORES
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    COUNT(DISTINCT sacado_id)
        AS ids_distintos,

    COUNT(DISTINCT cnpj_ficticio)
        AS cnpjs_distintos,

    COUNT(DISTINCT razao_social)
        AS razoes_sociais_distintas,

    SUM(sacado_id IS NULL)
        AS ids_ausentes,

    SUM(cnpj_ficticio IS NULL)
        AS cnpjs_ausentes,

    SUM(razao_social IS NULL)
        AS razoes_sociais_ausentes,

    SUM(cidade IS NULL)
        AS cidades_ausentes,

    SUM(estado IS NULL)
        AS estados_ausentes,

    MIN(CHAR_LENGTH(sacado_id))
        AS menor_tamanho_id,

    MAX(CHAR_LENGTH(sacado_id))
        AS maior_tamanho_id

FROM nexo_staging.vw_sacados_tratados\G


-- =====================================================
-- 07. VALIDACAO DOS IDENTIFICADORES
-- =====================================================

SELECT

    sacado_id

FROM nexo_staging.vw_sacados_tratados

WHERE sacado_id IS NULL

    OR sacado_id NOT REGEXP '^SAC[0-9]{4}$';


-- =====================================================
-- 08. VALIDACAO DOS CNPJS
-- =====================================================

SELECT

    COUNT(*) AS total_registros,

    SUM(cnpj_ficticio IS NULL)
        AS cnpjs_ausentes,

    SUM(CHAR_LENGTH(cnpj_ficticio) = 14)
        AS cnpjs_com_14_digitos,

    SUM(CHAR_LENGTH(cnpj_ficticio) <> 14)
        AS cnpjs_invalidos

FROM nexo_staging.vw_sacados_tratados;


-- Identificar caracteres inesperados no dado original

SELECT

    sacado_id,
    cnpj_ficticio

FROM nexo_raw.sacados

WHERE cnpj_ficticio REGEXP '[^0-9./[:space:]-]';


-- =====================================================
-- 09. DUPLICIDADES DE CNPJ
-- =====================================================

SELECT

    cnpj_ficticio,

    COUNT(*) AS quantidade,

    COUNT(DISTINCT sacado_id)
        AS sacados_distintos,

    COUNT(DISTINCT razao_social)
        AS razoes_sociais_distintas

FROM nexo_staging.vw_sacados_tratados

WHERE cnpj_ficticio IS NOT NULL

GROUP BY cnpj_ficticio

HAVING COUNT(*) > 1

ORDER BY quantidade DESC;


-- =====================================================
-- 10. DUPLICIDADES DE RAZAO SOCIAL
-- =====================================================

SELECT

    razao_social,

    COUNT(*) AS quantidade,

    COUNT(DISTINCT cnpj_ficticio)
        AS cnpjs_distintos

FROM nexo_staging.vw_sacados_tratados

GROUP BY razao_social

HAVING COUNT(*) > 1

ORDER BY quantidade DESC;


-- =====================================================
-- 11. DIAGNOSTICO GEOGRAFICO
-- =====================================================

SELECT

    estado,

    COUNT(*) AS quantidade,

    CASE

        WHEN estado IN (

            'AC', 'AL', 'AP', 'AM',
            'BA', 'CE', 'DF', 'ES',
            'GO', 'MA', 'MT', 'MS',
            'MG', 'PA', 'PB', 'PR',
            'PE', 'PI', 'RJ', 'RN',
            'RS', 'RO', 'RR', 'SC',
            'SP', 'SE', 'TO'

        )

        THEN 'VALIDO'

        ELSE 'REVISAR'

    END AS diagnostico

FROM nexo_staging.vw_sacados_tratados

GROUP BY estado

ORDER BY quantidade DESC;


-- Distribuicao por cidade e estado

SELECT

    cidade,
    estado,

    COUNT(*) AS quantidade

FROM nexo_staging.vw_sacados_tratados

GROUP BY cidade, estado

ORDER BY quantidade DESC;


-- =====================================================
-- 12. DIMENSIONAMENTO DOS CAMPOS
-- =====================================================

SELECT

    MAX(CHAR_LENGTH(sacado_id))
        AS tamanho_id,

    MAX(CHAR_LENGTH(razao_social))
        AS tamanho_razao_social,

    MAX(CHAR_LENGTH(cnpj_ficticio))
        AS tamanho_cnpj,

    MAX(CHAR_LENGTH(cidade))
        AS tamanho_cidade,

    MAX(CHAR_LENGTH(estado))
        AS tamanho_estado

FROM nexo_staging.vw_sacados_tratados\G


-- =====================================================
-- 13. INTEGRIDADE REFERENCIAL AUTOMATIZADA
-- =====================================================

CALL nexo_utils.sp_validar_referencias(

    'nexo_raw',
    'recebiveis',
    'sacado_ficticio_id',

    'nexo_raw',
    'sacados',
    'sacado_id'

);


-- =====================================================
-- 14. RELACIONAMENTO COM RECEBIVEIS
-- =====================================================

WITH titulos AS (

    SELECT

        nexo_utils.fn_tratar_identificador(
            sacado_ficticio_id
        ) AS sacado_id,

        COUNT(*) AS quantidade_recebiveis

    FROM nexo_raw.recebiveis

    GROUP BY 1

)

SELECT

    s.sacado_id,
    s.razao_social,
    s.estado,

    COALESCE(t.quantidade_recebiveis, 0)
        AS quantidade_recebiveis

FROM nexo_staging.vw_sacados_tratados s

LEFT JOIN titulos t
    ON s.sacado_id = t.sacado_id

ORDER BY quantidade_recebiveis DESC

LIMIT 20;


-- =====================================================
-- 15. AMOSTRA DOS DADOS PADRONIZADOS
-- =====================================================

SELECT *
FROM nexo_staging.vw_sacados_tratados
LIMIT 15;


-- =====================================================
-- FIM DO DIAGNOSTICO
-- =====================================================