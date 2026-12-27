ALTER TABLE app.billing_accounts
ENABLE ROW LEVEL SECURITY;

ALTER TABLE app.billing_accounts
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS
tenant_isolation_billing_accounts
ON app.billing_accounts;

CREATE POLICY
tenant_isolation_billing_accounts
ON app.billing_accounts
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);

ALTER TABLE app.subscriptions
ENABLE ROW LEVEL SECURITY;

ALTER TABLE app.subscriptions
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS
tenant_isolation_subscriptions
ON app.subscriptions;

CREATE POLICY
tenant_isolation_subscriptions
ON app.subscriptions
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);

ALTER TABLE app.payment_intents
ENABLE ROW LEVEL SECURITY;

ALTER TABLE app.payment_intents
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS
tenant_isolation_payment_intents
ON app.payment_intents;

CREATE POLICY
tenant_isolation_payment_intents
ON app.payment_intents
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);

ALTER TABLE app.refunds
ENABLE ROW LEVEL SECURITY;

ALTER TABLE app.refunds
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS
tenant_isolation_refunds
ON app.refunds;

CREATE POLICY
tenant_isolation_refunds
ON app.refunds
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);

ALTER TABLE app.invoices
ENABLE ROW LEVEL SECURITY;

ALTER TABLE app.invoices
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS
tenant_isolation_invoices
ON app.invoices;

CREATE POLICY
tenant_isolation_invoices
ON app.invoices
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);
