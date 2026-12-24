USE BankingDB;
GO
SET NOCOUNT ON;
DROP TABLE IF EXISTS #Result;
CREATE TABLE #Result (RuleNo INT, Test NVARCHAR(100), Expected VARCHAR(10), Result VARCHAR(10), Message NVARCHAR(300));
GO

CREATE OR ALTER PROCEDURE #Test @RuleNo INT, @Test NVARCHAR(100), @Expected VARCHAR(10), @Sql NVARCHAR(MAX)
AS
BEGIN
    DECLARE @Actual VARCHAR(10) = 'Accepted', @Message NVARCHAR(300) = NULL;
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC (@Sql);
    END TRY
    BEGIN CATCH
        SELECT @Actual = CASE WHEN ERROR_NUMBER() = 59999 THEN 'Wrong' ELSE 'Rejected' END, @Message = LEFT(ERROR_MESSAGE(), 300);
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO #Result VALUES (@RuleNo, @Test, @Expected, CASE WHEN @Actual = @Expected THEN 'OK' ELSE 'FAILED' END, @Message);
END;
GO

EXEC #Test 1, 'Same national ID twice', 'Rejected',
    N'INSERT INTO Customer (NationalID, FirstName, LastName, DateOfBirth, Phone, Street, PostalCode) VALUES (''10000000146'', N''Test'', N''Test'', ''19900101'', ''+905000000000'', N''Test'', ''35210'');';
EXEC #Test 2, 'Same IBAN twice', 'Rejected',
    N'INSERT INTO Account (IBAN, AccountTypeID, BranchID) SELECT IBAN, 1, 1 FROM Account WHERE AccountID = 1;';
EXEC #Test 2, 'Same card number twice', 'Rejected',
    N'INSERT INTO Card (CardNumber, CardType, ExpiryDate, CustomerID, LinkedAccountID) SELECT CardNumber, ''Debit'', ''20350101'', 1, 1 FROM Card WHERE CardID = 1;';
EXEC #Test 3, 'Customer younger than 18', 'Rejected',
    N'INSERT INTO Customer (NationalID, FirstName, LastName, DateOfBirth, Phone, Street, PostalCode) VALUES (''90000000001'', N''Test'', N''Test'', DATEADD(YEAR, -17, GETDATE()), ''+905000000000'', N''Test'', ''35210'');';
EXEC #Test 4, 'Second primary holder', 'Rejected',
    N'UPDATE AccountHolder SET HolderRole = ''Primary'' WHERE CustomerID = 2 AND AccountID = 1;';
EXEC #Test 4, 'Account left without a primary holder', 'Rejected',
    N'DELETE FROM AccountHolder WHERE AccountID = 4;';
EXEC #Test 4, 'Open an account with its holder', 'Accepted',
    N'EXEC usp_OpenAccount 3, ''TR990006100000000000099999'', ''TRY'', 1, 1; IF NOT EXISTS (SELECT 1 FROM Account a JOIN AccountHolder h ON h.AccountID = a.AccountID WHERE a.IBAN = ''TR990006100000000000099999'' AND h.CustomerID = 3 AND h.HolderRole = ''Primary'') THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 5, 'Negative balance', 'Rejected',
    N'UPDATE Account SET Balance = -1 WHERE AccountID = 1;';
EXEC #Test 6, 'Deposit to a frozen account', 'Rejected',
    N'EXEC usp_AddTransaction ''Deposit'', 100, ''ATM'', NULL, 4;';
EXEC #Test 7, 'Close an account that has money', 'Rejected',
    N'EXEC usp_UpdateAccountStatus 1, ''Closed'';';
EXEC #Test 7, 'Delete an account', 'Rejected',
    N'DELETE FROM Account WHERE AccountID = 1;';
EXEC #Test 7, 'Delete a customer with an open account', 'Rejected',
    N'EXEC usp_DeleteCustomer 1;';
EXEC #Test 7, 'Delete a customer: only marked Inactive', 'Accepted',
    N'EXEC usp_DeleteCustomer 106; IF NOT EXISTS (SELECT 1 FROM Customer WHERE CustomerID = 106 AND CustomerStatus = ''Inactive'') THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 8, 'Transaction amount is zero', 'Rejected',
    N'EXEC usp_AddTransaction ''Deposit'', 0, ''ATM'', NULL, 1;';
