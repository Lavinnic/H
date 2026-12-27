CREATE OR REPLACE FUNCTION app.current_tenant_id()
RETURNS uuid
LANGUAGE sql
STABLE
AS $$
SELECT NULLIF(
current_setting('app.tenant_id', true),
''
)::uuid
$$;

CREATE OR REPLACE FUNCTION app.require_tenant_id()
RETURNS uuid
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
tenant_id uuid;
BEGIN

tenant_id := app.current_tenant_id();

IF tenant_id IS NULL THEN
RAISE EXCEPTION
'Tenant context is required'
USING ERRCODE = '42501';
END IF;

RETURN tenant_id;

EXCEPTION
WHEN invalid_text_representation THEN
RAISE EXCEPTION
'Invalid tenant context'
USING ERRCODE = '42501';
END;
$$;
