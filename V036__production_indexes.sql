CREATE INDEX IF NOT EXISTS
idx_refresh_tokens_active_user
ON app.refresh_tokens(user_id, tenant_id, expires_at)
WHERE revoked_at IS NULL
AND used_at IS NULL;

CREATE INDEX IF NOT EXISTS
idx_idempotency_active
ON app.idempotency_keys(tenant_id, expires_at)
WHERE status = 'PROCESSING';

CREATE INDEX IF NOT EXISTS
idx_outbox_publish_queue
ON app.outbox_events(available_at, id)
WHERE published_at IS NULL;

CREATE INDEX IF NOT EXISTS
idx_outbox_dead_letters
ON app.outbox_events(attempts, available_at)
WHERE published_at IS NULL
AND attempts >= 10;
