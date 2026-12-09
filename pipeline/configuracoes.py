CONFIGURACOES_CARGA = {

    "pagamentos": {

        "chave": "pagamento_id",

        "origem": "vw_pagamentos_final",

        "arquivo_sql": (
            "dados_tratados_SQL/pagamentos/"
            "03_carregamento.sql"
        ),

        "colunas_auditoria": [

            "valor_pago",
            "valor_multa",
            "valor_juros_atraso",
            "desconto_concedido",
            "valor_recebimento_confirmado",
            "valor_pagamento_parcial",
            "duplicidade_excedente"

        ],

        "coluna_recuperacao": None

    }

}

CONFIGURACOES_CARGA["renegociacoes"] = {

    "chave": "renegociacao_id",

    "origem": "vw_renegociacoes_final",

    "arquivo_sql": (
        "dados_tratados_SQL/renegociacoes/"
        "03_carregamento.sql"
    ),

    "colunas_auditoria": [

        "saldo_anterior",
        "valor_renegociado",
        "novo_prazo_meses",
        "nova_taxa_mensal",
        "taxa_original",
        "prazo_original",
        "variacao_valor",
        "percentual_variacao",
        "variacao_taxa_pp",
        "variacao_prazo"

    ],

    "coluna_recuperacao": None

}

CONFIGURACOES_CARGA["garantias"] = {

    "chave": "garantia_id",

    "origem": "vw_garantias_final",

    "arquivo_sql": (
        "dados_tratados_SQL/garantias/"
        "03_carregamento.sql"
    ),

    "colunas_auditoria": [

        "valor_estimado",
        "percentual_cobertura",
        "valor_aprovado",
        "cobertura_calculada",
        "diferenca_cobertura",
        "elegivel_cobertura",
        "valor_garantia_elegivel"

    ],

    "coluna_recuperacao": None

}


# =====================================================
# CONFIGURACAO: SACADOS
# =====================================================

CONFIGURACOES_CARGA["sacados"] = {

    "chave": "sacado_id",

    "origem": "vw_sacados_final",

    "arquivo_sql": (
        "dados_tratados_SQL/sacados/"
        "03_carregamento.sql"
    ),

    "colunas_auditoria": [
        "estado_corrigido"
    ],

    "coluna_recuperacao": None

}

# =====================================================
# CONFIGURACAO: RECEBIVEIS
# =====================================================

CONFIGURACOES_CARGA["recebiveis"] = {

    "chave": "recebivel_id",

    "origem": "vw_recebiveis_final",

    "arquivo_sql": (
        "dados_tratados_SQL/recebiveis/"
        "03_carregamento.sql"
    ),

    "colunas_auditoria": [

        "valor_original",
        "valor_antecipado",
        "taxa_desconto",
        "valor_desconto",
        "valor_liquido",
        "prazo_dias",
        "valor_liquido_calculado",
        "diferenca_valor_liquido",
        "percentual_antecipado",
        "percentual_desconto_efetivo"

    ],

    "coluna_recuperacao": None

}

# =====================================================
# CONFIGURACAO: ANTECIPACOES
# =====================================================

CONFIGURACOES_CARGA["antecipacoes"] = {

    "chave": "antecipacao_id",

    "origem": "vw_antecipacoes_final",

    "arquivo_sql": (
        "dados_tratados_SQL/antecipacoes/"
        "03_carregamento.sql"
    ),

    "colunas_auditoria": [

        # DADOS ORIGINAIS

        "quantidade_recebiveis",
        "valor_bruto",
        "taxa_antecipacao",
        "valor_desconto",
        "tarifas",
        "valor_liquido_liberado",

        # CONTROLE DOS RELACIONAMENTOS

        "quantidade_vinculos_raw",
        "quantidade_recebiveis_distintos",
        "quantidade_vinculos_ausentes",
        "quantidade_recebiveis_validos",
        "quantidade_titulos_antecipados",
        "diferenca_quantidade_recebiveis",
        "quantidade_recebiveis_nao_aprovados",
        "quantidade_vinculos_duplicados",

        # VALORES DOS TITULOS

        "soma_valor_original_titulos",
        "soma_valor_antecipado_titulos",
        "soma_valor_desconto_titulos",
        "soma_valor_liquido_titulos",

        # INDICADORES FINANCEIROS

        "valor_liquido_calculado",
        "diferenca_valor_liquido",
        "custo_total_antecipacao",
        "percentual_desconto_efetivo",
        "percentual_tarifas",
        "percentual_custo_total",
        "ticket_medio_recebivel",

        # CONCILIACAO ENTRE TABELAS

        "conciliacao_titulos_avaliavel",
        "diferenca_bruto_titulos",
        "diferenca_desconto_titulos",
        "diferenca_liquido_titulos"

    ],

    "coluna_recuperacao": None

}

