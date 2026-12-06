
from pathlib import Path
import csv
import mysql.connector

# ==========================================
# 1. CONFIGURAÇÕES
# ==========================================

PASTA_DADOS = Path(__file__).parent / "dados_brutos"

CONFIG_MYSQL = {
    "host": "localhost",
    "port": 3306,
    "user": "root",
    "password": "",  # Preencha se seu MySQL possuir senha
    "database": "nexo_raw"
}

TAMANHO_LOTE = 1000

# ==========================================
# 2. MAPEAMENTO DOS ARQUIVOS E TABELAS
# ==========================================

TABELAS = {
    "analises_credito.csv": (
        "analises_credito",
        [
            "analise_id", "empresa_id", "data_analise",
            "faturamento_analisado", "endividamento_total",
            "score_credito", "risco_credito",
            "limite_solicitado", "limite_aprovado",
            "status_analise", "motivo_reprovacao"
        ]
    ),

    "antecipacao_recebiveis.csv": (
        "antecipacao_recebiveis",
        ["antecipacao_id", "recebivel_id"]
    ),

    "antecipacoes.csv": (
        "antecipacoes",
        [
            "antecipacao_id", "empresa_id", "data_operacao",
            "quantidade_recebiveis", "valor_bruto",
            "taxa_antecipacao", "valor_desconto",
            "tarifas", "valor_liquido_liberado",
            "status_antecipacao"
        ]
    ),

    "clientes_contatos.csv": (
        "clientes_contatos",
        [
            "contato_id", "empresa_id", "tipo_contato",
            "email_ficticio", "telefone_ficticio",
            "cidade", "estado", "data_atualizacao"
        ]
    ),

    "contratos.csv": (
        "contratos",
        [
            "contrato_id", "operacao_id",
            "numero_contrato_ficticio", "data_assinatura",
            "data_inicio", "data_vencimento_final",
            "valor_contratado", "taxa_mensal",
            "quantidade_parcelas", "status_contrato"
        ]
    ),

    "despesas_operacionais.csv": (
        "despesas_operacionais",
        [
            "despesa_id", "data_despesa",
            "categoria_despesa", "descricao",
            "departamento", "valor_despesa",
            "status_pagamento"
        ]
    ),

    "empresas.csv": (
        "empresas",
        [
            "empresa_id", "razao_social", "nome_fantasia",
            "cnpj_ficticio", "setor_economico",
            "porte_empresa", "cidade", "estado",
            "data_abertura", "faturamento_anual",
            "quantidade_funcionarios",
            "situacao_cadastral", "data_cadastro"
        ]
    ),

    "garantias.csv": (
        "garantias",
        [
            "garantia_id", "operacao_id", "tipo_garantia",
            "descricao_ficticia", "valor_estimado",
            "data_avaliacao", "percentual_cobertura",
            "status_garantia"
        ]
    ),

    "historico_status.csv": (
        "historico_status",
        [
            "historico_id", "tipo_registro", "registro_id",
            "status_anterior", "status_novo",
            "data_alteracao", "motivo_alteracao"
        ]
    ),

    "metas_mensais.csv": (
        "metas_mensais",
        [
            "Meta Id", "Mes Referencia", "Indicador",
            "Meta Valor", "Resultado Valor", "Unidade Medida"
        ],
        [
            "meta_id", "mes_referencia", "indicador",
            "meta_valor", "resultado_valor", "unidade_medida"
        ]
    ),

    "operacoes_credito.csv": (
        "operacoes_credito",
        [
            "operacao_id", "empresa_id", "analise_id",
            "tipo_operacao", "data_solicitacao",
            "data_aprovacao", "data_liberacao",
            "valor_solicitado", "valor_aprovado",
            "taxa_juros_mensal", "prazo_meses",
            "valor_total_contratado", "status_operacao"
        ]
    ),

    "pagamentos.csv": (
        "pagamentos",
        [
            "pagamento_id", "parcela_id", "data_pagamento",
            "valor_pago", "valor_multa",
            "valor_juros_atraso", "desconto_concedido",
            "forma_pagamento", "status_pagamento"
        ]
    ),

    "parcelas.csv": (
        "parcelas",
        [
            "parcela_id", "contrato_id", "numero_parcela",
            "data_vencimento", "valor_principal",
            "valor_juros", "valor_parcela",
            "status_parcela", "dias_atraso", "saldo_devedor"
        ]
    ),

    "recebiveis.csv": (
        "recebiveis",
        [
            "recebivel_id", "empresa_id", "sacado_ficticio_id",
            "numero_documento_ficticio", "data_emissao",
            "data_vencimento", "valor_original",
            "valor_antecipado", "taxa_desconto",
            "valor_desconto", "valor_liquido",
            "status_recebivel"
        ]
    ),

    "receitas_financeiras.csv": (
        "receitas_financeiras",
        [
            "receita_id", "operacao_id", "data_receita",
            "tipo_receita", "valor_bruto",
            "impostos_estimados", "valor_liquido",
            "status_receita"
        ]
    ),

    "renegociacoes.csv": (
        "renegociacoes",
        [
            "renegociacao_id", "contrato_id",
            "data_renegociacao", "saldo_anterior",
            "valor_renegociado", "novo_prazo_meses",
            "nova_taxa_mensal", "motivo_renegociacao",
            "status_renegociacao"
        ]
    ),

    "sacados.csv": (
        "sacados",
        [
            "sacado_id", "razao_social",
            "cnpj_ficticio", "cidade", "estado"
        ]
    )
}


