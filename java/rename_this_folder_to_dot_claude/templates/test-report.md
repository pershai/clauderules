<!-- Written at END of execution (rules/qa_workflow.md §2) — the artefact a stakeholder
     reads end-to-end without scrolling logs. Every finding points at evidence in
     results/. Verify before finalizing (rules/qa_workflow.md §6). -->
---
status: <PASS | FAIL | PARTIAL>
---

# Test Report: [Feature / Endpoint / Release Name]

## Executive summary

<One paragraph: what was tested, on what, the verdict, the one thing the reader must know.>

**Verdict: <PASS | FAIL | PARTIAL>.**

## Test environment

| Item             | Value |
|------------------|-------|
| Service / build  | <name @ version @ commit> |
| Runtime          | <e.g. Java 21 / Python 3.12 / Go 1.23> |
| Env              | <dev / staging / test-cluster> |
| DB / cache / queue | <versions used> |
| Test window (dates) |  |

## Per-scenario results

<!-- Every PASS/FAIL cell is backed by a machine-captured artefact in results/,
     named so it maps back to the matrix: <case-id>-<env>-<what>.log|.json|.txt.
     rules/qa_workflow.md §3 — evidence at execution time, not reconstructed. -->

| ID | Description | Starting state | Result | Evidence |
|----|-------------|----------------|--------|----------|
| A1 |             |                |        | results/… |

## Findings

<!-- Numbered, evidence-based, ranked by impact — not chronologically. Each finding
     carries an evidence pointer (link / results/ path / timestamp / case id).
     Hypotheses live in the separate list below, never mixed in here.
     See rules/investigation_discipline.md Rule 2. -->

1. …

## Hypotheses (not yet verified)

<!-- observation + plausible cause, explicitly marked — or delete the section. -->

- …

## Recommendations

<!-- Ranked by impact. -->

1. …

## Open dev questions

- …

## Out of scope / not tested

<!-- Residual risk the reader must know about — area + reason.
     See rules/qa_best_practices.md §11. -->

- <area + reason>
