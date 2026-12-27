CREATE INDEX IF NOT EXISTS
idx_outbox_retention
ON app.outbox_events(published_at)
WHERE published_at IS NOT NULL;

CREATE INDEX IF NOT EXISTS
idx_inbox_retention
ON app.inbox_messages(processed_at);

CREATE INDEX IF NOT EXISTS
idx_ai_usage_retention
ON app.ai_usage_records(created_at);
