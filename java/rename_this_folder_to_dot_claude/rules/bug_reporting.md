---
paths:
  - "**/bug-report*.md"
  - "docs/05_bug_reports/**"
---

# Bug-report style — terse, observational, no speculation

A bug report should let the reader find the defect in seconds, not parse five paragraphs of guesses. Reviewers read many reports in a session; padded, speculative writeups obscure the actual defect.

Adapted from `qa/rules/bug-report-style.md` for backend service work.

## Required sections

- **title** (frontmatter + H1) — concise, names the defect, no editorial
- **frontmatter** — `status`, `severity`, `component` (short phrase), `affects` (short phrase), `reporter`, `date`, `related` (links only)
- **Environment** — table: Service + version + commit, Runtime + env (dev/staging/prod), DB / cache / queue versions if relevant
- **Steps to reproduce** — numbered, terse, no commentary; runnable if possible (curl / SQL / CLI command)
- **Actual behaviour** — 1–3 sentences. Comes BEFORE Expected — it ties directly to what was observed during the steps.
- **Expected behaviour** — 1–3 sentences, as the contrast.
- **Reproduction confidence** — one line (High / Medium / Low + reproduction rate, e.g. 3/3)
- **Severity proposal** — one line (level + brief reason per the project's severity calibration)
- **Linked artefacts** — bullet list of links (logs, trace ids, metric queries, tracker links)

## Optional — include only if genuinely present

- **Evidence** — real logs / stack traces / trace ids / captured payloads. No invented log lines or pseudo-code.
- **Open questions for dev** — only real questions. Don't pad with rhetorical ones.

## Skip by default (only include if asked)

- **Summary** — title + Actual already convey it
- **Impact** — usually obvious from the defect; include only when non-obvious ("blocks all payment flow")
- **Likely root cause / suspects** — speculation; the dev diagnoses. If you have a real hypothesis, put it in a separate section marked `(hypothesis — not yet verified)` per `rules/investigation_discipline.md` Rule 2
- **"Why this matters" / motivation paragraphs**

## Style rules

- **Don't invent method / class / field / config names** to sound technical. If the code wasn't read, describe the behaviour in plain words.
  - Bad: "the `retryPolicy` field is ignored in `OrderService.retry()`"
  - Good: "orders that fail with a 5xx from the payment gateway are not retried"
- **Don't speculate about the mechanism** ("looks like a race", "must be a connection pool issue") in the body. If you have a verified hypothesis, put it under `## Hypotheses (not yet verified)` at the end.
- **No internal-shorthand identifiers** in the bug body (matrix tags, spec section numbers). They are meaningless to dev/PM/outside readers — describe the endpoint by its public path.
- **No padded `affects:` / `component:`** — short phrase, not a paragraph. `component: OrderService`, not `component: the service that handles order-related requests coming from the mobile clients`.
- **Tables in body only when they carry information a list can't.**
- **Prefer runnable steps** — a `curl` line, a psql query, a CLI invocation — over prose ("send a POST to the orders endpoint with...").
- **Include the trace ID / request ID** if available — one line, but load-bearing for the dev to find their end.
- **Never include secrets** — mask tokens, API keys, passwords, PII in steps and evidence. Even in a private tracker.

## Skeleton

```markdown
---
title: <defect in one line>
status: New
severity: <per project calibration>
component: <short phrase — e.g. OrderService, /orders API, orders-db>
affects: <short phrase — which service versions / envs / features>
reporter: <name>
date: YYYY-MM-DD
related: <links>
---

# <Same as title or shorter>

## Environment

| Field   | Value |
|---------|-------|
| Service | <name @ version @ commit-sha> |
| Runtime | <e.g. Java 21 / Python 3.12 / Go 1.23> |
| Env     | <dev / staging / prod> |
| DB      | <e.g. Postgres 16.2 — if relevant> |

## Steps to reproduce

1. …
2. …
3. …

## Actual behaviour

<1–3 sentences — what was observed during the steps.>

## Expected behaviour

<1–3 sentences — the contrast.>

## Reproduction confidence

<High / Medium / Low> — reproduced <N>/<M> on <conditions>.

## Severity proposal

<level> — <brief reason per the project's severity calibration>.

## Evidence (optional — only if real artefacts exist)

- <link to log capture / trace ID / metric snapshot / results/ file>

## Hypotheses (optional — not yet verified, must be marked)

- <observation + plausible cause> — not verified; would need to check <what>

## Open questions for dev (optional — only real questions)

- …

## Linked artefacts

- <test report / results/ paths / tracker links>
```

## What separates a good bug report from a bad one

**Good:**

```
## Actual behaviour
POST /v1/orders with `items: []` returns 500 with `NullPointerException`
in application logs. Expected 400 per OpenAPI schema.

## Steps to reproduce
1. curl -X POST https://staging.svc/v1/orders \
       -H 'Authorization: Bearer $TOKEN' \
       -d '{"userId":"...", "items":[]}'
```

**Bad:**

```
## Actual behaviour
The orders endpoint seems to have a null handling issue — probably in the
service layer — that causes it to blow up when the payload is empty.
Looks like the validation isn't wired properly to the schema.

## Steps to reproduce
1. Try to place an empty order via the API.
```

The bad version speculates about the location ("probably in the service layer"), the mechanism ("null handling issue"), and the design flaw ("validation isn't wired properly") — none verified. The good version reports what happened, cites the observable evidence (`NullPointerException` in application logs), and gives a runnable repro.

## Priority Context

- `rules/investigation_discipline.md` — the "why speculation is banned" underneath this rule
- `rules/qa_workflow.md` §3 Evidence capture — where the evidence in `Evidence:` lives
- `rules/testing.md` — how the eventual regression test looks
- `templates/bug-report.md` — the shell to copy
- QA-kit source: `qa/rules/bug-report-style.md`
