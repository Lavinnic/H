CREATE TABLE IF NOT EXISTS app.outbox_events (
id uuid PRIMARY KEY,
tenant_id uuid NOT NULL,
aggregate_type varchar(120) NOT NULL,
aggregate_id uuid NOT NULL,
event_type varchar(200) NOT NULL,
payload text NOT NULL,
created_at timestamptz NOT NULL,
available_at timestamptz NOT NULL,
published_at timestamptz NULL,
attempts integer NOT NULL DEFAULT 0,
last_error text NULL,
version bigint NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS
idx_outbox_publish_queue_v2
ON app.outbox_events(
published_at,
available_at,
created_at
);

CREATE TABLE IF NOT EXISTS app.inbox_messages (
id uuid PRIMARY KEY,
consumer_name varchar(150) NOT NULL,
event_id uuid NOT NULL,
tenant_id uuid NOT NULL,
processed_at timestamptz NOT NULL,
CONSTRAINT uk_inbox_consumer_event
UNIQUE (consumer_name,event_id)
);

CREATE INDEX IF NOT EXISTS
idx_inbox_tenant_processed
ON app.inbox_messages(
tenant_id,
processed_at
);
