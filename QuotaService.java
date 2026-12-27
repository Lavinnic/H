package com.lumi.usage;

import com.lumi.security.TenantContext;
import lombok.RequiredArgsConstructor;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class QuotaService {

private final StringRedisTemplate redis;
private final TenantQuotaRepository repository;

public void assertAllowed(
UUID tenantId,
long requested
) {
TenantQuota quota =
repository.findByTenantId(tenantId)
.orElseThrow();

String key =
"lumi:quota:" + tenantId;

String currentValue =
redis.opsForValue().get(key);

long current =
currentValue == null
? 0
: Long.parseLong(currentValue);

if (current + requested > quota.getMonthlyTokens()) {
throw new QuotaExceededException(
"Monthly token quota exceeded"
);
}
}

public void increment(
UUID tenantId,
long amount
) {
String key =
"lumi:quota:" + tenantId;

Long value =
redis.opsForValue().increment(
key,
amount
);

if (value != null && value == amount) {
redis.expire(
key,
Duration.ofDays(32)
);
}
}
}

// STAGE 13 — WALLET / LEDGER
