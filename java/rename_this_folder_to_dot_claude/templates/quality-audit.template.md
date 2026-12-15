# {service} — Quality Audit ({YYYY-MM-DD})

**Auditor:** Claude ({model})
**Standard:** `.claude/standards/microservice_quality_standard.md`
**Previous Audit:** [{previous-date}_audit.md]({previous-date}_audit.md) — {previous-score} / 10
{If first audit: **Previous Audit:** None — first audit}

## Final Score: **{X.X} / 10 — {Level}**

> Level legend: Junior (1-4) | Middle / Middle+ (5-7) | Senior- / Senior (7-9) | Staff (9-10)

---

## Scores by 7 Directions

| # | Direction | Score | Δ | Key Findings |
|---|-----------|:-----:|:-:|---------------|
| 1 | Architecture | {N} | {+/-/=} | {layers, god-classes with `File:line`, DTO mapping, SDK leakage} |
| 2 | Error Handling | {N} | {+/-/=} | {ProblemDetail, errorCode, regressions with `File:line`} |
| 3 | Data Access | {N} | {+/-/=} | {LAZY, EntityGraph, readOnly, migrations, equals/hashCode contract} |
| 4 | Resilience | {N} | {+/-/=} | {CircuitBreaker count, Retry, timeouts, missing protection with `File:line`} |
| 5 | Observability | {N} | {+/-/=} | {JSON logs, actuator endpoints, PII masking files count, business metrics, tracing} |
| 6 | Testing | {N} | {+/-/=} | {test classes count, Testcontainers, JaCoCo gate, E2E flow tests, Instancio} |
| 7 | Security | {N} | {+/-/=} | {JWT, rate limiting, HttpOnly cookies, secrets management, gaps} |

---

## What's Left

| # | Task | Priority | Estimate | Notes |
|---|------|:--------:|:--------:|-------|
| 1 | {description with `File:line` if applicable} | high/med/low | {Nh} | {context} |
| 2 | {description} | high/med/low | {Nh} | {context} |

---

## What's Done (do NOT list as missing in next audit)

| Topic | What's Implemented |
|-------|-------------------|
| {Feature 1} | {File names + brief description} |
| {Feature 2} | {File names + brief description} |
| ...    | ... |

> **For next auditor**: verify each item with `grep` before listing as missing in the next audit.

---

## Change History

| Date | Score | Δ | Key Change |
|------|:-----:|:-:|------------|
| {YYYY-MM-DD} | {X.X} | — | First audit in this format |
| {YYYY-MM-DD} | {X.X} | {+/-/=} | {summary of changes — what improved, what regressed} |

---

## Conclusions

{Optional 2-3 sentences: which scores changed and why (fixes, regressions, re-evaluation). Mention any blockers for moving to the next level.}
