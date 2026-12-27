package com.lumi.platform.apipf.scheduler;

import com.lumi.platform.apipf.repository.WebhookDeliveryRepository;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.util.concurrent.atomic.AtomicLong;

/** Database-side backlog counts that remain accurate at high volume. */
@Component
public class WebhookDeadLetterMonitor {
    private static final Logger log = LoggerFactory.getLogger(WebhookDeadLetterMonitor.class);

    private final WebhookDeliveryRepository repository;
    private final AtomicLong pending = new AtomicLong();
    private final AtomicLong deadLetter = new AtomicLong();

    public WebhookDeadLetterMonitor(WebhookDeliveryRepository repository, MeterRegistry registry) {
        this.repository = repository;
        Gauge.builder("lumi.webhook.pending", pending, AtomicLong::get).register(registry);
        Gauge.builder("lumi.webhook.dead_letter", deadLetter, AtomicLong::get).register(registry);
    }

    @Scheduled(
            fixedDelayString = "${lumi.apipf.webhook.monitor-interval-ms:30000}",
            initialDelayString = "${lumi.apipf.webhook.monitor-initial-ms:15000}")
    public void sample() {
        try {
            long pendingCount = repository.countByStatus("PENDING");
            long inFlightCount = repository.countByStatus("IN_FLIGHT");
            long deadLetterCount = repository.countByStatus("DEAD_LETTER");
            pending.set(Math.addExact(pendingCount, inFlightCount));
            deadLetter.set(deadLetterCount);
        } catch (Exception e) {
            // A failed sample must not overwrite the last known good values with zero.
            log.warn("Webhook monitor sample failed; retaining previous gauge values");
        }
    }
}
