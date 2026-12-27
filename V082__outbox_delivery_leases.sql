ALTER TABLE outbox_events
ADD COLUMN IF NOT EXISTS
worker_id UUID;

ALTER TABLE outbox_events
ADD COLUMN IF NOT EXISTS
lease_expires_at TIMESTAMPTZ;

ALTER TABLE outbox_events
ADD COLUMN IF NOT EXISTS
attempt_count INTEGER NOT NULL DEFAULT 0;

ALTER TABLE outbox_events
ADD COLUMN IF NOT EXISTS
next_attempt_at TIMESTAMPTZ;

ALTER TABLE outbox_events
ADD COLUMN IF NOT EXISTS
last_error TEXT;

ALTER TABLE outbox_events
ADD COLUMN IF NOT EXISTS
updated_at TIMESTAMPTZ NOT NULL
DEFAULT CURRENT_TIMESTAMP;

CREATE INDEX IF NOT EXISTS
idx_outbox_claimable
ON outbox_events (
status,
next_attempt_at,
created_at
);

CREATE INDEX IF NOT EXISTS
idx_outbox_lease
ON outbox_events (
lease_expires_at
)
WHERE status = 'PROCESSING';

ALTER TABLE outbox_events
ADD CONSTRAINT ck_outbox_attempt_count
CHECK (
attempt_count >= 0
);

// ============================================================
// STAGE 36 — PART 2/3
// INBOX DEDUPLICATION / EVENT CONSUMER SAFETY
// ============================================================
