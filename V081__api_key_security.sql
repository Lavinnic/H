CREATE TABLE IF NOT EXISTS api_keys (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
name VARCHAR(120) NOT NULL,
key_prefix VARCHAR(32) NOT NULL,
secret_hash VARCHAR(128) NOT NULL,
status VARCHAR(16) NOT NULL,
expires_at TIMESTAMPTZ,
last_used_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
revoked_at TIMESTAMPTZ,

CONSTRAINT uq_api_keys_prefix
UNIQUE (key_prefix),

CONSTRAINT uq_api_keys_hash
UNIQUE (secret_hash),

CONSTRAINT ck_api_keys_status
CHECK (
status IN (
'ACTIVE',
'REVOKED',
'EXPIRED'
)
)
);

CREATE INDEX IF NOT EXISTS
idx_api_keys_active_prefix
ON api_keys (
key_prefix
)
WHERE status = 'ACTIVE';

ALTER TABLE api_keys
ENABLE ROW LEVEL SECURITY;

ALTER TABLE api_keys
FORCE ROW LEVEL SECURITY;

CREATE POLICY api_keys_tenant_isolation
ON api_keys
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
// STAGE 35 — PART 3/3
// API KEY AUTHENTICATION / EXPIRATION / AUDIT
// ============================================================
