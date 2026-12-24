USE BankingDB;
GO

CREATE OR ALTER FUNCTION fn_MonthlyInstallment (@Principal DECIMAL(18,2), @YearlyRate DECIMAL(5,2), @Months SMALLINT)
RETURNS DECIMAL(18,2)
AS
BEGIN
    DECLARE @r FLOAT = @YearlyRate / 1200.0;
    RETURN ROUND(@Principal * @r / (1 - POWER(1 + @r, -@Months)), 2);
END;
GO

CREATE OR ALTER TRIGGER trg_Transaction_UpdateBalance
ON BankTransaction
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Account a ON a.AccountID IN (i.DebitAccountID, i.CreditAccountID)
               WHERE a.AccountStatus <> 'Active')
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50001, 'Transaction rejected: the account is frozen or closed.', 1;
    END;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Account f ON f.AccountID = i.DebitAccountID
               JOIN Account t ON t.AccountID = i.CreditAccountID
               WHERE f.Currency <> t.Currency)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50002, 'Transaction rejected: the accounts have different currencies.', 1;
    END;

    IF EXISTS (SELECT 1
               FROM Account a
               WHERE a.Balance < (SELECT SUM(i.Amount) FROM inserted i WHERE i.DebitAccountID = a.AccountID))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50003, 'Transaction rejected: insufficient balance.', 1;
    END;

    UPDATE Account
    SET Balance = Balance - (SELECT SUM(i.Amount) FROM inserted i WHERE i.DebitAccountID = Account.AccountID)
    WHERE AccountID IN (SELECT DebitAccountID FROM inserted);

    UPDATE Account
    SET Balance = Balance + (SELECT SUM(i.Amount) FROM inserted i WHERE i.CreditAccountID = Account.AccountID)
    WHERE AccountID IN (SELECT CreditAccountID FROM inserted);
END;
GO

CREATE OR ALTER TRIGGER trg_Customer_SoftDelete
ON Customer
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM deleted d
               JOIN AccountHolder h ON h.CustomerID = d.CustomerID
               JOIN Account a ON a.AccountID = h.AccountID
               WHERE a.AccountStatus <> 'Closed')
    OR EXISTS (SELECT 1 FROM deleted d
               JOIN Loan l ON l.CustomerID = d.CustomerID
               WHERE l.LoanStatus IN ('Active', 'Defaulted'))
    OR EXISTS (SELECT 1 FROM deleted d
               JOIN Card c ON c.CustomerID = d.CustomerID
               WHERE c.CurrentDebt > 0)
        THROW 50009, 'The customer still has an open account, a loan or a card debt.', 1;

    UPDATE Customer
    SET CustomerStatus = 'Inactive'
    WHERE CustomerID IN (SELECT CustomerID FROM deleted);
END;
GO

CREATE OR ALTER TRIGGER trg_Employee_SoftDelete
ON Employee
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE Employee
    SET IsDeleted = 1
    WHERE EmployeeID IN (SELECT EmployeeID FROM deleted);
END;
GO

CREATE OR ALTER TRIGGER trg_Account_Audit
ON Account
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO AuditLog (TableName, RecordID, ColumnName, OldValue, NewValue)
    SELECT 'Account', i.AccountID, v.ColumnName, v.OldValue, v.NewValue
    FROM inserted i
    JOIN deleted d ON d.AccountID = i.AccountID
    CROSS APPLY (VALUES
        ('Balance',       CAST(d.Balance AS NVARCHAR(100)), CAST(i.Balance AS NVARCHAR(100))),
        ('AccountStatus', d.AccountStatus, i.AccountStatus)
    ) v (ColumnName, OldValue, NewValue)
    WHERE ISNULL(v.OldValue, '') <> ISNULL(v.NewValue, '');
END;
GO

