SELECT
    c.name AS ColumnName,
    TYPE_NAME(c.user_type_id) AS DataType
FROM sys.columns AS c
WHERE c.object_id = OBJECT_ID('finance.Invoices')
  AND NOT EXISTS
  (
      SELECT 1
      FROM sys.index_columns AS ic
      WHERE ic.object_id = c.object_id
        AND ic.column_id = c.column_id
  )
ORDER BY c.name;

SELECT DISTINCT CurrencyCode
FROM finance.Invoices

SELECT DISTINCT Id
FROM finance.Invoices;