--                                                                      ***** Task 5 *****
-- 5.1
SELECT Code AS [Course Code]
,title AS [Course Title]
,CreditHours AS [Course Credit]
FROM academic.Courses
where IsActive = 1 
ORDER BY CreditHours DESC ,Title
--5.2
SELECT TOP(5)*
FROM [identity].StudentProfiles
ORDER BY NEWID()
-- 5.3
SELECT 
    Id,
    FirstName + ' ' + LastName AS [Full Name],
    Email
FROM [identity].Users
WHERE DATALENGTH(Email) <> DATALENGTH(
    TRIM(CHAR(32) + CHAR(9) + CHAR(10) + CHAR(13) + CHAR(160) FROM Email)
);
--5.4
SELECT 
    Id,
    FirstName + ' ' + LastName AS [Full Name],
    Email
FROM [identity].Users
WHERE LOWER(Email) <> Email COLLATE Latin1_General_CS_AS
-- 5.5
SELECT 
    Id,
    FirstName + ' ' + LastName AS [Full Name],
    Email
FROM [identity].Users
WHERE Email NOT LIKE '_%@_%._%';
-- 5.6
SELECT DISTINCT
    LOWER(TRIM(SUBSTRING(Email, CHARINDEX('@', Email) + 1, LEN(Email)))) AS [Email Provider]
FROM [identity].Users
WHERE CHARINDEX('@', Email) > 0
  AND LEN(TRIM(SUBSTRING(Email, CHARINDEX('@', Email) + 1, LEN(Email)))) > 0
ORDER BY [Email Provider] ASC;
-- 5.7
SELECT 
    Id,
    FirstName + ' ' + LastName AS [Full Name],
    Email,
    LastLoginAtUtc
FROM [identity].Users
ORDER BY 
    CASE WHEN LastLoginAtUtc IS NULL THEN 1 ELSE 0 END ASC,
    LastLoginAtUtc DESC;
--5.8
SELECT *
FROM finance.Payments
WHERE PaidAtUtc >= '2026-10-01' AND PaidAtUtc < '2026-11-01'
--5.9
SELECT 
    Id,
    InvoiceId,
    PaymentMethodId,
    Amount,
    CurrencyCode,
    CAST(PaidAtUtc AT TIME ZONE 'UTC' AT TIME ZONE 'Egypt Standard Time' AS datetime2(0)) AS [Payment DateTime (Cairo)],
    CAST(PaidAtUtc AT TIME ZONE 'UTC' AT TIME ZONE 'Egypt Standard Time' AS time(0)) AS [Payment Time (Cairo)]
FROM finance.Payments
WHERE PaidAtUtc IS NOT NULL
  AND CAST(PaidAtUtc AT TIME ZONE 'UTC' AT TIME ZONE 'Egypt Standard Time' AS time(0)) >= '00:00:00'
  AND CAST(PaidAtUtc AT TIME ZONE 'UTC' AT TIME ZONE 'Egypt Standard Time' AS time(0)) < '05:00:00';
  --5.10
  SELECT *
  FROM attendance.AttendanceSessions
  WHERE DATENAME (WEEKDAY ,SessionDate) = 'Friday'
  --5.11
  SELECT * 
  FROM [identity].Users
  WHERE PhoneNumber IS NOT NULL AND PhoneNumber LIKE '01[0125][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
  -- 5.12
SELECT 
    Id,
    FirstName + ' ' + LastName AS [Full Name],
    CASE 
        WHEN LEN(TRIM(PhoneNumber)) > 5 THEN
            LEFT(TRIM(PhoneNumber), 3) 
            + REPLICATE('*', LEN(TRIM(PhoneNumber)) - 5) 
            + RIGHT(TRIM(PhoneNumber), 2)
        ELSE PhoneNumber
    END AS [Masked Phone Number]
FROM [identity].Users
WHERE PhoneNumber IS NOT NULL;
--5.13
SELECT 
    Id,
    InvoiceNumber,
    TRY_CAST(
        RIGHT(InvoiceNumber, CHARINDEX('-', REVERSE(InvoiceNumber)) - 1) 
        AS BIGINT
    ) AS [Running Number]
