IF DB_ID('BankingDB') IS NULL
    CREATE DATABASE BankingDB;
GO

USE BankingDB;
GO

DROP TABLE IF EXISTS AuditLog, BankTransaction, Installment, Loan, LoanType, Card,
                     AccountHolder, Account, AccountType, Customer, Employee,
                     Branch, PostalArea;
GO

CREATE TABLE PostalArea (
    PostalCode  CHAR(5)       NOT NULL,
    City        NVARCHAR(50)  NOT NULL,
    CONSTRAINT PK_PostalArea PRIMARY KEY (PostalCode),
    CONSTRAINT CK_PostalArea_Code CHECK (PostalCode LIKE '[0-9][0-9][0-9][0-9][0-9]')
);

CREATE TABLE Branch (
    BranchID     INT IDENTITY(1,1) NOT NULL,
    BranchName   NVARCHAR(60)  NOT NULL,
    Street       NVARCHAR(100) NOT NULL,
    PostalCode   CHAR(5)       NOT NULL,
    Phone        VARCHAR(15)   NOT NULL,
    OpeningDate  DATE          NOT NULL,
    CONSTRAINT PK_Branch PRIMARY KEY (BranchID),
    CONSTRAINT UQ_Branch_Name UNIQUE (BranchName),
    CONSTRAINT FK_Branch_PostalArea FOREIGN KEY (PostalCode) REFERENCES PostalArea(PostalCode)
);

CREATE TABLE Employee (
    EmployeeID    INT IDENTITY(1,1) NOT NULL,
    FirstName     NVARCHAR(50)  NOT NULL,
    LastName      NVARCHAR(50)  NOT NULL,
    Position      VARCHAR(30)   NOT NULL,
    HireDate      DATE          NOT NULL,
    Salary        DECIMAL(10,2) NOT NULL,
    Email         VARCHAR(100)  NOT NULL,
    Phone         VARCHAR(15)   NULL,
    BranchID      INT           NOT NULL,
    SupervisorID  INT           NULL,
    IsDeleted     BIT           NOT NULL CONSTRAINT DF_Employee_IsDeleted DEFAULT 0,
    CONSTRAINT PK_Employee PRIMARY KEY (EmployeeID),
    CONSTRAINT UQ_Employee_Email UNIQUE (Email),
    CONSTRAINT UQ_Employee_Branch UNIQUE (EmployeeID, BranchID),
    CONSTRAINT FK_Employee_Branch FOREIGN KEY (BranchID) REFERENCES Branch(BranchID),
    CONSTRAINT FK_Employee_Supervisor FOREIGN KEY (SupervisorID, BranchID) REFERENCES Employee(EmployeeID, BranchID),
    CONSTRAINT CK_Employee_Position CHECK (Position IN ('Teller', 'Customer Advisor', 'Loan Officer', 'Branch Manager')),
    CONSTRAINT CK_Employee_Salary CHECK (Salary > 0),
    CONSTRAINT CK_Employee_Supervisor CHECK (SupervisorID <> EmployeeID)
);

CREATE TABLE Customer (
    CustomerID        INT IDENTITY(1,1) NOT NULL,
    NationalID        CHAR(11)      NOT NULL,
    FirstName         NVARCHAR(50)  NOT NULL,
    LastName          NVARCHAR(50)  NOT NULL,
    DateOfBirth       DATE          NOT NULL,
    Phone             VARCHAR(15)   NOT NULL,
    Email             VARCHAR(100)  NULL,
    Street            NVARCHAR(100) NOT NULL,
    PostalCode        CHAR(5)       NOT NULL,
    MonthlyIncome     DECIMAL(18,2) NULL,
    RegistrationDate  DATE          NOT NULL DEFAULT GETDATE(),
    CustomerStatus    VARCHAR(10)   NOT NULL DEFAULT 'Active',
    CONSTRAINT PK_Customer PRIMARY KEY (CustomerID),
    CONSTRAINT UQ_Customer_NationalID UNIQUE (NationalID),
    CONSTRAINT FK_Customer_PostalArea FOREIGN KEY (PostalCode) REFERENCES PostalArea(PostalCode),
    CONSTRAINT CK_Customer_NationalID CHECK (NationalID LIKE '[1-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'),
    CONSTRAINT CK_Customer_Age CHECK (DateOfBirth <= DATEADD(YEAR, -18, RegistrationDate)),
    CONSTRAINT CK_Customer_Income CHECK (MonthlyIncome >= 0),
    CONSTRAINT CK_Customer_Status CHECK (CustomerStatus IN ('Active', 'Inactive'))
);

