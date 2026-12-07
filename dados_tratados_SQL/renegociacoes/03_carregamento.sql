-- =====================================================
-- CARREGAMENTO STAGING
-- =====================================================

INSERT INTO nexo_staging.renegociacoes (

    renegociacao_id,
    contrato_id,
    data_renegociacao,
    saldo_anterior,
    valor_renegociado,
    novo_prazo_meses,
    nova_taxa_mensal,
    motivo_renegociacao,
    status_renegociacao,
    taxa_original,
    prazo_original,
    variacao_valor,
    percentual_variacao,
    variacao_taxa_pp,
    variacao_prazo,
    classificacao_variacao,
    quantidade_renegociacoes,
    alertas_qualidade

)

SELECT

    renegociacao_id,
    contrato_id,
    data_renegociacao,
    saldo_anterior,
    valor_renegociado,
    novo_prazo_meses,
    nova_taxa_mensal,
    motivo_renegociacao,
    status_renegociacao,
    taxa_original,
    prazo_original,
    variacao_valor,
    percentual_variacao,
    variacao_taxa_pp,
    variacao_prazo,
    classificacao_variacao,
    quantidade_renegociacoes,
    alertas_qualidade

FROM nexo_staging.vw_renegociacoes_final

WHERE destino = 'STAGING';


-- =====================================================
-- CARREGAMENTO QUARANTINE
-- =====================================================

INSERT INTO nexo_quarantine.renegociacoes (

    renegociacao_id,
    contrato_id,
    data_renegociacao,
    saldo_anterior,
    valor_renegociado,
    novo_prazo_meses,
    nova_taxa_mensal,
    motivo_renegociacao,
    status_renegociacao,
    taxa_original,
    prazo_original,
    variacao_valor,
    percentual_variacao,
    variacao_taxa_pp,
    variacao_prazo,
    classificacao_variacao,
    quantidade_renegociacoes,
    origem_contrato,
    diagnostico_qualidade,
    alertas_qualidade

)

SELECT

    renegociacao_id,
    contrato_id,
    data_renegociacao,
    saldo_anterior,
    valor_renegociado,
    novo_prazo_meses,
    nova_taxa_mensal,
    motivo_renegociacao,
    status_renegociacao,
    taxa_original,
    prazo_original,
    variacao_valor,
    percentual_variacao,
    variacao_taxa_pp,
    variacao_prazo,
    classificacao_variacao,
    quantidade_renegociacoes,
    origem_contrato,
    diagnostico_qualidade,
    alertas_qualidade

FROM nexo_staging.vw_renegociacoes_final

WHERE destino = 'QUARANTINE';