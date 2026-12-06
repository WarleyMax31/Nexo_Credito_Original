-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: PARCELAS
-- ETAPA 03: CARREGAMENTO
-- =====================================================

-- Carregamento STAGING

INSERT INTO nexo_staging.parcelas (

    parcela_id,
    contrato_id,
    numero_parcela,
    data_vencimento,
    valor_principal,
    valor_juros,
    valor_parcela,
    status_parcela,
    dias_atraso,
    saldo_devedor,
    saldo_devedor_original,
    saldo_devedor_calculado,
    saldo_recuperado,
    divergencia_status_atraso,
    alertas_qualidade

)

SELECT

    parcela_id,
    contrato_id,
    numero_parcela,
    data_vencimento,
    valor_principal,
    valor_juros,
    valor_parcela,
    status_parcela,
    dias_atraso,
    saldo_devedor,
    saldo_devedor_original,
    saldo_devedor_calculado,
    saldo_recuperado,
    divergencia_status_atraso,
    alertas_qualidade

FROM nexo_staging.vw_parcelas_final

WHERE destino = 'STAGING';


-- Carregamento QUARANTINE

INSERT INTO nexo_quarantine.parcelas (

    parcela_id,
    contrato_id,
    numero_parcela,
    data_vencimento,
    valor_principal,
    valor_juros,
    valor_parcela,
    status_parcela,
    dias_atraso,
    saldo_devedor,
    saldo_devedor_original,
    saldo_devedor_calculado,
    saldo_recuperado,
    divergencia_status_atraso,
    origem_contrato,
    diagnostico_qualidade,
    alertas_qualidade

)

SELECT

    parcela_id,
    contrato_id,
    numero_parcela,
    data_vencimento,
    valor_principal,
    valor_juros,
    valor_parcela,
    status_parcela,
    dias_atraso,
    saldo_devedor,
    saldo_devedor_original,
    saldo_devedor_calculado,
    saldo_recuperado,
    divergencia_status_atraso,
    origem_contrato,
    diagnostico_qualidade,
    alertas_qualidade

FROM nexo_staging.vw_parcelas_final

WHERE destino = 'QUARANTINE';