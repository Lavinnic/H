CREATE TABLE IF NOT EXISTS backup_records (
id UUID PRIMARY KEY,
status VARCHAR(16) NOT NULL,
object_reference VARCHAR(1000),
checksum VARCHAR(128),
size_bytes BIGINT NOT NULL DEFAULT 0,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
completed_at TIMESTAMPTZ,

CONSTRAINT ck_backup_status
CHECK (
status IN (
'STARTED',
'COMPLETED',
'FAILED',
'VERIFIED'
)
),

CONSTRAINT ck_backup_size
CHECK (size_bytes >= 0)
);

CREATE INDEX IF NOT EXISTS
idx_backup_records_created
ON backup_records (
created_at DESC
);

// ============================================================
// STAGE 39 — PART 2/3
// BACKUP VERIFICATION / CHECKSUM / RESTORE DRILL
// ============================================================
