package com.lumi.security;

import org.springframework.stereotype.Component;

import java.util.UUID;

@Component
public final class SecurityInvariant {

public void assertTenantAccess(
UUID resourceTenantId
) {
UUID currentTenant =
TenantContext.requireTenantId();

if (!currentTenant.equals(
resourceTenantId
)) {
throw new SecurityException(
"Cross-tenant access denied"
);
}
}
}// ============================================================
// STAGE 20+ — PRODUCTION HARDENING / IDENTITY / TOKEN ROTATION
// Java 21 / Spring Boot 3.4.x
// ============================================================


// ============================================================
