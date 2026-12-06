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