import argparse

from pipeline.conexao import conectar_mysql

from pipeline.configuracoes import CONFIGURACOES_CARGA

from pipeline.executor_sql import (
    executar_sql,
    executar_arquivo_sql
)

from pipeline.auditoria import (
    auditar_tabela,
    ErroAuditoria
)

from pipeline.monitoramento import (
    iniciar_processamento,
    finalizar_processamento,
    registrar_resultados,
    registrar_auditoria,
    registrar_erro
)


def consultar(conexao, comando):

    return executar_sql(
        conexao,
        comando
    )[0][0]


# Validar se os destinos estao vazios

def validar_destinos(conexao, tabela):

    resultado = consultar(
        conexao,
        f"""
        SELECT

            (SELECT COUNT(*)
             FROM nexo_staging.`{tabela}`)

            +

            (SELECT COUNT(*)
             FROM nexo_quarantine.`{tabela}`)

            AS existentes
        """
    )

    if resultado["existentes"] != 0:

        raise ErroAuditoria(
            "As tabelas de destino possuem registros."
        )


# Validar multiplicidade das chaves

def auditar_chaves(conexao, tabela, chave):

    resultado = consultar(
        conexao,
        f"""
        WITH registros AS (

            SELECT
                nexo_utils.fn_tratar_identificador(
                    `{chave}`
                ) AS identificador,
                1 AS quantidade

            FROM nexo_raw.`{tabela}`

            UNION ALL

            SELECT `{chave}`, -1
            FROM nexo_staging.`{tabela}`

            UNION ALL

            SELECT `{chave}`, -1
            FROM nexo_quarantine.`{tabela}`

        ),

        divergencias AS (

            SELECT identificador

            FROM registros

            GROUP BY identificador

            HAVING SUM(quantidade) <> 0

        )

        SELECT COUNT(*) AS divergencias

        FROM divergencias
        """
    )

    if resultado["divergencias"] != 0:

        raise ErroAuditoria(
            "Divergencias na multiplicidade das chaves."
        )

    return resultado["divergencias"]


# Validar distribuicao por camada

def auditar_destinos(conexao, tabela, origem, chave):

    resultado = consultar(
        conexao,
        f"""
        WITH registros AS (

            SELECT
                `{chave}` AS identificador,
                destino,
                1 AS quantidade

            FROM nexo_staging.`{origem}`

            UNION ALL

            SELECT
                `{chave}`, 'STAGING', -1

            FROM nexo_staging.`{tabela}`

            UNION ALL

            SELECT
                `{chave}`, 'QUARANTINE', -1

            FROM nexo_quarantine.`{tabela}`

        ),

        divergencias AS (

            SELECT identificador, destino

            FROM registros

            GROUP BY identificador, destino

            HAVING SUM(quantidade) <> 0

        )

        SELECT COUNT(*) AS divergencias

        FROM divergencias
        """
    )

    if resultado["divergencias"] != 0:

        raise ErroAuditoria(
            "Divergencias na distribuicao dos registros."
        )

    return resultado["divergencias"]


# Carregador generico

