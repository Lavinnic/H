INSERT INTO accounting_accounts (
id,
tenant_id,
code,
name,
account_type,
normal_balance,
active
)
SELECT
gen_random_uuid(),
t.id,
seed.code,
seed.name,
seed.account_type,
seed.normal_balance,
TRUE
FROM organizations t
CROSS JOIN (
VALUES
('1000', 'Cash', 'ASSET', 'DEBIT'),
('1010', 'Payment Processor Receivable', 'ASSET', 'DEBIT'),
('2100', 'Customer Wallet Liability', 'LIABILITY', 'CREDIT'),
('2200', 'Deferred Revenue', 'LIABILITY', 'CREDIT'),
('2300', 'Refund Payable', 'LIABILITY', 'CREDIT'),
('4000', 'Revenue', 'REVENUE', 'CREDIT'),
('5100', 'Payment Processing Expense', 'EXPENSE', 'DEBIT'),
('5200', 'AI Provider Cost', 'EXPENSE', 'DEBIT')
) AS seed(
code,
name,
account_type,
normal_balance
)
WHERE NOT EXISTS (
SELECT 1
FROM accounting_accounts a
WHERE a.tenant_id = t.id
AND a.code = seed.code
);
