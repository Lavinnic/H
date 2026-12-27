// ============================================================

CREATE TABLE IF NOT EXISTS refresh_tokens
(
id UUID PRIMARY KEY,
user_id UUID NOT NULL,
tenant_id UUID NOT NULL,
token_hash VARCHAR(128) NOT NULL UNIQUE,
family_id UUID NOT NULL,
parent_token_id UUID NULL,
issued_at TIMESTAMPTZ NOT NULL,
expires_at TIMESTAMPTZ NOT NULL,
used_at TIMESTAMPTZ NULL,
revoked_at TIMESTAMPTZ NULL,
replaced_by UUID NULL,
created_ip VARCHAR(64) NULL,
user_agent VARCHAR(1024) NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_refresh_family
ON refresh_tokens (family_id);

CREATE INDEX IF NOT EXISTS idx_refresh_user
ON refresh_tokens (user_id);

CREATE INDEX IF NOT EXISTS idx_refresh_expires
ON refresh_tokens (expires_at);

CREATE INDEX IF NOT EXISTS idx_refresh_active
ON refresh_tokens (user_id, expires_at)
WHERE revoked_at IS NULL
AND used_at IS NULL;

ALTER TABLE refresh_tokens
ADD CONSTRAINT fk_refresh_parent
FOREIGN KEY (parent_token_id)
REFERENCES refresh_tokens(id)
ON DELETE SET NULL;

ALTER TABLE refresh_tokens
ADD CONSTRAINT fk_refresh_replacement
FOREIGN KEY (replaced_by)
REFERENCES refresh_tokens(id)
ON DELETE SET NULL;


// ============================================================
