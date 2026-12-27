// ============================================================

package com.lumi.common.tenant;

import java.util.UUID;

public final class TenantContext {

private static final ThreadLocal<UUID> CURRENT = new ThreadLocal<>();

private TenantContext() {
}

public static void set(UUID tenantId) {
if (tenantId == null) {
throw new IllegalArgumentException("tenantId must not be null");
}

CURRENT.set(tenantId);
}

public static UUID requireTenantId() {
UUID tenantId = CURRENT.get();

if (tenantId == null) {
throw new IllegalStateException("Tenant context is not initialized");
}

return tenantId;
}

public static UUID get() {
return CURRENT.get();
}

public static void clear() {
CURRENT.remove();
}
}


// ============================================================
