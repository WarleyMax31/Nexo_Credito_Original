import argparse
import re

from pathlib import Path
from pprint import pprint

from pipeline.conexao import conectar_mysql

from pipeline.configuracoes import CONFIGURACOES_CARGA

from pipeline.executor_sql import (
    RAIZ_PROJETO,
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
    registrar_erro,
    confirmar_monitoramento
)


# =====================================================
# NEXO DATA ENGINEER 2.0
# CARREGADOR GENERICO E ORQUESTRADOR ELT
# =====================================================


# =====================================================
# CONSULTAR RESULTADO SQL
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

    colunas = (
        [chave]
        if isinstance(chave, str)
        else list(chave)
    )

    colunas_sql = ", ".join(
        f"`{coluna}`"
        for coluna in colunas
    )

    colunas_raw = ",\n".join(

        f"""
        nexo_utils.fn_tratar_identificador(
            `{coluna}`
        ) AS `{coluna}`
        """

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

            GROUP BY {colunas_sql}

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

def auditar_destinos(
    conexao,
    tabela,
    origem,
    chave
):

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

                'STAGING',

                -1

            FROM nexo_staging.`{tabela}`

            UNION ALL

            SELECT

                {colunas_sql},

                'QUARANTINE',

                -1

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
# EXECUCAO AUTOMATIZADA DOS SCRIPTS SQL
# DIAGNOSTICO E TRANSFORMACAO
# =====================================================

def executar_etapa_sql(tabela, arquivo):

    if not re.fullmatch(
        r"[a-zA-Z0-9_]+",
        tabela
    ):

        raise ValueError(
            "Nome de tabela invalido."
        )

    if arquivo not in (
        "01_diagnostico.sql",
        "02_transformacao.sql"
    ):

        raise ValueError(
            "Etapa SQL nao permitida."
        )

    caminho = (

        Path("dados_tratados_SQL")

        / tabela

        / arquivo

    )

    caminho_completo = (
        RAIZ_PROJETO / caminho
    )

    if not caminho_completo.is_file():

        raise FileNotFoundError(
            f"Arquivo nao encontrado: {caminho}"
        )

    if not caminho_completo.read_text(
        encoding="utf-8-sig"
    ).strip():

        raise ValueError(
            f"Arquivo SQL vazio: {caminho}"
        )

    conexao = conectar_mysql("nexo_raw")

    try:

        # PROTEGER TABELAS JA CARREGADAS

        if arquivo == "02_transformacao.sql":

            for camada in (
                "nexo_staging",
                "nexo_quarantine"
            ):

                resultado = executar_sql(
                    conexao,
                    """
                    SELECT COUNT(*) AS existentes

                    FROM information_schema.TABLES

                    WHERE TABLE_SCHEMA = %s

                        AND TABLE_NAME = %s
                    """,
                    (camada, tabela)
                )[0][0]

                if resultado["existentes"]:

                    registros = consultar(
                        conexao,
                        f"""
                        SELECT COUNT(*) AS total

                        FROM `{camada}`.`{tabela}`
                        """
                    )

                    if registros["total"] > 0:

                        raise ErroAuditoria(
                            f"{camada}.{tabela} "
                            "ja possui registros."
                        )


        # IDENTIFICAR ETAPA

        print("\nNEXO DATA ENGINEER 2.0")
        print("=" * 60)

        print(f"Tabela: {tabela}")

        print(f"Etapa: {arquivo}")

        print("=" * 60)


        # EXECUTAR ARQUIVO SQL

        resultados = executar_arquivo_sql(
            conexao,
            caminho
        )


        # APRESENTAR RESULTADOS

        for numero, resultado in enumerate(
            resultados,
            start=1
        ):

            print(f"\nRESULTADO {numero}")

            print("-" * 60)

            if resultado:

                pprint(
                    resultado,
                    sort_dicts=False,
                    width=120
                )

            else:

                print(
                    "Nenhum registro encontrado."
                )


        conexao.commit()

        print(
            "\nETAPA SQL EXECUTADA COM SUCESSO"
        )

        return resultados


    except Exception:

        conexao.rollback()

        print(
            "\nFalha na execucao SQL."
        )

        print(
            "Comandos DDL ja executados "
            "podem persistir."
        )

        raise


    finally:

        conexao.close()


# =====================================================
# CARREGADOR GENERICO
# =====================================================

def carregar_tabela(
    tabela,
    confirmar=False,
    simular_falha=False
):

    config = CONFIGURACOES_CARGA[tabela]

    chave_monitoramento = (

        config["chave"]

        if isinstance(config["chave"], str)

        else ", ".join(config["chave"])

    )

    conexao = None

    monitor = None

    processamento_id = None

    commit_executado = False

    etapa = "INICIALIZACAO"

    try:

        # =================================================
        # CONEXAO
        # =================================================

        conexao = conectar_mysql("nexo_raw")


        # =================================================
        # INICIAR MONITORAMENTO
        # =================================================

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


        # =================================================
        # INICIAR TRANSACAO
        # =================================================

        conexao.start_transaction(
            isolation_level="REPEATABLE READ"
        )


        # =================================================
        # VALIDACAO INICIAL
        # =================================================

        etapa = "VALIDACAO_INICIAL"

        validar_destinos(
            conexao,
            tabela
        )


        # =================================================
        # CARREGAMENTO
        # =================================================

        etapa = "CARREGAMENTO"

        executar_arquivo_sql(

            conexao,

            config["arquivo_sql"]

        )

        print("Carregamento executado.")


        # =================================================
        # SIMULACAO CONTROLADA DE FALHA
        # =================================================

        if simular_falha:

            raise ErroAuditoria(
                "Falha controlada apos carregamento."
            )


        # =================================================
        # AUDITORIAS
        # =================================================

        etapa = "AUDITORIA"

        auditoria = auditar_tabela(

            conexao,

            tabela,

            config["origem"],

            config["colunas_auditoria"]

        )

        quantitativa = (
            auditoria["quantitativa"]
        )


        # =================================================
        # AUDITORIA DAS CHAVES
        # =================================================

        etapa = "AUDITORIA_CHAVES"

        divergencias_chaves = auditar_chaves(

            conexao,

            tabela,

            config["chave"]

        )


        # =================================================
        # AUDITORIA DOS DESTINOS
        # =================================================

        etapa = "AUDITORIA_DESTINOS"

        divergencias_destinos = auditar_destinos(

            conexao,

            tabela,

            config["origem"],

            config["chave"]

        )


        # =================================================
        # CONTABILIZAR REGISTROS RECUPERADOS
        # =================================================

        recuperados = 0

        coluna = config["coluna_recuperacao"]

        if coluna:

            resultado = consultar(
                conexao,
                f"""
                SELECT COALESCE(

                    SUM(`{coluna}`),

                    0

                ) AS recuperados

                FROM nexo_staging.`{tabela}`
                """
            )

            recuperados = int(
                resultado["recuperados"]
            )


        # =================================================
        # CONSOLIDAR AUDITORIAS
        # =================================================

        quantidade_colunas = len(
            auditoria["financeiras"]
        )

        auditorias_esperadas = (

            3 + 2 * quantidade_colunas

        )


        # =================================================
        # APRESENTAR RESULTADO CONSOLIDADO
        # =================================================

        print("\nNEXO DATA ENGINEER 2.0")

        print("=" * 60)

        print("RESULTADO DA CARGA")

        print("=" * 60)

        print(f"Tabela: {tabela}")

        print(
            f"RAW: "
            f"{quantitativa['registros_raw']}"
        )

        print(
            f"STAGING: "
            f"{quantitativa['registros_staging']}"
        )

        print(
            f"QUARANTINE: "
            f"{quantitativa['registros_quarantine']}"
        )

        print(
            f"Recuperados: {recuperados}"
        )

        print("-" * 60)

        print(
            "Conciliacao quantitativa: "
            "APROVADO"
        )

        print(
            f"Colunas auditadas: "
            f"{quantidade_colunas}/"
            f"{quantidade_colunas}"
        )

        print(
            f"Divergencias de chaves: "
            f"{divergencias_chaves}"
        )

        print(
            f"Divergencias de destinos: "
            f"{divergencias_destinos}"
        )

        print(
            "Completude das colunas auditadas: "
            "APROVADO"
        )

        print(
            f"Total de validacoes aprovadas: "
            f"{auditorias_esperadas}"
        )

        print("=" * 60)


        # =================================================
        # TESTE TRANSACIONAL
        # =================================================

        if not confirmar:

            conexao.rollback()

            print("\nTESTE APROVADO")

            print("ROLLBACK executado.")

            print(
                "Nenhum registro da carga "
                "foi persistido."
            )


        # =================================================
        # CARREGAMENTO DEFINITIVO
        # =================================================

        else:

            etapa = "MONITORAMENTO"


            # REGISTRAR AUDITORIAS

            registrar_resultados(

                conexao,

                processamento_id,

                auditoria

            )


            # REGISTRAR PRESERVACAO DAS CHAVES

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


            # REGISTRAR DISTRIBUICAO POR CAMADA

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

                raw=quantitativa[
                    "registros_raw"
                ],

                staging=quantitativa[
                    "registros_staging"
                ],

                quarantine=quantitativa[
                    "registros_quarantine"
                ],

                consolidados=0,

                recuperados=recuperados,

                observacao=(
                    "Carga automatizada aprovada"
                )

            )


            # =============================================
            # COMMIT DEFINITIVO
            # =============================================

            etapa = "COMMIT"

            conexao.commit()

            commit_executado = True

            print("\nCOMMIT executado.")


            # =============================================
            # CONFIRMAR MONITORAMENTO AUTOMATICAMENTE
            # =============================================

            etapa = "CONFIRMACAO_MONITORAMENTO"

            monitor.rollback()

            confirmacao = confirmar_monitoramento(

                monitor,

                processamento_id,

                auditorias_esperadas

            )

            processamento = (
                confirmacao["processamento"]
            )

            auditorias = (
                confirmacao["auditorias"]
            )


            # =============================================
            # RESUMO DO MONITORAMENTO
            # =============================================

            print("\nMONITORAMENTO AUTOMATICO")

            print("=" * 60)

            print(
                f"Processamento ID: "
                f"{processamento_id}"
            )

            print(
                f"Tabela: "
                f"{processamento['nome_tabela']}"
            )

            print(
                f"RAW: "
                f"{processamento['registros_raw']}"
            )

            print(
                f"STAGING: "
                f"{processamento['registros_staging']}"
            )

            print(
                f"QUARANTINE: "
                f"{processamento['registros_quarantine']}"
            )

            print(
                f"Recuperados: "
                f"{processamento['registros_recuperados']}"
            )

            print(
                f"Diferenca de registros: "
                f"{processamento['diferenca_registros']}"
            )

            print(
                f"Auditorias aprovadas: "
                f"{auditorias['aprovadas']}/"
                f"{auditorias['total_auditorias']}"
            )

            print(
                f"Auditorias reprovadas: "
                f"{auditorias['reprovadas']}"
            )

            print(
                f"Alertas: "
                f"{auditorias['alertas']}"
            )

            print(
                f"Tempo de processamento: "
                f"{processamento['tempo_processamento_segundos']} s"
            )

            print("-" * 60)

            print("Monitoramento: CONFIRMADO")

            print("STATUS: CONCLUIDO")

            print("=" * 60)


    # =====================================================
    # TRATAMENTO DE ERROS
    # =====================================================

    except Exception as erro:


        # FALHA APOS COMMIT

        if commit_executado:

            print(
                "\nATENCAO: "
                "O COMMIT JA FOI EXECUTADO."
            )

            print(
                "Os dados permanecem carregados."
            )

            print(
                f"Processamento ID: "
                f"{processamento_id}"
            )

            print(
                f"ETAPA: {etapa}"
            )

            print(
                f"ERRO: {erro}"
            )

            print(
                "Nao execute novamente o carregamento "
                "sem investigar o processamento."
            )

            raise


        # FALHA DURANTE A CONFIRMACAO DO COMMIT

        if etapa == "COMMIT":

            print(
                "\nNao foi possivel confirmar "
                "o resultado do COMMIT."
            )

            print(
                f"Processamento ID: "
                f"{processamento_id}"
            )

            print(
                "Consulte o banco antes de "
                "executar novamente."
            )

            raise


        # ROLLBACK ANTES DO COMMIT

        if conexao is not None:

            conexao.rollback()

            print("ROLLBACK executado.")


        # REGISTRAR FALHA NO MONITORAMENTO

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


    # =====================================================
    # ENCERRAR CONEXOES
    # =====================================================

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

        description=(
            "Nexo Data Engineer 2.0 - "
            "Pipeline ELT automatizado"
        )

    )

    parser.add_argument(

        "--tabela",

        required=True,

        help="Nome da tabela a processar"

    )


    modos = parser.add_mutually_exclusive_group()


    modos.add_argument(

        "--diagnostico",

        action="store_true",

        help="Executar diagnostico SQL"

    )


    modos.add_argument(

        "--preparar",

        action="store_true",

        help=(
            "Executar transformacao, "
            "DDL e teste com ROLLBACK"
        )

    )


    modos.add_argument(

        "--confirmar",

        action="store_true",

        help=(
            "Executar carregamento definitivo "
            "e confirmar monitoramento"
        )

    )


    modos.add_argument(

        "--simular-falha",

        action="store_true",

        help="Simular falha durante o carregamento"

    )


    argumentos = parser.parse_args()

    tabela = argumentos.tabela


    # VALIDAR NOME DA TABELA

    if not re.fullmatch(
        r"[a-zA-Z0-9_]+",
        tabela
    ):

        parser.error(
            "Nome de tabela invalido."
        )


    # =====================================================
    # EXECUTAR DIAGNOSTICO
    # =====================================================

    if argumentos.diagnostico:

        executar_etapa_sql(

            tabela,

            "01_diagnostico.sql"

        )


    else:


        # VALIDAR CONFIGURACAO

        if tabela not in CONFIGURACOES_CARGA:

            parser.error(
                f"Tabela sem configuracao: {tabela}"
            )


        # =================================================
        # EXECUTAR TRANSFORMACAO E TESTE
        # =================================================

        if argumentos.preparar:

            caminho_carga = (

                RAIZ_PROJETO

                / CONFIGURACOES_CARGA[tabela][
                    "arquivo_sql"
                ]

            )

            if not caminho_carga.is_file():

                parser.error(
                    "Arquivo de carregamento inexistente."
                )

            if not caminho_carga.read_text(
                encoding="utf-8-sig"
            ).strip():

                parser.error(
                    "Arquivo de carregamento vazio."
                )


            executar_etapa_sql(

                tabela,

                "02_transformacao.sql"

            )


            carregar_tabela(

                tabela,

                confirmar=False

            )


        # =================================================
        # EXECUTAR CARREGAMENTO
        # =================================================

        else:

            carregar_tabela(

                tabela,

                confirmar=argumentos.confirmar,

                simular_falha=argumentos.simular_falha

            )