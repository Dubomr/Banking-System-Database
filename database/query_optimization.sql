USE BankingDB;
GO
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

PRINT 'Query 1: account statement';
DROP INDEX IF EXISTS IX_Transaction_Debit_Date ON BankTransaction;
DROP INDEX IF EXISTS IX_Transaction_Credit_Date ON BankTransaction;
GO
SELECT TransactionDate, TransactionType, Channel, 'Out' AS Direction, Amount
FROM BankTransaction
WHERE DebitAccountID = 1500 AND TransactionDate >= '20260101' AND TransactionDate < '20260701'
UNION ALL
SELECT TransactionDate, TransactionType, Channel, 'In', Amount
FROM BankTransaction
WHERE CreditAccountID = 1500 AND TransactionDate >= '20260101' AND TransactionDate < '20260701'
ORDER BY TransactionDate;
GO

CREATE INDEX IX_Transaction_Debit_Date
ON BankTransaction (DebitAccountID, TransactionDate)
INCLUDE (TransactionType, Channel, Amount);

CREATE INDEX IX_Transaction_Credit_Date
ON BankTransaction (CreditAccountID, TransactionDate)
INCLUDE (TransactionType, Channel, Amount);
GO
SELECT TransactionDate, TransactionType, Channel, 'Out' AS Direction, Amount
FROM BankTransaction
WHERE DebitAccountID = 1500 AND TransactionDate >= '20260101' AND TransactionDate < '20260701'
UNION ALL
SELECT TransactionDate, TransactionType, Channel, 'In', Amount
FROM BankTransaction
WHERE CreditAccountID = 1500 AND TransactionDate >= '20260101' AND TransactionDate < '20260701'
ORDER BY TransactionDate;
GO

PRINT 'Query 2: overdue installments';
DROP INDEX IF EXISTS IX_Installment_Status_Due ON Installment;
GO
SELECT i.LoanID, i.InstallmentNo, i.DueDate, i.AmountDue, c.FirstName, c.LastName, c.Phone
FROM Installment i
JOIN Loan l     ON l.LoanID = i.LoanID
JOIN Customer c ON c.CustomerID = l.CustomerID
WHERE i.InstallmentStatus = 'Overdue'
ORDER BY i.DueDate;
GO

CREATE INDEX IX_Installment_Status_Due
ON Installment (InstallmentStatus, DueDate)
INCLUDE (AmountDue);
GO
SELECT i.LoanID, i.InstallmentNo, i.DueDate, i.AmountDue, c.FirstName, c.LastName, c.Phone
FROM Installment i
JOIN Loan l     ON l.LoanID = i.LoanID
JOIN Customer c ON c.CustomerID = l.CustomerID
WHERE i.InstallmentStatus = 'Overdue'
ORDER BY i.DueDate;
GO

PRINT 'Query 3: search customers by last name';
DROP INDEX IF EXISTS IX_Customer_Name ON Customer;
GO
SELECT CustomerID, NationalID, FirstName, LastName, Phone, CustomerStatus
FROM Customer
WHERE LastName = N'Koç'
ORDER BY FirstName;
GO

CREATE INDEX IX_Customer_Name
ON Customer (LastName, FirstName)
INCLUDE (NationalID, Phone, CustomerStatus);
GO
SELECT CustomerID, NationalID, FirstName, LastName, Phone, CustomerStatus
FROM Customer
WHERE LastName = N'Koç'
ORDER BY FirstName;
GO

PRINT 'Query 4: daily spending of a card';
DROP INDEX IF EXISTS IX_Transaction_Card_Date ON BankTransaction;
GO
SELECT SUM(Amount) AS SpentToday
FROM BankTransaction
WHERE CardID = 950 AND TransactionType <> 'CardPayment'
  AND TransactionDate >= '20260516' AND TransactionDate < '20260517';
GO

CREATE INDEX IX_Transaction_Card_Date
ON BankTransaction (CardID, TransactionDate)
INCLUDE (TransactionType, Amount);
GO
SELECT SUM(Amount) AS SpentToday
FROM BankTransaction
WHERE CardID = 950 AND TransactionType <> 'CardPayment'
  AND TransactionDate >= '20260516' AND TransactionDate < '20260517';
GO

PRINT 'Column order';
CREATE INDEX IX_Test_Reversed
ON BankTransaction (TransactionDate, DebitAccountID)
INCLUDE (TransactionType, Channel, Amount);
GO
SELECT TransactionDate, TransactionType, Channel, Amount
FROM BankTransaction
WHERE DebitAccountID = 1500
  AND TransactionDate >= '20260101' AND TransactionDate < '20260701'
ORDER BY TransactionDate;
GO
SELECT TransactionDate, TransactionType, Channel, Amount
FROM BankTransaction WITH (INDEX(IX_Test_Reversed))
WHERE DebitAccountID = 1500
  AND TransactionDate >= '20260101' AND TransactionDate < '20260701'
ORDER BY TransactionDate;
GO
DROP INDEX IX_Test_Reversed ON BankTransaction;
GO

PRINT 'An index that does not help';
CREATE INDEX IX_Test_Channel ON BankTransaction (Channel);
GO
SELECT COUNT(DISTINCT CardID) AS CardsUsed FROM BankTransaction WHERE Channel = 'POS';
GO
SELECT COUNT(DISTINCT CardID) AS CardsUsed FROM BankTransaction WITH (INDEX(IX_Test_Channel)) WHERE Channel = 'POS';
GO
DROP INDEX IX_Test_Channel ON BankTransaction;
GO

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO
