OMEGA ∞ — LUMI upgrade patch pack

This archive contains targeted replacement source files and stronger JWT tests derived from the supplied text export. It is NOT a complete reconstructed repository and is NOT a certified release.

Apply the files under src/ to the canonical LUMI repository, review the diff, then run the acceptance commands in OMEGA_INFINITY_AUDIT.md. Do not deploy until RLS isolation and connection-pool reuse tests pass against PostgreSQL using the actual least-privilege application database role.

Main changes:
- Run TenantContextFilter after JWT authentication within Spring Security, not as an early servlet filter.
- Replace SET LOCAL at connection checkout with parameterized session set_config plus reset-on-close; abort when the reset fails.
- Harden JWT header, signature encoding, mandatory claims, time bounds, token length, and authorities parsing.
- Keep Prometheus metrics authenticated by default.
- Use DB-side webhook status counts and remove the previous 1,000-row cap.
- Avoid holding a DB transaction during AI provider network probes and apply one configurable timeout.
- Separate AI evaluation model calls from short persistence transactions and establish explicit tenant scope.
- Include a quality scorecard and release gates; model-routing strategy placeholders remain a P0 blocker.

Important limitations:
- Maven and Docker are not installed in this execution environment; compile/integration tests were not run.
- The supplied source is a concatenated text export with duplicated/malformed portions, not a canonical ZIP/Git repository.
- Connection-level RLS safety depends on PostgreSQL integration tests and a DB role that does not bypass RLS. The patch alone is not proof of tenant isolation.