CREATE OR ALTER TRIGGER trg_Customer_Audit
ON Customer
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO AuditLog (TableName, RecordID, ColumnName, OldValue, NewValue)
    SELECT 'Customer', i.CustomerID, v.ColumnName, v.OldValue, v.NewValue
    FROM inserted i
    JOIN deleted d ON d.CustomerID = i.CustomerID
    CROSS APPLY (VALUES
        ('FirstName',      d.FirstName, i.FirstName),
        ('LastName',       d.LastName, i.LastName),
        ('Phone',          d.Phone, i.Phone),
        ('Email',          d.Email, i.Email),
        ('Street',         d.Street, i.Street),
        ('PostalCode',     d.PostalCode, i.PostalCode),
        ('MonthlyIncome',  CAST(d.MonthlyIncome AS NVARCHAR(100)), CAST(i.MonthlyIncome AS NVARCHAR(100))),
        ('CustomerStatus', d.CustomerStatus, i.CustomerStatus)
    ) v (ColumnName, OldValue, NewValue)
    WHERE ISNULL(v.OldValue, '') <> ISNULL(v.NewValue, '');
END;
GO

CREATE OR ALTER TRIGGER trg_Card_Audit
ON Card
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO AuditLog (TableName, RecordID, ColumnName, OldValue, NewValue)
    SELECT 'Card', i.CardID, v.ColumnName, v.OldValue, v.NewValue
    FROM inserted i
    JOIN deleted d ON d.CardID = i.CardID
    CROSS APPLY (VALUES
        ('CardStatus',  d.CardStatus, i.CardStatus),
        ('ExpiryDate',  CAST(d.ExpiryDate AS NVARCHAR(100)), CAST(i.ExpiryDate AS NVARCHAR(100))),
        ('DailyLimit',  CAST(d.DailyLimit AS NVARCHAR(100)), CAST(i.DailyLimit AS NVARCHAR(100))),
        ('CreditLimit', CAST(d.CreditLimit AS NVARCHAR(100)), CAST(i.CreditLimit AS NVARCHAR(100))),
        ('CurrentDebt', CAST(d.CurrentDebt AS NVARCHAR(100)), CAST(i.CurrentDebt AS NVARCHAR(100)))
    ) v (ColumnName, OldValue, NewValue)
    WHERE ISNULL(v.OldValue, '') <> ISNULL(v.NewValue, '');
END;
GO

CREATE OR ALTER TRIGGER trg_Loan_Audit
ON Loan
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO AuditLog (TableName, RecordID, ColumnName, OldValue, NewValue)
    SELECT 'Loan', i.LoanID, v.ColumnName, v.OldValue, v.NewValue
    FROM inserted i
    JOIN deleted d ON d.LoanID = i.LoanID
    CROSS APPLY (VALUES
        ('LoanStatus',          d.LoanStatus, i.LoanStatus),
        ('PrincipalAmount',     CAST(d.PrincipalAmount AS NVARCHAR(100)), CAST(i.PrincipalAmount AS NVARCHAR(100))),
        ('InterestRate',        CAST(d.InterestRate AS NVARCHAR(100)), CAST(i.InterestRate AS NVARCHAR(100))),
        ('TermMonths',          CAST(d.TermMonths AS NVARCHAR(100)), CAST(i.TermMonths AS NVARCHAR(100))),
        ('DecidedByEmployeeID', CAST(d.DecidedByEmployeeID AS NVARCHAR(100)), CAST(i.DecidedByEmployeeID AS NVARCHAR(100)))
    ) v (ColumnName, OldValue, NewValue)
    WHERE ISNULL(v.OldValue, '') <> ISNULL(v.NewValue, '');
END;
GO

CREATE OR ALTER TRIGGER trg_Transaction_NoChange
ON BankTransaction
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    THROW 50004, 'A recorded transaction cannot be changed or deleted. Add a reversing transaction.', 1;
END;
GO

