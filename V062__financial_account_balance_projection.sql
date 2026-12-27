CREATE TABLE IF NOT EXISTS account_balance_projection (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
account_id UUID NOT NULL,
currency CHAR(3) NOT NULL,

debit_total NUMERIC(38,18) NOT NULL DEFAULT 0,
credit_total NUMERIC(38,18) NOT NULL DEFAULT 0,
balance NUMERIC(38,18) NOT NULL DEFAULT 0,

version BIGINT NOT NULL DEFAULT 0,

created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

CONSTRAINT uk_account_balance_projection
UNIQUE (
tenant_id,
account_id,
currency
),

CONSTRAINT ck_account_balance_projection_debit
CHECK (debit_total >= 0),

CONSTRAINT ck_account_balance_projection_credit
CHECK (credit_total >= 0)
);

CREATE INDEX IF NOT EXISTS
idx_account_balance_projection_tenant
ON account_balance_projection (
tenant_id
);

CREATE INDEX IF NOT EXISTS
idx_account_balance_projection_account
ON account_balance_projection (
tenant_id,
account_id,
currency
);
