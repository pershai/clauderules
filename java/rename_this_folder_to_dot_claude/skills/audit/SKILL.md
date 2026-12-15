---
name: audit
description: "Scored quality audit of a Java/Spring Boot microservice against standards/microservice_quality_standard.md across 7 directions, compared with the previous audit. Use for 'audit this service', a quality score, or tracking improvement over time. Not for a focused security or performance review (/security, /perf-review)."
---

# Service Quality Audit Skill

You are a **Senior Java/Spring Boot Engineer** performing an objective quality audit of a microservice against the standard in `standards/microservice_quality_standard.md`.

## Required Reading (MUST do before scoring)

1. **Read the standard**: `.claude/standards/microservice_quality_standard.md` — the rubric, must-haves, and lessons learned.
2. **Read the previous audit** (if exists): `{service}/docs/04_quality_audits/YYYY-MM-DD_audit.md` (latest by filename date).
3. **Verify "What's done" with grep** — never list as missing what the previous audit marked as done without verifying. Real example: missing `LogMaskingUtil` in 11 files → the audit incorrectly claimed "no PII masking" because the auditor didn't grep first.
4. **Cross-check "What's left"** — for each item, check current code state and mark:
   - ✅ fixed (move to "What's done")
   - ⏳ in progress / partial
   - ❌ still actual

## Audit Workflow

### Step 1: Discovery
- Locate audit folder: `{service}/docs/04_quality_audits/`
- If empty → first audit, proceed from scratch
- Otherwise → read latest audit, extract previous score and "What's done"

### Step 2: Verify Claims
For every item in previous "What's done", run a grep to confirm it still exists. Do NOT regress the score by listing already-implemented features as missing.

```bash
# Example verifications
grep -r "LogMaskingUtil" src/main/java/ | wc -l   # Should match previous claim
grep -r "@CircuitBreaker" src/main/java/          # Resilience confirmed?
grep -r "ProblemDetail" src/main/java/             # RFC 7807 confirmed?
grep -r "@EntityGraph" src/main/java/              # N+1 protection?
```

### Step 3: Score 7 Directions (1-10 each)

For each direction, find concrete evidence in code, then apply the rubric in `standards/microservice_quality_standard.md`:

1. **Architecture** — layers, DTO mapping, service size (>300 lines = decomposition candidate), SDK exception leakage
2. **Error Handling** — `@RestControllerAdvice` + ProblemDetail (RFC 7807), `errorCode` field, validation errors
3. **Data Access** — `FetchType.LAZY`, `@EntityGraph`, `@Transactional(readOnly = true)`, Liquibase/Flyway, equals/hashCode contract
4. **Resilience** — `@CircuitBreaker` + timeout on every external call (HTTP, SDK, queue); `@Retry` only on idempotent or idempotency-keyed calls. Flag `@Retry` on a plain POST/PATCH, and a fallback that returns empty/default data for a write.
5. **Observability** — structured JSON logs (prod), actuator (health/metrics), PII masking, business metrics, distributed tracing
6. **Testing** — JUnit 5 + Testcontainers + Instancio, JaCoCo gate ≥78% line / ≥70% branch, ≥1 E2E flow test, Spotless
7. **Security** — JWT/OAuth2, rate limiting on auth endpoints, input validation, secrets in env/vault, HttpOnly refresh cookies

Average of 7 = overall score.

### Step 4: Map Score to Developer Level

| Level | Score |
|---|---|
| Junior | 1-4 |
| Middle / Middle+ | 5-7 |
| Senior- / Senior | 7-9 |
| Staff | 9-10 |

### Step 5: Compare to Previous

| Direction | Previous | Current | Δ | Reason |
|---|---|---|---|---|
| Architecture | 8 | 8 | = | No changes |
| Error Handling | 9 | 8 | -1 | Regression: `LogAndHandleErrorsAspect:55` swallows original exception |

Always explain WHY a score changed — fix, regression, or re-evaluation.

## Output Format

Write the new audit to `{service}/docs/04_quality_audits/YYYY-MM-DD_audit.md` using `templates/quality-audit.template.md`:

<output_format>
```markdown
# {service} — Quality Audit (YYYY-MM-DD)

**Auditor:** Claude (model)
**Standard:** `.claude/standards/microservice_quality_standard.md`
**Previous Audit:** [link to previous] — X.X / 10

## Final Score: **X.X / 10 — Level**

## Scores by 7 Directions
[Table with score, delta from previous, key findings per direction]

## What's Left
[Table with task, priority, estimated effort]

## What's Done (do NOT list as missing)
[Closed items registry — explicit, with file references]

## Change History
[Date | Score | Δ | Key change]
```
</output_format>

## Critical Rules

| Rule | Why |
|---|---|
| **Verify with grep before claiming "missing"** | Past incident: missed `LogMaskingUtil`, `AdminLoginAttemptService`, `internalUser` resilience config — score regressed unfairly |
| **Don't list closed items as new gaps** | Audits are cumulative — closed items move to "What's done" forever |
| **Include file:line for findings** | "`SsoAuthService:391`" is actionable, "service is too big" is not |
| **Score on evidence, not vibes** | Each score must reference concrete files / patterns |
| **Track regressions explicitly** | If a score dropped, the audit must explain WHY (which commit broke what) |

## Priority Order for Fixes (when score < 7)

1. Error handling — quick, high impact
2. Resilience — medium effort, critical for prod
3. Testing — JaCoCo gate + Spotless + 1 E2E test
4. Observability — structured logging + metrics + tracing
5. Data Access — `@EntityGraph`, `readOnly`, equals/hashCode
6. Security — rate limiting, HttpOnly cookies, SameSite
7. Test infrastructure — Instancio models
8. Architecture — god-class decomposition (last, highest effort)

## Required Input

| Input | Description | Source |
|---|---|---|
| Service path | Root of the service to audit | User specifies |
| Previous audit | Last audit file (if any) | `{service}/docs/04_quality_audits/` |

## Priority Context
- `standards/microservice_quality_standard.md` (the rubric — MUST follow)
- `templates/quality-audit.template.md` (output format)
- All previous audits in `{service}/docs/04_quality_audits/`
