<!-- Shape per rules/bug_reporting.md: terse, observational, Actual before Expected,
     no invented names, no root-cause speculation. Sections marked (optional) are
     included only if genuinely present — delete otherwise. -->
---
title: <defect in one line>
status: New
severity: <per project calibration>
component: <short phrase — e.g. OrderService, /orders API, orders-db>
affects: <short phrase — service versions / envs / features>
reporter: <reporter>
date: YYYY-MM-DD
related: <links>
---

# <Same as title or shorter>

## Environment

| Field    | Value |
|----------|-------|
| Service  | <name @ version @ commit-sha> |
| Runtime  | <e.g. Java 21 / Python 3.12 / Go 1.23> |
| Env      | <dev / staging / prod> |
| DB       | <e.g. Postgres 16.2 — if relevant> |
| Cache    | <e.g. Redis 7.4 — if relevant> |
| Queue    | <e.g. Kafka 3.7 — if relevant> |

## Steps to reproduce

<!-- Prefer runnable steps (curl / psql / CLI) over prose. Include the trace ID
     or request ID if available — it is load-bearing for the dev. -->

1. …
2. …
3. …

## Actual behaviour

<1–3 sentences — what was observed during the steps. No speculation about the mechanism.>

## Expected behaviour

<1–3 sentences — the contrast.>

## Reproduction confidence

<High / Medium / Low> — reproduced <N>/<M> on <conditions>.

## Severity proposal

<level> — <brief reason per the project's severity calibration>.

## Evidence (optional — only if real artefacts exist)

<!-- Real artefacts only. No invented log lines, no pseudo-code. Every item points
     at a file in results/ or an externally accessible link (trace viewer, metric
     dashboard). -->

- <link to log capture / trace ID / metric snapshot / results/ file>

## Hypotheses (optional — not yet verified — MUST be marked)

<!-- Only if you have a genuine hypothesis worth capturing. Never mix into
     Actual behaviour. See rules/investigation_discipline.md Rule 2. -->

- <observation + plausible cause> — not verified; would need to check <what>

## Open questions for dev (optional — only real questions)

- …

## Linked artefacts

- <test-report / results/ paths / tracker links / related bug reports>
