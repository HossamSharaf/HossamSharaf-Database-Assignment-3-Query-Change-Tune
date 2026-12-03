  --                                                  ***** Task 2 *****
    --2.1
    INSERT INTO academic.Departments (Name,Code)
    values ('Data Science & Artificial Intelligence','DSAI')

    --2.2
    INSERT INTO academic.Courses (Title,Code ,DepartmentId ,CreditHours,PassingScore)
    VALUES ('Introduction to Data Analysis','DSAI-101',1056 , 3 ,60)

    --2.3
    INSERT INTO delivery.AcademicTerms(Name ,StartDate ,EndDate ,RegistrationStartDate , RegistrationEndDate,TermCode,AcademicYear)
    VALUES (
    'Summer 2027',
    '2027-06-15',
    '2027-08-31',
    '2027-05-01',
    '2027-06-10',
    'Summer'
    ,2027)
    
    --2.4
INSERT INTO communication.Announcements (
    Title,
    Body
   ,CreatedByUserId
    )
VALUES (
    'Summer 2027 Registration',
    'Summer 2027 registration opens on 1 May 2027.'
    , (SELECT TOP 1 Id FROM [identity].Users)
);

--2.5
INSERT INTO [identity].Roles(Code,Name,Description)
VALUES ('TA','Teaching Assistant',
'Teaching Assistant role for assisting instructors with sections, labs, and grading.')
