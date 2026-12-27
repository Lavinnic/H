package com.lumi.platform.security;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.lumi.platform.security.jwt.JwtTokenService;
import org.junit.jupiter.api.Test;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class JwtValidationTest {
    private static final byte[] KEY = "01234567890123456789012345678901".getBytes(StandardCharsets.UTF_8);
    private static final String SECRET = Base64.getEncoder().encodeToString(KEY);
    private static final ObjectMapper MAPPER = new ObjectMapper();
    private final JwtTokenService service = new JwtTokenService(MAPPER, SECRET, "lumi", "lumi-api", 900);

    @Test
    void issueAndVerify() {
        var issued = service.issue("user-1", "tenant-a", "session-1", Set.of("job:read"));
        var verified = service.verify(issued.token());
        assertThat(verified.userId()).isEqualTo("user-1");
        assertThat(verified.tenantId()).isEqualTo("tenant-a");
        assertThat(verified.sessionId()).isEqualTo("session-1");
        assertThat(verified.authorities()).containsExactly("job:read");
    }

    @Test
    void tamperedSignatureIsRejected() {
        var issued = service.issue("user-1", "tenant-a", "session-1", Set.of());
        String[] parts = issued.token().split("\\.");
        String tampered = parts[0] + "." + parts[1] + ".AAAA";
        assertThatThrownBy(() -> service.verify(tampered)).isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    void rejectsUnsupportedAlgorithmEvenWhenTheTokenHasAValidHmac() throws Exception {
        Map<String, Object> header = Map.of("alg", "none", "typ", "JWT");
        assertThatThrownBy(() -> service.verify(signedToken(header, validClaims())))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("header");
    }

    @Test
    void rejectsMissingRequiredExpiryClaim() throws Exception {
        Map<String, Object> claims = validClaims();
        claims.remove("exp");
        assertThatThrownBy(() -> service.verify(signedToken(Map.of("alg", "HS256", "typ", "JWT"), claims)))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    void rejectsNonNumericExpiryClaim() throws Exception {
        Map<String, Object> claims = validClaims();
        claims.put("exp", "tomorrow");
        assertThatThrownBy(() -> service.verify(signedToken(Map.of("alg", "HS256", "typ", "JWT"), claims)))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    void rejectsEmptyTenantAndInvalidAuthoritiesAtIssuance() {
        assertThatThrownBy(() -> service.issue("user-1", " ", "session-1", Set.of()))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> service.issue("user-1", "tenant-a", "session-1", Set.of(" ")))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    void rejectsExpiredToken() throws Exception {
        Map<String, Object> claims = validClaims();
        long now = Instant.now().getEpochSecond();
        claims.put("iat", now - 1800);
        claims.put("nbf", now - 1800);
        claims.put("exp", now - 1);
        assertThatThrownBy(() -> service.verify(signedToken(Map.of("alg", "HS256", "typ", "JWT"), claims)))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("expired");
    }

    private static Map<String, Object> validClaims() {
        long now = Instant.now().getEpochSecond();
        Map<String, Object> claims = new LinkedHashMap<>();
        claims.put("iss", "lumi");
        claims.put("aud", "lumi-api");
        claims.put("sub", "user-1");
        claims.put("tenant_id", "tenant-a");
        claims.put("session_id", "session-1");
        claims.put("jti", "jti-test-1");
        claims.put("iat", now);
        claims.put("nbf", now);
        claims.put("exp", now + 600);
        claims.put("authorities", List.of("job:read"));
        return claims;
    }

    private static String signedToken(Map<String, Object> header, Map<String, Object> claims) throws Exception {
        String encodedHeader = encode(MAPPER.writeValueAsBytes(header));
        String encodedClaims = encode(MAPPER.writeValueAsBytes(claims));
        String input = encodedHeader + "." + encodedClaims;
        Mac mac = Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec(KEY, "HmacSHA256"));
        return input + "." + encode(mac.doFinal(input.getBytes(StandardCharsets.US_ASCII)));
    }

    private static String encode(byte[] bytes) {
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }
}
