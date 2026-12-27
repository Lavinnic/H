package com.lumi.events;

import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Service
@RequiredArgsConstructor
public class InboxService {

private final InboxRepository repository;

@Transactional
public boolean claim(
UUID eventId,
String consumer
) {
if (repository.existsByEventIdAndConsumer(
eventId,
consumer
)) {
return false;
}

repository.save(
InboxRecord.create(
eventId,
consumer
)
);

return true;
}
}

// STAGE 15 — RATE LIMIT / RESILIENCE / IDEMPOTENCY
