# LUMI — OMEGA ∞ Technical Audit & Patch Pack

## Scope and evidence

Reviewed the uploaded text bundle (`کدهای نهای لومی یک الی چهل(2).txt`), which contains approximately 1.7 MB of text and 412 `===== FILE:` sections representing 411 distinct paths. This is a concatenated text export, not a clean source repository/archive: at least one path is duplicated, and `application.yml` contains literal Markdown fences plus a `CONTINUE FROM EXACT FILE` marker followed by unrelated SQL/Java/stage content. Therefore, it is unsafe to claim that the entire project has been reconstructed faithfully or that the full application builds.

Environment check: Java 21 is available. Maven and Docker are not installed in the execution environment, so `mvn clean verify`, Testcontainers integration tests, and Compose-based service validation could not be run.

## Confirmed high-risk findings in the supplied text

### P0 — Tenant RLS connection initialization is not reliable as written
`TenantAwareConnectionInitializer` executes `SET LOCAL app.tenant_id = ...` immediately after borrowing a pooled connection. `SET LOCAL` is transaction-scoped; if this statement runs while the connection is in autocommit mode before Spring starts the application transaction, the setting is cleared at the end of that statement. RLS can then see no tenant context. This is a security-critical design flaw, not a formatting issue.

**Required correction:** move tenant initialization into a guaranteed active transaction before tenant-scoped SQL, or implement a rigorously tested connection wrapper that sets a session value and always resets it before the pooled connection is returned. Add tests proving (1) tenant A cannot read/write tenant B, (2) missing tenant fails closed, (3) connection reuse cannot leak a previous tenant, and (4) async jobs establish an explicit tenant context. Do not deploy until this is fixed and tested against PostgreSQL with the real application DB role.

### P0 — Exported configuration is structurally contaminated
The supplied `application.yml` section contains a literal opening fence (` ```yaml `), YAML indentation that does not represent the intended Spring Boot hierarchy, a closing fence, then `CONTINUE FROM EXACT FILE` and unrelated SQL/Java content. As supplied, this cannot be treated as a valid, authoritative `application.yml`. Recover it from the trusted source repository or reconstruct it from configuration requirements and validate it with Spring Boot.

### P1 — Provider health probe performs HTTP while transactional
`ProviderHealthProbe.probe()` is annotated `@Transactional` but calls the external provider before saving the result. This contradicts the project's own external-work contract and can hold a database transaction/connection open during a slow network call. The configured timeout is also applied to connect timeout while the request timeout is hard-coded to three seconds. Non-5xx responses (including most 4xx responses) are incorrectly counted as healthy.

**Patch included:** remove the encompassing transaction, apply a single configurable timeout to connect and request, disable redirects, validate absolute HTTP(S) URIs, and classify only 2xx responses as healthy. Network egress controls and allowlisting still need deployment-level review.

### P1 — Webhook metrics undercount backlog
`WebhookDeadLetterMonitor` loads all deliveries, then applies `.limit(1000)`. This causes incorrect metrics whenever there are more than 1,000 records and creates unnecessary database/application memory work.

**Patch included:** add a repository-level `countByStatus` and count `PENDING`, `IN_FLIGHT`, and `DEAD_LETTER` in the database. On monitoring query failure, retain last known gauges instead of setting them to zero, which would mask an outage.

### P1 — JWT verifier needs stricter claim/header validation
`JwtTokenService.verify()` verifies a signature calculated with HS256 but does not decode and explicitly validate the JWT header (`alg`/`typ`), and assumes `exp`/`nbf` exist and are numeric. Malformed claims can cause unchecked exceptions. Required claims (`sub`, `tenant_id`, `session_id`, `jti`) are not all checked for non-empty values. Treat this as a hardening requirement before production; add tests for malformed header/payload, missing claims, wrong algorithm, expired/not-yet-valid tokens, and invalid signature. Do not trust token-carried authorities without confirming the issuance and revocation/session model.

### P1 — Metrics endpoint is public
`/actuator/prometheus` is configured with `permitAll()`. Metrics can expose operational topology and workload details. Require an explicit deployment decision: internal-only network exposure or authentication/authorization. Public exposure should not be the default.

### P1 — Tenant and authorization claims require end-to-end verification
The code places `tenant_id` and `authorities` in a signed JWT and copies them into the principal. This is only safe if token issuance is restricted, permissions are refreshed/revoked according to policy, and every sensitive endpoint has correct method-level authorization. Test the complete security filter order and negative authorization cases; source snippets alone do not prove this.

### P2 — Additional correctness/operational checks
- Confirm every migration exists, is uniquely versioned, and Flyway can migrate a fresh database to the current version.
- Review seed migration conflict handling: `ON CONFLICT DO NOTHING` without a precise conflict target can conceal unrelated uniqueness conflicts.
- Review all recovery SQL in `RUNBOOK.md` for tenant scoping, audit logging, operator authorization, and safe transactional execution before using it in production.
- Ensure the metrics, readiness, health, and error responses never leak tenant data, secrets, or internal exception details.
- Pin dependency/container image versions and run dependency, container, and infrastructure scans.

## Included source replacements

1. `ProviderHealthProbe.java` — avoids holding a transaction over HTTP and applies consistent timeouts and safer health classification.
2. `WebhookDeliveryRepository.java` — adds database-side status counting.
3. `WebhookDeadLetterMonitor.java` — removes the 1,000-row cap and retains last known values on monitor failure.

These replacements are targeted patches, **not a complete corrected LUMI release**. The tenant RLS connection design and JWT validation are intentionally marked as blocking review items rather than silently changed without the full repository, complete configuration, and integration tests.

## Required acceptance gate

Do not call the project production-ready until all of these pass on the canonical repository:
1. `mvn -B -ntp clean verify` using the pinned JDK/Maven versions.
2. Flyway migration from an empty PostgreSQL database and upgrade from the supported previous version.
3. Cross-tenant RLS tests using the actual least-privilege application role and pooled connections.
4. JWT negative tests and endpoint authorization tests.
5. Kafka/Redis/PostgreSQL integration tests, including retry, idempotency, DLQ, restart recovery, and concurrent writes.
6. Dependency and container scans with no unresolved critical/high findings, or documented risk acceptance.
7. Backup restore and rollback rehearsal; health/metrics endpoints reviewed for exposure.

## Status

**Current evidence-based status: NOT VERIFIED FOR PRODUCTION.** This does not mean every module is broken; it means the supplied text export and available environment do not provide the evidence required to certify the full system.
