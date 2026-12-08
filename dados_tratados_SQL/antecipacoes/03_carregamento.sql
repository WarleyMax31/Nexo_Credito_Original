-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: ANTECIPACOES
-- ETAPA 03: CARREGAMENTO
-- =====================================================


-- =====================================================
-- 01. CARREGAMENTO - STAGING
-- =====================================================

INSERT INTO nexo_staging.antecipacoes (

    -- DADOS ORIGINAIS

    antecipacao_id,
    empresa_id,
    data_operacao,
    quantidade_recebiveis,
    valor_bruto,
    taxa_antecipacao,
    valor_desconto,
    tarifas,
    valor_liquido_liberado,
    status_antecipacao,

    -- CONTROLE DOS RELACIONAMENTOS

    quantidade_vinculos_raw,
    quantidade_recebiveis_distintos,
    quantidade_vinculos_ausentes,
    quantidade_recebiveis_validos,
    quantidade_titulos_antecipados,
    diferenca_quantidade_recebiveis,
    quantidade_recebiveis_nao_aprovados,
    quantidade_vinculos_duplicados,

    -- VALORES DOS TITULOS RELACIONADOS

    soma_valor_original_titulos,
    soma_valor_antecipado_titulos,
    soma_valor_desconto_titulos,
    soma_valor_liquido_titulos,

    -- INDICADORES FINANCEIROS

    valor_liquido_calculado,
    diferenca_valor_liquido,
    custo_total_antecipacao,
    percentual_desconto_efetivo,
    percentual_tarifas,
    percentual_custo_total,
    ticket_medio_recebivel,

    -- CONCILIACAO ENTRE TABELAS

    conciliacao_titulos_avaliavel,
    diferenca_bruto_titulos,
    diferenca_desconto_titulos,
    diferenca_liquido_titulos,
    classificacao_conciliacao,
    alertas_qualidade

)

SELECT

    antecipacao_id,
    empresa_id,
    data_operacao,
    quantidade_recebiveis,
    valor_bruto,
    taxa_antecipacao,
    valor_desconto,
    tarifas,
    valor_liquido_liberado,
    status_antecipacao,

    quantidade_vinculos_raw,
    quantidade_recebiveis_distintos,
    quantidade_vinculos_ausentes,
    quantidade_recebiveis_validos,
    quantidade_titulos_antecipados,
    diferenca_quantidade_recebiveis,
    quantidade_recebiveis_nao_aprovados,
    quantidade_vinculos_duplicados,

    soma_valor_original_titulos,
    soma_valor_antecipado_titulos,
    soma_valor_desconto_titulos,
    soma_valor_liquido_titulos,

    valor_liquido_calculado,
    diferenca_valor_liquido,
    custo_total_antecipacao,
    percentual_desconto_efetivo,
    percentual_tarifas,
    percentual_custo_total,
    ticket_medio_recebivel,

    conciliacao_titulos_avaliavel,
    diferenca_bruto_titulos,
    diferenca_desconto_titulos,
    diferenca_liquido_titulos,
    classificacao_conciliacao,
    alertas_qualidade

FROM nexo_staging.vw_antecipacoes_final

WHERE destino = 'STAGING';



-- =====================================================
-- 02. CARREGAMENTO - QUARANTINE
-- =====================================================

INSERT INTO nexo_quarantine.antecipacoes (

    -- DADOS ORIGINAIS

    antecipacao_id,
    empresa_id,
    data_operacao,
    quantidade_recebiveis,
    valor_bruto,
    taxa_antecipacao,
    valor_desconto,
    tarifas,
    valor_liquido_liberado,
    status_antecipacao,

    -- CONTROLE CADASTRAL

    quantidade_registros_id,
    empresa_valida,

    -- CONTROLE DOS RELACIONAMENTOS

    quantidade_vinculos_raw,
    quantidade_recebiveis_distintos,
    quantidade_vinculos_ausentes,
    quantidade_recebiveis_validos,
    quantidade_titulos_antecipados,
    diferenca_quantidade_recebiveis,
    quantidade_recebiveis_nao_aprovados,
    quantidade_vinculos_duplicados,

    -- VALORES DOS TITULOS RELACIONADOS

    soma_valor_original_titulos,
    soma_valor_antecipado_titulos,
    soma_valor_desconto_titulos,
    soma_valor_liquido_titulos,

    -- INDICADORES FINANCEIROS

    valor_liquido_calculado,
    diferenca_valor_liquido,
    custo_total_antecipacao,
    percentual_desconto_efetivo,
    percentual_tarifas,
    percentual_custo_total,
    ticket_medio_recebivel,

    -- CONCILIACAO ENTRE TABELAS

    conciliacao_titulos_avaliavel,
    diferenca_bruto_titulos,
    diferenca_desconto_titulos,
    diferenca_liquido_titulos,
    classificacao_conciliacao,

    -- RASTREABILIDADE

    diagnostico_qualidade,
    alertas_qualidade

)

SELECT

    antecipacao_id,
    empresa_id,
    data_operacao,
    quantidade_recebiveis,
    valor_bruto,
    taxa_antecipacao,
    valor_desconto,
    tarifas,
    valor_liquido_liberado,
    status_antecipacao,

    quantidade_registros_id,
    empresa_valida,

    quantidade_vinculos_raw,
    quantidade_recebiveis_distintos,
    quantidade_vinculos_ausentes,
    quantidade_recebiveis_validos,
    quantidade_titulos_antecipados,
    diferenca_quantidade_recebiveis,
    quantidade_recebiveis_nao_aprovados,
    quantidade_vinculos_duplicados,

    soma_valor_original_titulos,
    soma_valor_antecipado_titulos,
    soma_valor_desconto_titulos,
    soma_valor_liquido_titulos,

    valor_liquido_calculado,
    diferenca_valor_liquido,
    custo_total_antecipacao,
    percentual_desconto_efetivo,
    percentual_tarifas,
    percentual_custo_total,
    ticket_medio_recebivel,

    conciliacao_titulos_avaliavel,
    diferenca_bruto_titulos,
    diferenca_desconto_titulos,
    diferenca_liquido_titulos,
    classificacao_conciliacao,

    diagnostico_qualidade,
    alertas_qualidade

FROM nexo_staging.vw_antecipacoes_final

WHERE destino = 'QUARANTINE';


-- =====================================================
-- FIM DA ETAPA 03
-- =====================================================