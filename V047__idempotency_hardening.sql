CREATE TABLE IF NOT EXISTS app.idempotency_keys (
id uuid PRIMARY KEY,
tenant_id uuid NOT NULL,
idempotency_key varchar(200) NOT NULL,
request_hash varchar(64) NOT NULL,
status_code integer NOT NULL DEFAULT 0,
response_body text,
created_at timestamptz NOT NULL,
expires_at timestamptz NOT NULL,

CONSTRAINT uk_idempotency_tenant_key
UNIQUE (
tenant_id,
idempotency_key
),

CONSTRAINT chk_idempotency_status
CHECK (
status_code >= 0
AND status_code <= 599
)
);

CREATE INDEX IF NOT EXISTS
idx_idempotency_expiration
ON app.idempotency_keys(expires_at);

ALTER TABLE app.idempotency_keys
ENABLE ROW LEVEL SECURITY;

ALTER TABLE app.idempotency_keys
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS
tenant_isolation_idempotency
ON app.idempotency_keys;

CREATE POLICY tenant_isolation_idempotency
ON app.idempotency_keys
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);
