package com.lumi.resilience;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.time.Duration;

@Component
@RequiredArgsConstructor
public class RateLimitFilter
extends OncePerRequestFilter {

private final DistributedRateLimiter limiter;

@Override
protected void doFilterInternal(
HttpServletRequest request,
HttpServletResponse response,
FilterChain filterChain
) throws ServletException, IOException {

String ip =
request.getRemoteAddr();

String path =
request.getRequestURI();

boolean allowed =
limiter.allow(
ip + ":" + path,
120,
Duration.ofMinutes(1)
);

if (!allowed) {
response.setStatus(429);
response.setHeader(
"Retry-After",
"60"
);
return;
}

filterChain.doFilter(
request,
response
);
}
}

// STAGE 16 — OBSERVABILITY / AUDIT / HEALTH
