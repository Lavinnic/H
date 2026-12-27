package com.lumi.events;

import lombok.RequiredArgsConstructor;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;

@Component
@RequiredArgsConstructor
public class OutboxPublisher {

private final OutboxRepository repository;
private final KafkaTemplate<String, String> kafka;

@Scheduled(
fixedDelayString = "${lumi.outbox.poll-ms:500}"
)
@Transactional
public void publish() {

List<OutboxEvent> events =
repository.findTop100ByPublishedFalseOrderByCreatedAtAsc();

for (OutboxEvent event : events) {
try {
kafka.send(
"lumi.domain.events",
event.getId().toString(),
event.getPayload()
).get();

event.setPublished(true);
event.setPublishedAt(Instant.now());
event.setAttempts(
event.getAttempts() + 1
);

} catch (Exception ex) {
event.setAttempts(
event.getAttempts() + 1
);

if (event.getAttempts() >= 10) {
event.setDeadLetter(true);
}
}
}
}
}
