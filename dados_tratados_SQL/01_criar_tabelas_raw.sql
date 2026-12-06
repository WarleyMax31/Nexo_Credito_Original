SELECT
    TABLE_SCHEMA,
    TABLE_NAME
FROM information_schema.TABLES
WHERE TABLE_SCHEMA IN (
    'nexo_raw',
    'nexo_staging',
    'nexo_analytics'
)
ORDER BY TABLE_SCHEMA, TABLE_NAME;