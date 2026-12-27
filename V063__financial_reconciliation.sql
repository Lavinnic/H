CREATE TABLE IF NOT EXISTS financial_reconciliation_runs (
id UUID PRIMARY KEY,
tenant_id UUID NOT NULL,

started_at TIMESTAMPTZ NOT NULL,
completed_at TIMESTAMPTZ,

journals_scanned BIGINT NOT NULL DEFAULT 0,
entries_scanned BIGINT NOT NULL DEFAULT 0,

debit_total NUMERIC(38,18) NOT NULL DEFAULT 0,
credit_total NUMERIC(38,18) NOT NULL DEFAULT 0,

discrepancy_count BIGINT NOT NULL DEFAULT 0,

status VARCHAR(20) NOT NULL,

error_message VARCHAR(2000),

CONSTRAINT ck_financial_reconciliation_status
CHECK (
status IN (
'RUNNING',
'COMPLETED',
'FAILED',
'DISCREPANCY'
)
)
);

CREATE INDEX IF NOT EXISTS
idx_financial_reconciliation_tenant
ON financial_reconciliation_runs (
tenant_id,
started_at DESC
);

STAGE 27 — PART 2/3// src/main/java/com/lumi/billing/accounting/service/FinancialReconciliationService.java
package com.lumi.billing.accounting.service;

import com.lumi.billing.accounting.domain.JournalStatus;
import com.lumi.billing.accounting.repository.JournalEntryRepository;
import com.lumi.billing.accounting.repository.JournalRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.UUID;

@Service
public class FinancialReconciliationService {

private final JournalRepository journalRepository;
private final JournalEntryRepository entryRepository;

public FinancialReconciliationService(
JournalRepository journalRepository,
JournalEntryRepository entryRepository) {

this.journalRepository = journalRepository;
this.entryRepository = entryRepository;
}

@Transactional(readOnly = true)
public ReconciliationResult reconcile(UUID tenantId) {

var journals =
journalRepository.findAll()
.stream()
.filter(j ->
tenantId.equals(j.getTenantId())
)
.filter(j ->
j.getStatus() == JournalStatus.POSTED
)
.toList();

BigDecimal debit = BigDecimal.ZERO;
BigDecimal credit = BigDecimal.ZERO;

long entries = 0;

for (var journal : journals) {

var journalEntries =
entryRepository.findAllByJournalId(
journal.getId()
);

entries += journalEntries.size();

for (var entry : journalEntries) {

debit = debit.add(
entry.getDebit()
);

credit = credit.add(
entry.getCredit()
);
}
}

return new ReconciliationResult(
tenantId,
journals.size(),
entries,
debit,
credit,
debit.compareTo(credit) == 0
);
}

public record ReconciliationResult(
UUID tenantId,
long journals,
long entries,
BigDecimal debit,
BigDecimal credit,
boolean balanced
) {}
}
