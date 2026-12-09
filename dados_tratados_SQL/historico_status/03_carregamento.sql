-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: HISTORICO_STATUS
-- CARREGAMENTO TRANSACIONAL
-- =====================================================

INSERT INTO nexo_staging.historico_status (

    historico_id,
    tipo_registro,
    registro_id,
    operacao_id,
    contrato_id,
    status_anterior,
    status_novo_original,
    status_novo,
    data_alteracao_original,
    data_alteracao,
    motivo_alteracao,
    origem_registro,
    quantidade_registros_id,
    eventos_mesma_data,
    status_candidato,
    quantidade_evidencias,
    status_recuperado,
    alertas_qualidade

)

SELECT

    historico_id,
    tipo_registro,
    registro_id,
    operacao_id,
    contrato_id,
    status_anterior,
    status_novo_original,
    status_novo,
    data_alteracao_original,
    data_alteracao,
    motivo_alteracao,
    origem_registro,
    quantidade_registros_id,
    eventos_mesma_data,
    status_candidato,
    quantidade_evidencias,
    status_recuperado,
    alertas_qualidade

FROM nexo_staging.vw_historico_status_final

WHERE destino = 'STAGING';


INSERT INTO nexo_quarantine.historico_status (

    historico_id,
    tipo_registro,
    registro_id,
    operacao_id,
    contrato_id,
    status_anterior,
    status_novo_original,
    status_novo,
    data_alteracao_original,
    data_alteracao,
    motivo_alteracao,
    origem_registro,
    quantidade_registros_id,
    eventos_mesma_data,
    status_candidato,
    quantidade_evidencias,
    status_recuperado,
    alertas_qualidade,
    diagnostico_qualidade

)

SELECT

    historico_id,
    tipo_registro,
    registro_id,
    operacao_id,
    contrato_id,
    status_anterior,
    status_novo_original,
    status_novo,
    data_alteracao_original,
    data_alteracao,
    motivo_alteracao,
    origem_registro,
    quantidade_registros_id,
    eventos_mesma_data,
    status_candidato,
    quantidade_evidencias,
    status_recuperado,
    alertas_qualidade,
    diagnostico_qualidade

FROM nexo_staging.vw_historico_status_final

WHERE destino = 'QUARANTINE';


-- COMMIT E ROLLBACK CONTROLADOS PELO PYTHON