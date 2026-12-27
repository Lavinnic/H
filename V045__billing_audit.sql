CREATE TABLE IF NOT EXISTS app.billing_audit_events (
id uuid PRIMARY KEY,
tenant_id uuid NOT NULL,
transaction_id uuid NOT NULL,
event_type varchar(100) NOT NULL,
amount numeric(38,6),
currency varchar(3),
payload jsonb,
created_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS
idx_billing_audit_tenant_time
ON app.billing_audit_events(
tenant_id,
created_at DESC
);

CREATE INDEX IF NOT EXISTS
idx_billing_audit_transaction
ON app.billing_audit_events(
transaction_id
);

ALTER TABLE app.billing_audit_events
ENABLE ROW LEVEL SECURITY;

ALTER TABLE app.billing_audit_events
FORCE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation_billing_audit
ON app.billing_audit_events
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);

STAGE 23 COMPLETEpp
