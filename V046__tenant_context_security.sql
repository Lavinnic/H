CREATE SCHEMA IF NOT EXISTS app;

CREATE OR REPLACE FUNCTION
app.require_tenant_id()
RETURNS uuid
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
tenant text;
BEGIN

tenant :=
current_setting(
'app.tenant_id',
true
);

IF tenant IS NULL
OR tenant = '' THEN

RAISE EXCEPTION
'Tenant context is missing';
END IF;

RETURN tenant::uuid;
END;
$$;

REVOKE ALL
ON FUNCTION app.require_tenant_id()
FROM PUBLIC;