EXEC #Test 8, 'Change a recorded transaction', 'Rejected',
    N'UPDATE BankTransaction SET Amount = 1 WHERE TransactionID = 1;';
EXEC #Test 8, 'Delete a recorded transaction', 'Rejected',
    N'DELETE FROM BankTransaction WHERE TransactionID = 1;';
EXEC #Test 9, 'Not enough money', 'Rejected',
    N'EXEC usp_AddTransaction ''Withdrawal'', 999999, ''ATM'', 1;';
EXEC #Test 9, 'Normal transfer changes both balances', 'Accepted',
    N'DECLARE @a DECIMAL(18,2) = (SELECT Balance FROM Account WHERE AccountID = 1), @b DECIMAL(18,2) = (SELECT Balance FROM Account WHERE AccountID = 3); EXEC usp_AddTransaction ''Transfer'', 100, ''Mobile'', 1, 3; IF NOT EXISTS (SELECT 1 FROM Account x JOIN Account y ON y.AccountID = 3 WHERE x.AccountID = 1 AND x.Balance = @a - 100 AND y.Balance = @b + 100) THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 10, 'Transfer to the same account', 'Rejected',
    N'EXEC usp_AddTransaction ''Transfer'', 10, ''Mobile'', 1, 1;';
EXEC #Test 10, 'Transfer from TRY to USD', 'Rejected',
    N'EXEC usp_AddTransaction ''Transfer'', 10, ''Mobile'', 1, 2;';
EXEC #Test 11, 'Branch transaction without employee', 'Rejected',
    N'EXEC usp_AddTransaction ''Deposit'', 10, ''Branch'', NULL, 1;';
EXEC #Test 12, 'Debit card on an account the customer does not hold', 'Rejected',
    N'INSERT INTO Card (CardNumber, CardType, ExpiryDate, CustomerID, LinkedAccountID) VALUES (''4543000099999999'', ''Debit'', ''20350101'', 3, 1);';
EXEC #Test 12, 'Debit card spends from another account', 'Rejected',
    N'INSERT INTO BankTransaction (TransactionType, Amount, Channel, DebitAccountID, CardID) VALUES (''CardPurchase'', 10, ''POS'', 3, 1);';
EXEC #Test 13, 'Purchase with a blocked card', 'Rejected',
    N'UPDATE Card SET CardStatus = ''Blocked'' WHERE CardID = 1; EXEC usp_AddTransaction ''CardPurchase'', 10, ''POS'', NULL, NULL, NULL, 1;';
EXEC #Test 13, 'Purchase with an expired card', 'Rejected',
    N'UPDATE Card SET ExpiryDate = DATEADD(DAY, -1, GETDATE()) WHERE CardID = 1; EXEC usp_AddTransaction ''CardPurchase'', 10, ''POS'', NULL, NULL, NULL, 1;';
EXEC #Test 13, 'Daily update marks an expired card', 'Accepted',
    N'UPDATE Card SET ExpiryDate = DATEADD(DAY, -1, GETDATE()) WHERE CardID = 1; EXEC usp_DailyUpdate; IF NOT EXISTS (SELECT 1 FROM Card WHERE CardID = 1 AND CardStatus = ''Expired'') THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 14, 'Daily card limit exceeded', 'Rejected',
    N'UPDATE Card SET DailyLimit = 1000 WHERE CardID = 1; EXEC usp_AddTransaction ''CardPurchase'', 600, ''POS'', NULL, NULL, NULL, 1; EXEC usp_AddTransaction ''CardPurchase'', 600, ''POS'', NULL, NULL, NULL, 1;';
EXEC #Test 14, 'Credit limit exceeded', 'Rejected',
    N'DECLARE @k INT = (SELECT MIN(CardID) FROM Card WHERE CardType = ''Credit''); UPDATE Card SET CreditLimit = 500 WHERE CardID = @k; EXEC usp_AddTransaction ''CardPurchase'', 600, ''POS'', NULL, NULL, NULL, @k;';
