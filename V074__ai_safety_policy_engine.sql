-- Stage 31: Enterprise AI Safety / Policy Engine

CREATE TABLE IF NOT EXISTS ai_request_policy (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
policy_name VARCHAR(120) NOT NULL,
scope VARCHAR(40) NOT NULL,
description VARCHAR(1000),
enabled BOOLEAN NOT NULL DEFAULT true,
priority INTEGER NOT NULL DEFAULT 100,
rules_json JSONB NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_airp_priority CHECK (priority >= 0)
);
CREATE INDEX IF NOT EXISTS idx_airp_tenant_scope ON ai_request_policy (tenant_id, scope, enabled);
CREATE UNIQUE INDEX IF NOT EXISTS uq_airp_tenant_name ON ai_request_policy (tenant_id, policy_name);

CREATE TABLE IF NOT EXISTS ai_response_policy (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
policy_name VARCHAR(120) NOT NULL,
scope VARCHAR(40) NOT NULL,
enabled BOOLEAN NOT NULL DEFAULT true,
block_on_pii BOOLEAN NOT NULL DEFAULT true,
block_on_secret BOOLEAN NOT NULL DEFAULT true,
max_output_tokens INTEGER,
rules_json JSONB,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_airsp_tenant_scope ON ai_response_policy (tenant_id, scope, enabled);

CREATE TABLE IF NOT EXISTS tool_policy (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
tool_name VARCHAR(120) NOT NULL,
enabled BOOLEAN NOT NULL DEFAULT false,
requires_human_approval BOOLEAN NOT NULL DEFAULT false,
required_authority VARCHAR(120),
argument_schema_json JSONB,
output_schema_json JSONB,
max_invocations_per_request INTEGER,
max_invocations_per_minute INTEGER,
cost_budget_micros BIGINT,
risk_level VARCHAR(16) NOT NULL DEFAULT 'MEDIUM',
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_tp_risk CHECK (risk_level IN ('LOW','MEDIUM','HIGH','CRITICAL'))
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_tp_tenant_tool ON tool_policy (tenant_id, tool_name);
CREATE INDEX IF NOT EXISTS idx_tp_enabled ON tool_policy (tenant_id, enabled);

CREATE TABLE IF NOT EXISTS tenant_ai_policy (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
ai_enabled BOOLEAN NOT NULL DEFAULT true,
provider_allowlist_json JSONB,
model_allowlist_json JSONB,
daily_cost_budget_micros BIGINT,
monthly_cost_budget_micros BIGINT,
max_tokens_per_request INTEGER,
max_requests_per_minute INTEGER,
pii_redaction_enabled BOOLEAN NOT NULL DEFAULT true,
prompt_injection_defense_enabled BOOLEAN NOT NULL DEFAULT true,
data_residency_region VARCHAR(40),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_taip_tenant ON tenant_ai_policy (tenant_id);

CREATE TABLE IF NOT EXISTS content_policy (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
policy_name VARCHAR(120) NOT NULL,
enabled BOOLEAN NOT NULL DEFAULT true,
blocked_categories_json JSONB,
blocked_keywords_json JSONB,
banned_patterns_json JSONB,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_cp_tenant ON content_policy (tenant_id, enabled);

CREATE TABLE IF NOT EXISTS ai_human_approval_request (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
requested_by VARCHAR(64),
tool_name VARCHAR(120) NOT NULL,
arguments_json JSONB,
reason VARCHAR(500),
correlation_id VARCHAR(64),
status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
resolved_by VARCHAR(64),
resolution_comment VARCHAR(1000),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
resolved_at TIMESTAMPTZ,
CONSTRAINT chk_ahar_status CHECK (status IN ('PENDING','APPROVED','REJECTED','EXPIRED'))
);
CREATE INDEX IF NOT EXISTS idx_ahar_tenant_status ON ai_human_approval_request (tenant_id, status);
CREATE INDEX IF NOT EXISTS idx_ahar_correlation ON ai_human_approval_request (correlation_id);

-- RLS
DO $$
DECLARE
t TEXT;
BEGIN
FOR t IN SELECT unnest(ARRAY[
'ai_request_policy','ai_response_policy','tool_policy','tenant_ai_policy',
'content_policy','ai_human_approval_request'
]) LOOP
EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', t);
IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = t AND policyname = t || '_tenant_isolation') THEN
EXECUTE format(
'CREATE POLICY %I ON %I USING (tenant_id = current_setting(''app.tenant_id'', true)) WITH CHECK (tenant_id = current_setting(''app.tenant_id'', true))',
t || '_tenant_isolation', t
);
END IF;
END LOOP;
END $$;
