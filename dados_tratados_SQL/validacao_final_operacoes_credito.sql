-- =====================================================
-- VALIDAÇÃO FINAL DAS REGRAS DE QUALIDADE
-- =====================================================

-- 1. Verificar inconsistências de status

SELECT
    COUNT(*) AS status_incompativeis,

    SUM(camada_destino = 'STAGING')
        AS encaminhados_staging,

    SUM(camada_destino = 'QUARANTINE')
        AS encaminhados_quarantine,

    SUM(
        motivos_inconsistencia LIKE
        '%STATUS INCOMPATIVEL COM AS DATAS%'
    ) AS diagnosticados_corretamente

FROM nexo_staging.vw_operacoes_credito_qualidade

WHERE status_operacao = 'EM ANÁLISE'

    AND (
        data_aprovacao IS NOT NULL
        OR data_liberacao IS NOT NULL
    );


-- 2. Verificar todos os status ausentes no histórico

WITH historicos AS (

    SELECT DISTINCT
        nexo_utils.fn_tratar_identificador(registro_id)
            AS operacao_id

    FROM nexo_raw.historico_status

    WHERE nexo_utils.fn_tratar_texto(tipo_registro)
        = 'OPERAÇÃO'

)

SELECT
    COUNT(*) AS status_ausentes,

    SUM(h.operacao_id IS NOT NULL)
        AS com_historico,

    SUM(h.operacao_id IS NULL)
        AS sem_historico

FROM nexo_staging.vw_operacoes_credito_tratadas AS o

LEFT JOIN historicos AS h
    ON o.operacao_id = h.operacao_id

WHERE o.status_operacao IS NULL;


-- 3. Validar a distribuição dos registros

SELECT
    camada_destino,
    COUNT(*) AS quantidade,
    COUNT(DISTINCT operacao_id) AS operacoes_unicas,
    SUM(empresa_recuperada) AS empresas_recuperadas,
    SUM(valor_solicitado) AS total_solicitado,
    SUM(valor_aprovado) AS total_aprovado,
    SUM(valor_total_contratado) AS total_contratado

FROM nexo_staging.vw_operacoes_credito_qualidade

GROUP BY camada_destino;

