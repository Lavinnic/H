-- Stage 35: Enterprise Identity / IAM 2.0

CREATE TABLE IF NOT EXISTS iam_user (
id UUID PRIMARY KEY,
email VARCHAR(320) NOT NULL,
email_verified BOOLEAN NOT NULL DEFAULT false,
password_hash VARCHAR(255),
password_changed_at TIMESTAMPTZ,
display_name VARCHAR(200),
primary_tenant_id VARCHAR(64),
status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
failed_login_count INTEGER NOT NULL DEFAULT 0,
locked_until TIMESTAMPTZ,
mfa_enabled BOOLEAN NOT NULL DEFAULT false,
last_login_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_iam_user_status CHECK (status IN ('PENDING','ACTIVE','LOCKED','DISABLED','DELETED')),
CONSTRAINT chk_iam_user_email_len CHECK (length(email) >= 3)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_user_email ON iam_user (lower(email));
CREATE INDEX IF NOT EXISTS idx_iam_user_status ON iam_user (status);
CREATE INDEX IF NOT EXISTS idx_iam_user_tenant ON iam_user (primary_tenant_id);

CREATE TABLE IF NOT EXISTS iam_organization (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
slug VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
parent_org_id UUID REFERENCES iam_organization(id),
enabled BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_org_slug ON iam_organization (tenant_id, slug);

CREATE TABLE IF NOT EXISTS iam_role (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64),
role_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
system_role BOOLEAN NOT NULL DEFAULT false,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_role_tenant_key
ON iam_role (COALESCE(tenant_id, ''), role_key);

CREATE TABLE IF NOT EXISTS iam_permission (
id UUID PRIMARY KEY,
permission_key VARCHAR(200) NOT NULL,
description VARCHAR(1000),
category VARCHAR(80),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_perm_key ON iam_permission (permission_key);

CREATE TABLE IF NOT EXISTS iam_role_permission (
id UUID PRIMARY KEY,
role_id UUID NOT NULL REFERENCES iam_role(id) ON DELETE CASCADE,
permission_id UUID NOT NULL REFERENCES iam_permission(id) ON DELETE CASCADE,
granted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
granted_by VARCHAR(64)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_rp_role_perm ON iam_role_permission (role_id, permission_id);
CREATE INDEX IF NOT EXISTS idx_iam_rp_perm ON iam_role_permission (permission_id);

CREATE TABLE IF NOT EXISTS iam_group (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
group_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_group_tenant_key ON iam_group (tenant_id, group_key);

CREATE TABLE IF NOT EXISTS iam_membership (
id UUID PRIMARY KEY,
user_id UUID NOT NULL REFERENCES iam_user(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
organization_id UUID REFERENCES iam_organization(id),
status VARCHAR(24) NOT NULL DEFAULT 'INVITED',
joined_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_iam_mem_status CHECK (status IN ('INVITED','ACTIVE','SUSPENDED','REMOVED'))
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_mem_user_tenant ON iam_membership (user_id, tenant_id);
CREATE INDEX IF NOT EXISTS idx_iam_mem_tenant ON iam_membership (tenant_id);

CREATE TABLE IF NOT EXISTS iam_user_role_assignment (
id UUID PRIMARY KEY,
user_id UUID NOT NULL REFERENCES iam_user(id) ON DELETE CASCADE,
role_id UUID NOT NULL REFERENCES iam_role(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
assigned_at TIMESTAMPTZ NOT NULL DEFAULT now(),
assigned_by VARCHAR(64)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_ura ON iam_user_role_assignment (user_id, role_id, tenant_id);
CREATE INDEX IF NOT EXISTS idx_iam_ura_role ON iam_user_role_assignment (role_id);

CREATE TABLE IF NOT EXISTS iam_refresh_token_family (
id UUID PRIMARY KEY,
user_id UUID NOT NULL REFERENCES iam_user(id) ON DELETE CASCADE,
tenant_id VARCHAR(64),
device_id VARCHAR(120),
current_generation INTEGER NOT NULL DEFAULT 1,
revoked BOOLEAN NOT NULL DEFAULT false,
revoked_reason VARCHAR(120),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_iam_rtf_user ON iam_refresh_token_family (user_id);
CREATE INDEX IF NOT EXISTS idx_iam_rtf_revoked ON iam_refresh_token_family (revoked);

CREATE TABLE IF NOT EXISTS iam_refresh_token_record (
id UUID PRIMARY KEY,
family_id UUID NOT NULL REFERENCES iam_refresh_token_family(id) ON DELETE CASCADE,
user_id UUID NOT NULL,
tenant_id VARCHAR(64),
token_hash VARCHAR(128) NOT NULL,
generation INTEGER NOT NULL,
consumed BOOLEAN NOT NULL DEFAULT false,
consumed_at TIMESTAMPTZ,
replaced_by_token_hash VARCHAR(128),
expires_at TIMESTAMPTZ NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_rtr_hash ON iam_refresh_token_record (token_hash);
CREATE INDEX IF NOT EXISTS idx_iam_rtr_family ON iam_refresh_token_record (family_id, generation);

CREATE TABLE IF NOT EXISTS iam_device (
id UUID PRIMARY KEY,
user_id UUID NOT NULL REFERENCES iam_user(id) ON DELETE CASCADE,
fingerprint VARCHAR(200) NOT NULL,
user_agent VARCHAR(500),
ip_address VARCHAR(64),
trusted BOOLEAN NOT NULL DEFAULT false,
last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now(),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_device_user_fp ON iam_device (user_id, fingerprint);

CREATE TABLE IF NOT EXISTS iam_login_attempt (
id UUID PRIMARY KEY,
email VARCHAR(320),
user_id UUID,
ip_address VARCHAR(64),
user_agent VARCHAR(500),
outcome VARCHAR(32) NOT NULL,
attempted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_iam_la_outcome CHECK (outcome IN (
'SUCCESS','BAD_CREDENTIALS','LOCKED','MFA_REQUIRED','MFA_FAILED','DISABLED'
))
);
CREATE INDEX IF NOT EXISTS idx_iam_la_email_time ON iam_login_attempt (email, attempted_at DESC);
CREATE INDEX IF NOT EXISTS idx_iam_la_ip_time ON iam_login_attempt (ip_address, attempted_at DESC);

CREATE TABLE IF NOT EXISTS iam_mfa_credential (
id UUID PRIMARY KEY,
user_id UUID NOT NULL REFERENCES iam_user(id) ON DELETE CASCADE,
credential_type VARCHAR(32) NOT NULL,
label VARCHAR(200),
secret_encrypted TEXT,
public_key_cose TEXT,
credential_id VARCHAR(500),
sign_count BIGINT NOT NULL DEFAULT 0,
code_hash VARCHAR(128),
active BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
last_used_at TIMESTAMPTZ,
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_iam_mfa_type CHECK (credential_type IN ('TOTP','WEBAUTHN','RECOVERY_CODE'))
);
CREATE INDEX IF NOT EXISTS idx_iam_mfa_user_type ON iam_mfa_credential (user_id, credential_type);
CREATE INDEX IF NOT EXISTS idx_iam_mfa_cred_id ON iam_mfa_credential (credential_id);

CREATE TABLE IF NOT EXISTS iam_recovery_code (
id UUID PRIMARY KEY,
user_id UUID NOT NULL REFERENCES iam_user(id) ON DELETE CASCADE,
code_hash VARCHAR(128) NOT NULL,
used BOOLEAN NOT NULL DEFAULT false,
used_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_rc_hash ON iam_recovery_code (code_hash);
CREATE INDEX IF NOT EXISTS idx_iam_rc_user ON iam_recovery_code (user_id, used);

CREATE TABLE IF NOT EXISTS iam_session (
id UUID PRIMARY KEY,
user_id UUID NOT NULL REFERENCES iam_user(id) ON DELETE CASCADE,
tenant_id VARCHAR(64),
device_id UUID REFERENCES iam_device(id),
refresh_token_family_id UUID REFERENCES iam_refresh_token_family(id),
ip_address VARCHAR(64),
user_agent VARCHAR(500),
risk_score INTEGER,
active BOOLEAN NOT NULL DEFAULT true,
revoked_reason VARCHAR(120),
last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now(),
expires_at TIMESTAMPTZ NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_iam_session_user ON iam_session (user_id, active);
CREATE INDEX IF NOT EXISTS idx_iam_session_expires ON iam_session (expires_at);

CREATE TABLE IF NOT EXISTS iam_service_account (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
sa_key VARCHAR(120) NOT NULL,
display_name VARCHAR(240) NOT NULL,
enabled BOOLEAN NOT NULL DEFAULT true,
created_by VARCHAR(64),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_sa_tenant_key ON iam_service_account (tenant_id, sa_key);

CREATE TABLE IF NOT EXISTS iam_api_key (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
service_account_id UUID REFERENCES iam_service_account(id),
created_by_user_id UUID REFERENCES iam_user(id),
key_prefix VARCHAR(24) NOT NULL,
key_hash VARCHAR(128) NOT NULL,
label VARCHAR(200),
scopes_json JSONB,
enabled BOOLEAN NOT NULL DEFAULT true,
last_used_at TIMESTAMPTZ,
expires_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_ak_hash ON iam_api_key (key_hash);
CREATE INDEX IF NOT EXISTS idx_iam_ak_tenant ON iam_api_key (tenant_id, enabled);
CREATE INDEX IF NOT EXISTS idx_iam_ak_prefix ON iam_api_key (key_prefix);

CREATE TABLE IF NOT EXISTS iam_oauth_client (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64),
client_id VARCHAR(120) NOT NULL,
client_secret_hash VARCHAR(128),
redirect_uris_json JSONB,
grant_types_json JSONB,
scopes_json JSONB,
public_client BOOLEAN NOT NULL DEFAULT false,
enabled BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_iam_oc_client_id ON iam_oauth_client (client_id);

-- RLS for tenant-scoped tables
DO $$
DECLARE
t TEXT;
BEGIN
FOR t IN SELECT unnest(ARRAY[
'iam_organization','iam_role','iam_group','iam_membership','iam_user_role_assignment',
'iam_service_account','iam_api_key','iam_oauth_client'
]) LOOP
EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', t);
IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = t AND policyname = t || '_tenant_isolation') THEN
EXECUTE format(
'CREATE POLICY %I ON %I USING (tenant_id IS NULL OR tenant_id = current_setting(''app.tenant_id'', true)) WITH CHECK (tenant_id IS NULL OR tenant_id = current_setting(''app.tenant_id'', true))',
t || '_tenant_isolation', t
);
END IF;
END LOOP;
END $$;

CREATE OR REPLACE FUNCTION trg_iam_user_touch() RETURNS trigger AS $$
BEGIN
NEW.updated_at = now();
IF NEW.version = OLD.version THEN
NEW.version = OLD.version + 1;
END IF;
RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_iam_user_touch_bi ON iam_user;
CREATE TRIGGER trg_iam_user_touch_bi
BEFORE UPDATE ON iam_user
FOR EACH ROW EXECUTE FUNCTION trg_iam_user_touch();
