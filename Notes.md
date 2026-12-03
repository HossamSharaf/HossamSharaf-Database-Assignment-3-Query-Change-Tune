# Task 6 — Collections Query Execution Plan & Performance Analysis

## 1. Query Under Analysis

The following SQL query retrieves the top 15 unpaid or partially paid invoices, along with student information, remaining amounts, and urgency levels.

```sql
SELECT TOP (15)
    i.InvoiceNumber,
    sp.StudentNumber,
    i.TotalAmount - i.PaidAmount AS Remaining,
    CASE 
        WHEN i.DueAtUtc < DATEADD(DAY, -60, SYSUTCDATETIME()) 
            THEN 'Urgent' 
        ELSE 'Normal' 
    END AS Urgency
FROM finance.Invoices AS i
INNER JOIN [identity].StudentProfiles AS sp 
    ON sp.Id = i.StudentId
WHERE i.PaidAmount < i.TotalAmount
  AND i.DueAtUtc < SYSUTCDATETIME()
ORDER BY Remaining DESC;
```

## 2. Expected Operators (Prediction Before Execution)

Before executing the query, I predicted that SQL Server would use the following execution plan (from right to left):

1. **Clustered Index Scan — Invoices:** Scan the `finance.Invoices` clustered index and filter rows matching `PaidAmount < TotalAmount` and `DueAtUtc < SYSUTCDATETIME()`, since no nonclustered index exists on `DueAtUtc`.

2. **Compute Scalar:** Calculate both `Remaining` (`TotalAmount - PaidAmount`) and `Urgency` using the `CASE` expression.

3. **Top N Sort:** Sort the filtered invoices by `Remaining DESC` and retain only the top 15 rows before performing the join.

4. **Nested Loops (Inner Join):** Join the selected invoices with `StudentProfiles`, using a Clustered Index Seek on `sp.Id = i.StudentId`.

5. **SELECT:** Return the final result set.

## 3. Actual Execution Plan & Performance Statistics

After executing the query, I examined the Actual Execution Plan and enabled:

```sql
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
```

The execution plan showed that SQL Server used a Clustered Index Scan, two Compute Scalar operators, a Sort operator, a Clustered Index Seek, Nested Loops, and a separate Top operator.

The query returned 15 rows.

### 3.1 Performance Summary

| Metric | Actual Result |
|---|---:|
| Total execution elapsed time | 438 ms |
| Invoices rows scanned | 700,003 |
| Invoices rows matching WHERE | 401,643 |
| Estimated qualifying rows | 205,375 |
| Invoices logical reads | 10,466 |
| StudentProfiles logical reads | 51 |
| Sort spill level | 1 |
| Pages written to tempdb | 2,642 |
| Pages read from tempdb | 2,642 |
| Memory grant | 31,720 KB |
| Cached plan size | 48 KB |
| Degree of Parallelism | 0 |
| Returned rows | 15 |

## 4. Explanation of Every Number

### A. STATISTICS IO Numbers (Messages Tab)

**15 rows affected**

The query returned exactly 15 rows because of the `TOP (15)` clause.

**Table: Invoices**

| Statistic | Value | Explanation |
|---|---:|---|
| Scan count | 1 | SQL Server performed one scan of the Invoices clustered index. |
| Logical reads | 10,466 | SQL Server read 10,466 pages from the buffer pool. |
| Physical reads | 0 | No pages needed to be read from physical storage. |
| Read-ahead reads | 0 | No read-ahead disk reads occurred. |

Each SQL Server data page is 8 KB.

Therefore:

```text
10,466 × 8 KB = 83,728 KB
                 ≈ 81.77 MB
```

This means SQL Server accessed approximately 81.77 MB of data pages to return only 15 rows.

**Table: StudentProfiles**

| Statistic | Value | Explanation |
|---|---:|---|
| Scan count | 0 | No table scan was performed. |
| Logical reads | 51 | SQL Server accessed 51 pages during the index lookups. |

These reads occurred during the 15 Clustered Index Seek executions.

**Table: Worktable**

| Statistic | Value | Explanation |
|---|---:|---|
| Scan count | 0 | No scan was reported. |
| Logical reads | 0 | No logical reads were reported. |
| Physical reads | 0 | No physical reads were reported. |
| Read-ahead reads | 11 | 11 pages were read ahead from tempdb. |

The Sort operator generated a spill warning because it needed more memory than was available in its granted workspace.

It used `tempdb` to handle the spilled sort data.

11 pages represent:

```text
11 × 8 KB = 88 KB
```

### B. Execution Plan Numbers (Arrows & Operators)

**Total Execution Elapsed Time: 0.438 seconds (438 ms)**

According to the execution plan:

- Invoices Scan: approximately 0.138 seconds.
- Remaining execution time: approximately 0.300 seconds.

The remaining time includes sorting, spilling, and other execution work. It should not be interpreted as an exact isolated Sort duration.

**Clustered Index Scan (Invoices)**

- Estimated Cost: 33%.
- Estimated Subtree Cost: 8.4881 out of 25.8741.
- Actual Rows: 401,643.
- Estimated Rows: 205,375.
- Actual Rows Read: 700,003.

The actual qualifying rows were approximately 195% of the estimated number.

This means the optimizer underestimated the number of qualifying invoices.

**Sort Operator**

- Estimated Cost: 67%.
- Estimated Subtree Cost: 17.2635.
- Actual Rows: 15.
- Sort Warning: Level 1 Spill.
- Spilled Pages: 2,642 written and 2,642 read.

The Sort operator processed the incoming invoice rows to establish the required `Remaining DESC` order. The downstream Top operator eventually requested only 15 joined rows.

The Sort was the main estimated cost contributor and generated a tempdb spill warning.

**Clustered Index Seek (StudentProfiles)**

- Estimated Cost: 0%.
- Actual Execution Time: Negligible.
- Actual Executions: 15.
- Actual Rows: 15.
- Estimated Rows: Approximately 16.

SQL Server efficiently retrieved the student records using the clustered primary key.

**Nested Loops, Top, Compute Scalar, and SELECT**

These operators had approximately 0% estimated cost individually because their estimated costs were very small compared with the Scan and Sort operations.

## 5. Explanation of Every Operator (Right to Left)

