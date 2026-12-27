-- Stage 37: Financial Infrastructure 2.0 (double-entry, immutable journal)

CREATE TABLE IF NOT EXISTS fin_ledger_account (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
account_code VARCHAR(40) NOT NULL,
display_name VARCHAR(240) NOT NULL,
account_type VARCHAR(16) NOT NULL,
normal_balance VARCHAR(8) NOT NULL,
currency VARCHAR(3) NOT NULL,
enabled BOOLEAN NOT NULL DEFAULT true,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_fin_acct_type CHECK (account_type IN ('ASSET','LIABILITY','EQUITY','REVENUE','EXPENSE')),
CONSTRAINT chk_fin_acct_norm CHECK (normal_balance IN ('DEBIT','CREDIT'))
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_fin_acct_tenant_code ON fin_ledger_account (tenant_id, account_code);

CREATE TABLE IF NOT EXISTS fin_accounting_period (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
period_start DATE NOT NULL,
period_end DATE NOT NULL,
status VARCHAR(16) NOT NULL DEFAULT 'OPEN',
closed_at TIMESTAMPTZ,
closed_by VARCHAR(64),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_fin_period_status CHECK (status IN ('OPEN','CLOSED','LOCKED')),
CONSTRAINT chk_fin_period_order CHECK (period_end >= period_start)
);
CREATE INDEX IF NOT EXISTS idx_fin_period_tenant ON fin_accounting_period (tenant_id, period_start, period_end);

CREATE TABLE IF NOT EXISTS fin_journal_entry (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
entry_type VARCHAR(16) NOT NULL DEFAULT 'STANDARD',
status VARCHAR(16) NOT NULL DEFAULT 'DRAFT',
posting_date DATE NOT NULL,
currency VARCHAR(3) NOT NULL,
total_debit NUMERIC(24,8) NOT NULL DEFAULT 0,
total_credit NUMERIC(24,8) NOT NULL DEFAULT 0,
description VARCHAR(1000),
reference_type VARCHAR(80),
reference_id VARCHAR(120),
correlation_id VARCHAR(64),
reversal_of_id UUID REFERENCES fin_journal_entry(id),
posted_at TIMESTAMPTZ,
posted_by VARCHAR(64),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_fin_je_type CHECK (entry_type IN ('STANDARD','REVERSAL','ADJUSTMENT')),
CONSTRAINT chk_fin_je_status CHECK (status IN ('DRAFT','POSTED','VOIDED')),
CONSTRAINT chk_fin_je_balanced CHECK (total_debit = total_credit),
CONSTRAINT chk_fin_je_totals_nonneg CHECK (total_debit >= 0 AND total_credit >= 0)
);
CREATE INDEX IF NOT EXISTS idx_fin_je_tenant_date ON fin_journal_entry (tenant_id, posting_date);
CREATE INDEX IF NOT EXISTS idx_fin_je_correlation ON fin_journal_entry (correlation_id);

CREATE TABLE IF NOT EXISTS fin_journal_line (
id UUID PRIMARY KEY,
journal_id UUID NOT NULL REFERENCES fin_journal_entry(id) ON DELETE RESTRICT,
tenant_id VARCHAR(64) NOT NULL,
account_id UUID NOT NULL REFERENCES fin_ledger_account(id),
posting_date DATE NOT NULL,
currency VARCHAR(3) NOT NULL,
debit NUMERIC(24,8) NOT NULL DEFAULT 0,
credit NUMERIC(24,8) NOT NULL DEFAULT 0,
memo VARCHAR(500),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_fin_jl_amounts CHECK (
debit >= 0 AND credit >= 0 AND (debit > 0 OR credit > 0) AND (debit = 0 OR credit = 0)
)
);
CREATE INDEX IF NOT EXISTS idx_fin_jl_journal ON fin_journal_line (journal_id);
CREATE INDEX IF NOT EXISTS idx_fin_jl_account ON fin_journal_line (account_id, posting_date);

-- Prevent updates/deletes to POSTED journals at the DB layer
CREATE OR REPLACE FUNCTION fin_guard_posted_journal() RETURNS trigger AS $$
BEGIN
IF TG_OP = 'UPDATE' THEN
IF OLD.status = 'POSTED' THEN
RAISE EXCEPTION 'Cannot modify a POSTED journal entry';
END IF;
ELSIF TG_OP = 'DELETE' THEN
IF OLD.status = 'POSTED' THEN
RAISE EXCEPTION 'Cannot delete a POSTED journal entry';
END IF;
END IF;
RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS fin_je_guard_bi ON fin_journal_entry;
CREATE TRIGGER fin_je_guard_bi
BEFORE UPDATE OR DELETE ON fin_journal_entry
FOR EACH ROW EXECUTE FUNCTION fin_guard_posted_journal();

CREATE OR REPLACE FUNCTION fin_guard_posted_journal_line() RETURNS trigger AS $$
DECLARE
j_status TEXT;
BEGIN
SELECT status INTO j_status FROM fin_journal_entry WHERE id = COALESCE(NEW.journal_id, OLD.journal_id);
IF j_status = 'POSTED' THEN
RAISE EXCEPTION 'Cannot modify lines of a POSTED journal';
END IF;
RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS fin_jl_guard_bi ON fin_journal_line;
CREATE TRIGGER fin_jl_guard_bi
BEFORE UPDATE OR DELETE ON fin_journal_line
FOR EACH ROW EXECUTE FUNCTION fin_guard_posted_journal_line();

CREATE TABLE IF NOT EXISTS fin_invoice (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
invoice_number VARCHAR(80) NOT NULL,
customer_ref VARCHAR(120),
status VARCHAR(24) NOT NULL DEFAULT 'DRAFT',
currency VARCHAR(3) NOT NULL,
subtotal NUMERIC(24,8) NOT NULL DEFAULT 0,
tax_total NUMERIC(24,8) NOT NULL DEFAULT 0,
discount_total NUMERIC(24,8) NOT NULL DEFAULT 0,
total NUMERIC(24,8) NOT NULL DEFAULT 0,
amount_paid NUMERIC(24,8) NOT NULL DEFAULT 0,
issued_at TIMESTAMPTZ,
due_date DATE,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_fin_inv_status CHECK (status IN ('DRAFT','ISSUED','PARTIALLY_PAID','PAID','OVERDUE','VOID','REFUNDED')),
CONSTRAINT chk_fin_inv_amounts CHECK (
subtotal >= 0 AND tax_total >= 0 AND discount_total >= 0 AND total >= 0 AND amount_paid >= 0
)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_fin_inv_tenant_number ON fin_invoice (tenant_id, invoice_number);
CREATE INDEX IF NOT EXISTS idx_fin_inv_status ON fin_invoice (tenant_id, status);
CREATE INDEX IF NOT EXISTS idx_fin_inv_due ON fin_invoice (tenant_id, due_date);

CREATE TABLE IF NOT EXISTS fin_invoice_line (
id UUID PRIMARY KEY,
invoice_id UUID NOT NULL REFERENCES fin_invoice(id) ON DELETE CASCADE,
tenant_id VARCHAR(64) NOT NULL,
line_number INTEGER NOT NULL,
description VARCHAR(500) NOT NULL,
quantity NUMERIC(24,8) NOT NULL,
unit_price NUMERIC(24,8) NOT NULL,
line_subtotal NUMERIC(24,8) NOT NULL,
tax_amount NUMERIC(24,8) NOT NULL DEFAULT 0,
discount_amount NUMERIC(24,8) NOT NULL DEFAULT 0,
line_total NUMERIC(24,8) NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT chk_fin_invl_qty CHECK (quantity > 0)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_fin_invl_invoice_line ON fin_invoice_line (invoice_id, line_number);

CREATE TABLE IF NOT EXISTS fin_payment (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
invoice_id UUID REFERENCES fin_invoice(id),
idempotency_key VARCHAR(200),
provider VARCHAR(80),
provider_reference VARCHAR(200),
status VARCHAR(24) NOT NULL DEFAULT 'INITIATED',
currency VARCHAR(3) NOT NULL,
amount NUMERIC(24,8) NOT NULL,
refunded_amount NUMERIC(24,8) NOT NULL DEFAULT 0,
failure_code VARCHAR(80),
failure_message TEXT,
captured_at TIMESTAMPTZ,
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0,
CONSTRAINT chk_fin_pay_status CHECK (status IN ('INITIATED','AUTHORIZED','CAPTURED','FAILED','REFUNDED','PARTIALLY_REFUNDED','CHARGEBACK')),
CONSTRAINT chk_fin_pay_amount CHECK (amount > 0 AND refunded_amount >= 0 AND refunded_amount <= amount)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_fin_pay_idem ON fin_payment (tenant_id, idempotency_key) WHERE idempotency_key IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_fin_pay_provider_ref ON fin_payment (provider, provider_reference) WHERE provider_reference IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_fin_pay_invoice ON fin_payment (invoice_id);

CREATE TABLE IF NOT EXISTS fin_wallet (
id UUID PRIMARY KEY,
tenant_id VARCHAR(64) NOT NULL,
account_code VARCHAR(40) NOT NULL,
currency VARCHAR(3) NOT NULL,
balance NUMERIC(24,8) NOT NULL DEFAULT 0,
last_journal_id UUID REFERENCES fin_journal_entry(id),
created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
version BIGINT NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_fin_wallet_tenant_code ON fin_wallet (tenant_id, account_code);
CREATE INDEX IF NOT EXISTS idx_fin_wallet_currency ON fin_wallet (tenant_id, currency);

-- RLS
DO $$
DECLARE
t TEXT;
BEGIN
FOR t IN SELECT unnest(ARRAY[
'fin_ledger_account','fin_accounting_period','fin_journal_entry','fin_journal_line',
'fin_invoice','fin_invoice_line','fin_payment','fin_wallet'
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
