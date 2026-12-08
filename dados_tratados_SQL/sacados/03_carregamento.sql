-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: SACADOS
-- ETAPA 03: CARREGAMENTO
-- =====================================================


-- =====================================================
-- 01. CARREGAMENTO STAGING
-- =====================================================

INSERT INTO nexo_staging.sacados (

    sacado_id,
    razao_social,
    cnpj_ficticio,
    cnpj_original,
    cidade,
    estado_original,
    estado,
    nome_estado,
    estado_corrigido,
    alertas_qualidade

)

SELECT

    sacado_id,
    razao_social,
    cnpj_ficticio,
    cnpj_original,
    cidade,
    estado_original,
    estado,
    nome_estado,
    estado_corrigido,
    alertas_qualidade

FROM nexo_staging.vw_sacados_final

WHERE destino = 'STAGING';


-- =====================================================
-- 02. CARREGAMENTO QUARANTINE
-- =====================================================

INSERT INTO nexo_quarantine.sacados (

    sacado_id,
    razao_social,
    cnpj_ficticio,
    cnpj_original,
    cidade,
    estado_original,
    estado,
    nome_estado,
    estado_corrigido,
    quantidade_id,
    quantidade_cnpj,
    quantidade_razao_social,
    diagnostico_qualidade,
    alertas_qualidade

)

SELECT

    sacado_id,
    razao_social,
    cnpj_ficticio,
    cnpj_original,
    cidade,
    estado_original,
    estado,
    nome_estado,
    estado_corrigido,
    quantidade_id,
    quantidade_cnpj,
    quantidade_razao_social,
    diagnostico_qualidade,
    alertas_qualidade

FROM nexo_staging.vw_sacados_final

WHERE destino = 'QUARANTINE';


