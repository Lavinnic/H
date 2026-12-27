DO $$
DECLARE
table_name text;
BEGIN

FOREACH table_name IN ARRAY ARRAY[
'outbox_events',
'inbox_messages',
'ai_usage_records'
]
LOOP

EXECUTE format(
'ALTER TABLE app.%I ENABLE ROW LEVEL SECURITY',
table_name
);

EXECUTE format(
'ALTER TABLE app.%I FORCE ROW LEVEL SECURITY',
table_name
);

END LOOP;

END;
$$;

DROP POLICY IF EXISTS
tenant_isolation_outbox
ON app.outbox_events;

CREATE POLICY tenant_isolation_outbox
ON app.outbox_events
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);

DROP POLICY IF EXISTS
tenant_isolation_inbox
ON app.inbox_messages;

CREATE POLICY tenant_isolation_inbox
ON app.inbox_messages
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);