### 5.1 Clustered Index Scan — Invoices (Node ID 6)

**What it does:**

Reads the 700,003 rows in `finance.Invoices` and applies the filtering conditions:

```sql
DueAtUtc < SYSUTCDATETIME()
AND PaidAmount < TotalAmount
```

It outputs 401,643 qualifying rows.

**Why SQL Server chose it:**

There was no suitable nonclustered index on `DueAtUtc`.

Additionally, approximately 57% of the table matched the filtering conditions:

```text
401,643 / 700,003 ≈ 57.38%
```

Since a large percentage of the table qualified, a Clustered Index Scan was a reasonable choice compared with using an index and potentially performing many additional lookups.

### 5.2 Compute Scalar — Remaining (Node ID 5)

**What it does:**

Calculates the remaining amount for each qualifying invoice:

```sql
TotalAmount - PaidAmount
```

The result is represented internally as:

```text
Expr1002
```

**Why SQL Server chose it:**

The Sort operator needs the calculated `Remaining` value to order invoices by:

```sql
ORDER BY Remaining DESC
```

### 5.3 Sort (Node ID 4)

**What it does:**

Sorts the incoming rows using:

```text
Expr1002 DESC
```

This represents:

```sql
ORDER BY Remaining DESC
```

The Sort operator provides rows in the required order to the downstream Nested Loops operator.

**Why SQL Server chose it:**

`Remaining` is a calculated expression rather than an indexed column.

Therefore, SQL Server needed an explicit Sort operator.

**Why the warning appeared:**

The optimizer estimated 205,375 qualifying rows, but the actual number was 401,643.

The memory granted to the Sort operator was insufficient for its execution requirements.

As a result, SQL Server spilled data to `tempdb`.

Sort warning details:

- Spill Level: 1.
- Spilled Threads: 1.
- Pages Written: 2,642.
- Pages Read: 2,642.
- Granted Memory: 31,720 KB.
- Used Memory: 31,720 KB.

### 5.4 Clustered Index Seek — StudentProfiles (Node ID 7)

**What it does:**

Performs an index lookup using:

```sql
sp.Id = i.StudentId
```

It retrieves the corresponding `StudentNumber` for each invoice.

**Why SQL Server chose it:**

`StudentProfiles.Id` is the clustered primary key.

Therefore, SQL Server can efficiently locate the matching student using a B-Tree index seek instead of scanning the entire table.

The operation was executed 15 times.

### 5.5 Nested Loops (Inner Join) (Node ID 2)

**What it does:**

Combines the sorted invoice rows with the corresponding student records.

For every outer invoice row, SQL Server performs an inner index seek on `StudentProfiles`.

**Why SQL Server chose it:**

Nested Loops is efficient when the inner table has an indexed lookup and only a small number of matching rows are required.

In this case, the Top operator stops requesting rows after 15 successful joined rows.

### 5.6 Top (Node ID 1)

**What it does:**

Limits the final number of rows to:

```sql
TOP (15)
```

It stops requesting additional rows from Nested Loops after receiving 15 joined rows.

**Why SQL Server chose it:**

It enforces the requested row limit.

### 5.7 Compute Scalar — Urgency (Node ID 0)

**What it does:**

Calculates the `Urgency` column using:

```sql
CASE
    WHEN DueAtUtc < DATEADD(DAY, -60, SYSUTCDATETIME())
        THEN 'Urgent'
    ELSE 'Normal'
END
```

The result is represented internally as:

```text
Expr1003
```

**Why SQL Server chose it:**

SQL Server deferred this calculation until after Top so that the expression could be evaluated only for the final 15 rows rather than all qualifying invoices.

### 5.8 SELECT (Root Operator)

**What it does:**

Represents the root of the execution plan and delivers the final result set to the client.

It also contains statement-level properties, such as:

- Memory Grant.
- Cached Plan Size.
- Degree of Parallelism.
- Statement Text.

## 6. Explanation of Every Item in Each Operator's Properties

### 6.1 Common Properties Across Operators

| Property | Explanation |
|---|---|
| Physical Operation | The actual physical algorithm SQL Server uses to execute an operation, such as Nested Loops or Clustered Index Scan. |
| Logical Operation | The logical relational operation, such as Inner Join or Clustered Index Scan. |
| Actual Execution Mode | Indicates how rows were processed during execution. Here, Row mode was used. |
| Estimated Execution Mode | The execution mode expected by the optimizer. |
| Storage | Indicates the storage format. RowStore means traditional row-oriented storage. |
| Actual Number of Rows Read | The number of rows accessed before filtering or other processing. |
| Actual Number of Rows for All Executions | The actual number of rows emitted by the operator across its executions. |
| Actual Number of Batches | 0 because the operators used Row execution mode rather than Batch mode. |
| Estimated I/O Cost | Estimated cost associated with data access operations. |
| Estimated CPU Cost | Estimated processor work required by the operator. |
| Estimated Operator Cost | Estimated cost of the individual operator, including I/O and CPU components. |
| Estimated Subtree Cost | Cumulative estimated cost of the operator and its child operators. |
| Number of Executions | The number of times the operator actually executed. |
| Estimated Number of Executions | The number of executions predicted by the optimizer. |
| Estimated Number of Rows for All Executions | The optimizer's estimated total output rows. |
| Estimated Number of Rows to be Read | Estimated number of rows accessed before filtering. |
| Estimated Row Size | Estimated average size, in bytes, of each output row. |
| Actual Rebinds | Counts executions where an operator's correlated parameters or required input values change. |
| Actual Rewinds | Counts executions where an operator can reuse previously produced results without full reinitialization. |
| Ordered | Indicates whether the operator guarantees ordered output. |
| Node ID | A unique identifier assigned to each operator in the execution plan. |
| Output List | The columns and expressions passed from the operator to its parent operator. |

### 6.2 Important Values Observed in the Plan

