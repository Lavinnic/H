CREATE TABLE IF NOT EXISTS security_audit_events (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
actor_id UUID,
target_id UUID,
action VARCHAR(64) NOT NULL,
severity VARCHAR(16) NOT NULL,
resource_type VARCHAR(120),
resource_id VARCHAR(255),
metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
trace_id VARCHAR(128),
request_id VARCHAR(128),
ip_hash VARCHAR(128),
user_agent_hash VARCHAR(128),
occurred_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

CONSTRAINT ck_security_audit_severity
CHECK (
severity IN (
'INFO',
'NOTICE',
'WARNING',
'HIGH',
'CRITICAL'
)
)
);

CREATE INDEX IF NOT EXISTS
idx_security_audit_tenant_time
ON security_audit_events (
tenant_id,
occurred_at DESC
);

CREATE INDEX IF NOT EXISTS
idx_security_audit_trace
ON security_audit_events (
trace_id,
occurred_at DESC
);

CREATE INDEX IF NOT EXISTS
idx_security_audit_action
ON security_audit_events (
tenant_id,
action,
occurred_at DESC
);

CREATE INDEX IF NOT EXISTS
idx_security_audit_target
ON security_audit_events (
tenant_id,
target_id,
occurred_at DESC
);

ALTER TABLE security_audit_events
ENABLE ROW LEVEL SECURITY;

ALTER TABLE security_audit_events
FORCE ROW LEVEL SECURITY;

CREATE POLICY security_audit_tenant_isolation
ON security_audit_events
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

// ============================================================
// STAGE 34 — PART 2/3
// STRUCTURED ERROR MODEL / API CONTRACT / ERROR TRACEABILITY
// ============================================================
