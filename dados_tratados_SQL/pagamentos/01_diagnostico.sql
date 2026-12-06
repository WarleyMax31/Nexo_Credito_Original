-- =====================================================
-- PROJETO: NEXO CREDITO
-- TABELA: PAGAMENTOS
-- ETAPA 01: DIAGNOSTICO
-- =====================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;


-- 01. Diagnostico estrutural

CALL nexo_utils.sp_diagnosticar_tabela(
    'nexo_raw', 'pagamentos'
);


-- 02. Valores ausentes

CALL nexo_utils.sp_verificar_nulos(
    'nexo_raw', 'pagamentos'
);


-- 03. Duplicidades

CALL nexo_utils.sp_verificar_duplicidades(
    'nexo_raw', 'pagamentos', 'pagamento_id'
);


-- 04. Integridade referencial RAW

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'pagamentos', 'parcela_id',
    'nexo_raw', 'parcelas', 'parcela_id'
);


-- 05. Integridade referencial STAGING

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'pagamentos', 'parcela_id',
    'nexo_staging', 'parcelas', 'parcela_id'
);


-- 06. Integridade referencial QUARANTINE

CALL nexo_utils.sp_validar_referencias(
    'nexo_raw', 'pagamentos', 'parcela_id',
    'nexo_quarantine', 'parcelas', 'parcela_id'
);


-- 07. Distribuicao dos status

SELECT

    nexo_utils.fn_tratar_texto(
        status_pagamento
    ) AS status_pagamento,

    COUNT(*) AS quantidade

FROM nexo_raw.pagamentos

GROUP BY 1

ORDER BY quantidade DESC;


-- 08. Formas de pagamento

SELECT

    nexo_utils.fn_tratar_texto(
        forma_pagamento
    ) AS forma_pagamento,

    COUNT(*) AS quantidade

FROM nexo_raw.pagamentos

GROUP BY 1

ORDER BY quantidade DESC;


-- 09. Amostra dos registros

SELECT *

FROM nexo_raw.pagamentos

LIMIT 15;

-- =====================================================
-- 10. VALIDACAO DOS VALORES FINANCEIROS
-- =====================================================

WITH pagamentos AS (

    SELECT

        nexo_utils.fn_tratar_data(
            data_pagamento
        ) AS data_pagamento,

        nexo_utils.fn_tratar_monetario(
            valor_pago
        ) AS valor_pago,

        nexo_utils.fn_tratar_monetario(
            valor_multa
        ) AS valor_multa,

        nexo_utils.fn_tratar_monetario(
            valor_juros_atraso
        ) AS valor_juros_atraso,

        nexo_utils.fn_tratar_monetario(
            desconto_concedido
        ) AS desconto_concedido

    FROM nexo_raw.pagamentos

)

SELECT

    COUNT(*) AS total_registros,

    SUM(data_pagamento IS NULL)
        AS datas_invalidas_ou_ausentes,

    SUM(valor_pago IS NULL)
        AS valores_pagos_ausentes,

    SUM(valor_multa IS NULL)
        AS multas_ausentes,

    SUM(valor_juros_atraso IS NULL)
        AS juros_ausentes,

    SUM(desconto_concedido IS NULL)
        AS descontos_ausentes,

    SUM(valor_pago < 0)
        AS pagamentos_negativos,

    SUM(valor_pago = 0)
        AS pagamentos_zerados,

    SUM(valor_multa < 0)
        AS multas_negativas,

    SUM(valor_juros_atraso < 0)
        AS juros_negativos,

    SUM(desconto_concedido < 0)
        AS descontos_negativos,

    SUM(valor_pago)
        AS total_pago,

    SUM(valor_multa)
        AS total_multas,

    SUM(valor_juros_atraso)
        AS total_juros_atraso,

    SUM(desconto_concedido)
        AS total_descontos

FROM pagamentos\G

-- =====================================================
-- 11. PAGAMENTOS MULTIPLOS POR PARCELA
-- =====================================================

WITH pagamentos AS (

    SELECT

        nexo_utils.fn_tratar_identificador(
            parcela_id
        ) AS parcela_id,

        COUNT(*) AS quantidade

    FROM nexo_raw.pagamentos

    GROUP BY 1

)

SELECT

    COUNT(*) AS parcelas_com_pagamentos,

    SUM(quantidade = 1)
        AS parcelas_pagamento_unico,

    SUM(quantidade > 1)
        AS parcelas_multiplos_pagamentos,

    MAX(quantidade)
        AS maior_quantidade_pagamentos

FROM pagamentos\G

-- =====================================================
-- 12. COBERTURA DOS PAGAMENTOS POR STATUS
-- =====================================================

WITH pagamentos AS (

    SELECT

        nexo_utils.fn_tratar_identificador(
            parcela_id
        ) AS parcela_id,

        COUNT(*) AS quantidade_pagamentos,

        SUM(

            nexo_utils.fn_tratar_monetario(
                valor_pago
            )

        ) AS total_pago

    FROM nexo_raw.pagamentos

    GROUP BY 1

)

SELECT

    p.status_parcela,

    COUNT(*) AS total_parcelas,

    SUM(pg.parcela_id IS NOT NULL)
        AS parcelas_com_pagamento,

    SUM(pg.parcela_id IS NULL)
        AS parcelas_sem_pagamento,

    SUM(p.valor_parcela)
        AS valor_previsto,

    SUM(COALESCE(pg.total_pago, 0))
        AS valor_pago_raw

FROM nexo_staging.parcelas AS p

LEFT JOIN pagamentos AS pg

    ON p.parcela_id = pg.parcela_id

GROUP BY p.status_parcela

ORDER BY total_parcelas DESC;

