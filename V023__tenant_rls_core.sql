// ============================================================

CREATE SCHEMA IF NOT EXISTS app;

CREATE OR REPLACE FUNCTION app.current_tenant_id()
RETURNS UUID
LANGUAGE sql
STABLE
AS $$
SELECT NULLIF(
current_setting(
'app.tenant_id',
true
),
''
)::UUID;
$$;

CREATE OR REPLACE FUNCTION app.require_tenant_id()
RETURNS UUID
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
tenant UUID;
BEGIN

tenant := app.current_tenant_id();

IF tenant IS NULL THEN
RAISE EXCEPTION
'tenant context is required';
END IF;

RETURN tenant;
END;
$$;


// ============================================================