| Property | Observed Value |
|---|---|
| Invoices Estimated Rows | 205,375 |
| Invoices Actual Rows | 401,643 |
| Invoices Actual Rows Read | 700,003 |
| Sort Actual Output Rows | 15 |
| StudentProfiles Actual Rows | 15 |
| StudentProfiles Estimated Rows | 16.000073 |
| Invoices Estimated Row Size | 62 bytes |
| Remaining Estimated Row Size | 71 bytes |
| Sort Estimated Row Size | 53 bytes |
| StudentProfiles Estimated Row Size | 26 bytes |
| Final Compute Scalar Estimated Row Size | 61 bytes |
| Scan Number of Executions | 1 |
| Sort Number of Executions | 1 |
| Clustered Index Seek Executions | 15 |
| Degree of Parallelism | 0 |
| Memory Grant | 31,720 KB |
| Cached Plan Size | 48 KB |

**Important Note:** Estimated row sizes are optimizer estimates. They do not necessarily represent the exact physical size of every row.

### 6.3 Operator-Specific Properties

**Clustered Index Scan (Node ID 6)**

| Property | Value |
|---|---|
| Object | `[LmsTrainingLab1].[finance].[Invoices].[PK_Invoices]` |
| Predicate | `DueAtUtc < SYSUTCDATETIME() AND PaidAmount < TotalAmount` |
| Actual Rows Read | 700,003 |
| Actual Rows | 401,643 |

**Clustered Index Seek (Node ID 7)**

| Property | Value |
|---|---|
| Object | `[LmsTrainingLab1].[identity].[StudentProfiles].[PK_StudentProfiles]` |
| Seek Predicate | `StudentProfiles.Id = Invoices.StudentId` |
| Actual Executions | 15 |
| Actual Rows | 15 |

**Sort (Node ID 4)**

| Property | Value |
|---|---|
| Order By | `Expr1002 DESC` |
| Spill Level | 1 |
| Spilled Threads | 1 |
| Pages Written | 2,642 |
| Pages Read | 2,642 |
| Granted Memory | 31,720 KB |
| Used Memory | 31,720 KB |

**Nested Loops (Node ID 2)**

| Property | Value |
|---|---|
| Logical Operation | Inner Join |
| Physical Operation | Nested Loops |
| Outer References | `Invoices.StudentId`, `Expr1006` |

Outer References are values passed from the outer input to the inner input to perform the correlated lookup.

**Top (Node ID 1)**

| Property | Value |
|---|---|
| Top Expression | 15 |
| Is Row Count | False |
| Is Percent | False |

This confirms that SQL Server used a literal `TOP (15)` rather than `SET ROWCOUNT` or `TOP ... PERCENT`.

**SELECT (Root)**

| Property | Value |
|---|---|
| Cached Plan Size | 48 KB |
| Degree of Parallelism | 0 |
| Memory Grant | 31,720 KB |
| Statement | The complete executed SQL query |

A Degree of Parallelism of 0 indicates that the query used a serial execution plan.

## 7. Where My Guess Was Wrong

After comparing my predicted execution plan with the actual execution plan, I identified two important differences.

### 7.1 Sort + Separate Top After Join Instead of Top N Sort Before Join

**My Prediction:**

I expected SQL Server to use a single Top N Sort operator that would sort the invoices and retain only the top 15 rows before performing the join.

**Actual Execution Plan:**

SQL Server used:

1. A regular Sort operator.
2. A Nested Loops Inner Join.
3. A separate Top operator after the join.

**Why was the actual plan different?**

The query uses an INNER JOIN.

SQL Server must ensure that the selected invoices have matching records in `StudentProfiles` before returning 15 final rows.

If some invoice rows do not have matching student records, the join could discard them.

Therefore, SQL Server cannot simply assume that the first 15 sorted invoices will produce 15 joined rows.

It needs to continue processing rows until 15 successful joined rows are returned.

Additionally, the cardinality estimation error (205,375 estimated rows versus 401,643 actual rows) contributed to the insufficient memory grant and the Sort spill to `tempdb`.

### 7.2 Two Compute Scalar Operators Instead of One

**My Prediction:**

I expected one Compute Scalar operator immediately after the Clustered Index Scan to calculate both:

- `Remaining`
- `Urgency`

**Actual Execution Plan:**

SQL Server used two separate Compute Scalar operators.

**First Compute Scalar (Node ID 5):**

Calculates:

```sql
TotalAmount - PaidAmount
```

This calculation must be available before Sort because SQL Server needs `Remaining` to order the invoices.

**Second Compute Scalar (Node ID 0):**

Calculates the `Urgency` CASE expression after the Top operator.

This allows SQL Server to calculate urgency only for the final 15 rows instead of calculating it for all 401,643 qualifying invoices.

## 8. Final Performance Analysis & Conclusion

The main performance bottleneck in this query is the combination of the Clustered Index Scan on `Invoices` and the Sort operation.

The Clustered Index Scan reads all 700,003 invoice rows and accesses 10,466 logical pages to identify 401,643 qualifying records.

After that, SQL Server sorts the qualifying rows by the calculated `Remaining` expression.

The Sort operator is particularly expensive because:

- The calculated `Remaining` expression is not indexed.
- The optimizer underestimated the number of qualifying rows.
- The granted memory was insufficient for the sorting operation.
- SQL Server spilled 2,642 pages to `tempdb`.

On the other hand, the Clustered Index Seek on `StudentProfiles` was efficient because it used the primary key and executed only 15 times.

**My main conclusion:**

The most important optimization opportunity is reducing the amount of data SQL Server needs to scan and sort.

A suitable nonclustered index on the invoice filtering and ordering columns, or a carefully designed persisted computed column and index for `Remaining`, could potentially improve performance.

However, the best indexing strategy should be tested against the actual workload, selectivity, write overhead, and execution plan before being implemented.

The query demonstrates how cardinality estimation, indexing, memory grants, sorting, and join selection directly affect SQL Server query performance.
## Task 07
## 7.1 — Users Registered in March 2026

### Slow Query (Before)

```sql
SELECT Id, Email
FROM [identity].Users
WHERE YEAR(CreatedAtUtc) = 2026
  AND MONTH(CreatedAtUtc) = 3;
```

### Problem

Wrapping the indexed column `CreatedAtUtc` inside scalar functions (`YEAR()` and `MONTH()`) makes the `WHERE` predicate **non-SARGable**.

SQL Server cannot efficiently use the B-Tree structure of `IX_Users_CreatedAtUtc` to locate the required date range directly. Instead, it performs a full **Index Scan**, evaluating the functions for every row.

