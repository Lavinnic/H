package com.lumi.platform.security.jwt;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * Strict HS256 JWT issuer/verifier. This implementation accepts only the
 * algorithm and header format emitted by this service, bounds token size,
 * verifies the signature before trusting claims, and validates all claims
 * used by authorization and tenant isolation.
 */
@Service
public class JwtTokenService {
    private static final int MAX_TOKEN_LENGTH = 16_384;
    private static final int MAX_AUTHORITY_COUNT = 256;
    private static final int MAX_AUTHORITY_LENGTH = 256;
    private static final long CLOCK_SKEW_SECONDS = 30;
    private static final TypeReference<Map<String, Object>> MAP_TYPE = new TypeReference<>() {};

    private final ObjectMapper objectMapper;
    private final byte[] hmacKey;
    private final String issuer;
    private final String audience;
    private final long accessTokenTtlSeconds;

    public JwtTokenService(ObjectMapper objectMapper,
                           @Value("${lumi.security.jwt.hmac-secret-base64:}") String hmacSecretBase64,
                           @Value("${lumi.security.jwt.issuer:lumi}") String issuer,
                           @Value("${lumi.security.jwt.audience:lumi-api}") String audience,
                           @Value("${lumi.security.jwt.access-ttl-seconds:900}") long accessTokenTtlSeconds) {
        this.objectMapper = objectMapper;
        if (hmacSecretBase64 == null || hmacSecretBase64.isBlank()) {
            throw new IllegalStateException("JWT HMAC secret not configured");
        }
        final byte[] key;
        try {
            key = Base64.getDecoder().decode(hmacSecretBase64);
        } catch (IllegalArgumentException e) {
            throw new IllegalStateException("JWT HMAC secret must be Base64", e);
        }
        if (key.length < 32) {
            throw new IllegalStateException("JWT HMAC secret must be at least 32 bytes");
        }
        if (issuer == null || issuer.isBlank() || audience == null || audience.isBlank()) {
            throw new IllegalStateException("JWT issuer and audience must be configured");
        }
        if (accessTokenTtlSeconds < 1 || accessTokenTtlSeconds > 86_400) {
            throw new IllegalStateException("JWT access-token TTL must be between 1 and 86400 seconds");
        }
        this.hmacKey = key.clone();
        this.issuer = issuer;
        this.audience = audience;
        this.accessTokenTtlSeconds = accessTokenTtlSeconds;
    }

    public record IssuedToken(String token, Instant expiresAt, String jti) {}

    public IssuedToken issue(String userId, String tenantId, String sessionId, Set<String> authorities) {
        requireText(userId, "userId");
        requireText(tenantId, "tenantId");
        requireText(sessionId, "sessionId");
        Set<String> safeAuthorities = normalizeAuthorities(authorities);

        Instant now = Instant.now();
        Instant exp = now.plusSeconds(accessTokenTtlSeconds);
        String jti = UUID.randomUUID().toString();
        Map<String, Object> claims = new LinkedHashMap<>();
        claims.put("iss", issuer);
        claims.put("aud", audience);
        claims.put("sub", userId);
        claims.put("iat", now.getEpochSecond());
        claims.put("nbf", now.getEpochSecond());
        claims.put("exp", exp.getEpochSecond());
        claims.put("jti", jti);
        claims.put("tenant_id", tenantId);
        claims.put("session_id", sessionId);
        claims.put("authorities", safeAuthorities);
        return new IssuedToken(sign(claims), exp, jti);
    }

    public VerifiedToken verify(String token) {
        if (token == null || token.isBlank() || token.length() > MAX_TOKEN_LENGTH) {
            throw invalid("Invalid token length");
        }
        String[] parts = token.split("\\.", -1);
        if (parts.length != 3 || parts[0].isEmpty() || parts[1].isEmpty() || parts[2].isEmpty()) {
            throw invalid("Malformed JWT");
        }

        Map<String, Object> header = parseObject(decodeSegment(parts[0], "header"), "header");
        if (!"HS256".equals(header.get("alg")) || !"JWT".equals(header.get("typ"))) {
            throw invalid("Unsupported JWT header");
        }

        byte[] suppliedSignature = decodeSegment(parts[2], "signature");
        // Reject non-canonical encodings rather than accepting padded/alternate forms.
        if (!parts[2].equals(base64Url(suppliedSignature))) {
            throw invalid("Malformed JWT signature encoding");
        }
        byte[] expectedSignature = hmacSha256(parts[0] + "." + parts[1]);
        if (!MessageDigest.isEqual(expectedSignature, suppliedSignature)) {
            throw invalid("Invalid signature");
        }

        Map<String, Object> claims = parseObject(decodeSegment(parts[1], "payload"), "payload");
        if (!issuer.equals(requiredTextClaim(claims, "iss", 256))) {
            throw invalid("Invalid issuer");
        }
        if (!audience.equals(requiredTextClaim(claims, "aud", 256))) {
            throw invalid("Invalid audience");
        }

        long issuedAt = requiredNumericDate(claims, "iat");
        long notBefore = requiredNumericDate(claims, "nbf");
        long expiresAt = requiredNumericDate(claims, "exp");
        long now = Instant.now().getEpochSecond();
        if (expiresAt <= now) throw invalid("Token expired");
        if (notBefore > now + CLOCK_SKEW_SECONDS) throw invalid("Token not yet valid");
        if (issuedAt > now + CLOCK_SKEW_SECONDS) throw invalid("Token issued in the future");
        if (expiresAt <= issuedAt || notBefore > expiresAt) throw invalid("Invalid token time range");
        if (expiresAt - issuedAt > accessTokenTtlSeconds + CLOCK_SKEW_SECONDS) {
            throw invalid("Token lifetime exceeds policy");
        }

        String subject = requiredTextClaim(claims, "sub", 512);
        String tenant = requiredTextClaim(claims, "tenant_id", 128);
        String session = requiredTextClaim(claims, "session_id", 512);
        String jti = requiredTextClaim(claims, "jti", 128);
        Set<String> authorities = parseAuthorities(claims.get("authorities"));
        return new VerifiedToken(subject, tenant, session, jti, authorities, Instant.ofEpochSecond(expiresAt));
    }

