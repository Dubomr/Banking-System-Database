USE BankingDB;
GO

DROP INDEX IF EXISTS IX_Transaction_Debit_Date   ON BankTransaction;
DROP INDEX IF EXISTS IX_Transaction_Credit_Date  ON BankTransaction;
DROP INDEX IF EXISTS IX_Transaction_Card_Date   ON BankTransaction;
DROP INDEX IF EXISTS IX_Installment_Status_Due   ON Installment;
DROP INDEX IF EXISTS IX_Customer_Name            ON Customer;
GO

CREATE INDEX IX_Transaction_Debit_Date
ON BankTransaction (DebitAccountID, TransactionDate)
INCLUDE (TransactionType, Channel, Amount);

CREATE INDEX IX_Transaction_Credit_Date
ON BankTransaction (CreditAccountID, TransactionDate)
INCLUDE (TransactionType, Channel, Amount);

CREATE INDEX IX_Transaction_Card_Date
ON BankTransaction (CardID, TransactionDate)
INCLUDE (TransactionType, Amount);

CREATE INDEX IX_Installment_Status_Due
ON Installment (InstallmentStatus, DueDate)
INCLUDE (AmountDue);

CREATE INDEX IX_Customer_Name
ON Customer (LastName, FirstName)
INCLUDE (NationalID, Phone, CustomerStatus);
GO
