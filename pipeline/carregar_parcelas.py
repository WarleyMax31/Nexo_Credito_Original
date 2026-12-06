import argparse

from pipeline.conexao import conectar_mysql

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


def carregar_parcelas(teste=True):

    conexao = conectar_mysql("nexo_raw")
    monitor = None
    processamento_id = None

    etapa = "INICIALIZACAO"

    try:

        if not teste:

            monitor = conectar_mysql(
                "nexo_monitoramento"
            )

            processamento_id = iniciar_processamento(
                monitor,
                "parcelas",
                "Carregamento automatizado"
            )

            monitor.commit()


        conexao.start_transaction(
            isolation_level="REPEATABLE READ"
        )


        # Impedir carregamentos duplicados

        etapa = "VALIDACAO_INICIAL"

        resultado = executar_sql(
            conexao,
            """
            SELECT
                (SELECT COUNT(*)
                 FROM nexo_staging.parcelas)

                +

                (SELECT COUNT(*)
                 FROM nexo_quarantine.parcelas)

                AS registros_existentes
            """
        )

        existentes = resultado[0][0][
            "registros_existentes"
        ]

        if existentes != 0:

            raise ErroAuditoria(
                "Tabelas de destino ja possuem registros."
            )


        # Executar carregamento

        etapa = "CARREGAMENTO"

        executar_arquivo_sql(
            conexao,
            "dados_tratados_SQL/parcelas/"
            "03_carregamento.sql"
        )

        print("Carregamento executado.")


        # Auditoria quantitativa e financeira

        etapa = "AUDITORIA"

        auditoria = auditar_tabela(
            conexao,
            "parcelas",
            "vw_parcelas_final",
            [
                "valor_principal",
                "valor_juros",
                "valor_parcela",
                "saldo_devedor_original",
                "saldo_devedor",
                "saldo_devedor_calculado",
                "saldo_recuperado"
            ]
        )

        quantitativa = auditoria["quantitativa"]


        # Auditoria individual dos identificadores

        etapa = "AUDITORIA_CHAVES"

        resultado = executar_sql(
            conexao,
            """
            WITH processados AS (

                SELECT parcela_id
                FROM nexo_staging.parcelas

                UNION ALL

                SELECT parcela_id
                FROM nexo_quarantine.parcelas

            ),

            contagem AS (

                SELECT
                    parcela_id,
                    COUNT(*) AS quantidade

                FROM processados

                GROUP BY parcela_id

            )

            SELECT COUNT(*) AS divergencias

            FROM nexo_raw.parcelas AS r

            LEFT JOIN contagem AS c

                ON nexo_utils.fn_tratar_identificador(
                    r.parcela_id
                ) = c.parcela_id

            WHERE COALESCE(c.quantidade, 0) <> 1
            """
        )

        divergencias = resultado[0][0]["divergencias"]

        if divergencias != 0:

            raise ErroAuditoria(
                f"Divergencias de identificadores: "
                f"{divergencias}"
            )


        # Validar recuperacoes e alertas

        etapa = "QUALIDADE"

        qualidade = executar_sql(
            conexao,
            """
            SELECT

                SUM(saldo_recuperado)
                    AS recuperados,

                SUM(divergencia_status_atraso)
                    AS alertas,

                SUM(saldo_devedor < 0)
                    AS saldos_negativos

            FROM nexo_staging.parcelas
            """
        )[0][0]

        recuperados = int(
            qualidade["recuperados"] or 0
        )

        if qualidade["saldos_negativos"] != 0:

            raise ErroAuditoria(
                "Existem saldos negativos na STAGING."
            )


        print("\nRESULTADO DA CARGA")
        print("-" * 50)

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
            f"Alertas na STAGING: "
            f"{qualidade['alertas']}"
        )

        print(
            f"Divergencias de chaves: {divergencias}"
        )

        print("\nAUDITORIAS")

        for coluna, resultado in (
            auditoria["financeiras"].items()
        ):

            print(
                f"{coluna}: "
                f"{resultado['resultado_conciliacao']}"
            )


        if teste:

            conexao.rollback()

            print("\nTESTE APROVADO")
            print("ROLLBACK executado.")

        else:

            etapa = "MONITORAMENTO"

            # Registrar sucesso na mesma transacao
            # dos dados, garantindo atomicidade.

            registrar_resultados(
                conexao,
                processamento_id,
                auditoria
            )

            registrar_auditoria(
                conexao,
                processamento_id,
                "DUPLICIDADE",
                "Preservacao individual das chaves",
                "parcela_id",
                0,
                divergencias,
                divergencias,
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
                observacao="Carga de parcelas aprovada"
            )

            conexao.commit()

            print("\nCOMMIT executado.")
            print("STATUS: CONCLUIDO")


    except Exception as erro:

        conexao.rollback()

        if monitor is not None:

            monitor.rollback()

            if processamento_id is not None:

                try:

                    registrar_erro(
                        monitor,
                        processamento_id,
                        etapa,
                        erro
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
                        "Erro no monitoramento:",
                        erro_log
                    )

        print(f"\nFalha na etapa: {etapa}")
        print(f"Erro: {erro}")

        raise

    finally:

        conexao.close()

        if monitor is not None:

            monitor.close()


if __name__ == "__main__":

    parser = argparse.ArgumentParser()

    parser.add_argument(
        "--confirmar",
        action="store_true",
        help="Confirmar carregamento definitivo"
    )

    argumentos = parser.parse_args()

    carregar_parcelas(
        teste=not argumentos.confirmar
    )