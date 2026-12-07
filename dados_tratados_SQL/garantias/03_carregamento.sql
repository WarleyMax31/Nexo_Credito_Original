-- =====================================================
-- NEXO CREDITO
-- TABELA: GARANTIAS
-- ETAPA 03: CARREGAMENTO
-- =====================================================

-- CARREGAMENTO STAGING

INSERT INTO nexo_staging.garantias (
    garantia_id,
    operacao_id,
    tipo_garantia,
    descricao_ficticia,
    valor_estimado,
    data_avaliacao,
    percentual_cobertura,
    status_garantia,
    valor_aprovado,
    cobertura_calculada,
    diferenca_cobertura,
    classificacao_cobertura,
    elegivel_cobertura,
    valor_garantia_elegivel,
    alertas_qualidade
)

SELECT
    garantia_id,
    operacao_id,
    tipo_garantia,
    descricao_ficticia,
    valor_estimado,
    data_avaliacao,
    percentual_cobertura,
    status_garantia,
    valor_aprovado,
    cobertura_calculada,
    diferenca_cobertura,
    classificacao_cobertura,
    elegivel_cobertura,
    valor_garantia_elegivel,
    alertas_qualidade

FROM nexo_staging.vw_garantias_final

WHERE destino = 'STAGING';


-- CARREGAMENTO QUARANTINE

INSERT INTO nexo_quarantine.garantias (
    garantia_id,
    operacao_id,
    tipo_garantia,
    descricao_ficticia,
    valor_estimado,
    data_avaliacao,
    percentual_cobertura,
    status_garantia,
    valor_aprovado,
    cobertura_calculada,
    diferenca_cobertura,
    classificacao_cobertura,
    elegivel_cobertura,
    valor_garantia_elegivel,
    origem_operacao,
    diagnostico_qualidade,
    alertas_qualidade
)

SELECT
    garantia_id,
    operacao_id,
    tipo_garantia,
    descricao_ficticia,
    valor_estimado,
    data_avaliacao,
    percentual_cobertura,
    status_garantia,
    valor_aprovado,
    cobertura_calculada,
    diferenca_cobertura,
    classificacao_cobertura,
    elegivel_cobertura,
    valor_garantia_elegivel,
    origem_operacao,
    diagnostico_qualidade,
    alertas_qualidade

FROM nexo_staging.vw_garantias_final

WHERE destino = 'QUARANTINE';