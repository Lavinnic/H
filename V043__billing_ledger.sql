CREATE TABLE IF NOT EXISTS app.ledger_accounts (
id uuid PRIMARY KEY,
tenant_id uuid NOT NULL,
balance numeric(38,6) NOT NULL DEFAULT 0,
reserved numeric(38,6) NOT NULL DEFAULT 0,
currency varchar(3) NOT NULL,
created_at timestamptz NOT NULL,
updated_at timestamptz NOT NULL,
version bigint NOT NULL DEFAULT 0,

CONSTRAINT uk_ledger_account_tenant
UNIQUE (tenant_id),

CONSTRAINT chk_ledger_balance
CHECK (balance >= 0),

CONSTRAINT chk_ledger_reserved
CHECK (reserved >= 0),

CONSTRAINT chk_ledger_currency
CHECK (length(currency) = 3)
);

CREATE TABLE IF NOT EXISTS app.ledger_entries (
id uuid PRIMARY KEY,
tenant_id uuid NOT NULL,
account_id uuid NOT NULL,
transaction_id uuid NOT NULL,
entry_type varchar(32) NOT NULL,
amount numeric(38,6) NOT NULL,
balance_after numeric(38,6) NOT NULL,
currency varchar(3) NOT NULL,
reference_type varchar(100),
reference_id uuid,
created_at timestamptz NOT NULL,

CONSTRAINT uk_ledger_transaction
UNIQUE (transaction_id),

CONSTRAINT chk_ledger_entry_amount
CHECK (amount <> 0),

CONSTRAINT chk_ledger_entry_balance
CHECK (balance_after >= 0),

CONSTRAINT chk_ledger_entry_currency
CHECK (length(currency) = 3)
);

CREATE INDEX IF NOT EXISTS
idx_ledger_entries_account_time
ON app.ledger_entries(
account_id,
created_at DESC
);

CREATE INDEX IF NOT EXISTS
idx_ledger_entries_tenant_time
ON app.ledger_entries(
tenant_id,
created_at DESC
);

ALTER TABLE app.ledger_accounts
ENABLE ROW LEVEL SECURITY;

ALTER TABLE app.ledger_accounts
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS
tenant_isolation_ledger_accounts
ON app.ledger_accounts;

CREATE POLICY tenant_isolation_ledger_accounts
ON app.ledger_accounts
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);

ALTER TABLE app.ledger_entries
ENABLE ROW LEVEL SECURITY;

ALTER TABLE app.ledger_entries
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS
tenant_isolation_ledger_entries
ON app.ledger_entries;

CREATE POLICY tenant_isolation_ledger_entries
ON app.ledger_entries
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);
