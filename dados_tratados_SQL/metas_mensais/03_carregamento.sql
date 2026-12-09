-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: METAS_MENSAIS
-- CARREGAMENTO TRANSACIONAL
-- =====================================================

INSERT INTO nexo_staging.metas_mensais (

    meta_id,
    mes_referencia_original,
    mes_referencia,
    indicador,
    meta_valor_original,
    resultado_valor_original,
    meta_valor,
    resultado_valor,
    unidade_medida,
    quantidade_registros_id,
    quantidade_metas_indicador_mes,
    direcao_indicador,
    unidade_esperada,
    formato_monetario_incompativel,
    meta_quantitativa_fracionada,
    variacao_absoluta,
    variacao_percentual,
    desvio_favoravel,
    percentual_atingimento,
    classificacao_desempenho,
    meta_alcancada,
    alertas_qualidade

)

SELECT

    meta_id,
    mes_referencia_original,
    mes_referencia,
    indicador,
    meta_valor_original,
    resultado_valor_original,
    meta_valor,
    resultado_valor,
    unidade_medida,
    quantidade_registros_id,
    quantidade_metas_indicador_mes,
    direcao_indicador,
    unidade_esperada,
    formato_monetario_incompativel,
    meta_quantitativa_fracionada,
    variacao_absoluta,
    variacao_percentual,
    desvio_favoravel,
    percentual_atingimento,
    classificacao_desempenho,
    meta_alcancada,
    alertas_qualidade

FROM nexo_staging.vw_metas_mensais_final

WHERE destino = 'STAGING';


INSERT INTO nexo_quarantine.metas_mensais (

    meta_id,
    mes_referencia_original,
    mes_referencia,
    indicador,
    meta_valor_original,
    resultado_valor_original,
    meta_valor,
    resultado_valor,
    unidade_medida,
    quantidade_registros_id,
    quantidade_metas_indicador_mes,
    direcao_indicador,
    unidade_esperada,
    formato_monetario_incompativel,
    meta_quantitativa_fracionada,
    variacao_absoluta,
    variacao_percentual,
    desvio_favoravel,
    percentual_atingimento,
    classificacao_desempenho,
    meta_alcancada,
    alertas_qualidade,
    diagnostico_qualidade

)

SELECT

    meta_id,
    mes_referencia_original,
    mes_referencia,
    indicador,
    meta_valor_original,
    resultado_valor_original,
    meta_valor,
    resultado_valor,
    unidade_medida,
    quantidade_registros_id,
    quantidade_metas_indicador_mes,
    direcao_indicador,
    unidade_esperada,
    formato_monetario_incompativel,
    meta_quantitativa_fracionada,
    variacao_absoluta,
    variacao_percentual,
    desvio_favoravel,
    percentual_atingimento,
    classificacao_desempenho,
    meta_alcancada,
    alertas_qualidade,
    diagnostico_qualidade

FROM nexo_staging.vw_metas_mensais_final

WHERE destino = 'QUARANTINE';


-- COMMIT E ROLLBACK CONTROLADOS PELO PYTHON