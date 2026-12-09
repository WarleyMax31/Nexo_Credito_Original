# =====================================================
# PROJETO: NEXO CREDITO
# NEXO DATA ENGINEER 2.0
# MODULO: AUDITORIA DE REGULARIZACAO
# =====================================================
#
# OBJETIVOS:
#
# 1. Auditar as tres tabelas iniciais.
# 2. Comparar integralmente os registros.
# 3. Preservar a multiplicidade das chaves.
# 4. Comprovar as consolidacoes.
# 5. Contabilizar as recuperacoes existentes.
# 6. Regularizar o monitoramento.
# 7. Confirmar as auditorias permanentes.
#
# =====================================================

import argparse
import re

from collections import Counter
from pathlib import Path

from pipeline.conexao import conectar_mysql

from pipeline.monitoramento import (
    confirmar_monitoramento
)


RAIZ_PROJETO = Path(__file__).resolve().parents[1]


# =====================================================
# 01. CONSULTA E COMPARACAO DE REGISTROS
# =====================================================

def consultar(cursor, sql, parametros=None):

    cursor.execute(
        sql,
        parametros or ()
    )

    return cursor.fetchall()


def comparar_registros(
    titulo,
    esperados,
    persistidos
):

    origem = Counter(esperados)
    destino = Counter(persistidos)

    ausentes = origem - destino
    excedentes = destino - origem

    quantidade_ausentes = sum(
        ausentes.values()
    )

    quantidade_excedentes = sum(
        excedentes.values()
    )

    aprovado = (
        quantidade_ausentes == 0

        and quantidade_excedentes == 0
    )

    print("-" * 70)
    print(titulo)
    print("-" * 70)

    print(f"Esperados: {len(esperados)}")

    print(f"Persistidos: {len(persistidos)}")

    print(
        "Registros esperados sem correspondencia:",
        quantidade_ausentes
    )

    print(
        "Registros persistidos sem correspondencia:",
        quantidade_excedentes
    )

    if ausentes:

        print(
            "Amostra de IDs divergentes na origem:",

            [
                registro[0]

                for registro in list(ausentes)[:10]
            ]
        )

    if excedentes:

        print(
            "Amostra de IDs divergentes no destino:",

            [
                registro[0]

                for registro in list(excedentes)[:10]
            ]
        )

    print(
        "RESULTADO:",

        "APROVADO" if aprovado else "REVISAR"
    )

    return aprovado


def consultar_chaves_raw(
    cursor,
    tabela,
    chave
):

    registros = consultar(

        cursor,

        f"""
        SELECT

            nexo_utils.fn_tratar_identificador(
                `{chave}`
            )

        FROM nexo_raw.`{tabela}`
        """

    )

    return Counter(

        registro[0]

        for registro in registros

    )


# =====================================================
# 02. AUDITORIA DE EMPRESAS
# =====================================================

