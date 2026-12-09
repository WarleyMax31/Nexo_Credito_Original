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


# =====================================================
# CONSULTA AUXILIAR
# =====================================================

def consultar(conexao, comando):

    return executar_sql(
        conexao,
        comando
    )[0][0]


# =====================================================
# VALIDAR SE OS DESTINOS ESTAO VAZIOS
# =====================================================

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


# =====================================================
# VALIDAR MULTIPLICIDADE DAS CHAVES
# SUPORTE A CHAVES SIMPLES E COMPOSTAS
# =====================================================

def auditar_chaves(conexao, tabela, chave):

    # Preservar compatibilidade com chaves simples

    colunas = (
        [chave]
        if isinstance(chave, str)
        else list(chave)
    )

    # Montar as colunas normalizadas da camada RAW

    colunas_raw = ",\n".join(

        f"""
        nexo_utils.fn_tratar_identificador(
            `{coluna}`
        ) AS `{coluna}`
        """

        for coluna in colunas

    )

    # Montar as colunas das camadas tratadas

    colunas_sql = ", ".join(

        f"`{coluna}`"

        for coluna in colunas

    )

    resultado = consultar(
        conexao,
        f"""
        WITH registros AS (

            SELECT

                {colunas_raw},

                1 AS quantidade

            FROM nexo_raw.`{tabela}`

            UNION ALL

            SELECT

                {colunas_sql},

                -1 AS quantidade

            FROM nexo_staging.`{tabela}`

            UNION ALL

            SELECT

                {colunas_sql},

                -1 AS quantidade

            FROM nexo_quarantine.`{tabela}`

        ),

        divergencias AS (

            SELECT

                {colunas_sql}

            FROM registros

            GROUP BY

                {colunas_sql}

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


# =====================================================
# VALIDAR DISTRIBUICAO POR CAMADA
# SUPORTE A CHAVES SIMPLES E COMPOSTAS
# =====================================================

def auditar_destinos(conexao, tabela, origem, chave):

    colunas = (
        [chave]
        if isinstance(chave, str)
        else list(chave)
    )

    colunas_sql = ", ".join(

        f"`{coluna}`"

        for coluna in colunas

    )

    resultado = consultar(
        conexao,
        f"""
        WITH registros AS (

            SELECT

                {colunas_sql},

                destino,

                1 AS quantidade

            FROM nexo_staging.`{origem}`

            UNION ALL

            SELECT

                {colunas_sql},

                'STAGING' AS destino,

                -1 AS quantidade

            FROM nexo_staging.`{tabela}`

            UNION ALL

            SELECT

                {colunas_sql},

                'QUARANTINE' AS destino,

                -1 AS quantidade

            FROM nexo_quarantine.`{tabela}`

        ),

        divergencias AS (

            SELECT

                {colunas_sql},

                destino

            FROM registros

            GROUP BY

                {colunas_sql},

                destino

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


# =====================================================
# CARREGADOR GENERICO
# =====================================================

def carregar_tabela(
    tabela,
    confirmar=False,
    simular_falha=False
):

    config = CONFIGURACOES_CARGA[tabela]

    # Identificacao das chaves no monitoramento

    chave_monitoramento = (

        config["chave"]

        if isinstance(config["chave"], str)

        else ", ".join(config["chave"])

    )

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


        # =============================================
        # VALIDACAO INICIAL
        # =============================================

        etapa = "VALIDACAO_INICIAL"

        validar_destinos(conexao, tabela)


        # =============================================
        # CARREGAMENTO
        # =============================================

        etapa = "CARREGAMENTO"

        executar_arquivo_sql(
            conexao,
            config["arquivo_sql"]
        )

        print("Carregamento executado.")


        # =============================================
        # SIMULACAO DE FALHA
        # =============================================

        if simular_falha:

            raise ErroAuditoria(
                "Falha controlada apos carregamento."
            )


        # =============================================
        # AUDITORIA QUANTITATIVA E FINANCEIRA
        # =============================================

        etapa = "AUDITORIA"

        auditoria = auditar_tabela(
            conexao,
            tabela,
            config["origem"],
            config["colunas_auditoria"]
        )

        quantitativa = auditoria["quantitativa"]


        # =============================================
        # AUDITORIA DAS CHAVES
        # =============================================

        etapa = "AUDITORIA_CHAVES"

        divergencias_chaves = auditar_chaves(
            conexao,
            tabela,
            config["chave"]
        )


        # =============================================
        # AUDITORIA DOS DESTINOS
        # =============================================

        etapa = "AUDITORIA_DESTINOS"

        divergencias_destinos = auditar_destinos(
            conexao,
            tabela,
            config["origem"],
            config["chave"]
        )


        # =============================================
        # CONTROLE DE REGISTROS RECUPERADOS
        # =============================================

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


        # =============================================
        # RESULTADO DO CARREGAMENTO
        # =============================================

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


        # =============================================
        # CONTROLE TRANSACIONAL
        # =============================================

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


            # AUDITORIA DA PRESERVACAO DAS CHAVES

            registrar_auditoria(
                conexao,
                processamento_id,
                "DUPLICIDADE",
                "Preservacao das chaves",
                chave_monitoramento,
                0,
                divergencias_chaves,
                divergencias_chaves,
                "APROVADO"
            )


            # AUDITORIA DA DISTRIBUICAO POR CAMADA

            registrar_auditoria(
                conexao,
                processamento_id,
                "QUANTITATIVA",
                "Distribuicao por camada",
                chave_monitoramento,
                0,
                divergencias_destinos,
                divergencias_destinos,
                "APROVADO"
            )


            # FINALIZAR PROCESSAMENTO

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


    # =================================================
    # TRATAMENTO DE ERROS
    # =================================================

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


    # =================================================
    # ENCERRAMENTO DAS CONEXOES
    # =================================================

    finally:

        if conexao is not None:

            conexao.close()

        if monitor is not None:

            monitor.close()


# =====================================================
# INTERFACE DE LINHA DE COMANDO
# =====================================================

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