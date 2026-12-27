// ============================================================

DO $$
DECLARE
table_record RECORD;
BEGIN

FOR table_record IN
SELECT
table_schema,
table_name
FROM information_schema.columns
WHERE column_name = 'tenant_id'
AND table_schema NOT IN (
'pg_catalog',
'information_schema'
)
LOOP

EXECUTE format(
'ALTER TABLE %I.%I ENABLE ROW LEVEL SECURITY',
table_record.table_schema,
table_record.table_name
);

EXECUTE format(
'ALTER TABLE %I.%I FORCE ROW LEVEL SECURITY',
table_record.table_schema,
table_record.table_name
);

EXECUTE format(
'DROP POLICY IF EXISTS tenant_isolation ON %I.%I',
table_record.table_schema,
table_record.table_name
);

EXECUTE format(
'CREATE POLICY tenant_isolation
ON %I.%I
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
)',
table_record.table_schema,
table_record.table_name
);

END LOOP;

END $$;


// ============================================================
