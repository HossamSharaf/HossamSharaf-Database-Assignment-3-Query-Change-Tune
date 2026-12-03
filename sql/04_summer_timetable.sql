--                                                             ***** Task 4
-- 4.1
INSERT INTO delivery.Sections (
    CourseId,
    TermId,
    SectionCode,
    Capacity,
    Location,
    CreatedAtUtc,
    DeliveryMode,
    Status
)
SELECT 
    s.CourseId,
    (
        SELECT Id 
        FROM delivery.AcademicTerms 
        WHERE Name = 'Summer 2027'
    ) AS TermId,
    s.SectionCode,
    s.Capacity,
    s.Location,
    GETUTCDATE() AS CreatedAtUtc,
    s.DeliveryMode,
    s.Status
FROM delivery.Sections AS s
WHERE s.TermId = (
    SELECT TOP 1 Id 
    FROM delivery.AcademicTerms 
    WHERE Name <> 'Summer 2027'
    ORDER BY StartDate DESC
);

SELECT * 
FROM delivery.Sections 
WHERE TermId = (
    SELECT Id 
    FROM delivery.AcademicTerms 
    WHERE Name = 'Summer 2027');
