USE BankingDB;
GO

IF DATABASE_PRINCIPAL_ID('Teller')          IS NULL CREATE ROLE Teller;
IF DATABASE_PRINCIPAL_ID('CustomerAdvisor') IS NULL CREATE ROLE CustomerAdvisor;
IF DATABASE_PRINCIPAL_ID('LoanOfficer')     IS NULL CREATE ROLE LoanOfficer;
IF DATABASE_PRINCIPAL_ID('BranchManager')   IS NULL CREATE ROLE BranchManager;
IF DATABASE_PRINCIPAL_ID('InternalAuditor') IS NULL CREATE ROLE InternalAuditor;
GO

GRANT SELECT, INSERT ON Customer         TO Teller;
GRANT SELECT ON PostalArea               TO Teller;
GRANT SELECT ON Branch                   TO Teller;
GRANT SELECT ON AccountType              TO Teller;
GRANT SELECT ON Account                  TO Teller;
GRANT SELECT ON AccountHolder            TO Teller;
GRANT SELECT ON BankTransaction          TO Teller;
GRANT SELECT ON vw_AccountDetails        TO Teller;
GRANT EXECUTE ON usp_OpenAccount         TO Teller;
GRANT EXECUTE ON usp_UpdateAccountStatus TO Teller;
GRANT EXECUTE ON usp_AddTransaction      TO Teller;

GRANT SELECT, UPDATE ON Customer                 TO CustomerAdvisor;
GRANT SELECT ON PostalArea                       TO CustomerAdvisor;
GRANT SELECT ON Account                          TO CustomerAdvisor;
GRANT SELECT, INSERT, DELETE ON AccountHolder    TO CustomerAdvisor;
GRANT SELECT, INSERT, UPDATE ON Card             TO CustomerAdvisor;
GRANT SELECT ON vw_AccountDetails                TO CustomerAdvisor;
GRANT EXECUTE ON usp_DeleteCustomer              TO CustomerAdvisor;

GRANT SELECT ON Customer                         TO LoanOfficer;
GRANT SELECT ON Account                          TO LoanOfficer;
GRANT SELECT ON AccountHolder                    TO LoanOfficer;
GRANT SELECT ON LoanType                         TO LoanOfficer;
GRANT SELECT, INSERT, UPDATE ON Loan             TO LoanOfficer;
GRANT SELECT, INSERT, UPDATE ON Installment      TO LoanOfficer;
GRANT SELECT, INSERT ON BankTransaction          TO LoanOfficer;

GRANT SELECT ON SCHEMA::dbo                      TO BranchManager;
GRANT UPDATE ON Loan                             TO BranchManager;
GRANT INSERT, UPDATE, DELETE ON Employee         TO BranchManager;
GRANT EXECUTE ON usp_UpdateAccountStatus         TO BranchManager;

GRANT SELECT ON Account                          TO InternalAuditor;
GRANT SELECT ON BankTransaction                  TO InternalAuditor;
GRANT SELECT ON AuditLog                         TO InternalAuditor;
GRANT SELECT ON vw_AccountDetails                TO InternalAuditor;
GO