This resulted in 4,623 logical reads.

### Faster Rewrite (After)

```sql
SELECT Id, Email
FROM [identity].Users
WHERE CreatedAtUtc >= '2026-03-01T00:00:00'
  AND CreatedAtUtc <  '2026-04-01T00:00:00';
```

**Why is this faster?**

Replacing `YEAR()` and `MONTH()` with a half-open date range (`>=` and `<`) keeps the indexed column unchanged.

This makes the predicate **SARGable**, allowing SQL Server to perform an **Index Seek** on `IX_Users_CreatedAtUtc` instead of scanning the entire index.

Using `< '2026-04-01'` also ensures that all timestamps on March 31 are included, regardless of their fractional-second precision.

### Before vs. After Comparison

| Metric | Before (Slow) | After (Fast) | Improvement |
|---|---:|---:|---|
| Primary Operator | Index Scan (NonClustered) | Index Seek (NonClustered) | Scan → Seek |
| Rows Returned | 6,928 | 6,928 | Identical |
| Logical Reads | 4,623 pages (~36.12 MB) | 77 pages (616 KB) | **98.3% reduction** |
| CPU Time | 62 ms | 0 ms (rounded) | Significantly reduced |
| Elapsed Time | 141 ms | 86 ms | **39% faster** |

### Conclusion

By replacing non-SARGable date functions with a SARGable date range, SQL Server was able to use an Index Seek instead of an Index Scan.

The optimization achieved:

- **98.3% fewer logical reads.**
- Approximately **39% lower elapsed time.**
- Identical results (6,928 rows).

This demonstrates how writing SARGable queries can significantly improve SQL Server query performance.
## 7.2 — Payments of the Last 30 Days

### Slow Query (Before)

```sql
SELECT Id, InvoiceId, Amount
FROM finance.Payments
WHERE DATEDIFF(DAY, PaidAtUtc, SYSUTCDATETIME()) <= 30;
```

### Problem

Passing the indexed column `PaidAtUtc` into the `DATEDIFF()` function makes the `WHERE` predicate **non-SARGable**.

SQL Server cannot efficiently use the sorted B-Tree structure of `IX_Payments_PaidAtUtc` to seek directly to the required cutoff date.

Instead, it performs a full **Index Scan**, evaluating `DATEDIFF()` for every row.

This resulted in 1,871 logical reads.

### Faster Rewrite (After)

```sql
SELECT Id, InvoiceId, Amount
FROM finance.Payments
WHERE PaidAtUtc >= DATEADD(DAY, -30, SYSUTCDATETIME());
```

**Why is this faster?**

By keeping the indexed column `PaidAtUtc` unchanged on the left side of the comparison and moving the date calculation to the right side, the predicate becomes **SARGable**.

SQL Server can calculate the cutoff timestamp using `DATEADD()` and perform an **Index Seek** on `IX_Payments_PaidAtUtc` instead of scanning the entire index.

### Before vs. After Comparison

| Metric | Before (Slow) | After (Fast) | Improvement |
|---|---:|---:|---|
| Primary Operator | Index Scan (NonClustered) | Index Seek (NonClustered) | Scan → Seek |
| Rows Returned | 13,916 | 13,916 | Identical |
| Logical Reads | 1,871 pages (~14.62 MB) | 68 pages (544 KB) | **96.4% reduction** |
| CPU Time | 62 ms | 16 ms | **74.2% reduction** |
| Elapsed Time | 138 ms | 123 ms | Approximately 10.9% faster |

### Conclusion

Replacing the non-SARGable `DATEDIFF()` condition with a SARGable date comparison allows SQL Server to use an Index Seek instead of an Index Scan.

The optimization achieved:

- **96.4% fewer logical reads.**
- **74.2% lower CPU time.**
- Approximately **10.9% lower elapsed time.**
- Identical results (13,916 rows).

This demonstrates how moving calculations away from indexed columns can significantly improve query performance.

**Note:** The two queries should be compared using the same UTC reference time to ensure an identical 30-day window, especially when validating returned rows.

## 7.3 — Last Names Starting with "Abd"

### Slow Query (Before)

```sql
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE LEFT(LastName, 3) = N'Abd';
```

### Problem

Wrapping the indexed column `LastName` inside the `LEFT()` function makes the `WHERE` predicate **non-SARGable**.

SQL Server cannot efficiently use the alphabetical B-Tree ordering of `IX_Users_LastName` to seek directly to names starting with `"Abd"`.

Instead, it performs a full **Index Scan**, evaluating `LEFT(LastName, 3)` for every row.

This resulted in 5,684 logical reads.

### Faster Rewrite (After)

```sql
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE LastName LIKE N'Abd%';
```

**Why is this faster?**

Using `LIKE` with a trailing wildcard (`N'Abd%'`) keeps the indexed column `LastName` unchanged.

This allows SQL Server to identify a contiguous alphabetical range in the B-Tree and perform an **Index Seek** on `IX_Users_LastName` instead of scanning the entire index.

### Before vs. After Comparison

| Metric | Before (Slow) | After (Fast) | Improvement |
|---|---:|---:|---|
| Primary Operator | Index Scan (NonClustered) | Index Seek (NonClustered) | Scan → Seek |
| Rows Returned | 14,780 | 14,780 | Identical |
| Logical Reads | 5,684 pages (~44.41 MB) | 204 pages (~1.59 MB) | **96.4% reduction** |
| CPU Time | 31 ms | 0 ms (rounded) | Significantly reduced |
| Elapsed Time | 158 ms | 111 ms | **29.7% faster** |

### Conclusion

Replacing the non-SARGable `LEFT()` function with a prefix search using `LIKE` allows SQL Server to use an Index Seek instead of an Index Scan.

The optimization achieved:

- **96.4% fewer logical reads.**
- Significantly reduced CPU time.
- Approximately **29.7% lower elapsed time**.
- Identical results (14,780 rows).

This demonstrates that prefix searches using `LIKE 'value%'` can take advantage of indexes, while wrapping indexed columns inside string functions can prevent efficient index usage.

## 7.4 — Arithmetic Operation on Key Column (AuditLogs)

### Slow Query (Before)

