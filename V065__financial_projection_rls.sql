ALTER TABLE account_balance_projection
ENABLE ROW LEVEL SECURITY;

ALTER TABLE account_balance_projection
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS account_balance_projection_tenant_isolation
ON account_balance_projection;

CREATE POLICY account_balance_projection_tenant_isolation
ON account_balance_projection
USING (
tenant_id =
current_setting(
'app.current_tenant',
true
)::uuid
)
WITH CHECK (
tenant_id =
current_setting(
'app.current_tenant',
true
)::uuid
);
