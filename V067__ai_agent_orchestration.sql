CREATE TABLE IF NOT EXISTS ai_agents (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
code VARCHAR(100) NOT NULL,
name VARCHAR(180) NOT NULL,
system_prompt VARCHAR(12000) NOT NULL,
model VARCHAR(120) NOT NULL,
status VARCHAR(20) NOT NULL,
max_steps INTEGER NOT NULL,
timeout_ms BIGINT NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
version BIGINT NOT NULL DEFAULT 0,

CONSTRAINT uk_ai_agents_tenant_code
UNIQUE (tenant_id, code),

CONSTRAINT ck_ai_agents_status
CHECK (
status IN (
'ACTIVE',
'PAUSED',
'ARCHIVED'
)
),

CONSTRAINT ck_ai_agents_max_steps
CHECK (
max_steps BETWEEN 1 AND 100
),

CONSTRAINT ck_ai_agents_timeout
CHECK (
timeout_ms BETWEEN 1000 AND 600000
)
);

CREATE INDEX IF NOT EXISTS
idx_ai_agents_tenant_status
ON ai_agents (
tenant_id,
status
);


CREATE TABLE IF NOT EXISTS ai_agent_executions (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
agent_id UUID NOT NULL,
conversation_id UUID,
idempotency_key VARCHAR(180) NOT NULL,
status VARCHAR(24) NOT NULL,
current_step INTEGER NOT NULL DEFAULT 0,
input_payload JSONB NOT NULL,
output_payload JSONB,
error_code VARCHAR(100),
error_message VARCHAR(2000),
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
started_at TIMESTAMPTZ,
completed_at TIMESTAMPTZ,
version BIGINT NOT NULL DEFAULT 0,

CONSTRAINT uk_agent_execution_idempotency
UNIQUE (
tenant_id,
idempotency_key
),

CONSTRAINT fk_agent_execution_agent
FOREIGN KEY (agent_id)
REFERENCES ai_agents(id)
ON DELETE RESTRICT,

CONSTRAINT ck_agent_execution_status
CHECK (
status IN (
'CREATED',
'RUNNING',
'WAITING_TOOL',
'COMPLETED',
'FAILED',
'CANCELLED',
'TIMED_OUT'
)
),

CONSTRAINT ck_agent_execution_step
CHECK (
current_step >= 0
)
);

CREATE INDEX IF NOT EXISTS
idx_agent_execution_agent
ON ai_agent_executions (
tenant_id,
agent_id,
created_at
);

CREATE INDEX IF NOT EXISTS
idx_agent_execution_status
ON ai_agent_executions (
tenant_id,
status
);


CREATE TABLE IF NOT EXISTS ai_agent_tool_calls (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
execution_id UUID NOT NULL,
tool_name VARCHAR(160) NOT NULL,
idempotency_key VARCHAR(180) NOT NULL,
status VARCHAR(20) NOT NULL,
arguments JSONB NOT NULL,
result_payload JSONB,
error_code VARCHAR(100),
error_message VARCHAR(2000),
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
started_at TIMESTAMPTZ,
completed_at TIMESTAMPTZ,
version BIGINT NOT NULL DEFAULT 0,

CONSTRAINT uk_agent_tool_call_idempotency
UNIQUE (
tenant_id,
execution_id,
idempotency_key
),

CONSTRAINT fk_agent_tool_call_execution
FOREIGN KEY (execution_id)
REFERENCES ai_agent_executions(id)
ON DELETE RESTRICT,

CONSTRAINT ck_agent_tool_call_status
CHECK (
status IN (
'REQUESTED',
'RUNNING',
'SUCCEEDED',
'FAILED',
'REJECTED',
'TIMED_OUT'
)
)
);

CREATE INDEX IF NOT EXISTS
idx_agent_tool_calls_execution
ON ai_agent_tool_calls (
tenant_id,
execution_id,
created_at
);

CREATE INDEX IF NOT EXISTS
idx_agent_tool_calls_status
ON ai_agent_tool_calls (
tenant_id,
status
);


ALTER TABLE ai_agents
ENABLE ROW LEVEL SECURITY;

ALTER TABLE ai_agents
FORCE ROW LEVEL SECURITY;

ALTER TABLE ai_agent_executions
ENABLE ROW LEVEL SECURITY;

ALTER TABLE ai_agent_executions
FORCE ROW LEVEL SECURITY;

ALTER TABLE ai_agent_tool_calls
ENABLE ROW LEVEL SECURITY;

ALTER TABLE ai_agent_tool_calls
FORCE ROW LEVEL SECURITY;


DROP POLICY IF EXISTS ai_agents_tenant_isolation
ON ai_agents;

CREATE POLICY ai_agents_tenant_isolation
ON ai_agents
USING (
tenant_id =
current_setting(
'app.current_tenant',
true
)::uuid
)
WITH CHECK (
tenant_id =
current_setting(
'app.current_tenant',
true
)::uuid
);


DROP POLICY IF EXISTS ai_agent_executions_tenant_isolation
ON ai_agent_executions;

CREATE POLICY ai_agent_executions_tenant_isolation
ON ai_agent_executions
USING (
tenant_id =
current_setting(
'app.current_tenant',
true
)::uuid
)
WITH CHECK (
tenant_id =
current_setting(
'app.current_tenant',
true
)::uuid
);


DROP POLICY IF EXISTS ai_agent_tool_calls_tenant_isolation
ON ai_agent_tool_calls;

CREATE POLICY ai_agent_tool_calls_tenant_isolation
ON ai_agent_tool_calls
USING (
tenant_id =
current_setting(
'app.current_tenant',
true
)::uuid
)
WITH CHECK (
tenant_id =
current_setting(
'app.current_tenant',
true
)::uuid
);
