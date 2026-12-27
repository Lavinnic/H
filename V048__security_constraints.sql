ALTER TABLE app.ledger_accounts
ADD CONSTRAINT chk_ledger_reserved_le_balance
CHECK (reserved <= balance);

ALTER TABLE app.idempotency_keys
ADD CONSTRAINT chk_idempotency_key_not_blank
CHECK (length(btrim(idempotency_key)) > 0);

ALTER TABLE app.idempotency_keys
ADD CONSTRAINT chk_idempotency_hash_length
CHECK (length(request_hash) = 64);

CREATE INDEX IF NOT EXISTS
idx_outbox_tenant_queue
ON app.outbox_events(
tenant_id,
published_at,
available_at,
created_at
);

STAGE 24 COMPLETESTAGE 25 — PRODUCTION BILLING / SUBSCRIPTION / PAYMENT INTENT / REFUND / DOUBLE-ENTRY LEDGER
