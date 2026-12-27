// ============================================================

CREATE TABLE IF NOT EXISTS inbox_events
(
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
consumer_name VARCHAR(150) NOT NULL,
event_id UUID NOT NULL,
processed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

CONSTRAINT uk_inbox_consumer_event
UNIQUE (
consumer_name,
event_id
)
);

CREATE INDEX IF NOT EXISTS idx_inbox_processed_at
ON inbox_events(processed_at);

ALTER TABLE inbox_events
ENABLE ROW LEVEL SECURITY;

ALTER TABLE inbox_events
FORCE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation_inbox
ON inbox_events
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);


// ============================================================
// STAGE 20+ — KAFKA EXACT-ONCE-STYLE CONSUMER GUARD
// ============================================================


// ============================================================
