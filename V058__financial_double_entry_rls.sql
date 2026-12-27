ALTER TABLE accounting_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE accounting_accounts FORCE ROW LEVEL SECURITY;

ALTER TABLE journals ENABLE ROW LEVEL SECURITY;
ALTER TABLE journals FORCE ROW LEVEL SECURITY;

ALTER TABLE journal_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE journal_entries FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS accounting_accounts_tenant_isolation
ON accounting_accounts;

CREATE POLICY accounting_accounts_tenant_isolation
ON accounting_accounts
USING (
tenant_id = current_setting(
'app.current_tenant',
true
)::uuid
)
WITH CHECK (
tenant_id = current_setting(
'app.current_tenant',
true
)::uuid
);

DROP POLICY IF EXISTS journals_tenant_isolation
ON journals;

CREATE POLICY journals_tenant_isolation
ON journals
USING (
tenant_id = current_setting(
'app.current_tenant',
true
)::uuid
)
WITH CHECK (
tenant_id = current_setting(
'app.current_tenant',
true
)::uuid
);

DROP POLICY IF EXISTS journal_entries_tenant_isolation
ON journal_entries;

CREATE POLICY journal_entries_tenant_isolation
ON journal_entries
USING (
tenant_id = current_setting(
'app.current_tenant',
true
)::uuid
)
WITH CHECK (
tenant_id = current_setting(
'app.current_tenant',
true
)::uuid
);
