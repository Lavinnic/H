# OMEGA ∞ — Quality scorecard from available evidence

This scorecard separates source-level improvements from quality that still requires executable evidence.

| Domain | Current evidence | Status | Release requirement |
|---|---|---|---|
| Tenant isolation / RLS | Filter-order and connection-lifecycle patch included | **BLOCKED** | PostgreSQL + Hikari pool tests with least-privilege DB role |
| Authentication / JWT | Strict claim/header checks and negative tests added | **PATCHED, NOT RUN** | Full test suite; session revocation and key-rotation validation |
| Authorization | Method-security configuration exists in export | **NOT VERIFIED** | Endpoint-by-endpoint positive and negative authorization tests |
| AI safety | Export documents redaction, allowlists, budgets and tool policy; invoker wiring is missing from export | **BLOCKED** | Resolve `EvaluationRunner.ModelInvoker`; adversarial regression set; prove every provider path uses controls |
| Model routing | `LATENCY` comparator is constant; `QUALITY` uses context window as proxy; `WEIGHTED` mixes tokens and cost units; region/hints appear unused | **BLOCKED** | Implement signal-backed routing; honor hints/region; define normalized objective weights and safe fallbacks; test each strategy |
| Financial correctness | Export documents immutable journals and `BigDecimal` | **NOT VERIFIED** | Ledger invariants, reversal, idempotency and concurrent-write tests |
| Distributed jobs / workflows | Export documents leases, retries and recovery | **NOT VERIFIED** | Crash/restart/duplicate delivery tests against real backing services |
| Webhooks / observability | Status gauges now count in DB without a row cap | **PATCHED, NOT RUN** | Load test, alert threshold review, DLQ recovery tests |
| Provider reliability | Probe no longer holds transaction across external HTTP | **PATCHED, NOT RUN** | Provider-specific HEAD behavior, timeout and egress-policy tests |
| Evaluation pipeline | Proxied short-transaction persistence and explicit tenant scope added | **PATCHED, NOT RUN** | Wire actual ModelInvoker and test job restart, tenant isolation, model-call transaction absence |
| Performance / scale | JMeter plans exist in export | **NOT VERIFIED** | Baseline, percentile latency, saturation, soak and regression thresholds |
| Configuration / migrations | The exported `application.yml` is contaminated | **BLOCKED** | Recover canonical config and run Flyway on clean + upgrade databases |
| Build / supply chain | `pom.xml` section exists in export | **NOT VERIFIED** | Clean reproducible build, SBOM, dependency/container scans |
| Recovery / operations | Runbook and chaos scenario files appear in export | **NOT VERIFIED** | Backup restore, rollback, failover and on-call rehearsal |

There is no defensible single “best in every field” grade until the required evidence exists. The safe target is a set of explicit service-level objectives, testable invariants and release gates per deployment profile.
