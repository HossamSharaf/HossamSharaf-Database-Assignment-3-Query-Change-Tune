--																			***** Task 1 *****
--1.1
SELECT 
    i.Id AS InvoiceId,
    i.InvoiceNumber,
    (
        SELECT u.FirstName + ' ' + u.LastName 
        FROM [identity].Users AS u 
        WHERE u.Id = (
            SELECT sp.UserId 
            FROM [identity].StudentProfiles AS sp 
            WHERE sp.Id = i.StudentId
        )
    ) AS StudentName,
    i.TotalAmount,
    i.PaidAmount,
    i.TotalAmount - i.PaidAmount AS StillLeft,
    DATEDIFF(DAY, i.DueAtUtc, GETUTCDATE()) AS DaysLate
INTO #LateInvoicesWorkingList
FROM finance.Invoices AS i
WHERE i.DueAtUtc < GETUTCDATE()
  AND i.PaidAmount < i.TotalAmount;

SELECT * FROM #LateInvoicesWorkingList;
-- 1.2
SELECT 
    InvoiceId,
    InvoiceNumber,
    StudentName,
    TotalAmount,
    PaidAmount,
    StillLeft,
    DaysLate,
    CASE 
        WHEN DaysLate > 60 OR StillLeft > 10000 THEN 'Urgent'
        WHEN DaysLate > 30 THEN 'Medium'
        ELSE 'Low'
    END AS Priority
FROM #LateInvoicesWorkingList;

-- 1.3
SELECT 
    InvoiceId,
    InvoiceNumber,
    StudentName,
    TotalAmount,
    PaidAmount,
    StillLeft,
    DaysLate,
    CASE 
        WHEN DaysLate > 60 OR StillLeft > 10000 THEN 'Urgent'
        WHEN DaysLate > 30 THEN 'Medium'
        ELSE 'Low'
    END AS Priority
FROM #LateInvoicesWorkingList
ORDER BY 
    CASE 
        WHEN DaysLate > 60 OR StillLeft > 10000 THEN 1
        WHEN DaysLate > 30 THEN 2
        ELSE 3
    END,
    StillLeft DESC;