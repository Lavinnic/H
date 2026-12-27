CREATE OR REPLACE FUNCTION enforce_posted_journal_balance()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
debit_total NUMERIC(38,18);
credit_total NUMERIC(38,18);
BEGIN
SELECT
COALESCE(SUM(debit), 0),
COALESCE(SUM(credit), 0)
INTO
debit_total,
credit_total
FROM journal_entries
WHERE journal_id = NEW.id;

IF debit_total <> credit_total THEN
RAISE EXCEPTION
'Journal % is unbalanced: debit %, credit %',
NEW.id,
debit_total,
credit_total;
END IF;

RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_posted_journal_balance
ON journals;

CREATE CONSTRAINT TRIGGER trg_enforce_posted_journal_balance
AFTER INSERT OR UPDATE
ON journals
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
WHEN (NEW.status = 'POSTED')
EXECUTE FUNCTION enforce_posted_journal_balance();

CREATE OR REPLACE FUNCTION prevent_posted_journal_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
IF OLD.status = 'POSTED' THEN
RAISE EXCEPTION
'Posted journals are immutable';
END IF;

RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_posted_journal_mutation
ON journals;

CREATE TRIGGER trg_prevent_posted_journal_mutation
BEFORE UPDATE
ON journals
FOR EACH ROW
WHEN (OLD.status = 'POSTED')
EXECUTE FUNCTION prevent_posted_journal_mutation();

CREATE OR REPLACE FUNCTION prevent_journal_entry_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
journal_status VARCHAR(20);
BEGIN// ============================================================
// STAGE 34 — PART 1/3
// DISTRIBUTED TRACE / CORRELATION / SECURITY AUDIT
// ============================================================
