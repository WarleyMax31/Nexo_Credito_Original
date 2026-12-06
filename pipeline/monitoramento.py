from pipeline.conexao import conectar_mysql

from pipeline.executor_sql import (
    executar_sql,
    executar_procedure
)


# Iniciar processamento

def iniciar_processamento(conexao, tabela, observacao=None):

    parametros, _ = executar_procedure(
        conexao,
        "nexo_utils.sp_iniciar_processamento",
        (
            tabela,
            observacao,
            0
        )
    )

    if isinstance(parametros, dict):

        processamento_id = int(
            list(parametros.values())[2]
        )

    else:

        processamento_id = int(parametros[2])

    return processamento_id


# Finalizar processamento

def finalizar_processamento(
    conexao,
    processamento_id,
    status,
    raw=None,
    staging=None,
    quarantine=None,
    consolidados=None,
    recuperados=None,
    observacao=None
):

    executar_procedure(
        conexao,
        "nexo_utils.sp_finalizar_processamento",
        (
            processamento_id,
            status,
            raw,
            staging,
            quarantine,
            consolidados,
            recuperados,
            observacao
        )
    )


# Registrar resultado de auditoria

def registrar_auditoria(
    conexao,
    processamento_id,
    tipo,
    nome,
    coluna,
    esperado,
    encontrado,
    diferenca,
    resultado,
    detalhes=None
):

    comando = """
        INSERT INTO nexo_monitoramento.auditoria_qualidade (

            processamento_id,
            tipo_auditoria,
            nome_validacao,
            coluna_validada,
            valor_esperado,
            valor_encontrado,
            diferenca,
            resultado,
            detalhes

        )
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)
    """

    executar_sql(
        conexao,
        comando,
        (
            processamento_id,
            tipo,
            nome,
            coluna,
            esperado,
            encontrado,
            diferenca,
            resultado,
            detalhes
        )
    )


# Registrar todas as auditorias

def registrar_resultados(
    conexao,
    processamento_id,
    auditoria
):

    quantitativa = auditoria["quantitativa"]

    registrar_auditoria(

        conexao,
        processamento_id,
        "QUANTITATIVA",
        "Conciliacao de registros",
        None,
        quantitativa["registros_raw"],
        quantitativa["total_processado"],
        quantitativa["diferenca_registros"],
        quantitativa["resultado_quantitativo"]

    )

    for coluna, resultado in auditoria["financeiras"].items():

        registrar_auditoria(

            conexao,
            processamento_id,
            "FINANCEIRA",
            f"Conciliacao de {coluna}",
            coluna,
            resultado["valor_origem"],
            resultado["valor_processado"],
            resultado["diferenca_financeira"],
            resultado["resultado_conciliacao"]

        )

        registrar_auditoria(

            conexao,
            processamento_id,
            "COMPLETUDE",
            f"Preservacao do preenchimento de {coluna}",
            coluna,
            0,
            resultado["diferenca_preenchidos"],
            resultado["diferenca_preenchidos"],
            "APROVADO"
            if resultado["diferenca_preenchidos"] == 0
            else "REPROVADO"

        )


# Registrar erros

def registrar_erro(
    conexao,
    processamento_id,
    etapa,
    erro,
    arquivo=None
):

    codigo = getattr(erro, "errno", None)

    executar_procedure(

        conexao,
        "nexo_utils.sp_registrar_erro",
        (
            processamento_id,
            etapa,
            str(codigo) if codigo is not None else None,
            str(erro),
            arquivo
        )

    )