def auditar_empresas(cursor):

    print("\n" + "=" * 70)
    print("TABELA: EMPRESAS")
    print("=" * 70)

    arquivo = (

        RAIZ_PROJETO

        / "dados_tratados_SQL"

        / "carregar_staging_empresas.sql"

    )

    codigo = arquivo.read_text(

        encoding="utf-8-sig"

    )

    # Extrai somente a consulta original.
    # O INSERT nao sera executado.

    consulta = re.search(

        r"\bWITH\s+empresas_tratadas\s+AS\s*\("

        r".*?"

        r"SELECT\s+DISTINCT\s+\*\s+"

        r"FROM\s+empresas_tratadas\s*;",

        codigo,

        flags=re.IGNORECASE | re.DOTALL

    )

    if not consulta:

        raise RuntimeError(

            "Consulta original de empresas "
            "nao localizada."

        )

    sql_origem = consulta.group(0)

    esperados = consultar(

        cursor,

        sql_origem

    )

    persistidos = consultar(

        cursor,

        """
        SELECT

            empresa_id,
            razao_social,
            nome_fantasia,
            cnpj_ficticio,
            setor_economico,
            porte_empresa,
            cidade,
            estado,
            data_abertura,
            faturamento_anual,
            quantidade_funcionarios,
            situacao_cadastral,
            data_cadastro

        FROM nexo_staging.empresas
        """

    )

    atributos_aprovados = comparar_registros(

        "CONSOLIDACAO ORIGINAL E ATRIBUTOS",

        esperados,

        persistidos

    )

    chaves_raw = consultar_chaves_raw(

        cursor,

        "empresas",

        "empresa_id"

    )

    chaves_staging = Counter(

        registro[0]

        for registro in persistidos

    )

    total_raw = sum(
        chaves_raw.values()
    )

    consolidados = (

        total_raw - len(esperados)

    )

    excedentes_raw = (

        total_raw - len(chaves_raw)

    )

    chaves_aprovadas = (

        None not in chaves_raw

        and set(chaves_raw) == set(chaves_staging)

        and all(

            quantidade == 1

            for quantidade in chaves_staging.values()

        )

    )

    # Empresas originalmente nao possui quarentena.

    existe_quarentena = consultar(

        cursor,

        """
        SELECT COUNT(*)

        FROM information_schema.TABLES

        WHERE TABLE_SCHEMA = 'nexo_quarantine'

          AND TABLE_NAME = 'empresas'

          AND TABLE_TYPE = 'BASE TABLE'
        """

    )[0][0]

    quantidade_quarentena = 0

    if existe_quarentena:

        quantidade_quarentena = consultar(

            cursor,

            """
            SELECT COUNT(*)

            FROM nexo_quarantine.empresas
            """

        )[0][0]

    consolidacao_aprovada = (

        atributos_aprovados

        and chaves_aprovadas

        and consolidados == excedentes_raw

        and consolidados >= 0

        and quantidade_quarentena == 0

        and total_raw
            == len(persistidos) + consolidados

    )

    print("-" * 70)

    print(f"RAW: {total_raw}")

    print(f"STAGING: {len(persistidos)}")

    print(f"QUARANTINE: {quantidade_quarentena}")

    print(
        "Excedentes por duplicidade:",

        excedentes_raw
    )

    print(
        "Consolidados comprovados:",

        consolidados if consolidacao_aprovada else 0
    )

    print(
        "Preservacao das chaves:",

        "APROVADO" if chaves_aprovadas else "REVISAR"
    )

    print(
        "STATUS:",

        "APROVADO" if consolidacao_aprovada else "REVISAR"
    )

    return consolidacao_aprovada


# =====================================================
# 03. AUDITORIA DE ANALISES DE CREDITO
# =====================================================

def auditar_analises_credito(cursor):

    print("\n" + "=" * 70)
    print("TABELA: ANALISES_CREDITO")
    print("=" * 70)

    colunas = """

        analise_id,
        empresa_id,
        data_analise,
        faturamento_analisado,
        endividamento_total,
        score_credito,
        risco_credito,
        limite_solicitado,
        limite_aprovado,
        status_analise,
        motivo_reprovacao

    """

    origem = (

        "nexo_staging.vw_analises_credito_tratadas"

    )

    esperados_staging = consultar(

        cursor,

        f"""
        SELECT {colunas}

        FROM {origem}

        WHERE diagnostico_qualidade =
            'SEM INCONSISTENCIAS IDENTIFICADAS'
        """

    )

    esperados_quarantine = consultar(

        cursor,

        f"""
        SELECT

            {colunas},

            diagnostico_qualidade

        FROM {origem}

        WHERE diagnostico_qualidade <>
            'SEM INCONSISTENCIAS IDENTIFICADAS'
        """

    )

    staging = consultar(

        cursor,

        f"""
        SELECT {colunas}

        FROM nexo_staging.analises_credito
        """

    )

    quarantine = consultar(

        cursor,

        f"""
        SELECT

            {colunas},

            diagnostico_qualidade

        FROM nexo_quarantine.analises_credito
        """

    )

    staging_aprovada = comparar_registros(

        "STAGING - COMPARACAO INTEGRAL",

        esperados_staging,

        staging

    )

    quarantine_aprovada = comparar_registros(

        "QUARANTINE - COMPARACAO INTEGRAL",

        esperados_quarantine,

        quarantine

    )

    chaves_raw = consultar_chaves_raw(

        cursor,

        "analises_credito",

        "analise_id"

    )

    chaves_destino = Counter(

        registro[0]

        for registro in staging + quarantine

    )

    chaves_aprovadas = (

        None not in chaves_raw

        and chaves_raw == chaves_destino

    )

    referencias_invalidas = consultar(

        cursor,

        """
        SELECT COUNT(*)

        FROM nexo_staging.analises_credito a

        LEFT JOIN nexo_staging.empresas e

            ON a.empresa_id = e.empresa_id

        WHERE e.empresa_id IS NULL
        """

    )[0][0]

    aprovado = (

        staging_aprovada

        and quarantine_aprovada

        and chaves_aprovadas

        and referencias_invalidas == 0

    )

    print("-" * 70)

    print(f"RAW: {sum(chaves_raw.values())}")

    print(f"STAGING: {len(staging)}")

    print(f"QUARANTINE: {len(quarantine)}")

    print("Consolidados: 0")

    print(
        "Multiplicidade das chaves:",

        "APROVADO" if chaves_aprovadas else "REVISAR"
    )

    print(
        "Referencias invalidas:",

        referencias_invalidas
    )

    print(
        "STATUS:",

        "APROVADO" if aprovado else "REVISAR"
    )

    return aprovado


