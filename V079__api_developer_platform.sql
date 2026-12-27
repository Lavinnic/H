-- Stage 36: API Platform / Developer Platform

CREATE TABLE IF NOT EXISTS apipf_client (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
client_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
contact_email VARCHAR(320),
plan_id UUID,
enabled BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_apipf_client_tenant_key ON apipf_client (tenant_id, client_key);

CREATE TABLE IF NOT EXISTS apipf_plan (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
plan_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
requests_per_minute INTEGER NOT NULL DEFAULT 60,
requests_per_day BIGINT NOT NULL DEFAULT 100000,
burst_size INTEGER NOT NULL DEFAULT 20,
scopes_json JSONB,
enabled BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_apipf_plan_rpm CHECK (requests_per_minute >= 0),
CONSTRAINT chk_apipf_plan_rpd CHECK (requests_per_day >= 0),
CONSTRAINT chk_apipf_plan_burst CHECK (burst_size >= 0)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_apipf_plan_tenant_key ON apipf_plan (tenant_id, plan_key);

CREATE TABLE IF NOT EXISTS apipf_webhook_subscription (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
client_id UUID NOT NULL REFERENCES apipf_client(id) ON DELETE CASCADE,
sub_key VARCHAR(120) NOT NULL,
target_url VARCHAR(1000) NOT NULL,
secret_hash VARCHAR(128) NOT NULL,
secret_encrypted TEXT NOT NULL,
event_types_json JSONB NOT NULL,
enabled BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_apipf_whsub_tenant_key ON apipf_webhook_subscription (tenant_id, sub_key);
CREATE INDEX IF NOT EXISTS idx_apipf_whsub_client ON apipf_webhook_subscription (client_id);

CREATE TABLE IF NOT EXISTS apipf_webhook_delivery (
id UUID PRIMARY KEY,
subscription_id UUID NOT NULL REFERENCES apipf_webhook_subscription(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
event_type VARCHAR(120) NOT NULL,
idempotency_key VARCHAR(200) NOT NULL,
payload JSONB NOT NULL,
signature VARCHAR(200) NOT NULL,
status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
attempt_count INTEGER NOT NULL DEFAULT 0,
max_attempts INTEGER NOT NULL DEFAULT 8,
last_http_status INTEGER,
last_error TEXT,
scheduled_at TIMESTAMPTZ NOT NULL DEFAULT now(),
delivered_at TIMESTAMPTZ,
dead_lettered_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_apipf_whdel_status CHECK (status IN ('PENDING','IN_FLIGHT','DELIVERED','FAILED','DEAD_LETTER'))
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_apipf_whdel_idem
ON apipf_webhook_delivery (subscription_id, idempotency_key);
CREATE INDEX IF NOT EXISTS idx_apipf_whdel_ready
ON apipf_webhook_delivery (status, scheduled_at) WHERE status = 'PENDING';
CREATE INDEX IF NOT EXISTS idx_apipf_whdel_tenant_time ON apipf_webhook_delivery (tenant_id, created_at);

CREATE TABLE IF NOT EXISTS apipf_idempotency_key (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
idem_key VARCHAR(200) NOT NULL,
request_hash VARCHAR(128) NOT NULL,
response_status INTEGER,
response_body TEXT,
completed BOOLEAN NOT NULL DEFAULT false,
expires_at TIMESTAMPTZ NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_apipf_idem_key ON apipf_idempotency_key (tenant_id, idem_key);
CREATE INDEX IF NOT EXISTS idx_apipf_idem_expires ON apipf_idempotency_key (expires_at);

-- RLS
DO $$
DECLARE
t TEXT;
BEGIN
FOR t IN SELECT unnest(ARRAY[
'apipf_client','apipf_plan','apipf_webhook_subscription','apipf_webhook_delivery','apipf_idempotency_key'
]) LOOP
EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', t);
IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = t AND policyname = t || '_tenant_isolation') THEN
EXECUTE format(
'CREATE POLICY %I ON %I USING (tenant_id = current_setting(''app.tenant_id'', true)) WITH CHECK (tenant_id = current_setting(''app.tenant_id'', true))',
t || '_tenant_isolation', t
);
END IF;
END LOOP;
END $$;
