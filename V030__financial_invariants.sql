// ============================================================

ALTER TABLE wallets
ADD CONSTRAINT ck_wallet_total_valid
CHECK (
available_balance >= 0
AND held_balance >= 0
);

ALTER TABLE ledger_entries
ADD CONSTRAINT ck_ledger_balance_valid
CHECK (
balance_after >= 0
);


// ============================================================
// STAGE 20+ — POSTGRES CONNECTION / TRANSACTION CONFIG
// ============================================================


// ============================================================
