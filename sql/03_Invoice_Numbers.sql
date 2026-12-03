--                                                              ***** Task 3 *****
-- 3.1
CREATE SEQUENCE finance.InvoiceNumberSeq
    AS BIGINT
    START WITH 1
    INCREMENT BY 1
    MINVALUE 1
    NO MAXVALUE
    NO CYCLE;



       ALTER TABLE finance.Invoices
ADD CONSTRAINT DF_Invoices_InvoiceNumber
DEFAULT (
    'LAB-INV-' 
    + CAST(YEAR(GETUTCDATE()) AS VARCHAR(4)) 
    + '-' 
    + RIGHT('000000' + CAST(NEXT VALUE FOR finance.InvoiceNumberSeq AS VARCHAR(6)), 6)
) FOR InvoiceNumber;

--3.2
INSERT INTO finance.Invoices (StudentId,TotalAmount,DueAtUtc,TermId)
VALUES ((SELECT TOP 1 Id FROM [identity].StudentProfiles)
,4500
,DATEADD(DAY , 30,GETUTCDATE())
,(SELECT TOP 1 Id FROM delivery.AcademicTerms)
)

--3.3
BEGIN TRANSACTION;

    SELECT 'LAB-INV-' 
           + CAST(YEAR(GETUTCDATE()) AS VARCHAR(4)) 
           + '-' 
           + RIGHT('000000' + CAST(NEXT VALUE FOR finance.InvoiceNumberSeq AS VARCHAR(6)), 6) AS TakenInRolledBackTx;

ROLLBACK TRANSACTION;

 SELECT 'LAB-INV-' 
       + CAST(YEAR(GETUTCDATE()) AS VARCHAR(4)) 
       + '-' 
       + RIGHT('000000' + CAST(NEXT VALUE FOR finance.InvoiceNumberSeq AS VARCHAR(6)), 6) AS NextNumberAfterRollback;
