
import mysql.connector

conexao = mysql.connector.connect(
    host="localhost",
    port=3306,
    user="root",
    password="",
    database="nexo_raw"
)

if conexao.is_connected():
    print("Conexão estabelecida com sucesso!")
    print("Banco:", conexao.database)
    print("MySQL:", conexao.get_server_info())

conexao.close()