CREATE OR ALTER TRIGGER trg_Transaction_Card
ON BankTransaction
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Card c ON c.CardID = i.CardID
               WHERE i.TransactionType <> 'CardPayment'
                 AND (c.CardStatus <> 'Active' OR c.ExpiryDate < CAST(GETDATE() AS DATE)))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50005, 'Transaction rejected: the card is expired, blocked or cancelled.', 1;
    END;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Card c ON c.CardID = i.CardID
               WHERE i.TransactionType <> 'CardPayment'
                 AND ISNULL(i.DebitAccountID, 0) <> ISNULL(c.LinkedAccountID, 0))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50006, 'Transaction rejected: the account does not belong to this card.', 1;
    END;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Card c ON c.CardID = i.CardID
               WHERE i.TransactionType <> 'CardPayment'
                 AND c.DailyLimit < (SELECT SUM(t.Amount)
                                     FROM BankTransaction t
                                     WHERE t.CardID = i.CardID
                                       AND t.TransactionType <> 'CardPayment'
                                       AND t.TransactionDate >= CAST(i.TransactionDate AS DATE)
                                       AND t.TransactionDate < DATEADD(DAY, 1, CAST(i.TransactionDate AS DATE))))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50007, 'Transaction rejected: the daily limit of the card is exceeded.', 1;
    END;

    UPDATE Card
    SET CurrentDebt = CurrentDebt + (SELECT SUM(CASE WHEN i.TransactionType = 'CardPayment' THEN -i.Amount ELSE i.Amount END)
                                     FROM inserted i WHERE i.CardID = Card.CardID)
    WHERE CardType = 'Credit' AND CardID IN (SELECT CardID FROM inserted);
END;
GO

CREATE OR ALTER TRIGGER trg_Transaction_LoanRepayment
ON BankTransaction
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Installment n ON n.LoanID = i.SettledLoanID AND n.InstallmentNo = i.SettledInstallmentNo
               WHERE n.AmountDue <> i.Amount)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50008, 'Payment rejected: the amount must be equal to the installment.', 1;
    END;

    UPDATE n
    SET InstallmentStatus = 'Paid'
    FROM Installment n
    JOIN inserted i ON i.SettledLoanID = n.LoanID AND i.SettledInstallmentNo = n.InstallmentNo;

    UPDATE Loan
    SET LoanStatus = 'Closed'
    WHERE LoanID IN (SELECT SettledLoanID FROM inserted)
      AND NOT EXISTS (SELECT 1 FROM Installment n WHERE n.LoanID = Loan.LoanID AND n.InstallmentStatus <> 'Paid');
END;
GO

CREATE OR ALTER TRIGGER trg_Loan_Rules
ON Loan
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN LoanType t ON t.LoanTypeID = i.LoanTypeID
               WHERE i.PrincipalAmount > t.MaxAmount OR i.TermMonths > t.MaxTermMonths OR i.InterestRate < t.BaseInterestRate)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50020, 'Loan rejected: amount, term or interest rate is outside the limits of the loan type.', 1;
    END;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Employee e ON e.EmployeeID = i.DecidedByEmployeeID
               WHERE e.Position NOT IN ('Loan Officer', 'Branch Manager'))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50021, 'Only a loan officer or a branch manager can approve or reject a loan.', 1;
    END;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Customer c ON c.CustomerID = i.CustomerID
               WHERE i.LoanStatus IN ('Applied', 'Approved', 'Active')
                 AND ISNULL(c.MonthlyIncome, 0) * 0.5 <
                     (SELECT SUM(dbo.fn_MonthlyInstallment(l.PrincipalAmount, l.InterestRate, l.TermMonths))
                      FROM Loan l
                      WHERE l.CustomerID = i.CustomerID
                        AND (l.LoanID = i.LoanID OR l.LoanStatus IN ('Approved', 'Active'))))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50022, 'Loan rejected: the monthly installments are more than half of the income.', 1;
    END;
END;
GO

CREATE OR ALTER TRIGGER trg_Installment_ActiveLoan
ON Installment
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Loan l ON l.LoanID = i.LoanID
               WHERE l.LoanStatus <> 'Active'
                  OR NOT EXISTS (SELECT 1 FROM BankTransaction t
                                 WHERE t.TransactionType = 'LoanDisbursement'
                                   AND t.CreditAccountID = l.DisbursementAccountID
                                   AND t.Amount = l.PrincipalAmount
                                   AND t.TransactionDate >= l.DecisionDate))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50023, 'Installments can only be created for an active loan that is already paid out.', 1;
    END;
END;
GO

CREATE OR ALTER TRIGGER trg_AccountHolder_Primary
ON AccountHolder
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM deleted d
               WHERE NOT EXISTS (SELECT 1 FROM AccountHolder h
                                 WHERE h.AccountID = d.AccountID AND h.HolderRole = 'Primary'))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50024, 'An account must always have a primary holder.', 1;
    END;
END;
GO
