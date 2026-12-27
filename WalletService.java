package com.lumi.billing;

import com.lumi.security.TenantContext;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class WalletService {

private final WalletRepository walletRepository;
private final LedgerEntryRepository ledgerRepository;
private final IdempotencyRepository idempotencyRepository;

@Transactional(
isolation = Isolation.READ_COMMITTED
)
public WalletResult credit(
BigDecimal amount,
String idempotencyKey,
String reference
) {
UUID tenantId =
TenantContext.requireTenantId();

if (amount.signum() <= 0) {
throw new IllegalArgumentException(
"Amount must be positive"
);
}

if (idempotencyRepository
.existsByTenantIdAndKey(
tenantId,
idempotencyKey
)) {

return walletRepository
.findByTenantIdForUpdate(tenantId)
.map(w -> new WalletResult(
w.getBalance(),
true
))
.orElseThrow();
}

Wallet wallet =
walletRepository
.findByTenantIdForUpdate(tenantId)
.orElseGet(() ->
walletRepository.save(
Wallet.create(tenantId)
)
);

BigDecimal newBalance =
wallet.getBalance().add(amount);

wallet.setBalance(newBalance);
wallet.setUpdatedAt(Instant.now());

walletRepository.save(wallet);

LedgerEntry entry =
LedgerEntry.credit(
tenantId,
amount,
newBalance,
reference
);

ledgerRepository.save(entry);

idempotencyRepository.save(
IdempotencyRecord.of(
tenantId,
idempotencyKey,
reference
)
);

return new WalletResult(
newBalance,
false
);
}

@Transactional
public WalletResult debit(
BigDecimal amount,
String idempotencyKey,
String reference
) {
UUID tenantId =
TenantContext.requireTenantId();

if (amount.signum() <= 0) {
throw new IllegalArgumentException(
"Amount must be positive"
);
}

Wallet wallet =
walletRepository
.findByTenantIdForUpdate(tenantId)
.orElseThrow();

if (wallet.getBalance().compareTo(amount) < 0) {
throw new InsufficientBalanceException();
}

BigDecimal newBalance =
wallet.getBalance().subtract(amount);

wallet.setBalance(newBalance);
wallet.setUpdatedAt(Instant.now());

walletRepository.save(wallet);

ledgerRepository.save(
LedgerEntry.debit(
tenantId,
amount,
newBalance,
reference
)
);

idempotencyRepository.save(
IdempotencyRecord.of(
tenantId,
idempotencyKey,
reference
)
);

return new WalletResult(
newBalance,
false
);
}
}

// STAGE 14 — OUTBOX / INBOX / DOMAIN EVENTS
