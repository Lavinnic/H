CREATE TABLE IF NOT EXISTS trusted_devices (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
user_id UUID NOT NULL,
device_fingerprint_hash VARCHAR(128) NOT NULL,
status VARCHAR(16) NOT NULL,
first_seen_at TIMESTAMPTZ NOT NULL,
last_seen_at TIMESTAMPTZ NOT NULL,
trusted_at TIMESTAMPTZ,
revoked_at TIMESTAMPTZ,

CONSTRAINT uq_trusted_devices_identity
UNIQUE (
tenant_id,
user_id,
device_fingerprint_hash
),

CONSTRAINT ck_trusted_devices_status
CHECK (
status IN (
'UNKNOWN',
'TRUSTED',
'BLOCKED',
'REVOKED'
)
)
);

CREATE TABLE IF NOT EXISTS session_security_events (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
user_id UUID NOT NULL,
session_id UUID,
event_type VARCHAR(64) NOT NULL,
metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS
idx_session_security_events_user
ON session_security_events (
tenant_id,
user_id,
created_at DESC
);

CREATE INDEX IF NOT EXISTS
idx_session_security_events_type
ON session_security_events (
tenant_id,
event_type,
created_at DESC
);

CREATE INDEX IF NOT EXISTS
idx_trusted_devices_user
ON trusted_devices (
tenant_id,
user_id,
status
);

ALTER TABLE trusted_devices
ENABLE ROW LEVEL SECURITY;

ALTER TABLE trusted_devices
FORCE ROW LEVEL SECURITY;

CREATE POLICY trusted_devices_tenant_isolation
ON trusted_devices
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

ALTER TABLE session_security_events
ENABLE ROW LEVEL SECURITY;

ALTER TABLE session_security_events
FORCE ROW LEVEL SECURITY;

CREATE POLICY session_security_events_tenant_isolation
ON session_security_events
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
// STAGE 32 — PART 1/3
// API IDEMPOTENCY / REQUEST DEDUPLICATION
// ATOMIC CLAIM / PROCESSING LEASE
// ============================================================
