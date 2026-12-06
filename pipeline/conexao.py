import mysql.connector
from mysql.connector import Error


def conectar_mysql(database="nexo_raw"):

    try:

        conexao = mysql.connector.connect(
            host="localhost",
            port=3306,
            user="root",
            password="",
            database=database,
            charset="utf8mb4",
            collation="utf8mb4_0900_ai_ci",
            autocommit=False
        )

        return conexao

    except Error as erro:

        print(f"Erro ao conectar ao MySQL: {erro}")

        raise


if __name__ == "__main__":

    conexao = conectar_mysql()

    try:

        if conexao.is_connected():

            print("Conexao estabelecida com sucesso!")
            print(f"Banco: {conexao.database}")
            print(f"MySQL: {conexao.server_info}")

    finally:

        conexao.close()

        print("Conexao encerrada.")