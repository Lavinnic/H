-- Stage 40: Production Certification / Reliability

CREATE TABLE IF NOT EXISTS compliance_finding (
id UUID PRIMARY KEY,
gate_name VARCHAR(120) NOT NULL,
check_key VARCHAR(200) NOT NULL,
status VARCHAR(16) NOT NULL,
severity VARCHAR(16) NOT NULL,
message TEXT,
evidence_json JSONB,
executed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_cf_status CHECK (status IN ('PASS','FAIL','WARN','SKIP')),
CONSTRAINT chk_cf_severity CHECK (severity IN ('INFO','LOW','MEDIUM','HIGH','CRITICAL'))
);
CREATE INDEX IF NOT EXISTS idx_cf_gate ON compliance_finding (gate_name, executed_at DESC);
CREATE INDEX IF NOT EXISTS idx_cf_status ON compliance_finding (status);
