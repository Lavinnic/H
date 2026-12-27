package com.lumi.events;

import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class OutboxService {

private final OutboxRepository repository;
private final ObjectMapper objectMapper;

@Transactional
public UUID append(
UUID tenantId,
String eventType,
Object payload
) {
try {
OutboxEvent event = new OutboxEvent();

event.setId(UUID.randomUUID());
event.setTenantId(tenantId);
event.setEventType(eventType);
event.setPayload(
objectMapper.writeValueAsString(payload)
);
event.setCreatedAt(Instant.now());
event.setPublished(false);
event.setAttempts(0);

return repository.save(event).getId();

} catch (Exception e) {
throw new IllegalStateException(
"Unable to serialize outbox event",
e
);
}
}
}
