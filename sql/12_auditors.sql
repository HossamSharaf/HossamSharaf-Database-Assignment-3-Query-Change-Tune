--								***** Task 12 *****
--12.1
SELECT Id, Code, Name
FROM academic.Departments;

SELECT TABLE_SCHEMA, TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_NAME LIKE '%Audit%' OR TABLE_NAME LIKE '%History%' OR TABLE_NAME LIKE '%Log%';

 CREATE TABLE academic.CoursePassMarkHistory (
    Id              INT IDENTITY(1,1) PRIMARY KEY,
    CourseId        INT            NOT NULL,
    OldPassingScore DECIMAL(5, 2)  NOT NULL,
    NewPassingScore DECIMAL(5, 2)  NOT NULL,
    ChangedAtUtc    DATETIME2      NOT NULL,
    ChangedBy       NVARCHAR(128)  NOT NULL
);

UPDATE academic.Courses
SET PassingScore = 70
OUTPUT 
    inserted.Id,
    deleted.PassingScore,
    inserted.PassingScore,
    SYSUTCDATETIME(),
    SUSER_SNAME()
INTO academic.CoursePassMarkHistory (
    CourseId,
    OldPassingScore,
    NewPassingScore,
    ChangedAtUtc,
    ChangedBy
)
WHERE DepartmentId = (
    SELECT Id 
    FROM academic.Departments 
    WHERE Code = 'CS' 
);

SELECT *
FROM academic.CoursePassMarkHistory;

-- 12.2
SELECT TOP 0
    Id + 0 AS Id,
    SectionId,
    Title,
    Body,
    PublishedAtUtc,
    ExpiresAtUtc,
    CreatedByUserId,
    CreatedAtUtc,
    UpdatedAtUtc,
    Status
INTO communication.AnnouncementsArchive
FROM communication.Announcements;

DELETE FROM communication.Announcements
OUTPUT deleted.*
INTO communication.AnnouncementsArchive
WHERE ExpiresAtUtc < DATEADD(MONTH, -6, SYSUTCDATETIME());

SELECT COUNT(*) AS ArchivedRowsCount
FROM communication.AnnouncementsArchive;