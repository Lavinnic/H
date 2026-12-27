CREATE TABLE IF NOT EXISTS accounting_accounts (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
code VARCHAR(80) NOT NULL,
name VARCHAR(180) NOT NULL,
account_type VARCHAR(32) NOT NULL,
normal_balance VARCHAR(16) NOT NULL,
active BOOLEAN NOT NULL DEFAULT TRUE,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
version BIGINT NOT NULL DEFAULT 0,

CONSTRAINT ck_accounting_accounts_type
CHECK (
account_type IN (
'ASSET',
'LIABILITY',
'EQUITY',
'REVENUE',
'EXPENSE'
)
),

CONSTRAINT ck_accounting_accounts_normal_balance
CHECK (
normal_balance IN ('DEBIT', 'CREDIT')
),

CONSTRAINT uk_accounting_accounts_tenant_code
UNIQUE (tenant_id, code)
);

CREATE INDEX IF NOT EXISTS idx_accounting_accounts_tenant
ON accounting_accounts (tenant_id);

CREATE INDEX IF NOT EXISTS idx_accounting_accounts_type
ON accounting_accounts (tenant_id, account_type);

CREATE TABLE IF NOT EXISTS journals (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
idempotency_key VARCHAR(180) NOT NULL,
status VARCHAR(20) NOT NULL,
reference_type VARCHAR(40) NOT NULL,
reference_id UUID NOT NULL,
currency CHAR(3) NOT NULL,
total_debit NUMERIC(38,18) NOT NULL DEFAULT 0,
total_credit NUMERIC(38,18) NOT NULL DEFAULT 0,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
posted_at TIMESTAMPTZ,
reversed_at TIMESTAMPTZ,

CONSTRAINT uk_journals_tenant_idempotency
UNIQUE (tenant_id, idempotency_key),

CONSTRAINT ck_journals_status
CHECK (
status IN ('POSTED', 'REVERSED')
),

CONSTRAINT ck_journals_totals
CHECK (
total_debit >= 0
AND total_credit >= 0
),

CONSTRAINT ck_journals_currency
CHECK (
currency ~ '^[A-Z]{3}$'
)
);

CREATE INDEX IF NOT EXISTS idx_journals_tenant_created
ON journals (tenant_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_journals_reference
ON journals (tenant_id, reference_type, reference_id);

CREATE TABLE IF NOT EXISTS journal_entries (
id UUID PRIMARY KEY,
journal_id UUID NOT NULL,
tenant_id UUID NOT NULL,
account_id UUID NOT NULL,
debit NUMERIC(38,18) NOT NULL DEFAULT 0,
credit NUMERIC(38,18) NOT NULL DEFAULT 0,
currency CHAR(3) NOT NULL,
description VARCHAR(500),
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

CONSTRAINT fk_journal_entries_journal
FOREIGN KEY (journal_id)
REFERENCES journals(id)
ON DELETE RESTRICT,

CONSTRAINT fk_journal_entries_account
FOREIGN KEY (account_id)
REFERENCES accounting_accounts(id)
ON DELETE RESTRICT,

CONSTRAINT ck_journal_entries_amounts
CHECK (
debit >= 0
AND credit >= 0
AND (
(debit > 0 AND credit = 0)
OR
(debit = 0 AND credit > 0)
)
),

CONSTRAINT ck_journal_entries_currency
CHECK (
currency ~ '^[A-Z]{3}$'
)
);

CREATE INDEX IF NOT EXISTS idx_journal_entries_journal
ON journal_entries (journal_id);

CREATE INDEX IF NOT EXISTS idx_journal_entries_account
ON journal_entries (tenant_id, account_id, created_at);

CREATE INDEX IF NOT EXISTS idx_journal_entries_tenant
ON journal_entries (tenant_id);

CREATE OR REPLACE FUNCTION validate_journal_tenant_consistency()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
journal_tenant UUID;
account_tenant UUID;
BEGIN
SELECT tenant_id
INTO journal_tenant
FROM journals
WHERE id = NEW.journal_id;

SELECT tenant_id
INTO account_tenant
FROM accounting_accounts
WHERE id = NEW.account_id;

IF journal_tenant IS NULL THEN
RAISE EXCEPTION 'Journal does not exist: %', NEW.journal_id;
END IF;

IF account_tenant IS NULL THEN
RAISE EXCEPTION 'Accounting account does not exist: %', NEW.account_id;
END IF;

IF journal_tenant <> NEW.tenant_id THEN
RAISE EXCEPTION 'Journal tenant mismatch';
END IF;

IF account_tenant <> NEW.tenant_id THEN
RAISE EXCEPTION 'Account tenant mismatch';
END IF;

RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_journal_tenant_consistency
ON journal_entries;

CREATE TRIGGER trg_validate_journal_tenant_consistency
BEFORE INSERT OR UPDATE
ON journal_entries
FOR EACH ROW
EXECUTE FUNCTION validate_journal_tenant_consistency();

CREATE OR REPLACE FUNCTION validate_journal_currency_consistency()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
journal_currency CHAR(3);
BEGIN
SELECT currency
INTO journal_currency
FROM journals
WHERE id = NEW.journal_id;

IF journal_currency IS NULL THEN
RAISE EXCEPTION 'Journal does not exist';
END IF;

IF journal_currency <> NEW.currency THEN
RAISE EXCEPTION
'Journal entry currency mismatch: journal=% entry=%',
journal_currency,
NEW.currency;
END IF;

RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_journal_currency_consistency
ON journal_entries;

CREATE TRIGGER trg_validate_journal_currency_consistency
BEFORE INSERT OR UPDATE
ON journal_entries
FOR EACH ROW
EXECUTE FUNCTION validate_journal_currency_consistency();
