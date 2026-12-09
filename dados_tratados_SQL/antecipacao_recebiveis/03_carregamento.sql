-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: ANTECIPACAO_RECEBIVEIS
-- ETAPA 03: CARREGAMENTO
-- =====================================================


-- =====================================================
-- 01. CARREGAMENTO DA CAMADA STAGING
-- =====================================================

INSERT INTO nexo_staging.antecipacao_recebiveis (

    antecipacao_id,

    recebivel_id,

    quantidade_registros_par,

    ordem_registro,

    origem_antecipacao,

    origem_recebivel,

    quantidade_antecipacoes,

    empresa_antecipacao,

    empresa_recebivel,

    data_operacao,

    data_emissao,

    data_vencimento,

    status_antecipacao,

    status_recebivel,

    valor_antecipado,

    valor_desconto,

    valor_liquido,

    taxa_desconto_original,

    taxa_antecipacao,

    duplicidade_excedente,

    empresas_consistentes,

    datas_consistentes,

    prazo_real_dias,

    desconto_calculado_taxa_original,

    desconto_calculado_taxa_antecipacao,

    diferenca_desconto_original,

    diferenca_desconto_antecipacao,

    taxa_candidata_recuperacao,

    classificacao_taxa,

    alertas_qualidade

)

SELECT

    antecipacao_id,

    recebivel_id,

    quantidade_registros_par,

    ordem_registro,

    origem_antecipacao,

    origem_recebivel,

    quantidade_antecipacoes,

    empresa_antecipacao,

    empresa_recebivel,

    data_operacao,

    data_emissao,

    data_vencimento,

    status_antecipacao,

    status_recebivel,

    valor_antecipado,

    valor_desconto,

    valor_liquido,

    taxa_desconto_original,

    taxa_antecipacao,

    duplicidade_excedente,

    empresas_consistentes,

    datas_consistentes,

    prazo_real_dias,

    desconto_calculado_taxa_original,

    desconto_calculado_taxa_antecipacao,

    diferenca_desconto_original,

    diferenca_desconto_antecipacao,

    taxa_candidata_recuperacao,

    classificacao_taxa,

    alertas_qualidade

FROM nexo_staging.vw_antecipacao_recebiveis_final

WHERE destino = 'STAGING';



-- =====================================================
-- 02. CARREGAMENTO DA CAMADA QUARANTINE
-- =====================================================

INSERT INTO nexo_quarantine.antecipacao_recebiveis (

    antecipacao_id,

    recebivel_id,

    quantidade_registros_par,

    ordem_registro,

    origem_antecipacao,

    origem_recebivel,

    quantidade_antecipacoes,

    empresa_antecipacao,

    empresa_recebivel,

    data_operacao,

    data_emissao,

    data_vencimento,

    status_antecipacao,

    status_recebivel,

    valor_antecipado,

    valor_desconto,

    valor_liquido,

    taxa_desconto_original,

    taxa_antecipacao,

    duplicidade_excedente,

    empresas_consistentes,

    datas_consistentes,

    prazo_real_dias,

    desconto_calculado_taxa_original,

    desconto_calculado_taxa_antecipacao,

    diferenca_desconto_original,

    diferenca_desconto_antecipacao,

    taxa_candidata_recuperacao,

    classificacao_taxa,

    diagnostico_qualidade,

    alertas_qualidade

)

SELECT

    antecipacao_id,

    recebivel_id,

    quantidade_registros_par,

    ordem_registro,

    origem_antecipacao,

    origem_recebivel,

    quantidade_antecipacoes,

    empresa_antecipacao,

    empresa_recebivel,

    data_operacao,

    data_emissao,

    data_vencimento,

    status_antecipacao,

    status_recebivel,

    valor_antecipado,

    valor_desconto,

    valor_liquido,

    taxa_desconto_original,

    taxa_antecipacao,

    duplicidade_excedente,

    empresas_consistentes,

    datas_consistentes,

    prazo_real_dias,

    desconto_calculado_taxa_original,

    desconto_calculado_taxa_antecipacao,

    diferenca_desconto_original,

    diferenca_desconto_antecipacao,

    taxa_candidata_recuperacao,

    classificacao_taxa,

    diagnostico_qualidade,

    alertas_qualidade

FROM nexo_staging.vw_antecipacao_recebiveis_final

WHERE destino = 'QUARANTINE';



-- =====================================================
-- FIM DA ETAPA 03 - CARREGAMENTO
--
-- CONTROLE TRANSACIONAL REALIZADO PELO PIPELINE PYTHON
-- =====================================================