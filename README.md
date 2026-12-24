# Banking System Database

A relational database for a retail bank, built on **Microsoft SQL Server**, with a small **Python / Tkinter** desktop interface on top of it.

It covers customers, joint accounts, debit and credit cards, loans with installment plans, branches and employees. The business rules live in the database itself (constraints, triggers and stored procedures), so they hold no matter which application writes the data.

**▶ Try it in your browser:** [dubomr.github.io/#banking](https://dubomr.github.io/#banking), a JavaScript re-creation with the same tables, rules, triggers and 45 checks on a smaller data set. Nothing to install.

![Transfer between two accounts in the interface](docs/images/interface_transaction.png)

## Highlights

- **13 tables in 3NF**, with 22 foreign keys and 34 CHECK constraints
- **13 triggers** that update balances and card debts, enforce limits and loan rules, and write the audit log
- **Append-only transactions:** a recorded transaction cannot be updated or deleted, only reversed
- **Soft delete** for customers and employees
- **Role-based permissions** for tellers, customer advisors, loan officers, branch managers and auditors
- **About 500,000 generated transactions** to test query performance on a realistic amount of data
- **45 automated checks** covering 21 business rules

## Data Model

![Relational model](docs/images/relational_model.png)

<details>
<summary>Entity-relationship diagram (Chen notation)</summary>

![E/R diagram](docs/images/er_diagram.png)

</details>

Some rules are carried by the schema alone:

- Composite foreign keys make sure that a supervisor works in the same branch as the employee, that a debit card is linked to an account of its owner, and that a loan is paid into an account of the borrower.
- Filtered unique indexes allow only one primary holder per account and only one payment per installment.

## Business Rules in Action

When an operation breaks a rule, the trigger rolls it back and the interface shows the message coming from SQL Server:

![A withdrawal rejected because of insufficient balance](docs/images/interface_rejected.png)

| Rule | Enforced by |
| --- | --- |
| No negative balance, no movement on frozen or closed accounts, same currency in a transfer | `trg_Transaction_UpdateBalance` |
| Expired or blocked cards cannot be used, daily and credit limits are respected | `trg_Transaction_Card` |
| Loan amount, term and rate stay within the loan type, installments stay under 50% of income | `trg_Loan_Rules` |
| A loan is closed when its last installment is paid | `trg_Transaction_LoanRepayment` |
| Transactions cannot be changed or deleted | `trg_Transaction_NoChange` |
| Changes to customers, accounts, cards and loans are logged with old and new values | `trg_*_Audit` |

The full list is in [Integrity Constraints](docs/Integrity_Constraints.pdf).

## Query Optimization

Four frequent queries were measured with and without their indexes on SQL Server 2025 Express:

| Query | Logical reads before | Logical reads after |
| --- | ---: | ---: |
| Account statement for six months | 9,622 | 6 |
| Overdue installments (reads on `Installment`) | 188 | 2 |
| Customer search by last name | 202 | 5 |
| Daily spending of a card | 4,811 | 3 |

The [report](docs/Query_Optimization_Report.pdf) includes the execution plans, the effect of column order in a composite index, and a case where an index makes the query slower.

## Getting Started

### Requirements

- SQL Server 2016 SP1 or newer (the free Express edition is enough)
- Python 3.9 or newer
- [ODBC Driver for SQL Server](https://learn.microsoft.com/sql/connect/odbc/download-odbc-driver-for-sql-server)

### 1. Create the database

Run the scripts in `database/` in order, either by opening them in SSMS or with `sqlcmd`:

```sh
sqlcmd -S .\SQLEXPRESS -E -C -I -f 65001 -i database/01_tables.sql
sqlcmd -S .\SQLEXPRESS -E -C -I -f 65001 -i database/02_sample_data.sql
sqlcmd -S .\SQLEXPRESS -E -C -I -f 65001 -i database/03_triggers.sql
sqlcmd -S .\SQLEXPRESS -E -C -I -f 65001 -i database/04_procedures_and_view.sql
sqlcmd -S .\SQLEXPRESS -E -C -I -f 65001 -i database/05_indexes.sql
sqlcmd -S .\SQLEXPRESS -E -C -I -f 65001 -i database/06_roles.sql
```

`01_tables.sql` drops and recreates the tables of `BankingDB`, so running the scripts again resets the data.

### 2. Run the checks

```sh
sqlcmd -S .\SQLEXPRESS -E -C -I -f 65001 -i tests/business_rules.sql
```

The last line should show `45` passed out of `45`. Every check is rolled back, so the data stays the same.

### 3. Start the interface

```sh
pip install -r interface/requirements.txt
python interface/app.py
```

The interface connects to `.\SQLEXPRESS` with Windows authentication. For another instance, change `SERVER` in `interface/database.py`.

Accounts 1 and 3 are good for trying transfers, account 4 is frozen, and customer 106 can be deleted to see the soft delete.

![Account statement in the interface](docs/images/interface_queries.png)

## Project Structure

```
database/
  01_tables.sql                  tables, keys and constraints
  02_sample_data.sql             generated sample data
  03_triggers.sql                triggers and the installment function
  04_procedures_and_view.sql     stored procedures and the account view
  05_indexes.sql                 indexes
  06_roles.sql                   roles and permissions
  query_optimization.sql         queries of the optimization report
tests/
  business_rules.sql             45 checks of the business rules
interface/
  app.py                         Tkinter interface
  database.py                    connection and SQL calls
docs/
  System_Analysis.pdf            scope, business rules and data dictionary
  ER_Diagram.pdf                 conceptual model
  Relational_Model.pdf           relational model
  Integrity_Constraints.pdf      keys, constraints and triggers
  Query_Optimization_Report.pdf  execution plans and measurements
```

## Notes

- All names, ID numbers, phone numbers, IBANs and card numbers are generated sample data.
- The interface uses parameterized queries, and no password is stored in the code.
- `TrustServerCertificate=yes` in the connection string is meant for a local server. Use a trusted certificate if the server is on a network.