```sql
SELECT *
FROM operations.AuditLogs
WHERE Id + 1 = 50001;
```

### Problem

Applying an arithmetic expression (`Id + 1`) directly to the clustered primary key column makes the `WHERE` predicate **non-SARGable**.

SQL Server cannot efficiently perform a direct B-Tree seek on `PK_AuditLogs` because the indexed column is wrapped inside an arithmetic expression.

Instead, it performs an **Index Scan** on a nonclustered index (`IX_AuditLogs_Ac...`), reading 127,092 pages (~992.9 MB), followed by a **Key Lookup** on `PK_AuditLogs` to retrieve the remaining columns required by `SELECT *`.

This results in significant unnecessary logical reads and additional lookup operations.

### Faster Rewrite (After)

```sql
SELECT *
FROM operations.AuditLogs
WHERE Id = 50000;
```

**Why is this faster?**

By evaluating the constant arithmetic operation (`50001 - 1 = 50000`) before executing the query, the indexed column `Id` remains unchanged on the left side of the comparison.

This makes the predicate **SARGable**, allowing SQL Server to navigate directly through the clustered B-Tree using a **Clustered Index Seek** on `PK_AuditLogs`.

As a result, SQL Server retrieves the required row using only 4 logical reads, eliminating the expensive Index Scan and Key Lookup.

### Before vs. After Comparison

| Metric | Before (Slow) | After (Fast) | Improvement |
|---|---:|---:|---|
| Primary Operator | Index Scan + Key Lookup | Clustered Index Seek | Full Scan → Direct Seek |
| Rows Returned | 1 | 1 | Identical |
| Logical Reads | 127,092 pages (~992.9 MB) | 4 pages (32 KB) | **99.997% reduction** |
| Read-Ahead Reads | 127,083 pages | 0 pages | Eliminated |
| CPU Time | 1,250 ms | 0 ms (rounded) | Significantly reduced |
| Elapsed Time | 2,248 ms | 0 ms (rounded) | Dramatically faster |

### Conclusion

Replacing the arithmetic expression on the indexed column with a direct comparison against a calculated constant allows SQL Server to use a **Clustered Index Seek** instead of scanning a nonclustered index and performing additional Key Lookups.

The optimization achieved:

- **99.997% fewer logical reads.**
- Reduced logical reads from 127,092 to just 4.
- Eliminated the expensive Index Scan and Key Lookup.
- Identical results (1 row returned).

This demonstrates that arithmetic operations should be performed on constants rather than indexed columns whenever possible to maintain SARGable predicates and improve query performance.

## 7.5 — Implicit Data Type Conversion on InvoiceNumber

### Slow Query (Before)

```sql
SELECT Id, TotalAmount, PaidAmount
FROM finance.Invoices
WHERE InvoiceNumber = N'LAB-INV-2026-000001';
```

### Problem

The `InvoiceNumber` column is defined as a non-Unicode data type (`VARCHAR`), while the search literal `N'LAB-INV-2026-000001'` uses the Unicode data type (`NVARCHAR`) because of the `N` prefix.

Since `NVARCHAR` has a higher data type precedence than `VARCHAR`, SQL Server may implicitly convert the indexed column using `CONVERT_IMPLICIT()`.

Applying this conversion to the indexed column can make the predicate **non-SARGable** and prevent SQL Server from efficiently using the B-Tree structure of `IX_Invoices_Number`.

In this case, SQL Server performs a full **Index Scan**, resulting in 3,254 logical reads.

The execution plan also displays a yellow warning on the `SELECT` operator:

`Type conversion in expression may affect "SeekPlan".`

### Faster Rewrite (After)

```sql
SELECT Id, TotalAmount, PaidAmount
FROM finance.Invoices
WHERE InvoiceNumber = 'LAB-INV-2026-000001';
```

**Why is this faster?**

Removing the `N` prefix makes the search literal a non-Unicode string (`VARCHAR`), matching the data type of the indexed column `InvoiceNumber`.

This eliminates the need for an implicit conversion on the indexed column, allowing SQL Server to perform a direct **Index Seek** on `IX_Invoices_Number`.

As a result, logical reads decrease from 3,254 to just 3 pages, and the execution plan no longer displays the conversion warning.

### Before vs. After Comparison

| Metric | Before (Slow) | After (Fast) | Improvement |
|---|---:|---:|---|
| Primary Operator | Index Scan (NonClustered) | Index Seek (NonClustered) | Scan → Seek |
| Execution Plan Warning | Type Conversion Warning | No conversion warning | Eliminated |
| Rows Returned | 0 | 0 | Identical |
| Logical Reads | 3,254 pages (~25.42 MB) | 3 pages (24 KB) | **99.91% reduction** |
| CPU Time | 79 ms | 0 ms (rounded) | Significantly reduced |
| Elapsed Time | 104 ms | 26 ms | **75% faster** |

### Conclusion

Matching the search literal's data type with the indexed column's data type eliminates unnecessary implicit conversions and allows SQL Server to use an Index Seek instead of an Index Scan.

The optimization achieved:

- **99.91% fewer logical reads.**
- Eliminated the implicit conversion warning.
- Reduced elapsed time by approximately **75%**.
- Identical results (0 rows returned).

This demonstrates the importance of using matching data types in SQL comparisons to avoid implicit conversions that can negatively affect index usage and query performance.

## 7.6 — Unnecessary UPPER() Function on Case-Insensitive Collation (Login Screen)

### Slow Query (Before)

```sql
DECLARE @Email NVARCHAR(320) = N'user1@example.com';

SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE UPPER(Email) = UPPER(@Email);
```

### Problem

The database uses a **Case-Insensitive (`_CI_AS`)** collation, verified using:

```sql
DATABASEPROPERTYEX('LmsTrainingLab1', 'Collation')
```

This means string comparisons on `Email` are already case-insensitive by default.

Wrapping the indexed column `Email` inside the `UPPER()` function is unnecessary because SQL Server already handles case-insensitive comparisons through the database collation.

Additionally, applying `UPPER()` to the indexed column makes the predicate **non-SARGable**, preventing SQL Server from efficiently seeking through `IX_Users_Email`.

Instead, SQL Server performs an **Index Scan** on an unrelated narrower index (`IX_Users_CreatedAtUtc`), followed by a **Key Lookup**, resulting in 4,623 logical reads.

