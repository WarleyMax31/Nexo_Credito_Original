-- =====================================================
-- NEXO DATA ENGINEER 2.0
-- TABELA: CLIENTES_CONTATOS
-- CARREGAMENTO TRANSACIONAL
-- =====================================================

-- =====================================================
-- 01. CARREGAR STAGING
-- =====================================================

INSERT INTO nexo_staging.clientes_contatos (

    contato_id,
    empresa_id,
    tipo_contato,
    email_ficticio,
    telefone_ficticio,
    cidade_original,
    cidade,
    estado_original,
    estado,
    nome_estado,
    data_atualizacao,
    cidade_recuperada,
    estado_corrigido,
    email_valido,
    telefone_valido,
    alertas_qualidade

)

SELECT

    contato_id,
    empresa_id,
    tipo_contato,
    email_ficticio,
    telefone_ficticio,
    cidade_original,
    cidade,
    estado_original,
    estado,
    nome_estado,
    data_atualizacao,
    cidade_recuperada,
    estado_corrigido,
    email_valido,
    telefone_valido,
    alertas_qualidade

FROM nexo_staging.vw_clientes_contatos_final

WHERE destino = 'STAGING';


-- =====================================================
-- 02. CARREGAR QUARANTINE
-- =====================================================

INSERT INTO nexo_quarantine.clientes_contatos (

    contato_id,
    empresa_id,
    tipo_contato,
    email_ficticio,
    telefone_ficticio,
    cidade_original,
    cidade,
    estado_original,
    estado,
    nome_estado,
    data_atualizacao,
    cidade_recuperada,
    estado_corrigido,
    email_valido,
    telefone_valido,
    quantidade_registros_id,
    diagnostico_qualidade,
    alertas_qualidade

)

SELECT

    contato_id,
    empresa_id,
    tipo_contato,
    email_ficticio,
    telefone_ficticio,
    cidade_original,
    cidade,
    estado_original,
    estado,
    nome_estado,
    data_atualizacao,
    cidade_recuperada,
    estado_corrigido,
    email_valido,
    telefone_valido,
    quantidade_registros_id,
    diagnostico_qualidade,
    alertas_qualidade

FROM nexo_staging.vw_clientes_contatos_final

WHERE destino = 'QUARANTINE';


-- FIM DO CARREGAMENTO
-- COMMIT E ROLLBACK CONTROLADOS PELO PYTHON