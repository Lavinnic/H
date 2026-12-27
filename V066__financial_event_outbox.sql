CREATE TABLE IF NOT EXISTS financial_outbox_events (
id UUID PRIMARY KEY,

tenant_id UUID NOT NULL,

aggregate_type VARCHAR(80) NOT NULL,
aggregate_id UUID NOT NULL,

event_type VARCHAR(160) NOT NULL,

payload JSONB NOT NULL,

status VARCHAR(20) NOT NULL DEFAULT 'PENDING',

attempts INTEGER NOT NULL DEFAULT 0,

available_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
published_at TIMESTAMPTZ,

last_error VARCHAR(2000),

CONSTRAINT ck_financial_outbox_status
CHECK (
status IN (
'PENDING',
'PROCESSING',
'PUBLISHED',
'FAILED'
)
),

CONSTRAINT ck_financial_outbox_attempts
CHECK (attempts >= 0)
);

CREATE INDEX IF NOT EXISTS
idx_financial_outbox_pending
ON financial_outbox_events (
status,
available_at,
created_at
);

CREATE INDEX IF NOT EXISTS
idx_financial_outbox_tenant
ON financial_outbox_events (
tenant_id,
created_at
);

ALTER TABLE financial_outbox_events
ENABLE ROW LEVEL SECURITY;

ALTER TABLE financial_outbox_events
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS financial_outbox_tenant_isolation
ON financial_outbox_events;

CREATE POLICY financial_outbox_tenant_isolation
ON financial_outbox_events
USING (
tenant_id =
current_setting(
'app.current_tenant',
true
)::uuid
)
WITH CHECK (
tenant_id =
current_setting(
'app.current_tenant',
true
)::uuid
);
