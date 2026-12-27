// ============================================================

CREATE TABLE IF NOT EXISTS outbox_events
(
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
aggregate_type VARCHAR(120) NOT NULL,
aggregate_id UUID NOT NULL,
event_type VARCHAR(150) NOT NULL,
payload TEXT NOT NULL,
event_version INTEGER NOT NULL DEFAULT 1,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
available_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
published_at TIMESTAMPTZ NULL,
attempts INTEGER NOT NULL DEFAULT 0,
last_error VARCHAR(2000)
);

CREATE INDEX IF NOT EXISTS idx_outbox_publishable
ON outbox_events(
published_at,
available_at
);

CREATE INDEX IF NOT EXISTS idx_outbox_aggregate
ON outbox_events(
aggregate_type,
aggregate_id
);

ALTER TABLE outbox_events
ENABLE ROW LEVEL SECURITY;

ALTER TABLE outbox_events
FORCE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation_outbox
ON outbox_events
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);


// ============================================================
// STAGE 20+ — INBOX / CONSUMER IDEMPOTENCY
// ============================================================


// ============================================================
