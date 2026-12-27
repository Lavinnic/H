CREATE TABLE IF NOT EXISTS inbox_messages (
id UUID PRIMARY KEY,
event_id VARCHAR(255) NOT NULL,
tenant_id UUID NOT NULL,
event_type VARCHAR(255) NOT NULL,
payload JSONB NOT NULL,
status VARCHAR(16) NOT NULL,
last_error TEXT,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
processed_at TIMESTAMPTZ,

CONSTRAINT uq_inbox_tenant_event
UNIQUE (
tenant_id,
event_id
),

CONSTRAINT ck_inbox_status
CHECK (
status IN (
'PROCESSING',
'PROCESSED',
'FAILED',
'DEAD'
)
)
);

CREATE INDEX IF NOT EXISTS
idx_inbox_status
ON inbox_messages (
status,
updated_at
);

CREATE INDEX IF NOT EXISTS
idx_inbox_event_type
ON inbox_messages (
tenant_id,
event_type,
created_at
);

ALTER TABLE inbox_messages
ENABLE ROW LEVEL SECURITY;

ALTER TABLE inbox_messages
FORCE ROW LEVEL SECURITY;

CREATE POLICY inbox_tenant_isolation
ON inbox_messages
USING (
tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
)
WITH CHECK (
tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
);

// ============================================================
// STAGE 36 — PART 3/3
// EVENT DELIVERY WORKER / TENANT CONTEXT / SAFE DISPATCH
// ============================================================
