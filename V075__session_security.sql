CREATE TABLE IF NOT EXISTS user_sessions (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
user_id UUID NOT NULL,
refresh_token_hash VARCHAR(128) NOT NULL,
status VARCHAR(32) NOT NULL,
risk_level VARCHAR(16) NOT NULL,
device_fingerprint_hash VARCHAR(128),
ip_hash VARCHAR(128),
user_agent_hash VARCHAR(128),
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
last_seen_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
expires_at TIMESTAMPTZ NOT NULL,
revoked_at TIMESTAMPTZ,
compromised_at TIMESTAMPTZ,
version BIGINT NOT NULL DEFAULT 0,

CONSTRAINT uq_user_sessions_refresh_hash
UNIQUE (refresh_token_hash),

CONSTRAINT ck_user_sessions_status
CHECK (
status IN (
'ACTIVE',
'REVOKED',
'COMPROMISED',
'EXPIRED'
)
),

CONSTRAINT ck_user_sessions_risk
CHECK (
risk_level IN (
'LOW',
'MEDIUM',
'HIGH',
'CRITICAL'
)
),

CONSTRAINT ck_user_sessions_expiry
CHECK (
expires_at > created_at
)
);

CREATE INDEX IF NOT EXISTS
idx_user_sessions_active_user
ON user_sessions (
tenant_id,
user_id,
status,
last_seen_at
);

CREATE INDEX IF NOT EXISTS
idx_user_sessions_expiration
ON user_sessions (
expires_at
)
WHERE status = 'ACTIVE';

ALTER TABLE user_sessions
ENABLE ROW LEVEL SECURITY;

ALTER TABLE user_sessions
FORCE ROW LEVEL SECURITY;

CREATE POLICY user_sessions_tenant_isolation
ON user_sessions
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
