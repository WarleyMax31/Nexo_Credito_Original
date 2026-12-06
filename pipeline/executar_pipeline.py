import argparse

from pipeline.conexao import conectar_mysql
from pipeline.executor_sql import executar_sql
from pipeline.auditoria import auditar_tabela

from pipeline.monitoramento import (
    iniciar_processamento,
    finalizar_processamento,
    registrar_resultados,
    registrar_erro
)


# Configuracao das tabelas

CONFIGURACOES = {

    "contratos": {

        "origem": "vw_contratos_final",

        "colunas": [
            "valor_contratado",
            "quantidade_parcelas"
        ],

        "consulta_recuperados": """
            SELECT COALESCE(SUM(taxa_recuperada), 0)
                AS recuperados
            FROM nexo_staging.contratos
        """

    }

}


# Orquestrador principal

def executar_pipeline(tabela):

    configuracao = CONFIGURACOES[tabela]

    conexao_dados = None
    conexao_monitoramento = None
    processamento_id = None

    etapa = "CONEXAO"

    try:

        conexao_dados = conectar_mysql("nexo_raw")

        conexao_monitoramento = conectar_mysql(
            "nexo_monitoramento"
        )

        # Iniciar monitoramento

        etapa = "INICIALIZACAO"

        processamento_id = iniciar_processamento(
            conexao_monitoramento,
            tabela,
            "Auditoria de carga existente via Python"
        )

        conexao_monitoramento.commit()

        print("=" * 60)
        print("NEXO CREDITO - PIPELINE ELT")
        print("=" * 60)

        print(f"Tabela: {tabela}")
        print(f"Processamento ID: {processamento_id}")


        # Executar auditorias

        etapa = "AUDITORIA"

        print("\nExecutando auditorias...")

        conexao_dados.start_transaction(
            consistent_snapshot=True,
            isolation_level="REPEATABLE READ",
            readonly=True
        )

        auditoria = auditar_tabela(
            conexao_dados,
            tabela,
            configuracao["origem"],
            configuracao["colunas"]
        )

        quantitativa = auditoria["quantitativa"]


        # Consultar registros recuperados

        etapa = "RECUPERACOES"

        resultado = executar_sql(
            conexao_dados,
            configuracao["consulta_recuperados"]
        )

        recuperados = int(
            resultado[0][0]["recuperados"]
        )

        conexao_dados.commit()


        # Registrar auditorias

        etapa = "MONITORAMENTO"

        registrar_resultados(
            conexao_monitoramento,
            processamento_id,
            auditoria
        )


        # Finalizar processamento

        finalizar_processamento(

            conexao_monitoramento,
            processamento_id,
            "CONCLUIDO",

            raw=quantitativa["registros_raw"],

            staging=quantitativa["registros_staging"],

            quarantine=quantitativa[
                "registros_quarantine"
            ],

            consolidados=0,
            recuperados=recuperados,

            observacao="Auditoria automatizada aprovada"

        )

        conexao_monitoramento.commit()


        # Apresentar resultados

        print("\nRESULTADO DO PROCESSAMENTO")
        print("-" * 60)

        print(
            f"RAW: {quantitativa['registros_raw']}"
        )

        print(
            f"STAGING: {quantitativa['registros_staging']}"
        )

        print(
            f"QUARANTINE: "
            f"{quantitativa['registros_quarantine']}"
        )

        print(f"Recuperados: {recuperados}")

        print(
            f"Diferenca: "
            f"{quantitativa['diferenca_registros']}"
        )

        print("\nAUDITORIAS FINANCEIRAS")

        for coluna, resultado in (
            auditoria["financeiras"].items()
        ):

            print(
                f"{coluna}: "
                f"{resultado['resultado_conciliacao']}"
            )

        print("\nSTATUS: CONCLUIDO")
        print("=" * 60)


    except Exception as erro:

        if conexao_dados is not None:

            conexao_dados.rollback()

        if conexao_monitoramento is not None:

            conexao_monitoramento.rollback()

            if processamento_id is not None:

                try:

                    registrar_erro(
                        conexao_monitoramento,
                        processamento_id,
                        etapa,
                        erro
                    )

                    finalizar_processamento(
                        conexao_monitoramento,
                        processamento_id,
                        "FALHA",
                        observacao=str(erro)
                    )

                    conexao_monitoramento.commit()

                except Exception as erro_monitoramento:

                    conexao_monitoramento.rollback()

                    print(
                        "Falha ao registrar erro:",
                        erro_monitoramento
                    )

        print(f"\nETAPA COM FALHA: {etapa}")
        print(f"ERRO: {erro}")

        raise


    finally:

        if conexao_dados is not None:

            conexao_dados.close()

        if conexao_monitoramento is not None:

            conexao_monitoramento.close()

        print("Conexoes encerradas.")


# Interface de linha de comando

if __name__ == "__main__":

    parser = argparse.ArgumentParser(
        description="Pipeline ELT - Nexo Credito"
    )

    parser.add_argument(
        "--tabela",
        required=True,
        choices=list(CONFIGURACOES.keys()),
        help="Tabela que sera auditada"
    )

    argumentos = parser.parse_args()

    executar_pipeline(argumentos.tabela)