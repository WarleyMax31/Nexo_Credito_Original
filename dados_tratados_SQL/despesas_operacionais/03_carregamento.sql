-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: DESPESAS_OPERACIONAIS
-- CARREGAMENTO TRANSACIONAL
-- =====================================================

INSERT INTO nexo_staging.despesas_operacionais (

    despesa_id,
    data_despesa,
    categoria_despesa,
    descricao,
    departamento,
    valor_despesa,
    status_pagamento,
    quantidade_registros_id,
    quantidade_lancamentos_similares,
    valor_despesa_paga,
    valor_despesa_pendente,
    valor_despesa_cancelada,
    valor_despesa_valida,
    alertas_qualidade

)

SELECT

    despesa_id,
    data_despesa,
    categoria_despesa,
    descricao,
    departamento,
    valor_despesa,
    status_pagamento,
    quantidade_registros_id,
    quantidade_lancamentos_similares,
    valor_despesa_paga,
    valor_despesa_pendente,
    valor_despesa_cancelada,
    valor_despesa_valida,
    alertas_qualidade

FROM nexo_staging.vw_despesas_operacionais_final

WHERE destino = 'STAGING';


INSERT INTO nexo_quarantine.despesas_operacionais (

    despesa_id,
    data_despesa,
    categoria_despesa,
    descricao,
    departamento,
    valor_despesa,
    status_pagamento,
    quantidade_registros_id,
    quantidade_lancamentos_similares,
    valor_despesa_paga,
    valor_despesa_pendente,
    valor_despesa_cancelada,
    valor_despesa_valida,
    alertas_qualidade,
    diagnostico_qualidade

)

SELECT

    despesa_id,
    data_despesa,
    categoria_despesa,
    descricao,
    departamento,
    valor_despesa,
    status_pagamento,
    quantidade_registros_id,
    quantidade_lancamentos_similares,
    valor_despesa_paga,
    valor_despesa_pendente,
    valor_despesa_cancelada,
    valor_despesa_valida,
    alertas_qualidade,
    diagnostico_qualidade

FROM nexo_staging.vw_despesas_operacionais_final

WHERE destino = 'QUARANTINE';


-- COMMIT E ROLLBACK CONTROLADOS PELO PYTHON