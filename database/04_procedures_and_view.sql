USE BankingDB;
GO

CREATE OR ALTER PROCEDURE usp_AddTransaction
    @TransactionType  VARCHAR(20),
    @Amount           DECIMAL(18,2),
    @Channel          VARCHAR(10),
    @FromAccountID    INT = NULL,
    @ToAccountID      INT = NULL,
    @EmployeeID       INT = NULL,
    @CardID           INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF (@TransactionType IN ('Withdrawal', 'Transfer') AND @FromAccountID IS NULL)
    OR (@TransactionType IN ('Deposit', 'Transfer')    AND @ToAccountID IS NULL)
        THROW 50010, 'The account number is missing for this transaction type.', 1;

    IF @TransactionType = 'CardPurchase' AND @CardID IS NULL
        THROW 50013, 'The card number is missing for a card purchase.', 1;

    IF @TransactionType = 'CardPurchase'
        SET @FromAccountID = (SELECT LinkedAccountID FROM Card WHERE CardID = @CardID);

    INSERT INTO BankTransaction (TransactionType, Amount, Channel, DebitAccountID, CreditAccountID, ProcessedByEmployeeID, CardID)
    VALUES (@TransactionType, @Amount, @Channel, @FromAccountID, @ToAccountID, @EmployeeID, @CardID);
END;
GO

CREATE OR ALTER PROCEDURE usp_UpdateAccountStatus
    @AccountID  INT,
    @NewStatus  VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM Account WHERE AccountID = @AccountID)
        THROW 50011, 'Account not found.', 1;

    UPDATE Account
    SET AccountStatus = @NewStatus,
        CloseDate = CASE WHEN @NewStatus = 'Closed' THEN GETDATE() END
    WHERE AccountID = @AccountID;
END;
GO

CREATE OR ALTER PROCEDURE usp_DeleteCustomer
    @CustomerID INT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM Customer WHERE CustomerID = @CustomerID)
        THROW 50012, 'Customer not found.', 1;

    DELETE FROM Customer
    WHERE CustomerID = @CustomerID;
END;
GO

CREATE OR ALTER PROCEDURE usp_OpenAccount
    @CustomerID     INT,
    @IBAN           CHAR(26),
    @Currency       CHAR(3),
    @AccountTypeID  INT,
    @BranchID       INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;
        INSERT INTO Account (IBAN, Currency, AccountTypeID, BranchID)
        VALUES (@IBAN, @Currency, @AccountTypeID, @BranchID);

        INSERT INTO AccountHolder (CustomerID, AccountID, HolderRole)
        VALUES (@CustomerID, SCOPE_IDENTITY(), 'Primary');
    COMMIT TRANSACTION;
END;
GO

CREATE OR ALTER PROCEDURE usp_DailyUpdate
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE Card
    SET CardStatus = 'Expired'
    WHERE CardStatus = 'Active' AND ExpiryDate < CAST(GETDATE() AS DATE);

    UPDATE Installment
    SET InstallmentStatus = 'Overdue'
    WHERE InstallmentStatus = 'Pending' AND DueDate < CAST(GETDATE() AS DATE);
END;
GO

CREATE OR ALTER VIEW vw_AccountDetails
AS
SELECT a.AccountID, a.IBAN, t.TypeName AS AccountType, a.Currency, a.Balance, a.AccountStatus,
       c.CustomerID, c.FirstName + ' ' + c.LastName AS CustomerName, h.HolderRole,
       b.BranchName, p.City AS BranchCity
FROM Account a
JOIN AccountType   t ON t.AccountTypeID = a.AccountTypeID
JOIN AccountHolder h ON h.AccountID     = a.AccountID
JOIN Customer      c ON c.CustomerID    = h.CustomerID
JOIN Branch        b ON b.BranchID      = a.BranchID
JOIN PostalArea    p ON p.PostalCode    = b.PostalCode;
GO
