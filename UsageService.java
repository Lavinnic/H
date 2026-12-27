package com.lumi.usage;

import com.lumi.security.TenantContext;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class UsageService {

private final UsageRecordRepository repository;
private final QuotaService quotaService;

@Transactional
public UsageRecord consume(
UUID userId,
String operation,
long inputTokens,
long outputTokens
) {
UUID tenantId = TenantContext.requireTenantId();

long totalTokens = inputTokens + outputTokens;

quotaService.assertAllowed(
tenantId,
totalTokens
);

UsageRecord record = new UsageRecord();

record.setTenantId(tenantId);
record.setUserId(userId);
record.setOperation(operation);
record.setInputTokens(inputTokens);
record.setOutputTokens(outputTokens);
record.setTotalTokens(totalTokens);
record.setEstimatedCost(
calculateCost(inputTokens, outputTokens)
);
record.setCreatedAt(Instant.now());

UsageRecord saved = repository.save(record);

quotaService.increment(
tenantId,
totalTokens
);

return saved;
}

private BigDecimal calculateCost(
long input,
long output
) {
BigDecimal inputCost =
BigDecimal.valueOf(input)
.multiply(new BigDecimal("0.000001"));

BigDecimal outputCost =
BigDecimal.valueOf(output)
.multiply(new BigDecimal("0.000002"));

return inputCost.add(outputCost);
}
}
