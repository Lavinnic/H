ALTER TABLE app.ai_usage_records
ADD CONSTRAINT chk_ai_usage_input_tokens
CHECK (input_tokens >= 0);

ALTER TABLE app.ai_usage_records
ADD CONSTRAINT chk_ai_usage_output_tokens
CHECK (output_tokens >= 0);

ALTER TABLE app.ai_usage_records
ADD CONSTRAINT chk_ai_usage_latency
CHECK (latency_ms >= 0);

ALTER TABLE app.outbox_events
ADD CONSTRAINT chk_outbox_attempts
CHECK (attempts >= 0);

ALTER TABLE app.outbox_events
ADD CONSTRAINT chk_outbox_dates
CHECK (
available_at >= created_at
);

ALTER TABLE app.inbox_messages
ADD CONSTRAINT chk_inbox_dates
CHECK (
processed_at IS NOT NULL
);

STAGE 22 COMPLETESTAGE 23 — EVENT BUS / KAFKA / WALLET LEDGER / BILLING / USAGE QUOTA
