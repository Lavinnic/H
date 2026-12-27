CREATE TABLE IF NOT EXISTS app.billing_accounts (
id uuid PRIMARY KEY,
tenant_id uuid NOT NULL,
currency varchar(3) NOT NULL,
credit_limit numeric(38,18) NOT NULL DEFAULT 0,
created_at timestamptz NOT NULL,
updated_at timestamptz NOT NULL,
version bigint NOT NULL DEFAULT 0,

CONSTRAINT uk_billing_account_tenant
UNIQUE (tenant_id),

CONSTRAINT chk_billing_currency
CHECK (
currency ~ '^[A-Z]{3}$'
),

CONSTRAINT chk_billing_credit_limit
CHECK (credit_limit >= 0)
);

CREATE TABLE IF NOT EXISTS app.subscriptions (
id uuid PRIMARY KEY,
tenant_id uuid NOT NULL,
plan_code varchar(100) NOT NULL,
status varchar(32) NOT NULL,
starts_at timestamptz NOT NULL,
ends_at timestamptz,
current_period_start timestamptz NOT NULL,
current_period_end timestamptz NOT NULL,
cancel_at_period_end boolean NOT NULL DEFAULT false,
created_at timestamptz NOT NULL,
updated_at timestamptz NOT NULL,
version bigint NOT NULL DEFAULT 0,

CONSTRAINT chk_subscription_period
CHECK (
current_period_end >
current_period_start
)
);

CREATE INDEX IF NOT EXISTS
idx_subscription_tenant_status
ON app.subscriptions(
tenant_id,
status
);

CREATE TABLE IF NOT EXISTS app.payment_intents (
id uuid PRIMARY KEY,
tenant_id uuid NOT NULL,
amount numeric(38,18) NOT NULL,
currency varchar(3) NOT NULL,
provider varchar(64) NOT NULL,
provider_reference varchar(255) NOT NULL,
status varchar(32) NOT NULL,
idempotency_key varchar(200) NOT NULL,
failure_code varchar(100),
failure_message varchar(1000),
created_at timestamptz NOT NULL,
updated_at timestamptz NOT NULL,
version bigint NOT NULL DEFAULT 0,

CONSTRAINT uk_payment_provider_reference
UNIQUE (
provider,
provider_reference
),

CONSTRAINT chk_payment_amount
CHECK (amount > 0),

CONSTRAINT chk_payment_currency
CHECK (
currency ~ '^[A-Z]{3}$'
),

CONSTRAINT uk_payment_tenant_idempotency
UNIQUE (
tenant_id,
idempotency_key
)
);

CREATE TABLE IF NOT EXISTS app.refunds (
id uuid PRIMARY KEY,
tenant_id uuid NOT NULL,
payment_intent_id uuid NOT NULL,
amount numeric(38,18) NOT NULL,
currency varchar(3) NOT NULL,
idempotency_key varchar(200) NOT NULL,
status varchar(32) NOT NULL,
provider_reference varchar(255),
created_at timestamptz NOT NULL,
updated_at timestamptz NOT NULL,
version bigint NOT NULL DEFAULT 0,

CONSTRAINT uk_refund_idempotency
UNIQUE (
tenant_id,
idempotency_key
),

CONSTRAINT chk_refund_amount
CHECK (amount > 0)
);

CREATE TABLE IF NOT EXISTS app.invoices (
id uuid PRIMARY KEY,
tenant_id uuid NOT NULL,
invoice_number varchar(100) NOT NULL,
subtotal numeric(38,18) NOT NULL,
tax numeric(38,18) NOT NULL,
total numeric(38,18) NOT NULL,
currency varchar(3) NOT NULL,
status varchar(32) NOT NULL,
due_at timestamptz,
paid_at timestamptz,
created_at timestamptz NOT NULL,
updated_at timestamptz NOT NULL,
version bigint NOT NULL DEFAULT 0,

CONSTRAINT uk_invoice_number
UNIQUE (
tenant_id,
invoice_number
),

CONSTRAINT chk_invoice_subtotal
CHECK (subtotal >= 0),

CONSTRAINT chk_invoice_tax
CHECK (tax >= 0),

CONSTRAINT chk_invoice_total
CHECK (
total = subtotal + tax
)
);

CREATE INDEX IF NOT EXISTS
idx_payment_intent_tenant_status
ON app.payment_intents(
tenant_id,
status
);

CREATE INDEX IF NOT EXISTS
idx_refund_payment
ON app.refunds(
tenant_id,
payment_intent_id
);

CREATE INDEX IF NOT EXISTS
idx_invoice_tenant_status
ON app.invoices(
tenant_id,
status
);
