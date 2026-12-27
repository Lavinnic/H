ALTER TABLE app.refresh_tokens
ADD COLUMN IF NOT EXISTS family_id uuid;

UPDATE app.refresh_tokens
SET family_id = id
WHERE family_id IS NULL;

ALTER TABLE app.refresh_tokens
ALTER COLUMN family_id SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS
ux_refresh_tokens_hash
ON app.refresh_tokens(token_hash);

CREATE INDEX IF NOT EXISTS
idx_refresh_tokens_family
ON app.refresh_tokens(family_id);

CREATE INDEX IF NOT EXISTS
idx_refresh_tokens_expiry
ON app.refresh_tokens(expires_at);

CREATE INDEX IF NOT EXISTS
idx_refresh_tokens_user_tenant
ON app.refresh_tokens(user_id, tenant_id);
