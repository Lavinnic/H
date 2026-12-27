// ============================================================

CREATE TABLE IF NOT EXISTS idempotency_records
(
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
scope VARCHAR(120) NOT NULL,
idempotency_key VARCHAR(200) NOT NULL,
request_hash VARCHAR(128) NOT NULL,
status_code INTEGER NULL,
response_body TEXT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
completed_at TIMESTAMPTZ NULL,
expires_at TIMESTAMPTZ NOT NULL,

CONSTRAINT uk_idempotency_scope_key
UNIQUE (
tenant_id,
scope,
idempotency_key
)
);

CREATE INDEX IF NOT EXISTS idx_idempotency_expires
ON idempotency_records (expires_at);


// ============================================================