# =====================================================
# CONFIGURACAO: ANTECIPACAO RECEBIVEIS
# =====================================================

CONFIGURACOES_CARGA["antecipacao_recebiveis"] = {

    # CHAVE PRIMARIA COMPOSTA

    "chave": [

        "antecipacao_id",

        "recebivel_id"

    ],

    "origem": "vw_antecipacao_recebiveis_final",

    "arquivo_sql": (
        "dados_tratados_SQL/antecipacao_recebiveis/"
        "03_carregamento.sql"
    ),

    "colunas_auditoria": [

        # CONTROLE DOS VINCULOS

        "quantidade_registros_par",
        "ordem_registro",
        "quantidade_antecipacoes",

        # INFORMACOES FINANCEIRAS

        "valor_antecipado",
        "valor_desconto",
        "valor_liquido",
        "taxa_desconto_original",
        "taxa_antecipacao",

        # INDICADORES DE QUALIDADE

        "duplicidade_excedente",
        "empresas_consistentes",
        "datas_consistentes",
        "prazo_real_dias",

        # CONCILIACAO DAS TAXAS

        "desconto_calculado_taxa_original",
        "desconto_calculado_taxa_antecipacao",
        "diferenca_desconto_original",
        "diferenca_desconto_antecipacao",
        "taxa_candidata_recuperacao"

    ],

    "coluna_recuperacao": None

}

# =====================================================
# CLIENTES_CONTATOS
# =====================================================

CONFIGURACOES_CARGA["clientes_contatos"] = {

    "chave": "contato_id",

    "origem": "vw_clientes_contatos_final",

    "arquivo_sql": (
        "dados_tratados_SQL/"
        "clientes_contatos/"
        "03_carregamento.sql"
    ),

    "colunas_auditoria": [

        "cidade_recuperada",

        "estado_corrigido",

        "email_valido",

        "telefone_valido"

    ],

    "coluna_recuperacao": "cidade_recuperada"

}

# =====================================================
# HISTORICO_STATUS
# =====================================================

CONFIGURACOES_CARGA["historico_status"] = {

    "chave": "historico_id",

    "origem": "vw_historico_status_final",

    "arquivo_sql": (
        "dados_tratados_SQL/"
        "historico_status/"
        "03_carregamento.sql"
    ),

    "colunas_auditoria": [

        "quantidade_registros_id",

        "eventos_mesma_data",

        "quantidade_evidencias",

        "status_recuperado"

    ],

    "coluna_recuperacao": "status_recuperado"

}

# =====================================================
# RECEITAS_FINANCEIRAS
# =====================================================

CONFIGURACOES_CARGA["receitas_financeiras"] = {

    "chave": "receita_id",

    "origem": "vw_receitas_financeiras_final",

    "arquivo_sql": (
        "dados_tratados_SQL/"
        "receitas_financeiras/"
        "03_carregamento.sql"
    ),

    "colunas_auditoria": [

        "valor_bruto",

        "impostos_estimados",

        "valor_liquido_original",

        "valor_liquido",

        "quantidade_registros_id",

        "valor_liquido_calculado",

        "diferenca_liquido_original",

        "valor_liquido_recuperado",

        "diferenca_liquido_final",

        "percentual_impostos",

        "percentual_liquido",

        "valor_liquido_reconhecido",

        "valor_liquido_pendente"

    ],

    "coluna_recuperacao": "valor_liquido_recuperado"

}


# =====================================================
# DESPESAS_OPERACIONAIS
# =====================================================

CONFIGURACOES_CARGA["despesas_operacionais"] = {

    "chave": "despesa_id",

    "origem": "vw_despesas_operacionais_final",

    "arquivo_sql": (
        "dados_tratados_SQL/"
        "despesas_operacionais/"
        "03_carregamento.sql"
    ),

    "colunas_auditoria": [

        "valor_despesa",

        "quantidade_registros_id",

        "quantidade_lancamentos_similares",

        "valor_despesa_paga",

        "valor_despesa_pendente",

        "valor_despesa_cancelada",

        "valor_despesa_valida"

    ],

    "coluna_recuperacao": None

}

# =====================================================
# METAS_MENSAIS
# =====================================================

CONFIGURACOES_CARGA["metas_mensais"] = {

    "chave": "meta_id",

    "origem": "vw_metas_mensais_final",

    "arquivo_sql": (
        "dados_tratados_SQL/"
        "metas_mensais/"
        "03_carregamento.sql"
    ),

    "colunas_auditoria": [

        "meta_valor",

        "resultado_valor",

        "quantidade_registros_id",

        "quantidade_metas_indicador_mes",

        "formato_monetario_incompativel",

        "meta_quantitativa_fracionada",

        "variacao_absoluta",

        "variacao_percentual",

        "desvio_favoravel",

        "percentual_atingimento",

        "meta_alcancada"

    ],

    "coluna_recuperacao": None

}