CREATE TABLE AccountType (
    AccountTypeID  INT IDENTITY(1,1) NOT NULL,
    TypeName       NVARCHAR(30)  NOT NULL,
    InterestRate   DECIMAL(5,2)  NOT NULL DEFAULT 0,
    MonthlyFee     DECIMAL(10,2) NOT NULL DEFAULT 0,
    Description    NVARCHAR(200) NULL,
    CONSTRAINT PK_AccountType PRIMARY KEY (AccountTypeID),
    CONSTRAINT UQ_AccountType_Name UNIQUE (TypeName),
    CONSTRAINT CK_AccountType_Rate CHECK (InterestRate BETWEEN 0 AND 100),
    CONSTRAINT CK_AccountType_Fee CHECK (MonthlyFee >= 0)
);

CREATE TABLE Account (
    AccountID      INT IDENTITY(1,1) NOT NULL,
    IBAN           CHAR(26)      NOT NULL,
    Currency       CHAR(3)       NOT NULL DEFAULT 'TRY',
    Balance        DECIMAL(18,2) NOT NULL DEFAULT 0,
    OpenDate       DATE          NOT NULL DEFAULT GETDATE(),
    CloseDate      DATE          NULL,
    AccountStatus  VARCHAR(10)   NOT NULL DEFAULT 'Active',
    AccountTypeID  INT           NOT NULL,
    BranchID       INT           NOT NULL,
    CONSTRAINT PK_Account PRIMARY KEY (AccountID),
    CONSTRAINT UQ_Account_IBAN UNIQUE (IBAN),
    CONSTRAINT FK_Account_AccountType FOREIGN KEY (AccountTypeID) REFERENCES AccountType(AccountTypeID),
    CONSTRAINT FK_Account_Branch FOREIGN KEY (BranchID) REFERENCES Branch(BranchID),
    CONSTRAINT CK_Account_IBAN CHECK (IBAN LIKE 'TR%' AND LEN(IBAN) = 26),
    CONSTRAINT CK_Account_Currency CHECK (Currency IN ('TRY', 'USD', 'EUR')),
    CONSTRAINT CK_Account_Balance CHECK (Balance >= 0),
    CONSTRAINT CK_Account_Status CHECK (AccountStatus IN ('Active', 'Frozen', 'Closed')),
    CONSTRAINT CK_Account_Close CHECK ((AccountStatus = 'Closed' AND CloseDate IS NOT NULL AND Balance = 0)
                                    OR (AccountStatus <> 'Closed' AND CloseDate IS NULL))
);

CREATE TABLE AccountHolder (
    CustomerID  INT          NOT NULL,
    AccountID   INT          NOT NULL,
    HolderRole  VARCHAR(10)  NOT NULL DEFAULT 'Primary',
    SinceDate   DATE         NOT NULL DEFAULT GETDATE(),
    CONSTRAINT PK_AccountHolder PRIMARY KEY (CustomerID, AccountID),
    CONSTRAINT FK_AccountHolder_Customer FOREIGN KEY (CustomerID) REFERENCES Customer(CustomerID),
    CONSTRAINT FK_AccountHolder_Account FOREIGN KEY (AccountID) REFERENCES Account(AccountID),
    CONSTRAINT CK_AccountHolder_Role CHECK (HolderRole IN ('Primary', 'Joint'))
);

CREATE UNIQUE INDEX UX_AccountHolder_Primary ON AccountHolder(AccountID) WHERE HolderRole = 'Primary';