### Faster Rewrite (After)

```sql
DECLARE @Email NVARCHAR(320) = N'user1@example.com';

SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE Email = @Email;
```

**Why is this faster?**

Removing `UPPER()` allows SQL Server to rely on the database's native case-insensitive collation.

The indexed column `Email` remains unchanged, making the predicate **SARGable** and allowing SQL Server to perform a direct **Covering Index Seek** on `IX_Users_Email`.

Since this index already includes `FirstName` and `LastName`, SQL Server can retrieve all requested columns directly from the index without performing an additional Key Lookup.

As a result, logical reads decrease from 4,623 to just 3 pages.

### Before vs. After Comparison

| Metric | Before (Slow) | After (Fast) | Improvement |
|---|---:|---:|---|
| Primary Operator | Index Scan + Key Lookup | Covering Index Seek | Scan + Lookup → Seek |
| Rows Returned | 0 | 0 | Identical |
| Logical Reads | 4,623 pages (~36.12 MB) | 3 pages (24 KB) | **99.94% reduction** |
| CPU Time | 63 ms | 0 ms (rounded) | Significantly reduced |
| Elapsed Time | 95 ms | 0 ms (rounded) | Significantly faster |

### Conclusion

Removing the unnecessary `UPPER()` function allows SQL Server to take advantage of the database's case-insensitive collation and use the existing email index efficiently.

The optimization achieved:

- **99.94% fewer logical reads.**
- Eliminated the unnecessary Index Scan and Key Lookup.
- Used a Covering Index Seek to retrieve all required columns.
- Identical results (0 rows returned).

This demonstrates that unnecessary string functions should be avoided on indexed columns, especially when the database collation already provides the required comparison behavior.

## 7.7 — Optional Search Filter / Catch-All Query

### Slow Query (Before)

```sql
DECLARE @LastName NVARCHAR(100) = N'Hassan';

SELECT Id, FirstName, Email
FROM [identity].Users
WHERE (@LastName IS NULL OR LastName = @LastName);
```

### Problem

This query uses an optional search condition:

`(@LastName IS NULL OR LastName = @LastName)`

SQL Server must consider two possible scenarios:

1. If `@LastName` is `NULL`, the query should return all users.
2. If `@LastName` contains a specific value, the query should return only matching users.

A single reusable execution plan may not be efficient for both scenarios.

Because an Index Seek based only on `LastName` would return incomplete results when `@LastName` is `NULL`, SQL Server may choose a safe **Index Scan** on `IX_Users_LastName`, even when the parameter contains a specific value such as `N'Hassan'`.

This resulted in 5,684 logical reads.

### Faster Rewrite (After)

```sql
DECLARE @LastName NVARCHAR(100) = N'Hassan';

SELECT Id, FirstName, Email
FROM [identity].Users
WHERE (@LastName IS NULL OR LastName = @LastName)
OPTION (RECOMPILE);
```

**Why is this faster?**

Adding `OPTION (RECOMPILE)` instructs SQL Server to compile a new execution plan using the current parameter values.

This enables **Parameter Embedding**, allowing SQL Server to simplify the original condition:

```sql
(@LastName IS NULL OR LastName = @LastName)
```

Into:

```sql
LastName = N'Hassan'
```

Since the parameter is known during compilation, SQL Server can eliminate the unnecessary `OR` condition and perform a direct **Index Seek** on `IX_Users_LastName`.

As a result, logical reads decrease from 5,684 to just 189 pages.

### Before vs. After Comparison

| Metric | Before (Slow) | After (Fast) | Improvement |
|---|---:|---:|---|
| Primary Operator | Index Scan (NonClustered) | Index Seek (NonClustered) | Scan → Seek |
| Rows Returned | 14,782 | 14,782 | Identical |
| Logical Reads | 5,684 pages (~44.41 MB) | 189 pages (~1.48 MB) | **96.7% reduction** |
| CPU Time | 47 ms | 16 ms | **66.0% reduction** |
| Elapsed Time | 174 ms | 104 ms | **40.2% faster** |

### Conclusion

Using `OPTION (RECOMPILE)` allows SQL Server to generate an execution plan based on the actual parameter value instead of relying on a generic plan for all possible scenarios.

The optimization achieved:

- **96.7% fewer logical reads.**
- **66% lower CPU time.**
- Approximately **40.2% lower elapsed time.**
- Identical results (14,782 rows).

This demonstrates how recompilation can improve optional search queries by allowing SQL Server to simplify parameter-dependent conditions and choose a more efficient execution plan.

**Trade-off:** `OPTION (RECOMPILE)` introduces compilation overhead because SQL Server recompiles the statement on every execution. It is useful when the execution savings outweigh the compilation cost.
 
 ## 7.8 — Custom Example: Wrapping an Indexed Column in COALESCE()

### Slow Query (Before)

```sql
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE COALESCE(Email, N'') = N'user1@example.com';
```

### Problem

Wrapping the indexed column `Email` inside the `COALESCE()` function makes the `WHERE` predicate **non-SARGable**.

Although standard SQL equality comparisons naturally exclude `NULL` values (because comparisons with `NULL` evaluate to `UNKNOWN`), applying `COALESCE()` to the indexed column prevents SQL Server from efficiently using the B-Tree structure of `IX_Users_Email`.

Instead, SQL Server performs an **Index Scan** on the narrower `IX_Users_CreatedAtUtc` index, followed by a **Key Lookup** to retrieve the required columns.

This resulted in 4,623 logical reads.

### Faster Rewrite (After)

```sql
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE Email = N'user1@example.com';
```

**Why is this faster?**

Removing the unnecessary `COALESCE()` function leaves the indexed column `Email` unchanged.

Since the original condition already excludes `NULL` values, the direct equality comparison preserves the same filtering behavior.

This makes the predicate **SARGable**, allowing SQL Server to perform a direct **Covering Index Seek** on `IX_Users_Email`.

Since the index already includes `FirstName` and `LastName`, SQL Server can retrieve all requested columns directly from the index without performing an additional Key Lookup.

As a result, logical reads decrease from 4,623 to just 3 pages.

### Before vs. After Comparison

