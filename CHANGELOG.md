# OMEGA ∞ patch notes

## Security-critical
- Corrected the tenant context filter ordering relative to JWT authentication.
- Removed the unreliable `SET LOCAL`-at-checkout pattern and added parameterized session context plus reset/abort lifecycle.
- Hardened custom JWT validation and issuance.
- Changed Prometheus endpoint default from public to authenticated.

## Reliability/observability
- Replaced full-table webhook entity loading and 1,000-row cap with database-side status counts.
- Provider probes no longer keep a transaction open across external HTTP calls; timeout and response classification are consistent.

## Tests
- Added negative JWT cases.
- Added tenant connection initialization/reset lifecycle tests.

## Not verified
- Build/test execution, live PostgreSQL RLS behavior, Hikari pool eviction semantics, integration with the complete source repository, external dependency scans.

## Additional blocker identified
- Documented invalid/incomplete model-routing strategy implementations in the source export (`LATENCY`, `QUALITY`, `WEIGHTED`) and unused region/provider/model hints. These were intentionally not given fabricated heuristics without authoritative telemetry, policy semantics, and routing tests.
- Documented missing `EvaluationRunner.ModelInvoker` wiring in the supplied export as a potential application-startup blocker unless present in the canonical repository.
