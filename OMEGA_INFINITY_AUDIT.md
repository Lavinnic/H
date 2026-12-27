# OMEGA ∞ — Upgrade Pack and Evidence-Based Readiness Review

## What changed in this pack

This pack makes targeted security and reliability improvements in the source shown in the supplied LUMI text export:

1. **Tenant filter ordering:** `TenantContextFilter` is placed after `JwtAuthenticationFilter` within Spring Security, and its servlet-container registration is disabled. It clears stale thread state, validates caller-supplied request IDs, and populates the tenant only from the authenticated principal.
2. **Connection-scoped RLS context:** `TenantAwareConnectionInitializer` replaces checkout-time `SET LOCAL` with parameterized PostgreSQL `set_config(..., false)`, clears the setting before returning the connection, and aborts a connection when cleanup fails. Missing tenant context becomes an empty value, which must deny tenant-scoped rows under the documented RLS policy.
3. **JWT hardening:** header algorithm/type, canonical signature encoding, signature-before-claims processing, token length, required claims, numeric dates, expiry/not-before/issued-at bounds, authority types, and configured TTL are checked. Issuance rejects empty tenant/user/session values and invalid authorities.
4. **Metrics access:** Prometheus is restricted to the explicit `ops:metrics` authority instead of being public. Deployment-specific scraping should use a protected network and a dedicated credential that is granted only this authority.
5. **Webhook monitoring:** status counts execute in the database, removing the 1,000-row undercount. A failed sample retains the last known values and emits a warning.
6. **Provider health probing:** no long transaction surrounds external HTTP; a single configurable request timeout is used, redirects are disabled, only 2xx indicates healthy, and malformed/non-HTTP(S) provider URLs fail closed.
7. **AI evaluation transaction boundaries:** moved state writes into a separate proxied persistence service, removed the transaction around the full shadow run, scopes the tenant for background evaluation, checks dataset/case ownership and count, and prevents database failures from being mislabeled as model failures.
8. **Tests included:** expanded JWT negative tests and focused connection-context lifecycle/scope tests.

## Blocking production gates

This is a source patch pack, **not a verified release**. Do not deploy it until all gates below pass in the canonical Git repository.

### P0 — Tenant isolation and connection-pool safety

Run PostgreSQL integration tests with the actual least-privilege application role (never superuser/table-owner/BYPASSRLS) and the real HikariCP pool. Prove:

- Request A can read and write only tenant A rows; request B can read and write only tenant B rows.
- Missing tenant context returns no tenant rows and rejects tenant-scoped writes.
- A connection borrowed for tenant A is reset before the next borrower; tenant B never sees A's context.
- The context survives transaction begin/commit/rollback exactly as expected.
- Background jobs establish explicit tenant context or use a separately designed privileged/system pathway with audited policy.
- The role cannot bypass RLS; evaluate `FORCE ROW LEVEL SECURITY` where appropriate.

The wrappers are defense-in-depth, not a substitute for actual database integration tests. Connection abort/reset behavior must be verified with the deployed driver and pool version. The unauthenticated login/bootstrap paths also need a separately designed, narrowly scoped tenant-resolution path if their database queries touch RLS-protected tables; do not simply trust a raw client tenant header.

### P0 — Evaluation runner wiring remains unresolved

The export declares `EvaluationRunner.ModelInvoker` as an interface but contains no concrete implementation or bean for it. Unless the authoritative repository defines that bean outside this export, Spring cannot construct `EvaluationRunner` and application startup will fail. This pack fixes its transaction/tenant boundaries but does not invent a provider adapter that could bypass model allowlists, safety policy, provider credentials, or prompt-version semantics. Restore the real implementation from the canonical repository or implement and test it against the approved provider/security design before release.

### P0 — Model-routing strategy is not implemented faithfully

The `ModelRoutingService` shown in the source export contains placeholders that produce misleading decisions:

- `LATENCY` sorts every candidate with the constant key `0`, so observed latency does not affect selection.
- `QUALITY` ranks by context-window size, which is not a measured quality score.
- `WEIGHTED` subtracts context-window tokens from estimated cost in micros, mixing incomparable units.
- `RouteRequest.region` is not used, and the visible gateway path does not honor `providerHint` / `modelHint`.

