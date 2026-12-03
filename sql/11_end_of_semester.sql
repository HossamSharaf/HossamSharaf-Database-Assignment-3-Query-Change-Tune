--								  *****Task 9 *****
--11.1
SELECT Id, Code, Title, PassingScore
FROM academic.Courses
WHERE Code LIKE 'DSAI%';

UPDATE academic.Courses
SET PassingScore = 65
WHERE Code LIKE 'DSAI%';

--11.2

UPDATE delivery.Enrollments
SET FinalGrade = CASE
    WHEN FinalScore >= 90 THEN 'A'
    WHEN FinalScore >= 80 THEN 'B'
    WHEN FinalScore >= 70 THEN 'C'
    WHEN FinalScore >= 60 THEN 'D'
    ELSE 'F'
END
WHERE FinalScore IS NOT NULL
  AND EnrollmentStatusId IN (
      SELECT Id
      FROM ref.EnrollmentStatuses
      WHERE Code IN ('Completed', 'Finished') -- or check IsFinal = 1 from step 1
  );
  --11.3
  UPDATE [identity].Roles 
  SET IsDeleted = 1
  WHERE Name = 'Teaching Assistant'
  --11.4
  CREATE TABLE finance.PaymentsStaging (
    Id              INT IDENTITY(1,1) PRIMARY KEY,
    InvoiceNumber   VARCHAR(50)    NOT NULL,
    Amount          DECIMAL(18, 2) NOT NULL,
    PaymentMethod   VARCHAR(30)    NOT NULL,
    PaidAtUtc       DATETIME2      NOT NULL
);
INSERT INTO finance.PaymentsStaging (InvoiceNumber, Amount, PaymentMethod, PaidAtUtc)
VALUES 
    ('LAB-INV-2026-000001', 1500.00, 'Card',         '2026-12-03T01:00:00'),
    ('LAB-INV-2026-000002', 2250.50, 'BankTransfer', '2026-12-03T01:05:00'),
    ('LAB-INV-2026-000003',  900.00, 'Cash',         '2026-12-03T01:10:00');
    TRUNCATE TABLE finance.PaymentsStaging;
    --11.5
    SELECT TABLE_SCHEMA, TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_TYPE = 'BASE TABLE'
ORDER BY TABLE_SCHEMA, TABLE_NAME;

DROP TABLE IF EXISTS finance.PaymentsStaging;
