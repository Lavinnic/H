-- Stage 32: Enterprise Prompt / Model Management

CREATE TABLE IF NOT EXISTS ai_provider (
id UUID PRIMARY KEY,
provider_key VARCHAR(64) NOT NULL,
display_name VARCHAR(240) NOT NULL,
base_url VARCHAR(500),
region VARCHAR(40),
enabled BOOLEAN NOT NULL DEFAULT true,
health_status VARCHAR(24) NOT NULL DEFAULT 'UNKNOWN',
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_aiprov_health CHECK (health_status IN ('UNKNOWN','HEALTHY','DEGRADED','DOWN'))
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_aiprov_key ON ai_provider (provider_key);

CREATE TABLE IF NOT EXISTS ai_model (
id UUID PRIMARY KEY,
provider_id UUID NOT NULL REFERENCES ai_provider(id),
model_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
context_window INTEGER,
max_output_tokens INTEGER,
capabilities_json JSONB,
enabled BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_aimodel_provider_key ON ai_model (provider_id, model_key);

CREATE TABLE IF NOT EXISTS ai_model_version (
id UUID PRIMARY KEY,
model_id UUID NOT NULL REFERENCES ai_model(id) ON DELETE CASCADE,
version_label VARCHAR(80) NOT NULL,
released_at TIMESTAMPTZ,
deprecated_at TIMESTAMPTZ,
enabled BOOLEAN NOT NULL DEFAULT true,
metadata_json JSONB,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_aimodelver_model_label ON ai_model_version (model_id, version_label);

CREATE TABLE IF NOT EXISTS model_pricing (
id UUID PRIMARY KEY,
model_id UUID NOT NULL REFERENCES ai_model(id) ON DELETE CASCADE,
effective_from TIMESTAMPTZ NOT NULL,
effective_to TIMESTAMPTZ,
input_cost_micros_per_1k BIGINT NOT NULL,
output_cost_micros_per_1k BIGINT NOT NULL,
currency VARCHAR(3) NOT NULL DEFAULT 'USD',
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_mp_costs CHECK (input_cost_micros_per_1k >= 0 AND output_cost_micros_per_1k >= 0)
);
CREATE INDEX IF NOT EXISTS idx_mp_model_effective ON model_pricing (model_id, effective_from);

CREATE TABLE IF NOT EXISTS prompt_template (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64),
template_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
description VARCHAR(1000),
created_by VARCHAR(64),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_pt_tenant_key ON prompt_template (COALESCE(tenant_id, ''), template_key);

CREATE TABLE IF NOT EXISTS prompt_version (
id UUID PRIMARY KEY,
template_id UUID NOT NULL REFERENCES prompt_template(id) ON DELETE CASCADE,
version_number INTEGER NOT NULL,
body TEXT NOT NULL,
variables_json JSONB,
checksum VARCHAR(64) NOT NULL,
status VARCHAR(24) NOT NULL DEFAULT 'DRAFT',
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
published_at TIMESTAMPTZ,
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_pv_status CHECK (status IN ('DRAFT','ACTIVE','DEPRECATED'))
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_pv_template_number ON prompt_version (template_id, version_number);
CREATE UNIQUE INDEX IF NOT EXISTS uq_pv_template_active ON prompt_version (template_id) WHERE status = 'ACTIVE';

CREATE TABLE IF NOT EXISTS prompt_deployment (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
template_id UUID NOT NULL REFERENCES prompt_template(id),
version_id UUID NOT NULL REFERENCES prompt_version(id),
rollout_percentage INTEGER NOT NULL DEFAULT 100,
deployed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
deployed_by VARCHAR(64),
active BOOLEAN NOT NULL DEFAULT true,
CONSTRAINT chk_pd_rollout CHECK (rollout_percentage BETWEEN 0 AND 100)
);
CREATE INDEX IF NOT EXISTS idx_pd_tenant_template ON prompt_deployment (tenant_id, template_id, active);

CREATE TABLE IF NOT EXISTS prompt_experiment (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
experiment_key VARCHAR(120) NOT NULL,
template_id UUID NOT NULL REFERENCES prompt_template(id),
variant_a_version_id UUID NOT NULL REFERENCES prompt_version(id),
variant_b_version_id UUID NOT NULL REFERENCES prompt_version(id),
traffic_split_a INTEGER NOT NULL DEFAULT 50,
status VARCHAR(24) NOT NULL DEFAULT 'RUNNING',
started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
stopped_at TIMESTAMPTZ,
CONSTRAINT chk_pe_split CHECK (traffic_split_a BETWEEN 0 AND 100),
CONSTRAINT chk_pe_status CHECK (status IN ('RUNNING','STOPPED','PROMOTED_A','PROMOTED_B'))
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_pe_tenant_key ON prompt_experiment (tenant_id, experiment_key);

CREATE TABLE IF NOT EXISTS model_routing_policy (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
policy_key VARCHAR(120) NOT NULL,
enabled BOOLEAN NOT NULL DEFAULT true,
strategy VARCHAR(40) NOT NULL,
config_json JSONB NOT NULL,
priority INTEGER NOT NULL DEFAULT 100,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_mrp_strategy CHECK (strategy IN ('COST','LATENCY','QUALITY','BALANCED','WEIGHTED'))
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_mrp_tenant_key ON model_routing_policy (tenant_id, policy_key);

CREATE TABLE IF NOT EXISTS model_fallback_policy (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
policy_key VARCHAR(120) NOT NULL,
primary_model_id UUID NOT NULL REFERENCES ai_model(id),
fallback_model_ids_json JSONB NOT NULL,
trigger_on_json JSONB,
enabled BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_mfp_tenant_key ON model_fallback_policy (tenant_id, policy_key);

CREATE TABLE IF NOT EXISTS model_health (
id UUID PRIMARY KEY,
model_id UUID NOT NULL REFERENCES ai_model(id) ON DELETE CASCADE,
observed_at TIMESTAMPTZ NOT NULL,
status VARCHAR(24) NOT NULL,
p50_latency_ms INTEGER,
p95_latency_ms INTEGER,
p99_latency_ms INTEGER,
error_rate DOUBLE PRECISION,
sample_size INTEGER,
CONSTRAINT chk_mh_status CHECK (status IN ('HEALTHY','DEGRADED','DOWN','UNKNOWN'))
);
CREATE INDEX IF NOT EXISTS idx_mh_model_time ON model_health (model_id, observed_at DESC);

CREATE TABLE IF NOT EXISTS provider_health (
id UUID PRIMARY KEY,
provider_id UUID NOT NULL REFERENCES ai_provider(id) ON DELETE CASCADE,
observed_at TIMESTAMPTZ NOT NULL,
status VARCHAR(24) NOT NULL,
error_rate DOUBLE PRECISION,
avg_latency_ms INTEGER
);
CREATE INDEX IF NOT EXISTS idx_ph_provider_time ON provider_health (provider_id, observed_at DESC);

-- RLS for tenant-scoped tables
DO $$
DECLARE
t TEXT;
BEGIN
FOR t IN SELECT unnest(ARRAY[
'prompt_template','prompt_deployment','prompt_experiment','model_routing_policy','model_fallback_policy'
]) LOOP
EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', t);
IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = t AND policyname = t || '_tenant_isolation') THEN
EXECUTE format(
'CREATE POLICY %I ON %I USING (tenant_id IS NULL OR tenant_id = current_setting(''app.tenant_id'', true)) WITH CHECK (tenant_id IS NULL OR tenant_id = current_setting(''app.tenant_id'', true))',
t || '_tenant_isolation', t
);
END IF;
END LOOP;
END $$;