| Metric | Before (Slow) | After (Fast) | Improvement |
|---|---:|---:|---|
| Primary Operator | Index Scan + Key Lookup | Covering Index Seek | Scan + Lookup → Seek |
| Rows Returned | 0 | 0 | Identical |
| Logical Reads | 4,623 pages (~36.12 MB) | 3 pages (24 KB) | **99.94% reduction** |
| CPU Time | 63 ms | 0 ms (rounded) | Significantly reduced |
| Elapsed Time | 71 ms | 0 ms (rounded) | Significantly faster |

### Conclusion

Removing the unnecessary `COALESCE()` function allows SQL Server to use the existing email index efficiently instead of scanning an unrelated index and performing additional Key Lookups.

The optimization achieved:

- **99.94% fewer logical reads.**
- Eliminated the unnecessary Index Scan and Key Lookup.
- Used a Covering Index Seek to retrieve all required columns.
- Preserved the original filtering behavior.
- Identical results (0 rows returned).

This demonstrates that functions such as `COALESCE()` and `ISNULL()` should be avoided on indexed columns when they are unnecessary, as they can prevent efficient index usage and increase query execution costs.

## Task 8 — When the Estimate Is Wrong (Sort Spilling to tempdb)

### 1. Slow Query (Before — Causing Cardinality Underestimation and tempdb Spill)

```sql
SELECT 
    InvoiceNumber,
    StudentId,
    TotalAmount - PaidAmount AS Remaining,
    DueAtUtc
FROM finance.Invoices
WHERE PaidAmount < TotalAmount
  AND DueAtUtc < SYSUTCDATETIME()
ORDER BY TotalAmount - PaidAmount DESC;
```

### 2. Deep-Dive Explanation of the Warning

#### A. What Happened?

When executing the query, SQL Server requested a **Memory Grant** before execution based on its estimated row count and the expected memory requirements of the Sort operator.

However, the actual number of rows processed was significantly higher than the estimated number of rows.

The allocated memory workspace was insufficient to hold all the rows during sorting.

As a result, SQL Server raised a yellow warning on the **Sort** operator and spilled intermediate sorting data to `tempdb` using a temporary worktable.

This introduced additional read and write operations, increasing query execution time.

#### B. Why Did It Happen?

The main cause is **Cardinality Underestimation**, caused by predicates and expressions that are difficult for the optimizer to estimate accurately.

There are two important factors:

**1. Column-to-Column Comparison (`PaidAmount < TotalAmount`)**

SQL Server must compare two different columns rather than comparing a column against a constant or parameter.

The optimizer may not have sufficient statistical information about the correlation between `PaidAmount` and `TotalAmount`.

As a result, the Cardinality Estimator may rely on estimation heuristics instead of accurate multi-column correlation information, leading to an underestimated number of qualifying rows.

**2. Unindexed Computed Expression (`TotalAmount - PaidAmount`)**

The `Remaining` value is calculated at runtime for every qualifying row.

Because this expression is not stored as an indexed computed column, SQL Server cannot directly use a dedicated histogram on `Remaining` to estimate its value distribution.

This makes cardinality estimation less reliable and can contribute to an insufficient Memory Grant for the Sort operation.

#### C. What Does the Spill Level Mean?

The **Spill Level** in SQL Server execution plan warnings indicates the severity of the sort spill and the number of passes needed to process the data using `tempdb`.

- **Spill Level 1:** Indicates a single-pass spill, where SQL Server writes sorted runs to `tempdb` and merges them.
- **Spill Level 2 or Higher:** Indicates more complex, multi-pass processing, which can require additional read/write operations and increase I/O overhead.

Higher spill levels generally indicate more expensive disk-based sorting operations.

#### D. Why Is a tempdb Spill Slow?

A `tempdb` spill introduces additional overhead compared with completing the operation using the granted memory.

**1. Additional I/O Operations**

SQL Server must write intermediate sorting data to `tempdb` and read it back during the merge phase.

These additional operations increase execution time.

**2. Memory vs. Disk Processing**

An in-memory sort avoids writing intermediate data to temporary storage.

A spilled sort requires additional storage operations, which can be significantly slower depending on the storage subsystem and cache behavior.

**3. tempdb Contention**

Heavy temporary object allocation and deallocation can increase pressure on `tempdb` resources.

Under concurrent workloads, this may contribute to allocation contention and reduced overall server performance.

### 3. Fixing the Cause (After — Eliminating the Sort Spill)

To improve cardinality estimation and avoid sorting the calculated expression at runtime, we can materialize `Remaining` as a **PERSISTED Computed Column** and create a covering index.

This allows SQL Server to maintain statistics on the computed column and access its values through an index that is already sorted by `Remaining DESC`.

#### Step 1 — Add a Persisted Computed Column

```sql
ALTER TABLE finance.Invoices
ADD Remaining AS (TotalAmount - PaidAmount) PERSISTED;
```

**Why?**

- Stores the computed `Remaining` value physically in the table.
- Avoids recalculating the expression whenever the column is accessed.
- Allows SQL Server to maintain statistics on the computed column.

#### Step 2 — Create a Covering Index

```sql
CREATE NONCLUSTERED INDEX IX_Invoices_Remaining_DueAtUtc
ON finance.Invoices (Remaining DESC, DueAtUtc)
INCLUDE (InvoiceNumber, StudentId);
```

**Why?**

- `Remaining DESC`: Stores index entries in the required sorting order.
- `DueAtUtc`: Provides the due-date column for filtering.
- `INCLUDE (InvoiceNumber, StudentId)`: Covers the remaining selected columns and avoids additional Key Lookups.

The index can provide rows in the required `Remaining DESC` order, eliminating the need for a separate Sort operator when the optimizer chooses this access path.

### 4. Rewritten Query (After)

```sql
SELECT 
    InvoiceNumber,
    StudentId,
    Remaining,
    DueAtUtc
FROM finance.Invoices
WHERE Remaining > 0
  AND DueAtUtc < SYSUTCDATETIME()
ORDER BY Remaining DESC;
```

**Why is this faster?**

The rewritten query uses the persisted computed column instead of calculating `TotalAmount - PaidAmount` for every row.

SQL Server can now use the statistics associated with `Remaining` to make better cardinality estimates.

