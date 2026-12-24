import pyodbc

SERVER = r".\SQLEXPRESS"
DATABASE = "BankingDB"


def connection_string():
    driver = [d for d in pyodbc.drivers() if "for SQL Server" in d][-1]
    return (f"DRIVER={{{driver}}};SERVER={SERVER};DATABASE={DATABASE};"
            "Trusted_Connection=yes;TrustServerCertificate=yes")


def run_select(sql, params=()):
    connection = pyodbc.connect(connection_string())
    try:
        cursor = connection.execute(sql, params)
        columns = [c[0] for c in cursor.description]
        return columns, cursor.fetchall()
    finally:
        connection.close()


def run_procedure(sql, params):
    connection = pyodbc.connect(connection_string())
    try:
        connection.execute(sql, params)
        connection.commit()
    finally:
        connection.close()


def add_transaction(transaction_type, amount, channel, from_account, to_account, employee, card):
    run_procedure("EXEC usp_AddTransaction ?, ?, ?, ?, ?, ?, ?",
                  (transaction_type, amount, channel, from_account, to_account, employee, card))


def update_account_status(account_id, new_status):
    run_procedure("EXEC usp_UpdateAccountStatus ?, ?", (account_id, new_status))


def delete_customer(customer_id):
    run_procedure("EXEC usp_DeleteCustomer ?", (customer_id,))


def open_account(customer_id, iban, currency, account_type, branch):
    run_procedure("EXEC usp_OpenAccount ?, ?, ?, ?, ?",
                  (customer_id, iban, currency, account_type, branch))


def daily_update():
    run_procedure("EXEC usp_DailyUpdate", ())


def get_accounts(account_1, account_2=None):
    return run_select("""SELECT AccountID, IBAN, Currency, Balance, AccountStatus, CloseDate
                         FROM Account WHERE AccountID IN (?, ?)""", (account_1, account_2))


def get_customer(customer_id):
    return run_select("""SELECT CustomerID, NationalID, FirstName, LastName, Phone, CustomerStatus
                         FROM Customer WHERE CustomerID = ?""", (customer_id,))


def get_customer_accounts(customer_id):
    return run_select("""SELECT AccountID, IBAN, AccountType, Currency, Balance, HolderRole, BranchName
                         FROM vw_AccountDetails WHERE CustomerID = ?""", (customer_id,))


def get_card_account(card_id):
    rows = run_select("SELECT LinkedAccountID FROM Card WHERE CardID = ?", (card_id,))[1]
    return rows[0][0] if rows else None


def get_audit_log():
    return run_select("""SELECT TOP 200 AuditID, TableName, RecordID, ColumnName, OldValue, NewValue,
                                ChangedBy, CONVERT(VARCHAR(19), ChangedAt, 120) AS ChangedAt
                         FROM AuditLog ORDER BY AuditID DESC""")


QUERIES = {
    "1. Account statement": ("""
        SELECT TransactionDate, TransactionType, Channel, 'Out' AS Direction, Amount
        FROM BankTransaction
        WHERE DebitAccountID = ? AND TransactionDate >= CAST(? AS DATE) AND TransactionDate < CAST(? AS DATE)
        UNION ALL
        SELECT TransactionDate, TransactionType, Channel, 'In', Amount
        FROM BankTransaction
        WHERE CreditAccountID = ? AND TransactionDate >= CAST(? AS DATE) AND TransactionDate < CAST(? AS DATE)
        ORDER BY TransactionDate""",
        [("Account ID", "1500"), ("From date", "2026-01-01"), ("To date", "2026-07-01")]),

    "2. Overdue installments": ("""
        SELECT i.LoanID, i.InstallmentNo, i.DueDate, i.AmountDue, c.FirstName, c.LastName, c.Phone
        FROM Installment i
        JOIN Loan l     ON l.LoanID = i.LoanID
        JOIN Customer c ON c.CustomerID = l.CustomerID
        WHERE i.InstallmentStatus = 'Overdue'
        ORDER BY i.DueDate""", []),

    "3. Search customers by last name": ("""
        SELECT CustomerID, NationalID, FirstName, LastName, Phone, CustomerStatus
        FROM Customer
        WHERE LastName = ?
        ORDER BY FirstName""", [("Last name", "Koç")]),

    "4. Branch summary": ("""
        SELECT b.BranchName, COUNT(*) AS AccountCount,
               SUM(CASE WHEN a.Currency = 'TRY' THEN a.Balance ELSE 0 END) AS TotalDepositsTRY,
               (SELECT SUM(l.PrincipalAmount)
                FROM Loan l
                JOIN Account la ON la.AccountID = l.DisbursementAccountID
                WHERE la.BranchID = b.BranchID AND l.LoanStatus = 'Active') AS ActiveLoansTRY
        FROM Branch b
        JOIN Account a ON a.BranchID = b.BranchID
        GROUP BY b.BranchID, b.BranchName
        ORDER BY TotalDepositsTRY DESC""", []),

    "5. Cards expiring in 30 days": ("""
        SELECT k.CardID, k.CardNumber, k.CardType, k.ExpiryDate, c.FirstName, c.LastName, c.Phone
        FROM Card k
        JOIN Customer c ON c.CustomerID = k.CustomerID
        WHERE k.CardStatus = 'Active'
          AND k.ExpiryDate BETWEEN CAST(GETDATE() AS DATE) AND DATEADD(DAY, 30, CAST(GETDATE() AS DATE))
        ORDER BY k.ExpiryDate""", []),

    "View: accounts of a customer": (
        "SELECT * FROM vw_AccountDetails WHERE CustomerID = ?", [("Customer ID", "1")]),
}


def run_query(name, values):
    sql, _ = QUERIES[name]
    if sql.count("?") > len(values):
        values = values * 2
    return run_select(sql, values)