# =====================================================
# 04. AUDITORIA DE OPERACOES DE CREDITO
# =====================================================

def auditar_operacoes_credito(cursor):

    print("\n" + "=" * 70)
    print("TABELA: OPERACOES_CREDITO")
    print("=" * 70)

    colunas_origem = """

        operacao_id,
        empresa_id_recuperada,
        analise_id,
        tipo_operacao,
        data_solicitacao,
        data_aprovacao,
        data_liberacao,
        valor_solicitado,
        valor_aprovado,
        taxa_juros_mensal,
        prazo_meses,
        valor_total_contratado,
        status_final,
        empresa_id_original,
        status_operacao,
        empresa_recuperada,
        status_foi_recuperado,
        data_status_historico

    """

    colunas_destino = """

        operacao_id,
        empresa_id,
        analise_id,
        tipo_operacao,
        data_solicitacao,
        data_aprovacao,
        data_liberacao,
        valor_solicitado,
        valor_aprovado,
        taxa_juros_mensal,
        prazo_meses,
        valor_total_contratado,
        status_operacao,
        empresa_id_original,
        status_original,
        empresa_recuperada,
        status_recuperado,
        data_status_historico

    """

    origem = (

        "nexo_staging.vw_operacoes_credito_final"

    )

    esperados_staging = consultar(

        cursor,

        f"""
        SELECT

            {colunas_origem},

            NULLIF(alertas_qualidade, '')

        FROM {origem}

        WHERE destino_final = 'STAGING'
        """

    )

    esperados_quarantine = consultar(

        cursor,

        f"""
        SELECT

            {colunas_origem},

            quantidade_versoes,

            origem_analise,

            diagnostico_final,

            NULLIF(alertas_qualidade, '')

        FROM {origem}

        WHERE destino_final = 'QUARANTINE'
        """

    )

    staging = consultar(

        cursor,

        f"""
        SELECT

            {colunas_destino},

            alertas_qualidade

        FROM nexo_staging.operacoes_credito
        """

    )

    quarantine = consultar(

        cursor,

        f"""
        SELECT

            {colunas_destino},

            quantidade_versoes,

            origem_analise,

            diagnostico_qualidade,

            alertas_qualidade

        FROM nexo_quarantine.operacoes_credito
        """

    )

    staging_aprovada = comparar_registros(

        "STAGING - COMPARACAO INTEGRAL",

        esperados_staging,

        staging

    )

    quarantine_aprovada = comparar_registros(

        "QUARANTINE - COMPARACAO INTEGRAL",

        esperados_quarantine,

        quarantine

    )

    chaves_raw = consultar_chaves_raw(

        cursor,

        "operacoes_credito",

        "operacao_id"

    )

    chaves_destino = Counter(

        registro[0]

        for registro in staging + quarantine

    )

    chaves_aprovadas = (

        None not in chaves_raw

        and chaves_raw == chaves_destino

    )

    referencias_invalidas = consultar(

        cursor,

        """
        SELECT COUNT(*)

        FROM nexo_staging.operacoes_credito o

        LEFT JOIN nexo_staging.empresas e

            ON o.empresa_id = e.empresa_id

        LEFT JOIN nexo_staging.analises_credito a

            ON o.analise_id = a.analise_id

        WHERE

            e.empresa_id IS NULL

            OR a.analise_id IS NULL

            OR NOT (

                o.empresa_id <=> a.empresa_id

            )
        """

    )[0][0]

    recuperacoes = consultar(

        cursor,

        """
        SELECT

            COALESCE(
                SUM(empresa_recuperada = 1), 0
            ),

            COALESCE(
                SUM(status_recuperado = 1), 0
            ),

            COALESCE(
                SUM(

                    empresa_recuperada = 1

                    AND status_recuperado = 1

                ), 0
            ),

            COUNT(DISTINCT CASE

                WHEN empresa_recuperada = 1

                    OR status_recuperado = 1

                THEN operacao_id

            END)

        FROM nexo_staging.operacoes_credito
        """

    )[0]

    (

        empresas_recuperadas,

        status_recuperados,

        ambas_recuperacoes,

        registros_recuperados

    ) = recuperacoes

    aprovado = (

        staging_aprovada

        and quarantine_aprovada

        and chaves_aprovadas

        and referencias_invalidas == 0

    )

    print("-" * 70)

    print(f"RAW: {sum(chaves_raw.values())}")

    print(f"STAGING: {len(staging)}")

    print(f"QUARANTINE: {len(quarantine)}")

    print("Consolidados: 0")

    print(
        "Multiplicidade das chaves:",

        "APROVADO" if chaves_aprovadas else "REVISAR"
    )

    print(
        "Referencias invalidas:",

        referencias_invalidas
    )

    print(
        "Empresas recuperadas:",

        empresas_recuperadas
    )

    print(
        "Status recuperados:",

        status_recuperados
    )

    print(
        "Registros com ambas as recuperacoes:",

        ambas_recuperacoes
    )

    print(
        "Total de registros recuperados:",

        registros_recuperados
    )

    print(
        "STATUS:",

        "APROVADO" if aprovado else "REVISAR"
    )

    return aprovado