Do not advertise these strategies as effective. A correct implementation needs tenant-authorized candidate filtering, provider/model allowlists, region/capability constraints, recent latency/error/quality metrics, normalized objective weights, budget ceilings, deterministic tie-breaking, and fallback/circuit-breaker rules. If a required signal is absent or stale, routing should return an explicit policy result or use a documented safe default—not fabricate a ranking. Add tests for every strategy before rollout.

### P0 — Evaluation runner wiring remains unresolved

The input is a concatenated text export (~1.7 MB, about 412 file sections), not a Git repository or source archive. The export includes duplicate sections and `application.yml` contamination (`CONTINUE FROM EXACT FILE` plus unrelated code). Recover canonical `pom.xml`, all Java sources, configuration, Flyway migrations, and tests from the authoritative repository before applying this patch. Do not overwrite a source checkout with the text export.

### P1 — Security and authorization

- Test JWT expiration, future `nbf`/`iat`, malformed header/payload, wrong alg/type, wrong issuer/audience, missing tenant/session/jti, malformed authorities and signature tampering.
- Confirm revocation/session checks are performed where policy requires them. A valid signature alone does not revoke a stolen token.
- Review every mutation endpoint's `@PreAuthorize` and every use of token-carried authorities.
- Verify actuator endpoint exposure, `health` detail policy, exception responses, CORS/CSRF assumptions, key rotation, and secret delivery.
- Consider migration to a well-maintained JWT library if already approved for this codebase; if retained, maintain an explicit test suite and security review for the custom implementation.

### P1 — Functional and resilience validation

- Resolve the `EvaluationRunner.ModelInvoker` bean and then run `mvn -B -ntp clean verify` with the pinned JDK/Maven versions.
- Flyway migration from empty PostgreSQL and from each supported upgrade baseline.
- PostgreSQL, Kafka, Redis and pooled-connection integration tests; concurrent writes; retries; idempotency; outbox/inbox; dead-letter recovery; worker restarts.
- Confirm `ProviderHealth.record` semantics and whether the monitored provider endpoint supports `HEAD`; adjust only with provider contracts, not assumptions. The included probe records a single-probe error indicator (0 for 2xx, 1 otherwise), not a multi-sample rolling error rate.
- Test that global provider health jobs work under the actual RLS/security design and that egress rules block metadata/internal-network SSRF targets.
- Dependency, container-image, and infrastructure scans; resolve or formally accept critical/high findings.
- Backup restore, migration rollback/recovery, load testing, SLO/error-budget alerts, and disaster-recovery rehearsal.

## Environment and verification limits

Java 21 is present. Maven and Docker are not installed in the execution environment, so compilation, `mvn clean verify`, Testcontainers, and Compose-based integration tests could not be run. The source export is not canonical. The included unit tests are added but **have not been executed**.

## Overall status

**OMEGA ∞ — source hardening applied; production readiness NOT VERIFIED.** The next valid milestone is a clean build plus PostgreSQL RLS/pool integration tests on the canonical repository, not a claim that the software is already best-in-class or production-certified.

## Suggested measurable quality bar for the wider platform

- **Security:** threat model; least privilege; tested tenant isolation; dependency/container scanning; signed releases; secret rotation; audit trail.
- **Correctness:** unit and integration coverage of business invariants; migration reproducibility; property-based tests for money/ledger/idempotency.
- **Reliability:** deadlines, bounded retries with jitter, idempotency, DLQs, recovery tests, SLOs and alert runbooks.
- **Performance:** workload-specific baselines, query/index plans, bounded queues, load and soak tests; performance targets derived from expected traffic.
- **AI quality/safety:** provider/model allowlists, PII/secret redaction, prompt-injection/tool policy tests, evaluation sets, regression tests, cost and latency budgets.
- **Maintainability:** architecture boundaries enforced in CI, formatting/static analysis, clear ownership, SBOM and reproducible builds.
- **Operations:** health/readiness contracts, dashboards, trace correlation, backup restoration, rollback drills, staged rollout and feature flags.

“Best in every field” cannot be established from source appearance alone; it requires measurable targets and repeatable test evidence for each deployment profile.
