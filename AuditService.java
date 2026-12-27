package com.lumi.observability;

import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AuditService {

private final AuditLogRepository repository;

@Transactional
public void record(
UUID tenantId,
UUID actorId,
String action,
String resourceType,
String resourceId,
String metadata
) {
AuditLog log = new AuditLog();

log.setId(UUID.randomUUID());
log.setTenantId(tenantId);
log.setActorId(actorId);
log.setAction(action);
log.setResourceType(resourceType);
log.setResourceId(resourceId);
log.setMetadata(metadata);
log.setCreatedAt(Instant.now());

repository.save(log);
}
}
