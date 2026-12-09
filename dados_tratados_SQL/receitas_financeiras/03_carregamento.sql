-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: RECEITAS_FINANCEIRAS
-- CARREGAMENTO TRANSACIONAL
-- =====================================================

INSERT INTO nexo_staging.receitas_financeiras (

    receita_id,
    operacao_id,
    empresa_id,
    data_receita,
    tipo_receita,
    valor_bruto,
    impostos_estimados,
    valor_liquido_original,
    valor_liquido,
    status_receita,
    status_operacao,
    data_solicitacao,
    data_liberacao,
    origem_operacao,
    quantidade_registros_id,
    valor_liquido_calculado,
    diferenca_liquido_original,
    classificacao_financeira,
    valor_liquido_recuperado,
    diferenca_liquido_final,
    percentual_impostos,
    percentual_liquido,
    valor_liquido_reconhecido,
    valor_liquido_pendente,
    alertas_qualidade

)

SELECT

    receita_id,
    operacao_id,
    empresa_id,
    data_receita,
    tipo_receita,
    valor_bruto,
    impostos_estimados,
    valor_liquido_original,
    valor_liquido,
    status_receita,
    status_operacao,
    data_solicitacao,
    data_liberacao,
    origem_operacao,
    quantidade_registros_id,
    valor_liquido_calculado,
    diferenca_liquido_original,
    classificacao_financeira,
    valor_liquido_recuperado,
    diferenca_liquido_final,
    percentual_impostos,
    percentual_liquido,
    valor_liquido_reconhecido,
    valor_liquido_pendente,
    alertas_qualidade

FROM nexo_staging.vw_receitas_financeiras_final

WHERE destino = 'STAGING';


INSERT INTO nexo_quarantine.receitas_financeiras (

    receita_id,
    operacao_id,
    empresa_id,
    data_receita,
    tipo_receita,
    valor_bruto,
    impostos_estimados,
    valor_liquido_original,
    valor_liquido,
    status_receita,
    status_operacao,
    data_solicitacao,
    data_liberacao,
    origem_operacao,
    quantidade_registros_id,
    valor_liquido_calculado,
    diferenca_liquido_original,
    classificacao_financeira,
    valor_liquido_recuperado,
    diferenca_liquido_final,
    percentual_impostos,
    percentual_liquido,
    valor_liquido_reconhecido,
    valor_liquido_pendente,
    alertas_qualidade,
    diagnostico_qualidade

)

SELECT

    receita_id,
    operacao_id,
    empresa_id,
    data_receita,
    tipo_receita,
    valor_bruto,
    impostos_estimados,
    valor_liquido_original,
    valor_liquido,
    status_receita,
    status_operacao,
    data_solicitacao,
    data_liberacao,
    origem_operacao,
    quantidade_registros_id,
    valor_liquido_calculado,
    diferenca_liquido_original,
    classificacao_financeira,
    valor_liquido_recuperado,
    diferenca_liquido_final,
    percentual_impostos,
    percentual_liquido,
    valor_liquido_reconhecido,
    valor_liquido_pendente,
    alertas_qualidade,
    diagnostico_qualidade

FROM nexo_staging.vw_receitas_financeiras_final

WHERE destino = 'QUARANTINE';


-- COMMIT E ROLLBACK CONTROLADOS PELO PYTHON