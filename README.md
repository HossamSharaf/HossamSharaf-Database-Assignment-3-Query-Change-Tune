## Details
# Name: Hossam Shawky Sharaf Eldein
# Group : 3

# How to Run the SQL Files

This repository contains T-SQL scripts and solutions designed for **Microsoft SQL Server** (`LmsTrainingLab1`). Follow the instructions below to execute the files using **SQL Server Management Studio (SSMS)**, **VS Code**, or the **Command Line (`sqlcmd`)**.

---

## Prerequisites

- **SQL Server Instance** (e.g., SQL Server Express, Developer, or Standard Edition).
- Target database **`LmsTrainingLab1`** restored/created on your instance.
- One of the following client tools:
  - **SQL Server Management Studio (SSMS)** *(Recommended)*
  - **Visual Studio Code** with the **SQL Server (mssql)** extension
  - **`sqlcmd` CLI utility**

---

## Option 1: Using SQL Server Management Studio (SSMS)

1. Open **SSMS** and connect to your SQL Server instance (e.g., `.\SQLEXPRESS`).
2. Open the desired `.sql` file via **File > Open > File...** (or press `Ctrl + O`).
3. Ensure the active database in the toolbar dropdown is set to **`LmsTrainingLab1`**, or include the following at the top of the script:
   ```sql
   USE LmsTrainingLab1;
   GO