EXEC #Test 14, 'Credit card purchase increases the debt', 'Accepted',
    N'DECLARE @k INT = (SELECT MIN(CardID) FROM Card WHERE CardType = ''Credit''); EXEC usp_AddTransaction ''CardPurchase'', 600, ''POS'', NULL, NULL, NULL, @k; IF NOT EXISTS (SELECT 1 FROM Card WHERE CardID = @k AND CurrentDebt = 600) THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 15, 'Loan amount above the maximum of the type', 'Rejected',
    N'INSERT INTO Loan (PrincipalAmount, InterestRate, TermMonths, CustomerID, LoanTypeID, DisbursementAccountID) VALUES (600000, 48, 36, 3, 1, 3);';
EXEC #Test 15, 'Interest rate below the base rate', 'Rejected',
    N'INSERT INTO Loan (PrincipalAmount, InterestRate, TermMonths, CustomerID, LoanTypeID, DisbursementAccountID) VALUES (20000, 10, 36, 3, 1, 3);';
EXEC #Test 15, 'Loan term is zero', 'Rejected',
    N'INSERT INTO Loan (PrincipalAmount, InterestRate, TermMonths, CustomerID, LoanTypeID, DisbursementAccountID) VALUES (20000, 48, 0, 3, 1, 3);';
EXEC #Test 16, 'Loan approved by a teller', 'Rejected',
    N'DECLARE @l INT = (SELECT MIN(LoanID) FROM Loan WHERE LoanStatus = ''Applied''); UPDATE Loan SET LoanStatus = ''Approved'', DecisionDate = GETDATE(), DecidedByEmployeeID = 35 WHERE LoanID = @l;';
EXEC #Test 16, 'Loan approved by a loan officer', 'Accepted',
    N'DECLARE @l INT = (SELECT MIN(LoanID) FROM Loan WHERE LoanStatus = ''Applied''); UPDATE Loan SET LoanStatus = ''Approved'', DecisionDate = GETDATE(), DecidedByEmployeeID = 11 WHERE LoanID = @l; IF NOT EXISTS (SELECT 1 FROM Loan WHERE LoanID = @l AND LoanStatus = ''Approved'') THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 17, 'Schedule for a loan that is not approved', 'Rejected',
    N'INSERT INTO Installment (LoanID, InstallmentNo, DueDate, AmountDue) SELECT MIN(LoanID), 1, ''20350101'', 100 FROM Loan WHERE LoanStatus = ''Applied'';';
EXEC #Test 17, 'Loan from application to schedule', 'Accepted',
    N'INSERT INTO Loan (PrincipalAmount, InterestRate, TermMonths, CustomerID, LoanTypeID, DisbursementAccountID) VALUES (12000, 48, 12, 3, 1, 3); DECLARE @l INT = SCOPE_IDENTITY(); UPDATE Loan SET LoanStatus = ''Approved'', DecisionDate = GETDATE(), DecidedByEmployeeID = 11 WHERE LoanID = @l; INSERT INTO BankTransaction (TransactionType, Amount, Channel, CreditAccountID, ProcessedByEmployeeID) VALUES (''LoanDisbursement'', 12000, ''Branch'', 3, 11); UPDATE Loan SET LoanStatus = ''Active'', StartDate = GETDATE() WHERE LoanID = @l; INSERT INTO Installment (LoanID, InstallmentNo, DueDate, AmountDue) VALUES (@l, 1, DATEADD(MONTH, 1, GETDATE()), dbo.fn_MonthlyInstallment(12000, 48, 12)); IF NOT EXISTS (SELECT 1 FROM Installment WHERE LoanID = @l AND AmountDue > 1000) THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 18, 'Installments above 50% of the income', 'Rejected',
    N'INSERT INTO Loan (PrincipalAmount, InterestRate, TermMonths, CustomerID, LoanTypeID, DisbursementAccountID) VALUES (500000, 48, 36, 3, 1, 3);';
