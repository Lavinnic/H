-- Baseline IAM roles and permissions. Idempotent seed.

INSERT INTO iam_permission (id, permission_key, description, category)
VALUES
(gen_random_uuid(), 'ai:policy:evaluate', 'Evaluate AI policy decisions', 'ai'),
(gen_random_uuid(), 'ai:catalog:read', 'Read AI model catalog', 'ai'),
(gen_random_uuid(), 'ai:prompt:read', 'Read prompt templates', 'ai'),
(gen_random_uuid(), 'ai:prompt:write', 'Write prompt templates', 'ai'),
(gen_random_uuid(), 'ai:prompt:publish', 'Publish prompt versions', 'ai'),
(gen_random_uuid(), 'ai:eval:read', 'Read evaluations', 'ai'),
(gen_random_uuid(), 'ai:eval:write', 'Write evaluation datasets', 'ai'),
(gen_random_uuid(), 'ai:eval:run', 'Run evaluations', 'ai'),
(gen_random_uuid(), 'job:submit', 'Submit distributed jobs', 'jobs'),
(gen_random_uuid(), 'job:read', 'Read job status', 'jobs'),
(gen_random_uuid(), 'job:cancel', 'Cancel jobs', 'jobs'),
(gen_random_uuid(), 'workflow:start', 'Start workflow instances', 'workflow'),
(gen_random_uuid(), 'workflow:read', 'Read workflow instances', 'workflow'),
(gen_random_uuid(), 'workflow:cancel', 'Cancel workflow instances', 'workflow'),
(gen_random_uuid(), 'rag:read', 'Search RAG index', 'rag'),
(gen_random_uuid(), 'rag:write', 'Ingest documents', 'rag'),
(gen_random_uuid(), 'finance:journal:post', 'Post journal entries', 'finance'),
(gen_random_uuid(), 'finance:journal:reverse', 'Reverse journal entries', 'finance'),
(gen_random_uuid(), 'finance:invoice:write', 'Write invoices', 'finance'),
(gen_random_uuid(), 'finance:payment:write', 'Write payments', 'finance'),
(gen_random_uuid(), 'commerce:checkout', 'Perform checkout', 'commerce'),
(gen_random_uuid(), 'commerce:inventory:write', 'Write inventory', 'commerce'),
(gen_random_uuid(), 'apipf:webhook:write', 'Manage webhook subscriptions', 'apipf'),
(gen_random_uuid(), 'iam:mfa:write', 'Enroll and verify MFA', 'iam'),
(gen_random_uuid(), 'iam:apikey:write', 'Issue API keys', 'iam'),
(gen_random_uuid(), 'global:route:read', 'Read region routing decisions', 'global'),
(gen_random_uuid(), 'compliance:readiness:run', 'Run production readiness gate', 'compliance')
ON CONFLICT (permission_key) DO NOTHING;

INSERT INTO iam_role (id, tenant_id, role_key, display_name, system_role)
VALUES
(gen_random_uuid(), NULL, 'tenant_admin', 'Tenant Administrator', true),
(gen_random_uuid(), NULL, 'developer', 'Developer', true),
(gen_random_uuid(), NULL, 'operator', 'Operator', true),
(gen_random_uuid(), NULL, 'finance_controller', 'Finance Controller', true),
(gen_random_uuid(), NULL, 'compliance_officer', 'Compliance Officer', true)
ON CONFLICT DO NOTHING;

-- tenant_admin gets every permission
INSERT INTO iam_role_permission (id, role_id, permission_id, granted_by)
SELECT gen_random_uuid(), r.id, p.id, 'system'
FROM iam_role r
CROSS JOIN iam_permission p
WHERE r.role_key = 'tenant_admin'
ON CONFLICT (role_id, permission_id) DO NOTHING;

-- developer: AI + jobs + workflow + rag + commerce + apipf (read/write)
INSERT INTO iam_role_permission (id, role_id, permission_id, granted_by)
SELECT gen_random_uuid(), r.id, p.id, 'system'
FROM iam_role r CROSS JOIN iam_permission p
WHERE r.role_key = 'developer'
AND p.permission_key IN (
'ai:catalog:read','ai:prompt:read','ai:prompt:write','ai:prompt:publish',
'ai:eval:read','ai:eval:write','ai:eval:run',
'job:submit','job:read','job:cancel',
'workflow:start','workflow:read','workflow:cancel',
'rag:read','rag:write',
'commerce:checkout','commerce:inventory:write',
'apipf:webhook:write','iam:mfa:write','iam:apikey:write'
)
ON CONFLICT (role_id, permission_id) DO NOTHING;

-- operator: broad read + ops
INSERT INTO iam_role_permission (id, role_id, permission_id, granted_by)
SELECT gen_random_uuid(), r.id, p.id, 'system'
FROM iam_role r CROSS JOIN iam_permission p
WHERE r.role_key = 'operator'
AND p.permission_key IN (
'job:read','job:cancel','workflow:read','workflow:cancel',
'rag:read','ai:catalog:read','global:route:read','compliance:readiness:run'
)
ON CONFLICT (role_id, permission_id) DO NOTHING;

-- finance_controller: full finance
INSERT INTO iam_role_permission (id, role_id, permission_id, granted_by)
SELECT gen_random_uuid(), r.id, p.id, 'system'
FROM iam_role r CROSS JOIN iam_permission p
WHERE r.role_key = 'finance_controller'
AND p.permission_key LIKE 'finance:%'
ON CONFLICT (role_id, permission_id) DO NOTHING;

-- compliance_officer: readiness + audit reads
INSERT INTO iam_role_permission (id, role_id, permission_id, granted_by)
SELECT gen_random_uuid(), r.id, p.id, 'system'
FROM iam_role r CROSS JOIN iam_permission p
WHERE r.role_key = 'compliance_officer'
AND p.permission_key IN ('compliance:readiness:run','global:route:read','ai:policy:evaluate')
ON CONFLICT (role_id, permission_id) DO NOTHING;
