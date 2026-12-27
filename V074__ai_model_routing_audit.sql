CREATE TABLE IF NOT EXISTS ai_model_routing_events (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
execution_id UUID,
provider VARCHAR(120) NOT NULL,
model VARCHAR(180) NOT NULL,
decision VARCHAR(64) NOT NULL,
estimated_input_tokens BIGINT NOT NULL DEFAULT 0,
estimated_output_tokens BIGINT NOT NULL DEFAULT 0,
actual_input_tokens BIGINT,
actual_output_tokens BIGINT,
estimated_cost NUMERIC(30,12),
actual_cost NUMERIC(30,12),
latency_ms BIGINT,
provider_request_id VARCHAR(255),
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

CONSTRAINT ck_ai_model_routing_tokens
CHECK (
estimated_input_tokens >= 0
AND estimated_output_tokens >= 0
AND (
actual_input_tokens IS NULL
OR actual_input_tokens >= 0
)
AND (
actual_output_tokens IS NULL
OR actual_output_tokens >= 0
)
)
);

CREATE INDEX IF NOT EXISTS
idx_ai_model_routing_tenant
ON ai_model_routing_events (
tenant_id,
created_at
);

CREATE INDEX IF NOT EXISTS
idx_ai_model_routing_provider
ON ai_model_routing_events (
provider,
model,
created_at
);

ALTER TABLE ai_model_routing_events
ENABLE ROW LEVEL SECURITY;

ALTER TABLE ai_model_routing_events
FORCE ROW LEVEL SECURITY;

CREATE POLICY ai_model_routing_tenant_isolation
ON ai_model_routing_events
USING (
tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
)
WITH CHECK (
tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
);