EXEC #Test 19, 'Daily update marks a late installment', 'Accepted',
    N'DECLARE @l INT = (SELECT MIN(LoanID) FROM Loan WHERE LoanStatus = ''Active''); DECLARE @n INT = (SELECT MIN(InstallmentNo) FROM Installment WHERE LoanID = @l AND InstallmentStatus <> ''Paid''); UPDATE Installment SET DueDate = DATEADD(DAY, -1, GETDATE()) WHERE LoanID = @l AND InstallmentNo = @n; EXEC usp_DailyUpdate; IF NOT EXISTS (SELECT 1 FROM Installment WHERE LoanID = @l AND InstallmentNo = @n AND InstallmentStatus = ''Overdue'') THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 19, 'Loan is closed after the last installment', 'Accepted',
    N'DECLARE @l INT = (SELECT MIN(LoanID) FROM Loan WHERE LoanStatus = ''Active''); DECLARE @n INT = (SELECT MIN(InstallmentNo) FROM Installment WHERE LoanID = @l AND InstallmentStatus <> ''Paid''); UPDATE Installment SET InstallmentStatus = ''Paid'' WHERE LoanID = @l AND InstallmentNo <> @n; INSERT INTO BankTransaction (TransactionType, Amount, Channel, DebitAccountID, SettledLoanID, SettledInstallmentNo) SELECT ''LoanRepayment'', n.AmountDue, ''Mobile'', l.DisbursementAccountID, n.LoanID, n.InstallmentNo FROM Installment n JOIN Loan l ON l.LoanID = n.LoanID WHERE n.LoanID = @l AND n.InstallmentNo = @n; IF NOT EXISTS (SELECT 1 FROM Loan WHERE LoanID = @l AND LoanStatus = ''Closed'') THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 19, 'Installment paid with a wrong amount', 'Rejected',
    N'DECLARE @l INT = (SELECT MIN(LoanID) FROM Loan WHERE LoanStatus = ''Active''); DECLARE @n INT = (SELECT MIN(InstallmentNo) FROM Installment WHERE LoanID = @l AND InstallmentStatus <> ''Paid''); INSERT INTO BankTransaction (TransactionType, Amount, Channel, DebitAccountID, SettledLoanID, SettledInstallmentNo) SELECT ''LoanRepayment'', 1, ''Mobile'', DisbursementAccountID, @l, @n FROM Loan WHERE LoanID = @l;';
EXEC #Test 20, 'Supervisor from another branch', 'Rejected',
    N'UPDATE Employee SET SupervisorID = 2 WHERE EmployeeID = 31;';
EXEC #Test 21, 'Customer change is in the audit log', 'Accepted',
    N'UPDATE Customer SET Phone = ''+905000009999'' WHERE CustomerID = 1; IF NOT EXISTS (SELECT 1 FROM AuditLog WHERE TableName = ''Customer'' AND ColumnName = ''Phone'' AND RecordID = 1 AND OldValue <> NewValue AND ChangedAt >= DATEADD(MINUTE, -1, GETDATE())) THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 21, 'Account change is in the audit log', 'Accepted',
    N'UPDATE Account SET AccountStatus = ''Frozen'' WHERE AccountID = 1; IF NOT EXISTS (SELECT 1 FROM AuditLog WHERE TableName = ''Account'' AND ColumnName = ''AccountStatus'' AND RecordID = 1 AND OldValue <> NewValue AND ChangedAt >= DATEADD(MINUTE, -1, GETDATE())) THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 21, 'Card change is in the audit log', 'Accepted',
    N'UPDATE Card SET CardStatus = ''Blocked'' WHERE CardID = 1; IF NOT EXISTS (SELECT 1 FROM AuditLog WHERE TableName = ''Card'' AND ColumnName = ''CardStatus'' AND RecordID = 1 AND OldValue <> NewValue AND ChangedAt >= DATEADD(MINUTE, -1, GETDATE())) THROW 59999, ''The result is wrong'', 1;';
EXEC #Test 21, 'Loan change is in the audit log', 'Accepted',
    N'UPDATE Loan SET LoanStatus = ''Defaulted'' WHERE LoanID = 4; IF NOT EXISTS (SELECT 1 FROM AuditLog WHERE TableName = ''Loan'' AND ColumnName = ''LoanStatus'' AND RecordID = 4 AND OldValue <> NewValue AND ChangedAt >= DATEADD(MINUTE, -1, GETDATE())) THROW 59999, ''The result is wrong'', 1;';
GO

SELECT * FROM #Result ORDER BY RuleNo;
SELECT SUM(CASE WHEN Result = 'OK' THEN 1 ELSE 0 END) AS Passed, COUNT(*) AS Total FROM #Result;
GO
