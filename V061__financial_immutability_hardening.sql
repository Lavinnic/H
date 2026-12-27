CREATE OR REPLACE FUNCTION reject_posted_journal_update()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
IF OLD.status = 'POSTED' THEN

IF NEW.status <> 'REVERSED' THEN
RAISE EXCEPTION
'Posted journal may only transition to REVERSED';
END IF;

IF NEW.id <> OLD.id
OR NEW.tenant_id <> OLD.tenant_id
OR NEW.idempotency_key <> OLD.idempotency_key
OR NEW.reference_type <> OLD.reference_type
OR NEW.reference_id <> OLD.reference_id
OR NEW.currency <> OLD.currency
OR NEW.total_debit <> OLD.total_debit
OR NEW.total_credit <> OLD.total_credit
OR NEW.created_at <> OLD.created_at
OR NEW.posted_at <> OLD.posted_at THEN

RAISE EXCEPTION
'Posted journal financial fields are immutable';
END IF;
END IF;

RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_reject_posted_journal_update
ON journals;

CREATE TRIGGER trg_reject_posted_journal_update
BEFORE UPDATE
ON journals
FOR EACH ROW
EXECUTE FUNCTION reject_posted_journal_update();


CREATE OR REPLACE FUNCTION reject_posted_journal_entry_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
journal_status VARCHAR(20);
BEGIN

SELECT status
INTO journal_status
FROM journals
WHERE id = COALESCE(OLD.journal_id, NEW.journal_id);

IF journal_status = 'POSTED' THEN
RAISE EXCEPTION
'Journal entries of posted journals are immutable';
END IF;

RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS trg_reject_posted_journal_entry_mutation
ON journal_entries;

CREATE TRIGGER trg_reject_posted_journal_entry_mutation
BEFORE UPDATE OR DELETE
ON journal_entries
FOR EACH ROW
EXECUTE FUNCTION reject_posted_journal_entry_mutation();


CREATE OR REPLACE FUNCTION validate_journal_totals()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
actual_debit NUMERIC(38,18);
actual_credit NUMERIC(38,18);
BEGIN

SELECT
COALESCE(SUM(debit), 0),
COALESCE(SUM(credit), 0)
INTO
actual_debit,
actual_credit
FROM journal_entries
WHERE journal_id = NEW.id;

IF actual_debit <> NEW.total_debit
OR actual_credit <> NEW.total_credit THEN

RAISE EXCEPTION
'Journal totals mismatch: expected debit %, credit %; actual debit %, credit %',
NEW.total_debit,
NEW.total_credit,
actual_debit,
actual_credit;
END IF;

IF NEW.status = 'POSTED'
AND actual_debit <> actual_credit THEN

RAISE EXCEPTION
'Posted journal is unbalanced';
END IF;

RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_journal_totals
ON journals;

CREATE CONSTRAINT TRIGGER trg_validate_journal_totals
AFTER INSERT OR UPDATE
ON journals
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION validate_journal_totals();