CREATE TABLE Card (
    CardID           INT IDENTITY(1,1) NOT NULL,
    CardNumber       CHAR(16)      NOT NULL,
    CardType         VARCHAR(6)    NOT NULL,
    IssueDate        DATE          NOT NULL DEFAULT GETDATE(),
    ExpiryDate       DATE          NOT NULL,
    CardStatus       VARCHAR(10)   NOT NULL DEFAULT 'Active',
    DailyLimit       DECIMAL(18,2) NOT NULL DEFAULT 10000,
    CreditLimit      DECIMAL(18,2) NULL,
    CurrentDebt      DECIMAL(18,2) NULL,
    CustomerID       INT           NOT NULL,
    LinkedAccountID  INT           NULL,
    CONSTRAINT PK_Card PRIMARY KEY (CardID),
    CONSTRAINT UQ_Card_Number UNIQUE (CardNumber),
    CONSTRAINT FK_Card_Customer FOREIGN KEY (CustomerID) REFERENCES Customer(CustomerID),
    CONSTRAINT FK_Card_Account FOREIGN KEY (LinkedAccountID) REFERENCES Account(AccountID),
    CONSTRAINT FK_Card_Holder FOREIGN KEY (CustomerID, LinkedAccountID) REFERENCES AccountHolder(CustomerID, AccountID),
    CONSTRAINT CK_Card_Number CHECK (LEN(CardNumber) = 16 AND CardNumber NOT LIKE '%[^0-9]%'),
    CONSTRAINT CK_Card_Type CHECK (CardType IN ('Debit', 'Credit')),
    CONSTRAINT CK_Card_Status CHECK (CardStatus IN ('Active', 'Blocked', 'Expired', 'Cancelled')),
    CONSTRAINT CK_Card_Dates CHECK (ExpiryDate > IssueDate),
    CONSTRAINT CK_Card_DailyLimit CHECK (DailyLimit > 0),
    CONSTRAINT CK_Card_Kind CHECK (
        (CardType = 'Debit' AND LinkedAccountID IS NOT NULL AND CreditLimit IS NULL AND CurrentDebt IS NULL)
     OR (CardType = 'Credit' AND LinkedAccountID IS NULL AND CreditLimit > 0 AND CurrentDebt BETWEEN 0 AND CreditLimit))
);

CREATE TABLE LoanType (
    LoanTypeID        INT IDENTITY(1,1) NOT NULL,
    TypeName          NVARCHAR(30)  NOT NULL,
    BaseInterestRate  DECIMAL(5,2)  NOT NULL,
    MaxAmount         DECIMAL(18,2) NOT NULL,
    MaxTermMonths     SMALLINT      NOT NULL,
    CONSTRAINT PK_LoanType PRIMARY KEY (LoanTypeID),
    CONSTRAINT UQ_LoanType_Name UNIQUE (TypeName),
    CONSTRAINT CK_LoanType_Values CHECK (BaseInterestRate > 0 AND MaxAmount > 0 AND MaxTermMonths > 0)
);

CREATE TABLE Loan (
    LoanID                 INT IDENTITY(1,1) NOT NULL,
    PrincipalAmount        DECIMAL(18,2) NOT NULL,
    InterestRate           DECIMAL(5,2)  NOT NULL,
    TermMonths             SMALLINT      NOT NULL,
    ApplicationDate        DATE          NOT NULL DEFAULT GETDATE(),
    DecisionDate           DATE          NULL,
    StartDate              DATE          NULL,
    LoanStatus             VARCHAR(10)   NOT NULL DEFAULT 'Applied',
    CustomerID             INT           NOT NULL,
    LoanTypeID             INT           NOT NULL,
    DisbursementAccountID  INT           NOT NULL,
    DecidedByEmployeeID    INT           NULL,
    CONSTRAINT PK_Loan PRIMARY KEY (LoanID),
    CONSTRAINT FK_Loan_Customer FOREIGN KEY (CustomerID) REFERENCES Customer(CustomerID),
    CONSTRAINT FK_Loan_LoanType FOREIGN KEY (LoanTypeID) REFERENCES LoanType(LoanTypeID),
    CONSTRAINT FK_Loan_Account FOREIGN KEY (DisbursementAccountID) REFERENCES Account(AccountID),
    CONSTRAINT FK_Loan_Holder FOREIGN KEY (CustomerID, DisbursementAccountID) REFERENCES AccountHolder(CustomerID, AccountID),
    CONSTRAINT FK_Loan_Employee FOREIGN KEY (DecidedByEmployeeID) REFERENCES Employee(EmployeeID),
    CONSTRAINT CK_Loan_Values CHECK (PrincipalAmount > 0 AND InterestRate > 0 AND TermMonths > 0),
    CONSTRAINT CK_Loan_Status CHECK (LoanStatus IN ('Applied', 'Approved', 'Rejected', 'Active', 'Closed', 'Defaulted')),
    CONSTRAINT CK_Loan_Decision CHECK ((LoanStatus = 'Applied' AND DecidedByEmployeeID IS NULL AND DecisionDate IS NULL)
                                    OR (LoanStatus <> 'Applied' AND DecidedByEmployeeID IS NOT NULL AND DecisionDate IS NOT NULL))
);

