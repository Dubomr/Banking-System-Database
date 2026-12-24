USE BankingDB;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @Today DATE = GETDATE();

DROP TABLE IF EXISTS #Numbers;
SELECT TOP (500000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
INTO #Numbers
FROM sys.all_columns a CROSS JOIN sys.all_columns b;
CREATE UNIQUE CLUSTERED INDEX IX_n ON #Numbers(n);

DECLARE @FirstNames TABLE (id INT IDENTITY(0,1), Name NVARCHAR(50));
INSERT INTO @FirstNames (Name) VALUES
(N'Mehmet'),(N'Elif'),(N'Mustafa'),(N'Zeynep'),(N'Ahmet'),(N'Fatma'),(N'Can'),(N'Merve'),(N'Emre'),(N'Selin'),
(N'Burak'),(N'Esra'),(N'Murat'),(N'Büşra'),(N'Kerem'),(N'Gamze'),(N'Oğuz'),(N'Derya'),(N'Serkan'),(N'İrem'),
(N'Tolga'),(N'Pınar'),(N'Onur'),(N'Ceren'),(N'Barış'),(N'Sevgi'),(N'Volkan'),(N'Aslı'),(N'Hakan');

DECLARE @LastNames TABLE (id INT IDENTITY(0,1), Name NVARCHAR(50));
INSERT INTO @LastNames (Name) VALUES
(N'Yılmaz'),(N'Kaya'),(N'Demir'),(N'Çelik'),(N'Şahin'),(N'Yıldız'),(N'Aydın'),(N'Öztürk'),(N'Arslan'),(N'Doğan'),
(N'Kılıç'),(N'Aslan'),(N'Çetin'),(N'Kara'),(N'Koç'),(N'Kurt'),(N'Özdemir'),(N'Şimşek'),(N'Polat'),(N'Korkmaz'),
(N'Güneş'),(N'Aksoy'),(N'Erdoğan'),(N'Yavuz'),(N'Acar'),(N'Bulut'),(N'Taş'),(N'Keskin'),(N'Avcı'),(N'Tekin'),
(N'Güler'),(N'Bozkurt'),(N'Turan'),(N'Işık'),(N'Uçar'),(N'Sezer'),(N'Karaca');

INSERT INTO PostalArea (PostalCode, City) VALUES
('34394', N'İstanbul'),('34710', N'İstanbul'),('34330', N'İstanbul'),('35210', N'İzmir'),('35100', N'İzmir'),
('06420', N'Ankara'),('06510', N'Ankara'),('16010', N'Bursa'),('07100', N'Antalya'),('01120', N'Adana');

INSERT INTO Branch (BranchName, Street, PostalCode, Phone, OpeningDate) VALUES
(N'Maslak Branch',    N'Büyükdere Cd. No:4',   '34394', '+902120000001', '20100301'),
(N'Kadıköy Branch',   N'Bahariye Cd. No:12',   '34710', '+902160000002', '20110601'),
(N'Levent Branch',    N'Nispetiye Cd. No:30',  '34330', '+902120000003', '20120915'),
(N'Alsancak Branch',  N'Kıbrıs Şehitleri 55',  '35210', '+902320000004', '20100510'),
(N'Bornova Branch',   N'Kazım Dirik Mh. 12',   '35100', '+902320000005', '20140220'),
(N'Kızılay Branch',   N'Atatürk Blv. No:80',   '06420', '+903120000006', '20090112'),
(N'Çankaya Branch',   N'Tunalı Hilmi Cd. 21',  '06510', '+903120000007', '20151102'),
(N'Osmangazi Branch', N'Altıparmak Cd. No:9',  '16010', '+902240000008', '20160418'),
(N'Muratpaşa Branch', N'Işıklar Cd. No:17',    '07100', '+902420000009', '20170707'),
(N'Seyhan Branch',    N'Ziyapaşa Blv. No:3',   '01120', '+903220000010', '20181022');

INSERT INTO Employee (FirstName, LastName, Position, HireDate, Salary, Email, BranchID, SupervisorID)
SELECT f.Name, l.Name,
       CASE WHEN n <= 10 THEN 'Branch Manager'
            WHEN n % 40 BETWEEN 11 AND 20 THEN 'Loan Officer'
            WHEN n % 40 BETWEEN 21 AND 30 THEN 'Customer Advisor'
            ELSE 'Teller' END,
       DATEADD(DAY, n * 23, '20180101'),
       CASE WHEN n <= 10 THEN 120000 ELSE 45000 + n * 250 END,
       CONCAT('employee', n, '@example.com'),
       (n - 1) % 10 + 1,
       CASE WHEN n <= 10 THEN NULL ELSE (n - 1) % 10 + 1 END
FROM #Numbers
JOIN @FirstNames f ON f.id = n % 29
JOIN @LastNames  l ON l.id = n % 37
WHERE n <= 80
ORDER BY n;

INSERT INTO AccountType (TypeName, InterestRate, MonthlyFee, Description) VALUES
(N'Checking',      0.00, 25.00, N'Everyday account'),
(N'Savings',      35.00,  0.00, N'Savings account with interest'),
(N'Time Deposit', 45.00,  0.00, N'Fixed-term deposit');

INSERT INTO LoanType (TypeName, BaseInterestRate, MaxAmount, MaxTermMonths) VALUES
(N'Personal',  48.00,   500000,  36),
(N'Vehicle',   42.00,  1500000,  48),
(N'Mortgage',  36.00, 10000000, 120),
(N'Education', 30.00,   300000,  60);

INSERT INTO Customer (NationalID, FirstName, LastName, DateOfBirth, Phone, Email, Street, PostalCode, MonthlyIncome, RegistrationDate) VALUES
('10000000146', N'Ayşe',  N'Yılmaz', '19950412', '+905000002233', 'ayse@example.com',  N'Atatürk Cd. No:5', '35210', 65000, '20240110'),
('10000000292', N'Ali',   N'Yılmaz', '19931102', '+905000002244', 'ali@example.com',   N'Atatürk Cd. No:5', '35210', 80000, '20240110'),
('10000000438', N'Deniz', N'Koç',    '20000730', '+905000002255', 'deniz@example.com', N'Bağdat Cd. No:101','34710', 50000, '20240214');

INSERT INTO Customer (NationalID, FirstName, LastName, DateOfBirth, Phone, Email, Street, PostalCode, MonthlyIncome, RegistrationDate)
SELECT CAST(20000000000 + CAST(n AS BIGINT) * 7919 AS CHAR(11)),
       f.Name, l.Name,
       DATEADD(DAY, (n * 37) % 14000, '19650101'),
       CONCAT('+90500', RIGHT(CONCAT('0000000', n), 7)),
       CONCAT('customer', n, '@example.com'),
       CONCAT(N'Cumhuriyet Cd. No:', n % 150 + 1),
       p.PostalCode,
       30000 + (n % 90) * 1000,
       DATEADD(DAY, n % 300, '20240101')
FROM #Numbers
JOIN @FirstNames f ON f.id = n % 29
JOIN @LastNames  l ON l.id = n % 37
JOIN (SELECT PostalCode, ROW_NUMBER() OVER (ORDER BY PostalCode) - 1 AS id FROM PostalArea) p ON p.id = n % 10
WHERE n BETWEEN 4 AND 10000
ORDER BY n;

INSERT INTO Account (IBAN, Currency, OpenDate, AccountTypeID, BranchID)
SELECT CONCAT('TR', RIGHT(CONCAT('00', n % 90 + 10), 2), '00061', RIGHT(CONCAT(REPLICATE('0', 17), n), 17)),
       CASE WHEN n = 2 OR (n > 4 AND n % 10 = 0) THEN 'USD' WHEN n > 4 AND n % 10 = 5 THEN 'EUR' ELSE 'TRY' END,
       DATEADD(DAY, n % 300, '20240215'),
       CASE WHEN n IN (1, 3) THEN 1 WHEN n IN (2, 4) THEN 2 ELSE n % 3 + 1 END,
       CASE WHEN n = 1 THEN 4 WHEN n = 2 THEN 4 WHEN n = 3 THEN 2 WHEN n = 4 THEN 4 ELSE (n * 3 + n / 10) % 10 + 1 END
FROM #Numbers
WHERE n <= 10000
ORDER BY n;

INSERT INTO AccountHolder (CustomerID, AccountID, HolderRole, SinceDate)
SELECT CASE a.AccountID WHEN 1 THEN 1 WHEN 2 THEN 1 WHEN 3 THEN 3 WHEN 4 THEN 2 ELSE a.AccountID END,
       a.AccountID, 'Primary', a.OpenDate
FROM Account a;
INSERT INTO AccountHolder (CustomerID, AccountID, HolderRole, SinceDate)
SELECT 2, 1, 'Joint', '20240216'
UNION ALL SELECT 4, 5, 'Joint', '20240220'
UNION ALL SELECT a.AccountID + 1, a.AccountID, 'Joint', a.OpenDate
          FROM Account a WHERE a.AccountID > 10 AND a.AccountID % 20 = 1;

INSERT INTO Card (CardNumber, CardType, IssueDate, ExpiryDate, DailyLimit, CustomerID, LinkedAccountID)
SELECT CONCAT('4543', RIGHT(CONCAT(REPLICATE('0', 12), h.AccountID), 12)), 'Debit',
       h.SinceDate, DATEADD(DAY, 1 + (h.AccountID * 7) % 1000, @Today),
       5000 + (h.AccountID % 4) * 5000, h.CustomerID, h.AccountID
FROM AccountHolder h
WHERE h.HolderRole = 'Primary' AND h.AccountID % 5 <> 4
ORDER BY h.AccountID;

INSERT INTO Card (CardNumber, CardType, IssueDate, ExpiryDate, DailyLimit, CreditLimit, CurrentDebt, CustomerID)
SELECT CONCAT('5412', RIGHT(CONCAT(REPLICATE('0', 12), CustomerID), 12)), 'Credit',
       RegistrationDate, DATEADD(DAY, 1 + (CustomerID * 11) % 1000, @Today),
       15000, 50000, 0, CustomerID
FROM Customer
WHERE CustomerID % 4 = 1
ORDER BY CustomerID;

INSERT INTO BankTransaction (TransactionType, Amount, TransactionDate, Channel, Description, CreditAccountID, ProcessedByEmployeeID)
SELECT 'Deposit',
       CASE AccountID WHEN 1 THEN 10000 WHEN 2 THEN 3000 WHEN 3 THEN 5000 WHEN 4 THEN 2000
                      ELSE 60000 + (AccountID % 50) * 1000 END,
       DATEADD(HOUR, 10, CAST(OpenDate AS DATETIME)), 'Branch', N'Opening deposit', AccountID, 30 + BranchID
FROM Account
ORDER BY OpenDate, AccountID;

INSERT INTO BankTransaction (TransactionType, Amount, TransactionDate, Channel, DebitAccountID, CreditAccountID, CardID, ProcessedByEmployeeID)
SELECT t.TransactionType, t.Amount, t.TransactionDate, t.Channel,
       CASE WHEN t.TransactionType <> 'Deposit' THEN t.AccountID END,
       CASE WHEN t.TransactionType = 'Deposit'  THEN t.AccountID
            WHEN t.TransactionType = 'Transfer' THEN CASE WHEN t.AccountID + 10 > 10000 THEN t.AccountID - 9990 + 10 ELSE t.AccountID + 10 END END,
       CASE WHEN t.TransactionType = 'CardPurchase' THEN c.CardID END,
       CASE WHEN t.Channel = 'Branch' THEN 30 + a.BranchID END
FROM (
    SELECT n, k.AccountID,
           CASE WHEN n % 10 IN (0, 1, 2) THEN 'Deposit'
                WHEN n % 10 IN (3, 4)    THEN 'Withdrawal'
                WHEN n % 10 IN (5, 6)    THEN 'Transfer'
                WHEN k.AccountID % 5 = 4 THEN 'Withdrawal'
                ELSE 'CardPurchase' END AS TransactionType,
           50 + (n * 13) % 950 AS Amount,
           DATEADD(SECOND, n * 125, '20250101') AS TransactionDate,
           CASE WHEN n % 10 = 0 THEN 'Branch'
                WHEN n % 10 IN (1, 2, 3, 4) THEN 'ATM'
                WHEN n % 10 IN (5, 6) THEN CASE WHEN n % 3 = 0 THEN 'Online' ELSE 'Mobile' END
                WHEN k.AccountID % 5 = 4 THEN 'ATM'
                WHEN n % 10 = 7 THEN 'Online' ELSE 'POS' END AS Channel
    FROM #Numbers
    CROSS APPLY (SELECT CAST((CAST(n AS BIGINT) * 7907) % 9996 + 5 AS INT) AS AccountID) k
    WHERE n <= 480000
) t
JOIN Account a ON a.AccountID = t.AccountID
LEFT JOIN Card c ON c.LinkedAccountID = t.AccountID
ORDER BY t.n;

INSERT INTO Loan (PrincipalAmount, InterestRate, TermMonths, ApplicationDate, DecisionDate, StartDate, LoanStatus,
                  CustomerID, LoanTypeID, DisbursementAccountID, DecidedByEmployeeID)
SELECT x.Principal, lt.BaseInterestRate + x.k % 4, x.Term, x.AppDate,
       CASE WHEN x.LoanStatus <> 'Applied' THEN DATEADD(DAY, 2, x.AppDate) END,
       CASE WHEN x.LoanStatus IN ('Active', 'Closed') THEN DATEADD(DAY, 4, x.AppDate) END,
       x.LoanStatus, x.AccountID, lt.LoanTypeID, x.AccountID,
       CASE WHEN x.LoanStatus <> 'Applied' THEN 11 + x.k % 10 END
FROM (
    SELECT k, AccountID,
           10000 + (k % 19) * 5000 AS Principal,
           CASE WHEN k % 20 = 3 THEN 12 ELSE 12 * (k % 3 + 1) END AS Term,
           CASE WHEN k % 20 = 1 THEN 'Applied' WHEN k % 20 = 2 THEN 'Rejected'
                WHEN k % 20 = 3 THEN 'Closed'  ELSE 'Active' END AS LoanStatus,
           CASE WHEN k % 20 = 1 THEN DATEADD(DAY, -(k % 15), @Today)
                WHEN k % 20 = 3 THEN DATEADD(DAY, -(390 + k % 60), @Today)
                ELSE DATEADD(DAY, -(10 + (k * 7) % 320), @Today) END AS AppDate
    FROM (SELECT AccountID, ROW_NUMBER() OVER (ORDER BY AccountID) AS k
          FROM Account WHERE Currency = 'TRY' AND AccountID > 5 AND AccountID % 4 = 2 AND AccountID % 100 <> 6) a
    WHERE k <= 2000
) x
JOIN LoanType lt ON lt.LoanTypeID = x.k % 4 + 1
ORDER BY x.k;

INSERT INTO Installment (LoanID, InstallmentNo, DueDate, AmountDue, InstallmentStatus)
SELECT l.LoanID, m.n, DATEADD(MONTH, m.n, l.StartDate),
       ROUND(l.PrincipalAmount * r.Rate / (1 - POWER(1 + r.Rate, -l.TermMonths)), 2),
       CASE WHEN DATEADD(MONTH, m.n, l.StartDate) >= @Today THEN 'Pending'
            WHEN l.LoanStatus = 'Active' AND l.LoanID % 15 = 0
                 AND DATEADD(MONTH, m.n, l.StartDate) >= DATEADD(DAY, -45, @Today) THEN 'Overdue'
            ELSE 'Paid' END
FROM Loan l
JOIN #Numbers m ON m.n <= l.TermMonths
CROSS APPLY (SELECT CAST(l.InterestRate AS FLOAT) / 1200 AS Rate) r
WHERE l.LoanStatus IN ('Active', 'Closed');

INSERT INTO BankTransaction (TransactionType, Amount, TransactionDate, Channel, Description, CreditAccountID, ProcessedByEmployeeID)
SELECT 'LoanDisbursement', PrincipalAmount, DATEADD(HOUR, 11, CAST(StartDate AS DATETIME)), 'Branch',
       CONCAT(N'Loan ', LoanID), DisbursementAccountID, DecidedByEmployeeID
FROM Loan
WHERE LoanStatus IN ('Active', 'Closed')
ORDER BY StartDate;

INSERT INTO BankTransaction (TransactionType, Amount, TransactionDate, Channel, DebitAccountID, SettledLoanID, SettledInstallmentNo)
SELECT 'LoanRepayment', i.AmountDue, DATEADD(HOUR, 9, CAST(i.DueDate AS DATETIME)), 'Mobile',
       l.DisbursementAccountID, i.LoanID, i.InstallmentNo
FROM Installment i
JOIN Loan l ON l.LoanID = i.LoanID
WHERE i.InstallmentStatus = 'Paid'
ORDER BY i.DueDate;

UPDATE a
SET Balance = ISNULL(c.Total, 0) - ISNULL(d.Total, 0)
FROM Account a
LEFT JOIN (SELECT CreditAccountID, SUM(Amount) AS Total FROM BankTransaction GROUP BY CreditAccountID) c ON c.CreditAccountID = a.AccountID
LEFT JOIN (SELECT DebitAccountID,  SUM(Amount) AS Total FROM BankTransaction GROUP BY DebitAccountID)  d ON d.DebitAccountID  = a.AccountID;

INSERT INTO BankTransaction (TransactionType, Amount, TransactionDate, Channel, Description, DebitAccountID, ProcessedByEmployeeID)
SELECT 'Withdrawal', Balance, '2026-12-01T15:00:00', 'Branch', N'Account closing', AccountID, 30 + BranchID
FROM Account WHERE AccountID % 100 = 6 AND AccountID > 6;

UPDATE Account SET Balance = 0, AccountStatus = 'Closed', CloseDate = '20261201' WHERE AccountID % 100 = 6 AND AccountID > 6;
UPDATE Card    SET CardStatus = 'Cancelled' WHERE LinkedAccountID IN (SELECT AccountID FROM Account WHERE AccountStatus = 'Closed');
UPDATE Account SET AccountStatus = 'Frozen' WHERE AccountID = 4 OR AccountID % 100 = 57;

UPDATE STATISTICS BankTransaction;
UPDATE STATISTICS Installment;

SELECT 'Branch' AS TableName, COUNT(*) AS [Rows] FROM Branch      UNION ALL
SELECT 'Employee',        COUNT(*) FROM Employee        UNION ALL
SELECT 'Customer',        COUNT(*) FROM Customer        UNION ALL
SELECT 'Account',         COUNT(*) FROM Account         UNION ALL
SELECT 'AccountHolder',   COUNT(*) FROM AccountHolder   UNION ALL
SELECT 'Card',            COUNT(*) FROM Card            UNION ALL
SELECT 'Loan',            COUNT(*) FROM Loan            UNION ALL
SELECT 'Installment',     COUNT(*) FROM Installment     UNION ALL
SELECT 'BankTransaction', COUNT(*) FROM BankTransaction;
GO
