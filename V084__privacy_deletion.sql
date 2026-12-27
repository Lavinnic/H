CREATE TABLE IF NOT EXISTS privacy_deletion_requests (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
user_id UUID NOT NULL,
requested_at TIMESTAMPTZ NOT NULL,
execute_after TIMESTAMPTZ NOT NULL,
executed_at TIMESTAMPTZ,
status VARCHAR(16) NOT NULL,
reason VARCHAR(1000),

CONSTRAINT ck_privacy_deletion_status
CHECK (
status IN (
'PENDING',
'PROCESSING',
'COMPLETED',
'CANCELLED',
'FAILED'
)
)
);

CREATE INDEX IF NOT EXISTS
idx_privacy_deletion_pending
ON privacy_deletion_requests (
execute_after
)
WHERE status = 'PENDING';

ALTER TABLE privacy_deletion_requests
ENABLE ROW LEVEL SECURITY;

ALTER TABLE privacy_deletion_requests
FORCE ROW LEVEL SECURITY;

CREATE POLICY privacy_deletion_tenant_isolation
ON privacy_deletion_requests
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
// STAGE 38 — PART 2/3
// PRIVACY JOB / PAGINATED CLEANUP / SAFE ANONYMIZATION
// ============================================================