def carregar_tabela(
    tabela,
    confirmar=False,
    simular_falha=False
):

    config = CONFIGURACOES_CARGA[tabela]

    conexao = None
    monitor = None
    processamento_id = None

    etapa = "INICIALIZACAO"

    try:

        conexao = conectar_mysql("nexo_raw")

        if confirmar:

            monitor = conectar_mysql(
                "nexo_monitoramento"
            )

            processamento_id = iniciar_processamento(
                monitor,
                tabela,
                "Carregamento pelo pipeline generico"
            )

            monitor.commit()

        conexao.start_transaction(
            isolation_level="REPEATABLE READ"
        )


        etapa = "VALIDACAO_INICIAL"

        validar_destinos(conexao, tabela)


        etapa = "CARREGAMENTO"

        executar_arquivo_sql(
            conexao,
            config["arquivo_sql"]
        )

        print("Carregamento executado.")


        # Simular falha apos inserir os registros

        if simular_falha:

            raise ErroAuditoria(
                "Falha controlada apos carregamento."
            )


        etapa = "AUDITORIA"

        auditoria = auditar_tabela(
            conexao,
            tabela,
            config["origem"],
            config["colunas_auditoria"]
        )

        quantitativa = auditoria["quantitativa"]


        etapa = "AUDITORIA_CHAVES"

        divergencias_chaves = auditar_chaves(
            conexao,
            tabela,
            config["chave"]
        )


        etapa = "AUDITORIA_DESTINOS"

        divergencias_destinos = auditar_destinos(
            conexao,
            tabela,
            config["origem"],
            config["chave"]
        )


        recuperados = 0

        coluna = config["coluna_recuperacao"]

        if coluna:

            resultado = consultar(
                conexao,
                f"""
                SELECT COALESCE(
                    SUM(`{coluna}`), 0
                ) AS recuperados

                FROM nexo_staging.`{tabela}`
                """
            )

            recuperados = int(
                resultado["recuperados"]
            )


        print("\nRESULTADO DA CARGA")
        print("-" * 50)

        print(f"Tabela: {tabela}")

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
            f"Divergencias de chaves: "
            f"{divergencias_chaves}"
        )

        print(
            f"Divergencias de destinos: "
            f"{divergencias_destinos}"
        )


        for coluna, resultado in (
            auditoria["financeiras"].items()
        ):

            print(
                f"{coluna}: "
                f"{resultado['resultado_conciliacao']}"
            )


        if not confirmar:

            conexao.rollback()

            print("\nTESTE APROVADO")
            print("ROLLBACK executado.")

        else:

            etapa = "MONITORAMENTO"

            registrar_resultados(
                conexao,
                processamento_id,
                auditoria
            )

            registrar_auditoria(
                conexao,
                processamento_id,
                "DUPLICIDADE",
                "Preservacao das chaves",
                config["chave"],
                0,
                divergencias_chaves,
                divergencias_chaves,
                "APROVADO"
            )

            registrar_auditoria(
                conexao,
                processamento_id,
                "QUANTITATIVA",
                "Distribuicao por camada",
                config["chave"],
                0,
                divergencias_destinos,
                divergencias_destinos,
                "APROVADO"
            )

            finalizar_processamento(
                conexao,
                processamento_id,
                "CONCLUIDO",
                raw=quantitativa["registros_raw"],
                staging=quantitativa["registros_staging"],
                quarantine=quantitativa[
                    "registros_quarantine"
                ],
                consolidados=0,
                recuperados=recuperados,
                observacao="Carga automatizada aprovada"
            )

            conexao.commit()

            print("\nCOMMIT executado.")
            print("STATUS: CONCLUIDO")


    except Exception as erro:

        if conexao is not None:

            conexao.rollback()

            print("ROLLBACK executado.")


        if monitor is not None:

            monitor.rollback()

            if processamento_id is not None:

                try:

                    registrar_erro(
                        monitor,
                        processamento_id,
                        etapa,
                        erro,
                        config["arquivo_sql"]
                    )

                    finalizar_processamento(
                        monitor,
                        processamento_id,
                        "FALHA",
                        observacao=str(erro)
                    )

                    monitor.commit()

                except Exception as erro_log:

                    monitor.rollback()

                    print(
                        "Falha no monitoramento:",
                        erro_log
                    )

        print(f"ETAPA: {etapa}")
        print(f"ERRO: {erro}")

        raise


    finally:

        if conexao is not None:

            conexao.close()

        if monitor is not None:

            monitor.close()


if __name__ == "__main__":

    parser = argparse.ArgumentParser(
        description="Carregador ELT - Nexo Credito"
    )

    parser.add_argument(
        "--tabela",
        required=True,
        choices=list(CONFIGURACOES_CARGA.keys())
    )

    modos = parser.add_mutually_exclusive_group()

    modos.add_argument(
        "--confirmar",
        action="store_true"
    )

    modos.add_argument(
        "--simular-falha",
        action="store_true"
    )

    argumentos = parser.parse_args()

    carregar_tabela(
        argumentos.tabela,
        argumentos.confirmar,
        argumentos.simular_falha
    )