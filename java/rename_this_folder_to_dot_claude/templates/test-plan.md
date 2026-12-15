<!-- Written BEFORE execution (rules/qa_workflow.md §2). Findings and Conclusion stay
     in the plan, empty at first, and are filled as evidence accumulates. -->
# Test Plan: [Feature / Endpoint / Release Name]

## Background

<What is being tested and why; link to the ticket / requirements / feature-spec.>

## Scope

### In scope

- …

### Out of scope

<!-- Residual risk is communicated here. Every excluded area names a reason. -->

- <what is deliberately NOT tested and why>

## Risk areas

<!-- Per rules/qa_best_practices.md §11: what could break, which surface is most
     exposed, which upstream/downstream contracts might drift. The matrix below
     is driven by this. -->

- …

## Test environment

| Item            | Value |
|-----------------|-------|
| Service / build | <name @ version @ commit> |
| Runtime         | <e.g. Java 21 / Python 3.12 / Go 1.23> |
| Env             | <dev / staging / test-cluster> |
| DB              | <e.g. Postgres 16 via Testcontainer> |
| Cache / queue   | <if relevant> |
| Test data       | <fixture / seed / recorded traffic> |
| Test accounts   | <if relevant> |

## Test matrix

<!-- Evidence: how each case's outcome is captured AT execution time (response body,
     log slice, DB SELECT, metric query, trace ID) — rules/qa_workflow.md §3.
     Every executed case leaves that artefact in results/.

     Starting state per case is explicit — rules/qa_best_practices.md §7.
     Backend service starting states:
       - Cold start (fresh process, empty pools/caches)
       - Warm start (steady-state, pools open, caches populated)
       - Fresh data (DB clean, e.g. right after Testcontainer boot)
       - Existing data (representative population)
       - Recovery start (after crash / restart)

     Req: the R-id(s) from the feature-spec this case covers, or `regression` /
     `exploratory` for cases outside the spec — rules/qa_best_practices.md §12.
     Every R-id must appear in ≥1 row (or in Out of scope with a reason). -->

| ID | Req | Description | Priority | Starting state | Evidence | Status |
|----|-----|-------------|----------|-----------------|----------|--------|
| A1 | R1  |             |          |                 |          |        |

## Coverage dimensions

<!-- One row per dimension from rules/qa_best_practices.md §13. Decision is one of:
     covered (name the case ids) / not applicable (why) / excluded (why).
     Silence is the only wrong answer. When behaviour is state- or
     combination-driven, also show the model per §14 (states/transitions or
     parameter table) and mark which case covers which transition.

     Backend service dimensions typically include: API tier, persistence tier,
     upstream/downstream, runtime env, feature flags, migration state,
     multi-tenancy, observability. Add project-specific dimensions here. -->

| Dimension                     | Decision | Cases / reason |
|-------------------------------|----------|----------------|
| API — happy path              |          |                |
| API — validation errors       |          |                |
| API — auth (missing/invalid)  |          |                |
| Persistence — empty DB        |          |                |
| Persistence — many-row / pagination |    |                |
| Persistence — constraint violation |     |                |
| Upstream dep — timeout        |          |                |
| Upstream dep — 5xx            |          |                |
| Runtime — cold start          |          |                |
| Runtime — resource limits     |          |                |
| Feature flags — combinations  |          |                |
| Observability — logs/metrics/traces emitted |  |         |

## Pass/fail criteria

<!-- Measurable and observable only (rules/qa_best_practices.md §5): concrete HTTP
     status, structured log entry, DB row state, metric increment — never
     "works correctly". Every criterion should be greppable / queryable / assertable. -->

- A1: …

## Open questions

<!-- Requirement gaps and ambiguities surfaced before execution.
     Never silently filled — see rules/investigation_discipline.md Rule 1. -->

- …

## Findings

<!-- empty until execution; numbered, evidence-based; hypotheses go to a separate
     list below marked `(hypothesis — not yet verified)`. Rank by impact. -->

## Hypotheses (not yet verified)

<!-- delete section if none; never mix hypotheses into Findings. -->

## Conclusion

<!-- empty until execution -->
