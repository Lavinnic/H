CREATE TABLE IF NOT EXISTS session_families (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,
user_id UUID NOT NULL,
status VARCHAR(32) NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
revoked_at TIMESTAMPTZ,
version BIGINT NOT NULL DEFAULT 0,

CONSTRAINT ck_session_families_status
CHECK (
status IN (
'ACTIVE',
'REVOKED',
'COMPROMISED',
'EXPIRED'
)
)
);

CREATE TABLE IF NOT EXISTS session_family_members (
id UUID PRIMARY KEY,
family_id UUID NOT NULL,
refresh_token_hash VARCHAR(128) NOT NULL,
issued_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
consumed_at TIMESTAMPTZ,
revoked_at TIMESTAMPTZ,
sequence_number BIGINT NOT NULL,
version BIGINT NOT NULL DEFAULT 0,

CONSTRAINT fk_session_family_members_family
FOREIGN KEY (family_id)
REFERENCES session_families(id)
ON DELETE CASCADE,

CONSTRAINT uq_session_family_members_hash
UNIQUE (refresh_token_hash),

CONSTRAINT uq_session_family_members_sequence
UNIQUE (
family_id,
sequence_number
),

CONSTRAINT ck_session_family_members_sequence
CHECK (sequence_number > 0)
);

CREATE INDEX IF NOT EXISTS
idx_session_family_members_family_seq
ON session_family_members (
family_id,
sequence_number DESC
);

CREATE INDEX IF NOT EXISTS
idx_session_families_tenant_user
ON session_families (
tenant_id,
user_id,
status
);

ALTER TABLE session_families
ENABLE ROW LEVEL SECURITY;

ALTER TABLE session_families
FORCE ROW LEVEL SECURITY;

CREATE POLICY session_families_tenant_isolation
ON session_families
USING (
tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
)
WITH CHECK (
tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
);

ALTER TABLE session_family_members
ENABLE ROW LEVEL SECURITY;

ALTER TABLE session_family_members
FORCE ROW LEVEL SECURITY;

CREATE POLICY session_family_members_tenant_isolation
ON session_family_members
USING (
EXISTS (
SELECT 1
FROM session_families f
WHERE f.id =
session_family_members.family_id
AND f.tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
)
)
WITH CHECK (
EXISTS (
SELECT 1
FROM session_families f
WHERE f.id =
session_family_members.family_id
AND f.tenant_id =
NULLIF(
current_setting(
'app.current_tenant',
true
),
''
)::uuid
)
);

// ============================================================
// STAGE 31 — PART 3/3
// DEVICE TRUST / SESSION REVOCATION / SECURITY EVENTS
// ============================================================
