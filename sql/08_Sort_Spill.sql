--warn 
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
SELECT 
    InvoiceNumber,
    StudentId,
    TotalAmount - PaidAmount AS Remaining,
    DueAtUtc
FROM finance.Invoices
WHERE PaidAmount < TotalAmount
  AND DueAtUtc < SYSUTCDATETIME()
ORDER BY TotalAmount - PaidAmount DESC;
SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
--no warn
ALTER TABLE finance.Invoices
ADD Remaining AS (TotalAmount - PaidAmount) PERSISTED;

CREATE NONCLUSTERED INDEX IX_Invoices_Remaining_DueAtUtc
ON finance.Invoices (Remaining DESC, DueAtUtc)
INCLUDE (InvoiceNumber, StudentId);

SET STATISTICS IO ON;
SET STATISTICS TIME ON;
SELECT 
    InvoiceNumber,
    StudentId,
    Remaining,
    DueAtUtc
FROM finance.Invoices
WHERE Remaining > 0
  AND DueAtUtc < SYSUTCDATETIME()
ORDER BY Remaining DESC;
SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;