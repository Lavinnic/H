package com.lumi.platform.security.tenant;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.MDC;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.UUID;
import java.util.regex.Pattern;

/**
 * Must run inside Spring Security after JwtAuthenticationFilter so the trusted
 * Authentication already exists. The servlet-container registration is disabled
 * in WebSecurityConfig to prevent an early, ineffective execution.
 */
@Component
public class TenantContextFilter extends OncePerRequestFilter {
    private static final Pattern SAFE_REQUEST_ID = Pattern.compile("[A-Za-z0-9._:-]{1,128}");

    @Override
    protected void doFilterInternal(HttpServletRequest request,
                                    HttpServletResponse response,
                                    FilterChain filterChain) throws ServletException, IOException {
        // A pooled servlet thread must never inherit context from an earlier request.
        TenantContext.clear();
        MDC.remove("tenant_id");
        MDC.remove("user_id");
        MDC.remove("request_id");

        String requestId = request.getHeader("X-Request-Id");
        if (requestId == null || !SAFE_REQUEST_ID.matcher(requestId).matches()) {
            requestId = UUID.randomUUID().toString();
        }
        TenantContext.setRequestId(requestId);
        MDC.put("request_id", requestId);
        response.setHeader("X-Request-Id", requestId);

        try {
            Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
            if (authentication != null && authentication.isAuthenticated()) {
                Object candidate = authentication.getDetails();
                if (!(candidate instanceof LumiPrincipal)) {
                    candidate = authentication.getPrincipal();
                }
                if (candidate instanceof LumiPrincipal principal) {
                    if (principal.tenantId() != null && !principal.tenantId().isBlank()) {
                        TenantContext.setTenantId(principal.tenantId());
                        MDC.put("tenant_id", principal.tenantId());
                    }
                    if (principal.userId() != null && !principal.userId().isBlank()) {
                        TenantContext.setUserId(principal.userId());
                        MDC.put("user_id", principal.userId());
                    }
                }
            }
            filterChain.doFilter(request, response);
        } finally {
            TenantContext.clear();
            MDC.remove("request_id");
            MDC.remove("tenant_id");
            MDC.remove("user_id");
        }
    }
}
