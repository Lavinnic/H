CREATE TABLE IF NOT EXISTS crypto_keys (
id UUID PRIMARY KEY,
purpose VARCHAR(32) NOT NULL,
key_version INTEGER NOT NULL,
status VARCHAR(16) NOT NULL,
external_key_reference VARCHAR(512) NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
activated_at TIMESTAMPTZ,
retired_at TIMESTAMPTZ,

CONSTRAINT uq_crypto_keys_purpose_version
UNIQUE (
purpose,
key_version
),

CONSTRAINT ck_crypto_keys_version
CHECK (key_version > 0),

CONSTRAINT ck_crypto_keys_status
CHECK (
status IN (
'ACTIVE',
'RETIRED',
'REVOKED'
)
)
);

CREATE UNIQUE INDEX IF NOT EXISTS
uq_crypto_keys_one_active
ON crypto_keys (
purpose
)
WHERE status = 'ACTIVE';

// ============================================================
// STAGE 35 — PART 2/3
// API KEY SECURITY / HASH-ONLY STORAGE / ROTATION
// ============================================================
