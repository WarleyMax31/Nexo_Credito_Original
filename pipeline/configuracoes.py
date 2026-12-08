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