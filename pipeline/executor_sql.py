from pathlib import Path

from pipeline.conexao import conectar_mysql


# Diretorio principal do projeto

RAIZ_PROJETO = Path(__file__).resolve().parent.parent


# Executar instrucoes SQL

def executar_sql(conexao, comando, parametros=None):

    cursor = conexao.cursor(dictionary=True)

    resultados = []

    try:

        cursor.execute(comando, parametros)

        while True:

            if cursor.with_rows:

                resultados.append(cursor.fetchall())

            if not cursor.nextset():

                break

        return resultados

    finally:

        cursor.close()


# Executar procedimentos armazenados

def executar_procedure(conexao, procedure, parametros=()):

    cursor = conexao.cursor(dictionary=True)

    resultados = []

    try:

        retorno = cursor.callproc(procedure, parametros)

        for resultado in cursor.stored_results():

            resultados.append(resultado.fetchall())

        return retorno, resultados

    finally:

        cursor.close()


# Executar arquivos SQL

def executar_arquivo_sql(conexao, caminho_arquivo):

    caminho = RAIZ_PROJETO / caminho_arquivo

    if not caminho.is_file():

        raise FileNotFoundError(
            f"Arquivo nao encontrado: {caminho}"
        )

    comando = caminho.read_text(encoding="utf-8-sig")

    return executar_sql(conexao, comando)


# Teste do executor

if __name__ == "__main__":

    conexao = conectar_mysql()

    try:

        resultados = executar_sql(
            conexao,
            """
            SELECT COUNT(*) AS total_registros
            FROM nexo_raw.parcelas
            """
        )

        print("Executor SQL funcionando!")
        print(resultados)

    finally:

        conexao.close()