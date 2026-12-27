-- Stage 33: AI Evaluation / Observability

CREATE TABLE IF NOT EXISTS ai_eval_dataset (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64),
dataset_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
description VARCHAR(1000),
created_by VARCHAR(64),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_aed_tenant_key
ON ai_eval_dataset (COALESCE(tenant_id, ''), dataset_key);

CREATE TABLE IF NOT EXISTS ai_eval_dataset_version (
id UUID PRIMARY KEY,
dataset_id UUID NOT NULL REFERENCES ai_eval_dataset(id) ON DELETE CASCADE,
tenant_id VARCHAR(64),
version_number INTEGER NOT NULL,
case_count INTEGER NOT NULL DEFAULT 0,
checksum VARCHAR(64) NOT NULL,
frozen BOOLEAN NOT NULL DEFAULT false,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_aedv_version CHECK (version_number >= 1)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_aedv_dataset_version
ON ai_eval_dataset_version (dataset_id, version_number);

CREATE TABLE IF NOT EXISTS ai_eval_case (
id UUID PRIMARY KEY,
dataset_version_id UUID NOT NULL REFERENCES ai_eval_dataset_version(id) ON DELETE CASCADE,
tenant_id VARCHAR(64),
case_index INTEGER NOT NULL,
input_payload JSONB NOT NULL,
expected_output JSONB,
tags_json JSONB,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_aec_index CHECK (case_index >= 0)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_aec_version_index
ON ai_eval_case (dataset_version_id, case_index);
CREATE INDEX IF NOT EXISTS idx_aec_tenant ON ai_eval_case (tenant_id);

CREATE TABLE IF NOT EXISTS ai_eval_run (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
dataset_version_id UUID NOT NULL REFERENCES ai_eval_dataset_version(id),
model_id UUID REFERENCES ai_model(id),
prompt_version_id UUID REFERENCES prompt_version(id),
status VARCHAR(24) NOT NULL,
total_cases INTEGER NOT NULL DEFAULT 0,
completed_cases INTEGER NOT NULL DEFAULT 0,
failed_cases INTEGER NOT NULL DEFAULT 0,
threshold_config_json JSONB,
aggregate_metrics_json JSONB,
regression_detected BOOLEAN NOT NULL DEFAULT false,
started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
completed_at TIMESTAMPTZ,
started_by VARCHAR(64),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_aer_status CHECK (status IN ('PENDING','RUNNING','COMPLETED','FAILED','CANCELLED'))
);
CREATE INDEX IF NOT EXISTS idx_aer_tenant_status ON ai_eval_run (tenant_id, status);
CREATE INDEX IF NOT EXISTS idx_aer_dataset ON ai_eval_run (dataset_version_id);

CREATE TABLE IF NOT EXISTS ai_eval_result (
id UUID PRIMARY KEY,
run_id UUID NOT NULL REFERENCES ai_eval_run(id) ON DELETE CASCADE,
case_id UUID NOT NULL REFERENCES ai_eval_case(id),
tenant_id VARCHAR(64) NOT NULL,
actual_output JSONB,
score DOUBLE PRECISION NOT NULL DEFAULT 0,
passed BOOLEAN NOT NULL DEFAULT false,
latency_ms BIGINT,
input_tokens INTEGER,
output_tokens INTEGER,
cost_micros BIGINT,
hallucination_signal DOUBLE PRECISION,
error_message TEXT,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_aerun_score CHECK (score BETWEEN 0 AND 1)
);
CREATE INDEX IF NOT EXISTS idx_aerun_run_case ON ai_eval_result (run_id, case_id);
CREATE INDEX IF NOT EXISTS idx_aerun_tenant ON ai_eval_result (tenant_id);

-- Tenant isolation
DO $$
DECLARE
t TEXT;
BEGIN
FOR t IN SELECT unnest(ARRAY[
'ai_eval_dataset','ai_eval_dataset_version','ai_eval_case','ai_eval_run','ai_eval_result'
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