FROM finance.Invoices
WHERE CHARINDEX('-', InvoiceNumber) > 0
ORDER BY [Running Number] ASC;
-- 5.14
SELECT 
    Id,
    Title,
    CASE 
        WHEN EstimatedMinutes IS NULL THEN 'Not set'
        ELSE CAST(EstimatedMinutes / 60 AS VARCHAR(10)) + ' h ' 
           + CAST(EstimatedMinutes % 60 AS VARCHAR(10)) + ' min'
    END AS [Lesson Length]
FROM content.Lessons;
--5.15
SELECT *
FROM communication.Announcements
WHERE Title LIKE '%[0-9][%]%'
   OR Body LIKE '%[0-9][%]%';
   --5.16
   SELECT TOP (5) WITH TIES *
   FROM finance.Invoices
   ORDER BY TotalAmount DESC
--5.17
SELECT  TOP (10) PERCENT *
FROM finance.Payments
ORDER BY Amount DESC
-- 5.18
SELECT *
FROM delivery.Sections
WHERE Location <> 'Hall A' 
   OR Location IS NULL;
-- 5.19
SELECT 
    InvoiceNumber,
    TotalAmount,
    PaidAmount,
    (TotalAmount - PaidAmount) AS [Amount Owed],
    CASE 
        WHEN PaidAmount = 0 THEN 'Not Paid'
        ELSE 'Partially Paid'
    END AS [Payment Status],
    CASE 
        WHEN DueAtUtc < SYSUTCDATETIME() THEN 'Overdue'
        ELSE 'Not Overdue'
    END AS [Due Status],
    CAST(
        ISNULL(ROUND((PaidAmount * 100.0) / NULLIF(TotalAmount, 0), 1), 0) 
        AS DECIMAL(5, 1)
    ) AS [Percentage Paid],
    CAST(
        CAST(ISNULL(ROUND((PaidAmount * 100.0) / NULLIF(TotalAmount, 0), 1), 0) AS DECIMAL(5, 1)) 
        AS VARCHAR(10)
    ) + '%' AS [Percentage Paid Formatted]
FROM finance.Invoices
WHERE (TotalAmount - PaidAmount) > 0
ORDER BY [Amount Owed] DESC;
--5.20
DECLARE @PageNumber int =3
DECLARE @PAGESIZE INT =20
SELECT *
FROM [identity].USERS
ORDER BY CreatedAtUtc DESC,Id DESC
OFFSET ((@PageNumber -1) * @PAGESIZE) ROWS
FETCH NEXT @PAGESIZE ROWS ONLY
--5.21
DECLARE @LastSeenId BIGINT = 500000; 

SELECT TOP (50) *
FROM [operations].AuditLogs
WHERE Id > @LastSeenId
ORDER BY Id ASC;
-- 5.22
SELECT TOP (10) *
FROM finance.Payments
WHERE PaidAtUtc IS NOT NULL
ORDER BY PaidAtUtc DESC, Id DESC;
-- 5.23
SELECT DISTINCT TOP (10)
    UPPER(TRIM(Title)) AS [Lesson Title],
    LEN(TRIM(Title)) AS [Title Length],
    CASE 
        WHEN EstimatedMinutes IS NULL THEN 'Not set'
        WHEN EstimatedMinutes <= 15 THEN 'Quick'
        WHEN EstimatedMinutes <= 45 THEN 'Standard'
        ELSE 'Long'
    END AS [Duration Category]
FROM content.Lessons
WHERE IsPublished = 1
  AND LEN(TRIM(Title)) > 40
ORDER BY 
    [Title Length] DESC,
    [Lesson Title] ASC;
-- 5.24
SELECT DISTINCT TOP (12)
    CONVERT(CHAR(7), DueAtUtc, 120) AS [Due Month],
    CurrencyCode,
    CASE 
        WHEN PaidAmount = 0 THEN 'Not Paid'
        ELSE 'Partially Paid'
    END AS [Payment State]
FROM finance.Invoices
WHERE (TotalAmount - PaidAmount) > 0
  AND DueAtUtc < SYSUTCDATETIME()
ORDER BY 
    [Due Month] DESC,
    CurrencyCode ASC,
    [Payment State] ASC;