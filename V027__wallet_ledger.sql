// ============================================================

CREATE TABLE IF NOT EXISTS wallets
(
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
owner_id UUID NOT NULL,
currency VARCHAR(3) NOT NULL,
available_balance NUMERIC(30,8) NOT NULL DEFAULT 0,
held_balance NUMERIC(30,8) NOT NULL DEFAULT 0,
version BIGINT NOT NULL DEFAULT 0,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

CONSTRAINT uk_wallet_tenant_owner
UNIQUE (
tenant_id,
owner_id,
currency
),

CONSTRAINT ck_wallet_available_nonnegative
CHECK (
available_balance >= 0
),

CONSTRAINT ck_wallet_held_nonnegative
CHECK (
held_balance >= 0
)
);

CREATE INDEX IF NOT EXISTS idx_wallet_tenant
ON wallets(tenant_id);

CREATE TABLE IF NOT EXISTS ledger_entries
(
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
wallet_id UUID NOT NULL,
entry_type VARCHAR(30) NOT NULL,
amount NUMERIC(30,8) NOT NULL,
balance_after NUMERIC(30,8) NOT NULL,
currency VARCHAR(3) NOT NULL,
reference_type VARCHAR(50) NOT NULL,
reference_id UUID NOT NULL,
idempotency_key VARCHAR(200) NOT NULL,
description VARCHAR(1000),
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

CONSTRAINT uk_ledger_idempotency
UNIQUE (
tenant_id,
idempotency_key
),

CONSTRAINT fk_ledger_wallet
FOREIGN KEY (wallet_id)
REFERENCES wallets(id)
ON DELETE RESTRICT,

CONSTRAINT ck_ledger_amount_positive
CHECK (
amount > 0
)
);

CREATE INDEX IF NOT EXISTS idx_ledger_wallet_created
ON ledger_entries(
wallet_id,
created_at DESC
);

CREATE INDEX IF NOT EXISTS idx_ledger_reference
ON ledger_entries(
reference_type,
reference_id
);

ALTER TABLE wallets
ENABLE ROW LEVEL SECURITY;

ALTER TABLE wallets
FORCE ROW LEVEL SECURITY;

ALTER TABLE ledger_entries
ENABLE ROW LEVEL SECURITY;

ALTER TABLE ledger_entries
FORCE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation_wallets
ON wallets
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);

CREATE POLICY tenant_isolation_ledger_entries
ON ledger_entries
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);


// ============================================================
// STAGE 20+ — OUTBOX
// ============================================================


// ============================================================
