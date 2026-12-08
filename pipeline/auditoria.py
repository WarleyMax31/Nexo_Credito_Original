from pipeline.conexao import conectar_mysql
from pipeline.executor_sql import executar_procedure


class ErroAuditoria(Exception):

    pass


# Extrair o resultado da Stored Procedure

def extrair_resultado(resultados):

    if len(resultados) != 1 or len(resultados[0]) != 1:

        raise ErroAuditoria(
            "Resultado de auditoria ausente ou inesperado."
        )

    return resultados[0][0]


# Auditoria quantitativa

def auditar_carga(conexao, tabela):

    _, resultados = executar_procedure(
        conexao,
        "nexo_utils.sp_auditar_carga",
        (tabela,)
    )

    resultado = extrair_resultado(resultados)

    if (
        resultado["resultado_quantitativo"] != "APROVADO"
        or resultado["diferenca_registros"] != 0
    ):

        raise ErroAuditoria(
            f"Auditoria quantitativa reprovada: {tabela}\n"
            f"Resultado da auditoria: {resultado}"
        )

    return resultado


# Auditoria financeira

def auditar_valores(conexao, origem, tabela, coluna):

    _, resultados = executar_procedure(
        conexao,
        "nexo_utils.sp_auditar_valores",
        (origem, tabela, coluna)
    )

    resultado = extrair_resultado(resultados)

    if (
        resultado["resultado_conciliacao"] != "APROVADO"
        or resultado["diferenca_financeira"] != 0
        or resultado["diferenca_preenchidos"] != 0
    ):

        raise ErroAuditoria(
            f"Auditoria financeira reprovada: "
            f"{tabela}.{coluna}"
        )

    return resultado


# Executar auditoria completa

def auditar_tabela(conexao, tabela, origem, colunas):

    quantitativa = auditar_carga(
        conexao,
        tabela
    )

    financeiras = {}

    for coluna in colunas:

        financeiras[coluna] = auditar_valores(
            conexao,
            origem,
            tabela,
            coluna
        )

    return {
        "tabela": tabela,
        "status": "APROVADO",
        "quantitativa": quantitativa,
        "financeiras": financeiras
    }


# Teste do modulo

if __name__ == "__main__":

    from pprint import pprint

    conexao = conectar_mysql()

    try:

        resultado = auditar_tabela(
            conexao,
            "contratos",
            "vw_contratos_final",
            [
                "valor_contratado",
                "quantidade_parcelas"
            ]
        )

        print("AUDITORIA CONCLUIDA COM SUCESSO!")

        pprint(resultado)

    except ErroAuditoria as erro:

        print(f"AUDITORIA REPROVADA: {erro}")

        raise

    finally:

        conexao.close()