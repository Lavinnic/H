CREATE TABLE IF NOT EXISTS idempotency_records (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
scope VARCHAR(120) NOT NULL,
idempotency_key VARCHAR(255) NOT NULL,
request_hash VARCHAR(128) NOT NULL,
state VARCHAR(16) NOT NULL,
response_status INTEGER,
response_body TEXT,
locked_until TIMESTAMPTZ NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
expires_at TIMESTAMPTZ NOT NULL,
version BIGINT NOT NULL DEFAULT 0,

CONSTRAINT uq_idempotency_scope_key
UNIQUE (
tenant_id,
scope,
idempotency_key
),

CONSTRAINT ck_idempotency_state
CHECK (
state IN (
'PROCESSING',
'COMPLETED',
'FAILED',
'EXPIRED'
)
),

CONSTRAINT ck_idempotency_expiry
CHECK (
expires_at >= created_at
)
);

CREATE INDEX IF NOT EXISTS
idx_idempotency_processing
ON idempotency_records (
locked_until
)
WHERE state = 'PROCESSING';

CREATE INDEX IF NOT EXISTS
idx_idempotency_expiration
ON idempotency_records (
expires_at
);

ALTER TABLE idempotency_records
ENABLE ROW LEVEL SECURITY;

ALTER TABLE idempotency_records
FORCE ROW LEVEL SECURITY;

CREATE POLICY idempotency_tenant_isolation
ON idempotency_records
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
// STAGE 33 — PART 1/3
// API ABUSE PROTECTION / DISTRIBUTED RATE LIMITING
// ATOMIC REDIS TOKEN BUCKET / TENANT + USER + IP
// ============================================================
