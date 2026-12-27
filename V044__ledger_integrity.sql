CREATE INDEX IF NOT EXISTS
idx_ledger_entries_transaction
ON app.ledger_entries(transaction_id);

CREATE INDEX IF NOT EXISTS
idx_ledger_entries_reference
ON app.ledger_entries(
reference_type,
reference_id
)
WHERE reference_id IS NOT NULL;

ALTER TABLE app.ledger_entries
ADD CONSTRAINT fk_ledger_entries_account
FOREIGN KEY (account_id)
REFERENCES app.ledger_accounts(id)
ON DELETE RESTRICT;