CREATE TABLE Installment (
    LoanID             INT           NOT NULL,
    InstallmentNo      SMALLINT      NOT NULL,
    DueDate            DATE          NOT NULL,
    AmountDue          DECIMAL(18,2) NOT NULL,
    InstallmentStatus  VARCHAR(10)   NOT NULL DEFAULT 'Pending',
    CONSTRAINT PK_Installment PRIMARY KEY (LoanID, InstallmentNo),
    CONSTRAINT FK_Installment_Loan FOREIGN KEY (LoanID) REFERENCES Loan(LoanID),
    CONSTRAINT CK_Installment_Values CHECK (InstallmentNo > 0 AND AmountDue > 0),
    CONSTRAINT CK_Installment_Status CHECK (InstallmentStatus IN ('Pending', 'Paid', 'Overdue'))
);

CREATE TABLE BankTransaction (
    TransactionID          BIGINT IDENTITY(1,1) NOT NULL,
    TransactionType        VARCHAR(20)   NOT NULL,
    Amount                 DECIMAL(18,2) NOT NULL,
    TransactionDate        DATETIME      NOT NULL DEFAULT GETDATE(),
    Channel                VARCHAR(10)   NOT NULL,
    Description            NVARCHAR(200) NULL,
    DebitAccountID         INT           NULL,
    CreditAccountID        INT           NULL,
    CardID                 INT           NULL,
    ProcessedByEmployeeID  INT           NULL,
    SettledLoanID          INT           NULL,
    SettledInstallmentNo   SMALLINT      NULL,
    CONSTRAINT PK_BankTransaction PRIMARY KEY (TransactionID),
    CONSTRAINT FK_Transaction_Debit FOREIGN KEY (DebitAccountID) REFERENCES Account(AccountID),
    CONSTRAINT FK_Transaction_Credit FOREIGN KEY (CreditAccountID) REFERENCES Account(AccountID),
    CONSTRAINT FK_Transaction_Card FOREIGN KEY (CardID) REFERENCES Card(CardID),
    CONSTRAINT FK_Transaction_Employee FOREIGN KEY (ProcessedByEmployeeID) REFERENCES Employee(EmployeeID),
    CONSTRAINT FK_Transaction_Installment FOREIGN KEY (SettledLoanID, SettledInstallmentNo) REFERENCES Installment(LoanID, InstallmentNo),
    CONSTRAINT CK_Transaction_Type CHECK (TransactionType IN ('Deposit', 'Withdrawal', 'Transfer', 'CardPurchase',
                                                             'CardPayment', 'LoanDisbursement', 'LoanRepayment', 'Fee')),
    CONSTRAINT CK_Transaction_Amount CHECK (Amount > 0),
    CONSTRAINT CK_Transaction_Channel CHECK (Channel IN ('Branch', 'ATM', 'Online', 'Mobile', 'POS')),
    CONSTRAINT CK_Transaction_Accounts CHECK (DebitAccountID <> CreditAccountID),
    CONSTRAINT CK_Transaction_Source CHECK (DebitAccountID IS NOT NULL OR CreditAccountID IS NOT NULL OR CardID IS NOT NULL),
    CONSTRAINT CK_Transaction_Employee CHECK (Channel <> 'Branch' OR ProcessedByEmployeeID IS NOT NULL)
);

CREATE UNIQUE INDEX UX_Transaction_Installment ON BankTransaction(SettledLoanID, SettledInstallmentNo)
    WHERE SettledLoanID IS NOT NULL;

CREATE TABLE AuditLog (
    AuditID     INT IDENTITY(1,1) NOT NULL,
    TableName   VARCHAR(30)   NOT NULL,
    RecordID    INT           NOT NULL,
    ColumnName  VARCHAR(30)   NOT NULL,
    OldValue    NVARCHAR(100) NULL,
    NewValue    NVARCHAR(100) NULL,
    ChangedBy   NVARCHAR(128) NOT NULL DEFAULT SUSER_SNAME(),
    ChangedAt   DATETIME      NOT NULL DEFAULT GETDATE(),
    CONSTRAINT PK_AuditLog PRIMARY KEY (AuditID)
);
GO
