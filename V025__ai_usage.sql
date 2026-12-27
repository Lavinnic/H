// ============================================================

CREATE TABLE IF NOT EXISTS ai_usage_records
(
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
user_id UUID NOT NULL,
request_id UUID NOT NULL,
provider VARCHAR(50) NOT NULL,
model VARCHAR(150) NOT NULL,

input_tokens BIGINT NOT NULL DEFAULT 0,
output_tokens BIGINT NOT NULL DEFAULT 0,
total_tokens BIGINT NOT NULL DEFAULT 0,

input_cost NUMERIC(20,10),
output_cost NUMERIC(20,10),
total_cost NUMERIC(20,10),

latency_ms BIGINT NOT NULL DEFAULT 0,

created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_ai_usage_tenant_created
ON ai_usage_records (
tenant_id,
created_at
);

CREATE INDEX IF NOT EXISTS idx_ai_usage_user_created
ON ai_usage_records (
user_id,
created_at
);

CREATE INDEX IF NOT EXISTS idx_ai_usage_request
ON ai_usage_records (
request_id
);

ALTER TABLE ai_usage_records
ENABLE ROW LEVEL SECURITY;

ALTER TABLE ai_usage_records
FORCE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation_ai_usage
ON ai_usage_records
USING (
tenant_id = app.require_tenant_id()
)
WITH CHECK (
tenant_id = app.require_tenant_id()
);


// ============================================================
// STAGE 20+ — QUOTA ATOMIC RESERVATION
// ============================================================


// ============================================================