# ==========================================
# 3. LEITURA DOS CSVs
# ==========================================

def ler_csv(caminho, colunas_esperadas):

    for encoding in ["utf-8-sig", "cp1252"]:

        try:
            with open(
                caminho,
                "r",
                encoding=encoding,
                newline=""
            ) as arquivo:

                leitor = csv.DictReader(
                    arquivo,
                    delimiter=";"
                )

                cabecalho = leitor.fieldnames

                if cabecalho != colunas_esperadas:
                    raise ValueError(
                        f"Cabeçalho incompatível: {caminho.name}\n"
                        f"Esperado: {colunas_esperadas}\n"
                        f"Encontrado: {cabecalho}"
                    )

                registros = list(leitor)

            return registros

        except UnicodeDecodeError:
            continue

    raise ValueError(f"Não foi possível ler {caminho.name}")


# ==========================================
# 4. IMPORTAÇÃO PARA O MYSQL
# ==========================================

def importar_dados():

    conexao = mysql.connector.connect(**CONFIG_MYSQL)
    cursor = conexao.cursor()

    relatorio = {}

    try:

        # Proteção contra importação duplicada
        for nome_arquivo, configuracao in TABELAS.items():

            tabela = configuracao[0]

            cursor.execute(
                f"SELECT COUNT(*) FROM `{tabela}`"
            )

            quantidade = cursor.fetchone()[0]

            if quantidade > 0:
                raise RuntimeError(
                    f"A tabela {tabela} já possui "
                    f"{quantidade} registros. "
                    "Importação cancelada para evitar duplicidade."
                )

        for nome_arquivo, configuracao in TABELAS.items():

            tabela = configuracao[0]
            colunas_csv = configuracao[1]

            colunas_sql = (
                configuracao[2]
                if len(configuracao) == 3
                else colunas_csv
            )

            caminho = PASTA_DADOS / nome_arquivo

            if not caminho.exists():
                raise FileNotFoundError(
                    f"Arquivo não encontrado: {caminho}"
                )

            registros = ler_csv(caminho, colunas_csv)

            nomes_colunas = ", ".join(
                f"`{coluna}`" for coluna in colunas_sql
            )

            placeholders = ", ".join(
                ["%s"] * len(colunas_sql)
            )

            sql = (
                f"INSERT INTO `{tabela}` "
                f"({nomes_colunas}) "
                f"VALUES ({placeholders})"
            )

            lote = []
            total = 0

            for registro in registros:

                valores = tuple(
                    registro[coluna]
                    for coluna in colunas_csv
                )

                lote.append(valores)

                if len(lote) >= TAMANHO_LOTE:

                    cursor.executemany(sql, lote)
                    total += len(lote)
                    lote.clear()

            if lote:
                cursor.executemany(sql, lote)
                total += len(lote)

            relatorio[tabela] = total

            print(
                f"{tabela}: {total} registros preparados"
            )

        # Confirma todas as importações
        conexao.commit()

        print("\nIMPORTAÇÃO CONCLUÍDA!")

        for tabela, quantidade in relatorio.items():
            print(f"{tabela}: {quantidade} registros")

        print(
            f"\nTOTAL: {sum(relatorio.values())} registros"
        )

    except Exception:

        conexao.rollback()

        print("\nERRO NA IMPORTAÇÃO!")
        print("Transação revertida. Nenhuma carga parcial foi confirmada.")

        raise

    finally:

        cursor.close()
        conexao.close()


# ==========================================
# 5. EXECUÇÃO
# ==========================================

if __name__ == "__main__":
    importar_dados()