Additionally, the new covering index is ordered by `Remaining DESC`, allowing SQL Server to retrieve rows in the required order without an expensive Sort operation.

This can eliminate the Sort spill and reduce unnecessary `tempdb` activity.

### 5. Before vs. After Summary

| Metric / Behavior | Before (Slow) | After (Optimized) |
|---|---|---|
| Cardinality Estimation | Potential underestimation | Improved statistics on `Remaining` |
| Computed Expression | Calculated at runtime | Persisted computed column |
| Execution Plan | Clustered Index Scan + Sort | Index access using the new covering index |
| Sorting Operation | Sort operator with tempdb spill | Sort potentially eliminated |
| Memory Grant | Potentially insufficient | Reduced need for Sort memory |
| tempdb Worktable | Intermediate data written to tempdb | No Sort spill if the Sort operator is eliminated |
| Index Coverage | Additional data access may be required | Covering index includes selected columns |

### 6. Conclusion

The main problem was not simply the Sort operator itself, but the optimizer's difficulty in estimating the number of qualifying rows and allocating sufficient memory.

By introducing a persisted computed column and creating a covering index, we provide SQL Server with better statistical information and a more efficient access path.

The optimization aims to achieve:

- Better cardinality estimation through statistics on `Remaining`.
- Elimination of the expensive Sort operator when the new index is selected.
- Avoidance of Sort spills to `tempdb`.
- Reduced memory requirements for sorting.
- Improved overall query performance.

This demonstrates how computed columns, statistics, and properly designed indexes can help SQL Server choose better execution plans and avoid expensive `tempdb` operations.

## Task 9 — One of Each

### 1. DISTINCT on a Column Without an Index

**Query:**

```sql
SELECT DISTINCT CurrencyCode
FROM finance.Invoices;
```

**Execution Plan Analysis:**

SQL Server used two main operators:

1. **Clustered Index Scan (77%):** Reads all 700,003 rows from the Invoices table because CurrencyCode does not have an index.
2. **Hash Match (Aggregate) (23%):** Uses a hash table to group identical values and return only distinct values.

The execution plan returned one distinct row.

**Why Hash Match (Aggregate)?**

The input data was not ordered by CurrencyCode. Therefore, SQL Server used a hash-based aggregation method to remove duplicates without requiring sorted input.

### 2. The Alternative — Stream Aggregate

Another operator SQL Server can use to remove duplicates is **Stream Aggregate**.

**How does it work?**

1. It receives rows sorted by the DISTINCT column.
2. It compares each value with the previous value.
3. If the value is different, it outputs it.
4. If the value is identical, it skips it.

**What does SQL Server need?**

SQL Server needs ordered input. An index whose leading key is the DISTINCT column can provide this ordering.

For example, an index on CurrencyCode could allow SQL Server to read the values in order and potentially use Stream Aggregate without an additional Sort operator.

### 3. DISTINCT on an Already Unique Column

**Query:**

```sql
SELECT DISTINCT Id
FROM finance.Invoices;
```

**Execution Plan Analysis:**

SQL Server used an **Index Scan (NonClustered)** operator to read the 700,003 rows.

There was no Hash Match (Aggregate), Stream Aggregate, or Sort operator for duplicate removal.

**Why?**

Id is a unique column (Primary Key). SQL Server knows that duplicate values cannot exist, so the optimizer eliminates the unnecessary DISTINCT operation.

The Index Scan is still required to retrieve all Id values, but no additional duplicate-removal operation is needed.

### 4. Conclusion

SQL Server can use different strategies to remove duplicate values:

- **Hash Match (Aggregate):** Uses a hash table and does not require sorted input.
- **Stream Aggregate:** Requires sorted input and removes duplicates by comparing consecutive values.
- **Unique Index / Primary Key:** Allows SQL Server to recognize that values are already unique and eliminate unnecessary DISTINCT processing.

## Task 10 — The CTO's Question

## When Should We Use Numbers and When Should We Use GUIDs for IDs?

There is no universally best choice. The decision depends on the application's architecture, performance requirements, and data distribution.

### 1. Numbers (INT / BIGINT)

**Advantages:**
- Require less storage: INT uses 4 bytes, while BIGINT uses 8 bytes.
- Produce smaller indexes.
- Usually provide better index and join performance.
- Sequential values can reduce index fragmentation when used as clustered keys.

**Disadvantages:**
- Usually require centralized generation or coordination.
- Can cause conflicts when multiple databases generate IDs independently.
- Are predictable and easy to guess.

### 2. GUIDs (UNIQUEIDENTIFIER)

**Advantages:**
- Have an extremely low probability of collision.
- Can be generated in the application before inserting records.
- Are suitable for distributed systems and multiple databases.
- Make merging data from different systems easier.

**Disadvantages:**
- Require 16 bytes of storage.
- Produce larger indexes and consume more memory.
- Random GUIDs can cause index fragmentation and page splits when used as clustered keys.
- Are less readable and harder to debug.

### 3. Comparison

| Factor | Numbers | GUIDs |
|---|---|---|
| Storage | 4 or 8 bytes | 16 bytes |
| Index Size | Smaller | Larger |
| Performance | Usually better | More overhead |
| Generation | Often database-generated | Can be generated anywhere |
| Distributed Systems | Requires coordination | Easier to manage |
| Predictability | Predictable | Difficult to guess |

### 4. When Should We Use Each?

**Use Numbers (INT / BIGINT) when:**
- Building traditional database applications.
- Records are mainly created in one database.
- Storage and query performance are important.
- IDs are primarily used internally.

**Use GUIDs when:**
- Building distributed applications.
- Multiple services or databases generate records independently.
- IDs must be generated before reaching the database.
- Data needs to be merged from multiple systems.

### 5. Optimization

In SQL Server, `NEWSEQUENTIALID()` can generate sequentially ordered GUID values and help reduce fragmentation compared to random GUIDs generated by `NEWID()`.

However, it does not eliminate all GUID-related overhead.

### Conclusion

For most traditional applications, INT or BIGINT is a good choice because of its smaller storage size and efficient indexing.

For distributed systems where independent ID generation is important, GUIDs are often a better choice.

The final decision should be based on the application's requirements rather than choosing one type for every situation.

