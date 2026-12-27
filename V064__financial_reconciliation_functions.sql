CREATE OR REPLACE FUNCTION calculate_tenant_financial_totals(
p_tenant_id UUID
)
RETURNS TABLE (
debit_total NUMERIC(38,18),
credit_total NUMERIC(38,18),
entry_count BIGINT
)
LANGUAGE sql
STABLE
AS $$
SELECT
COALESCE(SUM(e.debit), 0),
COALESCE(SUM(e.credit), 0),
COUNT(*)
FROM journal_entries e
JOIN journals j
ON j.id = e.journal_id
WHERE e.tenant_id = p_tenant_id
AND j.tenant_id = p_tenant_id
AND j.status = 'POSTED';
$$;


CREATE OR REPLACE FUNCTION calculate_account_balance(
p_tenant_id UUID,
p_account_id UUID,
p_currency CHAR(3)
)
RETURNS NUMERIC(38,18)
LANGUAGE sql
STABLE
AS $$
SELECT
COALESCE(SUM(e.debit), 0)
-
COALESCE(SUM(e.credit), 0)
FROM journal_entries e
JOIN journals j
ON j.id = e.journal_id
WHERE e.tenant_id = p_tenant_id
AND e.account_id = p_account_id
AND e.currency = p_currency
AND j.status = 'POSTED';
$$;
