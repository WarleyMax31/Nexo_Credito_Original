-- =====================================================
-- CARREGAMENTO STAGING
-- =====================================================

INSERT INTO nexo_staging.pagamentos (

    pagamento_id,
    parcela_id,
    data_pagamento,
    valor_pago,
    valor_multa,
    valor_juros_atraso,
    desconto_concedido,
    forma_pagamento,
    status_pagamento,
    quantidade_pagamentos,
    valor_integral_esperado,
    diferenca_financeira,
    duplicidade_excedente,
    valor_recebimento_confirmado,
    valor_pagamento_parcial,
    alertas_qualidade

)

SELECT

    pagamento_id,
    parcela_id,
    data_pagamento,
    valor_pago,
    valor_multa,
    valor_juros_atraso,
    desconto_concedido,
    forma_pagamento,
    status_pagamento,
    quantidade_pagamentos,
    valor_integral_esperado,
    diferenca_financeira,
    duplicidade_excedente,
    valor_recebimento_confirmado,
    valor_pagamento_parcial,
    alertas_qualidade

FROM nexo_staging.vw_pagamentos_final

WHERE destino = 'STAGING';


-- =====================================================
-- CARREGAMENTO QUARANTINE
-- =====================================================

INSERT INTO nexo_quarantine.pagamentos (

    pagamento_id,
    parcela_id,
    data_pagamento,
    valor_pago,
    valor_multa,
    valor_juros_atraso,
    desconto_concedido,
    forma_pagamento,
    status_pagamento,
    quantidade_pagamentos,
    valor_integral_esperado,
    diferenca_financeira,
    duplicidade_excedente,
    valor_recebimento_confirmado,
    valor_pagamento_parcial,
    origem_parcela,
    diagnostico_qualidade,
    alertas_qualidade

)

SELECT

    pagamento_id,
    parcela_id,
    data_pagamento,
    valor_pago,
    valor_multa,
    valor_juros_atraso,
    desconto_concedido,
    forma_pagamento,
    status_pagamento,
    quantidade_pagamentos,
    valor_integral_esperado,
    diferenca_financeira,
    duplicidade_excedente,
    valor_recebimento_confirmado,
    valor_pagamento_parcial,
    origem_parcela,
    diagnostico_qualidade,
    alertas_qualidade

FROM nexo_staging.vw_pagamentos_final

WHERE destino = 'QUARANTINE';