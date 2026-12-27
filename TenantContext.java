package com.lumi.platform.security.tenant;

import java.util.Optional;

/** Request/thread-local identity context. Client-supplied tenant IDs are never trusted here. */
public final class TenantContext {
    private static final ThreadLocal<String> TENANT = new ThreadLocal<>();
    private static final ThreadLocal<String> USER = new ThreadLocal<>();
    private static final ThreadLocal<String> REQUEST_ID = new ThreadLocal<>();

    private TenantContext() {}

    public static void setTenantId(String tenantId) { TENANT.set(tenantId); }
    public static void setUserId(String userId) { USER.set(userId); }
    public static void setRequestId(String requestId) { REQUEST_ID.set(requestId); }

    public static String getTenantId() { return TENANT.get(); }

    public static String requireTenantId() {
        String tenant = TENANT.get();
        if (tenant == null || tenant.isBlank()) {
            throw new IllegalStateException("Tenant context not available");
        }
        return tenant;
    }

    /**
     * Establishes a tenant context for a bounded internal/background operation.
     * It refuses to switch an already-established tenant on the current thread
     * and restores the previous value when closed.
     */
    public static TenantScope openTenantScope(String tenantId) {
        if (tenantId == null || tenantId.isBlank()) {
            throw new IllegalArgumentException("Tenant ID is required");
        }
        String previous = TENANT.get();
        if (previous != null && !previous.equals(tenantId)) {
            throw new IllegalStateException("Refusing to switch tenant within an active context");
        }
        TENANT.set(tenantId);
        return () -> {
            if (previous == null) TENANT.remove();
            else TENANT.set(previous);
        };
    }

    @FunctionalInterface
    public interface TenantScope extends AutoCloseable {
        @Override void close();
    }


    public static String getUserId() { return USER.get(); }
    public static String getRequestId() { return REQUEST_ID.get(); }
    public static Optional<String> tryTenantId() { return Optional.ofNullable(TENANT.get()); }

    public static void clear() {
        TENANT.remove();
        USER.remove();
        REQUEST_ID.remove();
    }
}