    private String sign(Map<String, Object> claims) {
        try {
            String header = base64Url(objectMapper.writeValueAsBytes(Map.of("alg", "HS256", "typ", "JWT")));
            String payload = base64Url(objectMapper.writeValueAsBytes(claims));
            String input = header + "." + payload;
            return input + "." + base64Url(hmacSha256(input));
        } catch (Exception e) {
            throw new IllegalStateException("JWT signing failure", e);
        }
    }

    private Map<String, Object> parseObject(byte[] json, String part) {
        try {
            Map<String, Object> result = objectMapper.readValue(json, MAP_TYPE);
            if (result == null) throw invalid("Malformed JWT " + part);
            return result;
        } catch (IllegalArgumentException e) {
            throw e;
        } catch (Exception e) {
            throw new IllegalArgumentException("Malformed JWT " + part, e);
        }
    }

    private static byte[] decodeSegment(String segment, String name) {
        try {
            return Base64.getUrlDecoder().decode(segment);
        } catch (IllegalArgumentException e) {
            throw invalid("Malformed JWT " + name);
        }
    }

    private long requiredNumericDate(Map<String, Object> claims, String name) {
        Object raw = claims.get(name);
        if (!(raw instanceof Number number)) throw invalid("Missing or invalid JWT " + name);
        try {
            long value = new BigDecimal(number.toString()).longValueExact();
            if (value < 0) throw invalid("Negative JWT " + name);
            return value;
        } catch (ArithmeticException | NumberFormatException e) {
            throw new IllegalArgumentException("Invalid JWT " + name, e);
        }
    }

    private static String requiredTextClaim(Map<String, Object> claims, String name, int maxLength) {
        Object raw = claims.get(name);
        if (!(raw instanceof String value) || value.isBlank() || value.length() > maxLength) {
            throw invalid("Missing or invalid JWT " + name);
        }
        return value;
    }

    private static Set<String> parseAuthorities(Object raw) {
        if (!(raw instanceof List<?> list) || list.size() > MAX_AUTHORITY_COUNT) {
            throw invalid("Invalid JWT authorities");
        }
        Set<String> authorities = list.stream().map(value -> {
            if (!(value instanceof String text) || text.isBlank() || text.length() > MAX_AUTHORITY_LENGTH) {
                throw invalid("Invalid JWT authority");
            }
            return text;
        }).collect(Collectors.toUnmodifiableSet());
        if (authorities.size() != list.size()) throw invalid("Duplicate JWT authority");
        return authorities;
    }

    private static Set<String> normalizeAuthorities(Set<String> authorities) {
        if (authorities == null || authorities.size() > MAX_AUTHORITY_COUNT) {
            throw new IllegalArgumentException("Invalid authorities");
        }
        Set<String> result = authorities.stream().map(value -> {
            requireText(value, "authority");
            if (value.length() > MAX_AUTHORITY_LENGTH) throw new IllegalArgumentException("Authority too long");
            return value;
        }).collect(Collectors.toUnmodifiableSet());
        return result;
    }

    private byte[] hmacSha256(String data) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(hmacKey, "HmacSHA256"));
            return mac.doFinal(data.getBytes(StandardCharsets.US_ASCII));
        } catch (Exception e) {
            throw new IllegalStateException("HMAC failure", e);
        }
    }

    private static String base64Url(byte[] data) {
        return Base64.getUrlEncoder().withoutPadding().encodeToString(data);
    }

    private static void requireText(String value, String name) {
        if (value == null || value.isBlank()) throw new IllegalArgumentException(name + " is required");
    }

    private static IllegalArgumentException invalid(String message) {
        return new IllegalArgumentException(message);
    }

    public record VerifiedToken(String userId, String tenantId, String sessionId,
                                String jti, Set<String> authorities, Instant expiresAt) {}
}
