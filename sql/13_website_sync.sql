--								*****Task 13*****
--13.1
DROP TABLE IF EXISTS dbo.PublicCourseCatalog;


CREATE TABLE dbo.PublicCourseCatalog (
    CourseId     INT            PRIMARY KEY,
    Code         VARCHAR(50)    NOT NULL,
    Title        NVARCHAR(255)  NOT NULL,
    CreditHours  DECIMAL(4, 2)  NOT NULL,
    IsVisible    BIT            NOT NULL,
    LastSyncedAt DATETIME2      NOT NULL
);


MERGE INTO dbo.PublicCourseCatalog AS Target
USING academic.Courses AS Source
   ON Target.CourseId = Source.Id

-- 1. New active courses appear on the website
WHEN NOT MATCHED BY TARGET AND Source.IsActive = 1 THEN
    INSERT (CourseId, Code, Title, CreditHours, IsVisible, LastSyncedAt)
    VALUES (Source.Id, Source.Code, Source.Title, Source.CreditHours, 1, SYSUTCDATETIME())

-- 2. Courses with changed code, title, credits, or active/hidden status are updated
WHEN MATCHED AND (
       Target.Code        <> Source.Code
    OR Target.Title       <> Source.Title
    OR Target.CreditHours <> Source.CreditHours
    OR Target.IsVisible   <> Source.IsActive
) THEN
    UPDATE SET
        Target.Code         = Source.Code,
        Target.Title        = Source.Title,
        Target.CreditHours  = Source.CreditHours,
        Target.IsVisible    = Source.IsActive,
        Target.LastSyncedAt = SYSUTCDATETIME()

-- 3. Courses deleted from source are hidden on the website, never deleted
WHEN NOT MATCHED BY SOURCE AND Target.IsVisible = 1 THEN
    UPDATE SET
        Target.IsVisible    = 0,
        Target.LastSyncedAt = SYSUTCDATETIME()

-- Show exactly what each run changed
OUTPUT 
    $action AS SyncAction,
    COALESCE(inserted.CourseId, deleted.CourseId) AS CourseId,
    deleted.Code AS OldCode,
    inserted.Code AS NewCode,
    deleted.Title AS OldTitle,
    inserted.Title AS NewTitle,
    deleted.CreditHours AS OldCredits,
    inserted.CreditHours AS NewCredits,
    deleted.IsVisible AS WasVisible,
    inserted.IsVisible AS IsNowVisible;