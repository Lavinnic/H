package com.lumi.platform.aimodels.service;

import com.lumi.platform.aimodels.domain.AIProvider;
import com.lumi.platform.aimodels.domain.ProviderHealth;
import com.lumi.platform.aimodels.repository.AIProviderRepository;
import com.lumi.platform.aimodels.repository.ProviderHealthRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;

/**
 * Probes provider endpoints without holding a database transaction during HTTP.
 * Database persistence is delegated to the repository's transaction boundary.
 */
@Component
public class ProviderHealthProbe {
    private static final Logger log = LoggerFactory.getLogger(ProviderHealthProbe.class);

    private final AIProviderRepository providerRepository;
    private final ProviderHealthRepository healthRepository;
    private final HttpClient http;
    private final Duration requestTimeout;

    public ProviderHealthProbe(
            AIProviderRepository providerRepository,
            ProviderHealthRepository healthRepository,
            @Value("${lumi.aimodels.probe.timeout-ms:3000}") long timeoutMs) {
        if (timeoutMs < 1) {
            throw new IllegalArgumentException("lumi.aimodels.probe.timeout-ms must be positive");
        }
        this.providerRepository = providerRepository;
        this.healthRepository = healthRepository;
        this.requestTimeout = Duration.ofMillis(timeoutMs);
        this.http = HttpClient.newBuilder()
                .connectTimeout(requestTimeout)
                .followRedirects(HttpClient.Redirect.NEVER)
                .build();
    }

    @Scheduled(
            fixedDelayString = "${lumi.aimodels.probe.interval-ms:60000}",
            initialDelayString = "${lumi.aimodels.probe.initial-delay-ms:20000}")
    public void probeAll() {
        List<AIProvider> providers = providerRepository.findByEnabledTrue();
        for (AIProvider provider : providers) {
            try {
                probe(provider);
            } catch (RuntimeException e) {
                // One provider or persistence failure must not stop the whole sweep.
                log.error("Provider health probe failed provider={}", provider.getProviderKey(), e);
            }
        }
    }

    /**
     * Deliberately not @Transactional: network I/O must not run while a DB
     * transaction or row lock is held.
     */
    public void probe(AIProvider provider) {
        if (provider == null || provider.getBaseUrl() == null || provider.getBaseUrl().isBlank()) {
            return;
        }

        long start = System.nanoTime();
        AIProvider.HealthStatus status;
        Integer latencyMs = null;

        try {
            URI uri = URI.create(provider.getBaseUrl());
            String scheme = uri.getScheme();
            if (uri.getHost() == null ||
                    !( "https".equalsIgnoreCase(scheme) || "http".equalsIgnoreCase(scheme))) {
                throw new IllegalArgumentException("Provider URL must be an absolute HTTP(S) URL");
            }

            HttpRequest request = HttpRequest.newBuilder()
                    .uri(uri)
                    .timeout(requestTimeout)
                    .method("HEAD", HttpRequest.BodyPublishers.noBody())
                    .build();

            HttpResponse<Void> response =
                    http.send(request, HttpResponse.BodyHandlers.discarding());

            latencyMs = (int) Math.min(
                    Integer.MAX_VALUE, (System.nanoTime() - start) / 1_000_000L);

            // A reachable endpoint returning 4xx/5xx is not considered healthy.
            status = response.statusCode() >= 200 && response.statusCode() < 300
                    ? AIProvider.HealthStatus.HEALTHY
                    : AIProvider.HealthStatus.DEGRADED;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            status = AIProvider.HealthStatus.DOWN;
            log.warn("Provider probe interrupted provider={}", provider.getProviderKey());
        } catch (Exception e) {
            status = AIProvider.HealthStatus.DOWN;
            log.warn("Provider probe failed provider={}", provider.getProviderKey(), e);
        }

        // Spring Data repository persistence owns its own short transaction.
        // This probe is a single-sample signal: any non-healthy outcome counts as one failed probe.
        double errorRate = status == AIProvider.HealthStatus.HEALTHY ? 0.0 : 1.0;
        healthRepository.save(ProviderHealth.record(provider.getId(), status, errorRate, latencyMs));
    }
}
