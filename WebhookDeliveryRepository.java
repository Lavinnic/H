package com.lumi.platform.apipf.repository;

import com.lumi.platform.apipf.domain.WebhookDelivery;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface WebhookDeliveryRepository extends JpaRepository<WebhookDelivery, UUID> {

    Optional<WebhookDelivery> findBySubscriptionIdAndIdempotencyKey(
            UUID subscriptionId, String idempotencyKey);

    @Query(value = """
            SELECT * FROM apipf_webhook_delivery d
            WHERE d.status = 'PENDING'
              AND d.scheduled_at <= :now
            ORDER BY d.scheduled_at
            LIMIT :batchSize
            FOR UPDATE SKIP LOCKED
            """, nativeQuery = true)
    List<WebhookDelivery> lockReadyBatch(
            @Param("now") Instant now, @Param("batchSize") int batchSize);

    long countBySubscriptionIdAndStatus(UUID subscriptionId, String status);

    // Database-side counts avoid loading every delivery into application memory
    // and avoid under-reporting when the table contains more than 1,000 rows.
    long countByStatus(String status);
}
