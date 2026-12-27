ALTER TABLE app.refunds
ADD CONSTRAINT fk_refund_payment
FOREIGN KEY (
payment_intent_id
)
REFERENCES app.payment_intents(id);

ALTER TABLE app.subscriptions
ADD CONSTRAINT chk_subscription_status
CHECK (
status IN (
'TRIALING',
'ACTIVE',
'PAST_DUE',
'PAUSED',
'CANCELED',
'EXPIRED'
)
);

ALTER TABLE app.payment_intents
ADD CONSTRAINT chk_payment_status
CHECK (
status IN (
'CREATED',
'REQUIRES_ACTION',
'PROCESSING',
'SUCCEEDED',
'FAILED',
'CANCELED',
'REFUNDED'
)
);

ALTER TABLE app.refunds
ADD CONSTRAINT chk_refund_status
CHECK (
status IN (
'REQUESTED',
'PROCESSING',
'SUCCEEDED',
'FAILED',
'CANCELED'
)
);

ALTER TABLE app.invoices
ADD CONSTRAINT chk_invoice_status
CHECK (
status IN (
'DRAFT',
'OPEN',
'PAID',
'VOID',
'UNCOLLECTIBLE'
)
);

CREATE INDEX IF NOT EXISTS
idx_payment_provider_reference
ON app.payment_intents(
provider,
provider_reference
);

CREATE INDEX IF NOT EXISTS
idx_refund_status
ON app.refunds(
tenant_id,
status,
created_at
);

CREATE INDEX IF NOT EXISTS
idx_invoice_due
ON app.invoices(
tenant_id,
due_at
)
WHERE status = 'OPEN';

STAGE 25 COMPLETESTAGE 27 — PRODUCTION FINANCIAL CORE