# =====================================================
# 05. REGISTRO DAS VALIDACOES
# =====================================================

def registrar_validacao(
    cursor,
    processamento_id,
    tipo,
    nome,
    coluna,
    esperado,
    encontrado,
    detalhes
):

    diferenca = encontrado - esperado

    resultado = (

        "APROVADO"

        if diferenca == 0

        else "REPROVADO"

    )

    cursor.execute(

        """
        INSERT INTO
            nexo_monitoramento.auditoria_qualidade (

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

        VALUES (

            %s, %s, %s,

            %s, %s, %s,

            %s, %s, %s

        )
        """,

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

    if resultado != "APROVADO":

        raise RuntimeError(

            f"Validacao reprovada: {nome}"

        )


# =====================================================
# 06. REGULARIZACAO DO MONITORAMENTO
# =====================================================

def registrar_regularizacao(
    cursor,
    tabela,
    chave,
    raw,
    staging,
    quarantine,
    consolidados,
    recuperados
):

    # Impede a duplicacao da regularizacao.

    cursor.execute(

        """
        SELECT COUNT(*)

        FROM nexo_monitoramento.controle_processamento

        WHERE nome_tabela = %s

          AND status_processamento = 'CONCLUIDO'
        """,

        (tabela,)

    )

    if cursor.fetchone()[0] > 0:

        raise RuntimeError(

            f"{tabela} ja possui "
            "processamento concluido."

        )

    # Registra uma auditoria atual.
    # Nao simula um carregamento retroativo.

    cursor.execute(

        """
        CALL nexo_utils.sp_iniciar_processamento(

            %s,

            %s,

            @processamento_regularizacao

        )
        """,

        (

            tabela,

            "Auditoria de regularizacao "
            "de carga existente"

        )

    )

    while cursor.nextset():
        pass

    cursor.execute(

        "SELECT @processamento_regularizacao"

    )

    processamento_id = cursor.fetchone()[0]

    if processamento_id is None:

        raise RuntimeError(

            "Processamento nao identificado."

        )

    # As validacoes abaixo somente sao registradas
    # apos a aprovacao da auditoria integral
    # realizada na mesma transacao.

    validacoes = [

        (

            "QUANTITATIVA",

            "Conciliacao quantitativa",

            None,

            raw,

            staging + quarantine + consolidados,

            "Registros fisicos e "
            "consolidados comprovados"

        ),

        (

            "DUPLICIDADE",

            "Preservacao das chaves",

            chave,

            0,

            0,

            "Preservacao comprovada "
            "pela auditoria integral"

        ),

        (

            "REGRA_NEGOCIO",

            "Equivalencia integral dos atributos",

            None,

            0,

            0,

            "Comparacao integral por Counter"

        ),

        (

            "QUANTITATIVA",

            "Distribuicao por camada",

            None,

            0,

            0,

            "Destinos equivalentes "
            "as regras originais"

        )

    ]

    if tabela == "empresas":

        validacoes.append(

            (

                "DUPLICIDADE",

                "Consolidacao de duplicidades",

                chave,

                raw - staging,

                consolidados,

                "Consolidacao original "
                "por SELECT DISTINCT"

            )

        )

    else:

        validacoes.append(

            (

                "REFERENCIAL",

                "Integridade referencial",

                "empresa_id",

                0,

                0,

                "Relacionamentos verificados "
                "na STAGING"

            )

        )

        validacoes.append(

            (

                "DUPLICIDADE",

                "Multiplicidade dos registros",

                chave,

                0,

                0,

                "Ocorrencias RAW equivalentes "
                "aos destinos"

            )

        )

    for validacao in validacoes:

        registrar_validacao(

            cursor,

            processamento_id,

            *validacao

        )

    cursor.execute(

        """
        CALL nexo_utils.sp_finalizar_processamento(

            %s, %s, %s, %s,

            %s, %s, %s, %s

        )
        """,

        (

            processamento_id,

            "CONCLUIDO",

            raw,

            staging,

            quarantine,

            consolidados,

            recuperados,

            "Regularizacao aprovada. "
            "Carga existente preservada. "
            "Auditoria realizada nesta execucao."

        )

    )

    while cursor.nextset():
        pass

    return processamento_id, len(validacoes)


# =====================================================
# 07. EXECUCAO CONSOLIDADA
# =====================================================

def main():

    parser = argparse.ArgumentParser(

        description=(

            "Auditoria de regularizacao "
            "das tabelas iniciais"

        )

    )

    parser.add_argument(

        "--confirmar",

        action="store_true",

        help=(

            "Registrar as auditorias aprovadas "
            "no monitoramento"

        )

    )

    argumentos = parser.parse_args()

    conexao = conectar_mysql()

    cursor = conexao.cursor()

    commit_executado = False

    commit_iniciado = False

    bloqueio_obtido = False

    nome_bloqueio = "nexo_regularizacao_inicial"

    try:

        cursor.execute(

            "SET NAMES utf8mb4 "
            "COLLATE utf8mb4_0900_ai_ci"

        )

        conexao.rollback()

        # Evita duas regularizacoes simultaneas
        # executadas por este modulo.

        if argumentos.confirmar:

            cursor.execute(

                "SELECT GET_LOCK(%s, 0)",

                (nome_bloqueio,)

            )

            bloqueio_obtido = (
                cursor.fetchone()[0] == 1
            )

            if not bloqueio_obtido:

                raise RuntimeError(

                    "Outra regularizacao "
                    "esta em execucao."

                )

            conexao.rollback()

        cursor.execute(

            "SET TRANSACTION ISOLATION LEVEL "
            "REPEATABLE READ"

        )

        if argumentos.confirmar:

            cursor.execute(

                "START TRANSACTION"

            )

        else:

            cursor.execute(

                "START TRANSACTION READ ONLY"

            )

        print("=" * 70)

        print("NEXO DATA ENGINEER 2.0")

        print("AUDITORIA DE REGULARIZACAO")

        print("=" * 70)

        resultados = {

            "empresas":

                auditar_empresas(cursor),

            "analises_credito":

                auditar_analises_credito(cursor),

            "operacoes_credito":

                auditar_operacoes_credito(cursor)

        }

        print("\n" + "=" * 70)

        print("RESULTADO CONSOLIDADO")

        print("=" * 70)

        for tabela, aprovado in resultados.items():

            status = (

                "APROVADO"

                if aprovado

                else "REVISAR"

            )

            print(f"{tabela}: {status}")

        print("-" * 70)

        print(

            f"Tabelas aprovadas: "
            f"{sum(resultados.values())}/3"

        )

        if not all(resultados.values()):

            raise RuntimeError(

                "Regularizacao requer investigacao."

            )

        if not argumentos.confirmar:

            conexao.rollback()

            print("AUDITORIA APROVADA")

            print("NENHUM REGISTRO ALTERADO")

            return True

        # =============================================
        # REGISTRO NO MONITORAMENTO
        # =============================================

        tabelas = {

            "empresas":

                "empresa_id",

            "analises_credito":

                "analise_id",

            "operacoes_credito":

                "operacao_id"

        }

        processamentos = {}

        print("=" * 70)

        print("REGULARIZACAO DO MONITORAMENTO")

        print("=" * 70)

        for tabela, chave in tabelas.items():

            cursor.execute(

                f"""
                SELECT COUNT(*)

                FROM nexo_raw.`{tabela}`
                """

            )

            raw = cursor.fetchone()[0]

            cursor.execute(

                f"""
                SELECT COUNT(*)

                FROM nexo_staging.`{tabela}`
                """

            )

            staging = cursor.fetchone()[0]

            quarantine = 0

            consolidados = 0

            recuperados = 0

            if tabela == "empresas":

                consolidados = raw - staging

            else:

                cursor.execute(

                    f"""
                    SELECT COUNT(*)

                    FROM nexo_quarantine.`{tabela}`
                    """

                )

                quarantine = cursor.fetchone()[0]

            if tabela == "operacoes_credito":

                cursor.execute(

                    """
                    SELECT COUNT(DISTINCT operacao_id)

                    FROM nexo_staging.operacoes_credito

                    WHERE empresa_recuperada = 1

                       OR status_recuperado = 1
                    """

                )

                recuperados = cursor.fetchone()[0]

            if raw != (

                staging + quarantine + consolidados

            ):

                raise RuntimeError(

                    f"Diferenca quantitativa: {tabela}"

                )

            processamento_id, quantidade = (

                registrar_regularizacao(

                    cursor,

                    tabela,

                    chave,

                    raw,

                    staging,

                    quarantine,

                    consolidados,

                    recuperados

                )

            )

            processamentos[tabela] = (

                processamento_id,

                quantidade

            )

            print("-" * 70)

            print(f"Tabela: {tabela}")

            print(f"RAW: {raw}")

            print(f"STAGING: {staging}")

            print(f"QUARANTINE: {quarantine}")

            print(f"Consolidados: {consolidados}")

            print(f"Recuperados: {recuperados}")

            print(f"Auditorias: {quantidade}")

            print(

                f"Processamento ID: {processamento_id}"

            )

        # =============================================
        # COMMIT UNICO DAS TRES REGULARIZACOES
        # =============================================

        commit_iniciado = True

        conexao.commit()

        commit_executado = True

        print("=" * 70)

        print("COMMIT EXECUTADO")

        print("=" * 70)

        # =============================================
        # MONITORAMENTO PERMANENTE
        # =============================================

        print("MONITORAMENTO AUTOMATICO")

        for tabela, (

            processamento_id,

            quantidade

        ) in processamentos.items():

            confirmar_monitoramento(

                conexao,

                processamento_id,

                quantidade

            )

            print(

                f"{tabela}: "

                f"CONFIRMADO - "

                f"{quantidade}/{quantidade}"

            )

        total_auditorias = sum(

            quantidade

            for _, quantidade

            in processamentos.values()

        )

        print("=" * 70)

        print(

            f"Auditorias permanentes: "

            f"{total_auditorias}/{total_auditorias}"

        )

        print("Tabelas regularizadas: 3/3")

        print("REGULARIZACAO CONCLUIDA")

        print("DADOS OPERACIONAIS PRESERVADOS")

        print("=" * 70)

        return True

    except Exception as erro:

        if commit_executado:

            print(

                "COMMIT realizado. "

                "Falha na verificacao posterior."

            )

            print(

                "Nao repetir a regularizacao "

                "antes de verificar o monitoramento."

            )

        elif commit_iniciado:

            print(

                "Resultado do COMMIT indeterminado. "

                "Verificar antes de repetir."

            )

        else:

            conexao.rollback()

            print("ROLLBACK executado.")

        print(f"ERRO: {erro}")

        return False

    finally:

        try:

            if bloqueio_obtido:

                cursor.execute(

                    "SELECT RELEASE_LOCK(%s)",

                    (nome_bloqueio,)

                )

                cursor.fetchone()

        finally:

            cursor.close()

            conexao.close()


# =====================================================
# 08. INICIALIZACAO
# =====================================================

if __name__ == "__main__":

    raise SystemExit(

        0 if main() else 1

    )