CREATE TABLE IF NOT EXISTS distributed_jobs (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
job_type VARCHAR(48) NOT NULL,
priority VARCHAR(16) NOT NULL,
status VARCHAR(16) NOT NULL,
payload JSONB NOT NULL,
attempt_count INTEGER NOT NULL DEFAULT 0,
max_attempts INTEGER NOT NULL DEFAULT 8,
next_attempt_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
claimed_by UUID,
lease_expires_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
version BIGINT NOT NULL DEFAULT 0,

CONSTRAINT ck_distributed_job_priority
CHECK (
priority IN (
'CRITICAL',
'HIGH',
'NORMAL',
'LOW',
'BULK'
)
),

CONSTRAINT ck_distributed_job_status
CHECK (
status IN (
'PENDING',
'CLAIMED',
'RUNNING',
'SUCCEEDED',
'FAILED',
'RETRYING',
'DEAD',
'CANCELLED'
)
),

CONSTRAINT ck_distributed_job_attempts
CHECK (
attempt_count >= 0
AND max_attempts BETWEEN 1 AND 100
)
);

CREATE INDEX IF NOT EXISTS
idx_distributed_jobs_claim
ON distributed_jobs (
status,
priority,
next_attempt_at,
created_at
);

CREATE INDEX IF NOT EXISTS
idx_distributed_jobs_tenant
ON distributed_jobs (
tenant_id,
status,
created_at
);

CREATE INDEX IF NOT EXISTS
idx_distributed_jobs_lease
ON distributed_jobs (
lease_expires_at
);

ALTER TABLE distributed_jobs
ENABLE ROW LEVEL SECURITY;

ALTER TABLE distributed_jobs
FORCE ROW LEVEL SECURITY;

CREATE POLICY distributed_jobs_tenant_isolation
ON distributed_jobs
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

// STAGE 29 — PART 1/3
// CONTINUATION// ============================================================
// STAGE 29 — PART 2/3
// DISTRIBUTED JOB ORCHESTRATION
// ATOMIC CLAIM / LEASE / RETRY / DEAD-LETTER HARDENING
// ============================================================
