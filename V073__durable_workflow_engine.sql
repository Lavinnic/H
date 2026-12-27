-- Stage 30: Durable Workflow Engine

CREATE TABLE IF NOT EXISTS workflow_definition (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
def_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
description VARCHAR(2000),
status VARCHAR(24) NOT NULL,
created_by VARCHAR(64),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_wf_def_status CHECK (status IN ('DRAFT','ACTIVE','DEPRECATED','ARCHIVED'))
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_wf_def_tenant_key
ON workflow_definition (tenant_id, def_key);

CREATE INDEX IF NOT EXISTS idx_wf_def_tenant_status
ON workflow_definition (tenant_id, status);

CREATE TABLE IF NOT EXISTS workflow_version (
id UUID PRIMARY KEY,
definition_id UUID NOT NULL REFERENCES workflow_definition(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
version_number INTEGER NOT NULL,
status VARCHAR(24) NOT NULL,
graph_definition JSONB NOT NULL,
checksum VARCHAR(64) NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
published_at TIMESTAMPTZ,
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_wf_ver_status CHECK (status IN ('DRAFT','ACTIVE','DEPRECATED')),
CONSTRAINT chk_wf_ver_num CHECK (version_number >= 1)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_wf_ver_def_number
ON workflow_version (definition_id, version_number);

-- Only one ACTIVE version per definition
CREATE UNIQUE INDEX IF NOT EXISTS uq_wf_ver_one_active
ON workflow_version (definition_id)
WHERE status = 'ACTIVE';

CREATE INDEX IF NOT EXISTS idx_wf_ver_tenant
ON workflow_version (tenant_id, status);

CREATE TABLE IF NOT EXISTS workflow_instance (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
definition_id UUID NOT NULL REFERENCES workflow_definition(id),
version_id UUID NOT NULL REFERENCES workflow_version(id),
business_key VARCHAR(200),
idempotency_key VARCHAR(200),
correlation_id VARCHAR(64),
trace_id VARCHAR(64),
status VARCHAR(24) NOT NULL,
current_node_key VARCHAR(120),
state_variables JSONB NOT NULL DEFAULT '{}'::jsonb,
attempt_count INTEGER NOT NULL DEFAULT 0,
max_attempts INTEGER NOT NULL DEFAULT 10,
worker_id VARCHAR(120),
lease_expires_at TIMESTAMPTZ,
started_at TIMESTAMPTZ,
completed_at TIMESTAMPTZ,
last_error_code VARCHAR(80),
last_error_message TEXT,
next_wakeup_at TIMESTAMPTZ,
created_by VARCHAR(64),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_wf_inst_status CHECK (status IN (
'PENDING','RUNNING','SUSPENDED','COMPLETED','FAILED','CANCELLED','COMPENSATING'
)),
CONSTRAINT chk_wf_inst_lease CHECK (
(status = 'RUNNING' AND lease_expires_at IS NOT NULL)
OR status <> 'RUNNING'
)
);

CREATE INDEX IF NOT EXISTS idx_wf_inst_tenant_status
ON workflow_instance (tenant_id, status);

CREATE INDEX IF NOT EXISTS idx_wf_inst_lease_expires
ON workflow_instance (status, lease_expires_at)
WHERE status = 'RUNNING';

CREATE UNIQUE INDEX IF NOT EXISTS uq_wf_inst_idempotency
ON workflow_instance (tenant_id, idempotency_key)
WHERE idempotency_key IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_wf_inst_correlation
ON workflow_instance (correlation_id)
WHERE correlation_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_wf_inst_ready
ON workflow_instance (status, next_wakeup_at, created_at)
WHERE status IN ('PENDING','SUSPENDED');

CREATE TABLE IF NOT EXISTS workflow_execution (
id UUID PRIMARY KEY,
instance_id UUID NOT NULL REFERENCES workflow_instance(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
node_key VARCHAR(120) NOT NULL,
attempt_number INTEGER NOT NULL,
worker_id VARCHAR(120),
outcome VARCHAR(24),
input_snapshot JSONB,
output_snapshot JSONB,
error_code VARCHAR(80),
error_message TEXT,
started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
finished_at TIMESTAMPTZ,
duration_ms BIGINT,
CONSTRAINT chk_wf_exec_outcome CHECK (outcome IS NULL OR outcome IN (
'SUCCEEDED','FAILED','SKIPPED','TIMED_OUT','COMPENSATED'
))
);

CREATE INDEX IF NOT EXISTS idx_wf_exec_instance
ON workflow_execution (instance_id, started_at);

CREATE INDEX IF NOT EXISTS idx_wf_exec_tenant
ON workflow_execution (tenant_id, started_at);

CREATE TABLE IF NOT EXISTS workflow_checkpoint (
id UUID PRIMARY KEY,
instance_id UUID NOT NULL REFERENCES workflow_instance(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
node_key VARCHAR(120) NOT NULL,
state_snapshot JSONB NOT NULL,
sequence_number BIGINT NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_wf_ckpt_seq CHECK (sequence_number >= 1)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_wf_ckpt_instance_seq
ON workflow_checkpoint (instance_id, sequence_number);

CREATE INDEX IF NOT EXISTS idx_wf_ckpt_instance
ON workflow_checkpoint (instance_id, created_at);

CREATE TABLE IF NOT EXISTS workflow_event (
id UUID PRIMARY KEY,
instance_id UUID NOT NULL REFERENCES workflow_instance(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
event_type VARCHAR(80) NOT NULL,
node_key VARCHAR(120),
payload JSONB,
occurred_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_wf_event_instance
ON workflow_event (instance_id, occurred_at);

CREATE INDEX IF NOT EXISTS idx_wf_event_tenant
ON workflow_event (tenant_id, occurred_at);

CREATE TABLE IF NOT EXISTS workflow_compensation (
id UUID PRIMARY KEY,
instance_id UUID NOT NULL REFERENCES workflow_instance(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
compensates_node_key VARCHAR(120) NOT NULL,
compensation_node_key VARCHAR(120) NOT NULL,
status VARCHAR(24) NOT NULL,
state_snapshot JSONB,
error_message TEXT,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
completed_at TIMESTAMPTZ,
CONSTRAINT chk_wf_comp_status CHECK (status IN ('PENDING','RUNNING','COMPLETED','FAILED','SKIPPED'))
);

CREATE INDEX IF NOT EXISTS idx_wf_comp_instance
ON workflow_compensation (instance_id, status);

-- Tenant isolation (RLS)
ALTER TABLE workflow_definition ENABLE ROW LEVEL SECURITY;
ALTER TABLE workflow_version ENABLE ROW LEVEL SECURITY;
ALTER TABLE workflow_instance ENABLE ROW LEVEL SECURITY;
ALTER TABLE workflow_execution ENABLE ROW LEVEL SECURITY;
ALTER TABLE workflow_checkpoint ENABLE ROW LEVEL SECURITY;
ALTER TABLE workflow_event ENABLE ROW LEVEL SECURITY;
ALTER TABLE workflow_compensation ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
t TEXT;
BEGIN
FOR t IN SELECT unnest(ARRAY[
'workflow_definition','workflow_version','workflow_instance',
'workflow_execution','workflow_checkpoint','workflow_event','workflow_compensation'
]) LOOP
IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = t AND policyname = t || '_tenant_isolation') THEN
EXECUTE format(
'CREATE POLICY %I ON %I USING (tenant_id = current_setting(''app.tenant_id'', true)) WITH CHECK (tenant_id = current_setting(''app.tenant_id'', true))',
t || '_tenant_isolation', t
);
END IF;
END LOOP;
END $$;

CREATE OR REPLACE FUNCTION trg_wf_inst_touch() RETURNS trigger AS $$
BEGIN
NEW.updated_at = now();
IF NEW.version = OLD.version THEN
NEW.version = OLD.version + 1;
END IF;
RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_wf_inst_touch_bi ON workflow_instance;
CREATE TRIGGER trg_wf_inst_touch_bi
BEFORE UPDATE ON workflow_instance
FOR EACH ROW EXECUTE FUNCTION trg_wf_inst_touch();
