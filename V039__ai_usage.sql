CREATE TABLE IF NOT EXISTS app.ai_usage_records (
id uuid PRIMARY KEY,
tenant_id uuid NOT NULL,
provider varchar(100) NOT NULL,
model varchar(200) NOT NULL,
input_tokens bigint NOT NULL,
output_tokens bigint NOT NULL,
latency_ms bigint NOT NULL,
created_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS
idx_ai_usage_tenant_time
ON app.ai_usage_records(
tenant_id,
created_at
);

CREATE INDEX IF NOT EXISTS
idx_ai_usage_provider_time
ON app.ai_usage_records(
provider,
created_at
);

ALTER TABLE app.ai_usage_records
ENABLE ROW LEVEL SECURITY;

ALTER TABLE app.ai_usage_records
FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS
tenant_isolation_ai_usage
ON app.ai_usage_records;

CREATE POLICY tenant_isolation_ai_usage
ON app.ai_usage_records
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);
