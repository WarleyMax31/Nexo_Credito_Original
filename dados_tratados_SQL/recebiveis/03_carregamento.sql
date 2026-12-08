-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: RECEBIVEIS
-- ETAPA 03: CARREGAMENTO
-- =====================================================


-- =====================================================
-- 01. CARREGAMENTO - STAGING
-- =====================================================

INSERT INTO nexo_staging.recebiveis (

    recebivel_id,
    empresa_id,
    sacado_ficticio_id,
    numero_documento_ficticio,
    data_emissao,
    data_vencimento,
    valor_original,
    valor_antecipado,
    taxa_desconto,
    valor_desconto,
    valor_liquido,
    status_recebivel,

    recebivel_id_referencia,
    quantidade_registros_id,
    quantidade_ids_documento,
    classificacao_duplicidade,
    prazo_dias,
    classificacao_antecipacao,
    valor_liquido_calculado,
    diferenca_valor_liquido,
    percentual_antecipado,
    percentual_desconto_efetivo,
    alertas_qualidade

)

SELECT

    recebivel_id,
    empresa_id,
    sacado_ficticio_id,
    numero_documento_ficticio,
    data_emissao,
    data_vencimento,
    valor_original,
    valor_antecipado,
    taxa_desconto,
    valor_desconto,
    valor_liquido,
    status_recebivel,

    recebivel_id_referencia,
    quantidade_registros_id,
    quantidade_ids_documento,
    classificacao_duplicidade,
    prazo_dias,
    classificacao_antecipacao,
    valor_liquido_calculado,
    diferenca_valor_liquido,
    percentual_antecipado,
    percentual_desconto_efetivo,
    alertas_qualidade

FROM nexo_staging.vw_recebiveis_final

WHERE destino = 'STAGING';



-- =====================================================
-- 02. CARREGAMENTO - QUARANTINE
-- =====================================================

INSERT INTO nexo_quarantine.recebiveis (

    recebivel_id,
    empresa_id,
    sacado_ficticio_id,
    numero_documento_ficticio,
    data_emissao,
    data_vencimento,
    valor_original,
    valor_antecipado,
    taxa_desconto,
    valor_desconto,
    valor_liquido,
    status_recebivel,

    recebivel_id_referencia,
    quantidade_registros_id,
    quantidade_versoes_id,
    quantidade_ids_documento,
    quantidade_versoes_documento,
    ordem_registro,
    classificacao_duplicidade,

    empresa_valida,
    sacado_valido,
    empresa_candidata,

    prazo_dias,
    campos_antecipacao_preenchidos,
    classificacao_antecipacao,
    valor_liquido_calculado,
    diferenca_valor_liquido,
    percentual_antecipado,
    percentual_desconto_efetivo,

    diagnostico_qualidade,
    alertas_qualidade

)

SELECT

    recebivel_id,
    empresa_id,
    sacado_ficticio_id,
    numero_documento_ficticio,
    data_emissao,
    data_vencimento,
    valor_original,
    valor_antecipado,
    taxa_desconto,
    valor_desconto,
    valor_liquido,
    status_recebivel,

    recebivel_id_referencia,
    quantidade_registros_id,
    quantidade_versoes_id,
    quantidade_ids_documento,
    quantidade_versoes_documento,
    ordem_registro,
    classificacao_duplicidade,

    empresa_valida,
    sacado_valido,
    empresa_candidata,

    prazo_dias,
    campos_antecipacao_preenchidos,
    classificacao_antecipacao,
    valor_liquido_calculado,
    diferenca_valor_liquido,
    percentual_antecipado,
    percentual_desconto_efetivo,

    diagnostico_qualidade,
    alertas_qualidade

FROM nexo_staging.vw_recebiveis_final

WHERE destino = 'QUARANTINE';


-- =====================================================
-- FIM DA ETAPA 03
-- =====================================================