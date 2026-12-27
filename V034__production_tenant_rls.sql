CREATE OR REPLACE FUNCTION app.require_tenant_id()
RETURNS uuid
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
tenant text;
BEGIN
tenant := current_setting('app.tenant_id', true);

IF tenant IS NULL OR tenant = '' THEN
RAISE EXCEPTION
'Tenant context is required'
USING ERRCODE = '42501';
END IF;

RETURN tenant::uuid;
END;
$$;

ALTER TABLE app.idempotency_keys
ENABLE ROW LEVEL SECURITY;

ALTER TABLE app.idempotency_keys
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS tenant_isolation_idempotency
ON app.idempotency_keys;

CREATE POLICY tenant_isolation_idempotency
ON app.idempotency_keys
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);

CREATE INDEX IF NOT EXISTS
idx_idempotency_tenant_key
ON app.idempotency_keys(tenant_id, idempotency_key);

CREATE INDEX IF NOT EXISTS
idx_idempotency_expiry
ON app.idempotency_keys(expires_at);
