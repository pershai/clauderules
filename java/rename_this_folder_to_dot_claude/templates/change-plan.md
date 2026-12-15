<!-- Change plan: workflow.md § For Significant Changes. Replace the <hints>, delete the
     example rows, keep each section short. It has two readers: the person who approves it,
     and the reviewer who checks the diff against it (/change-review). Before asking for
     approval, run the plan check (workflow.md § For Significant Changes, step 3). -->
---
title: <the change in one line>
status: Draft
date: YYYY-MM-DD
related: <ticket, ADR (docs/00_adr/######-*.md), bug report>
---

# ######: <title>

## Background

<The problem or the request, and why now. Facts with their source: file:line, ticket, log line, metric.>

## Goal

<One sentence: what the user or the system can do when this is done. Not "implement X": what X is for.>

## Must Be True When Done

<!-- Work backwards from the goal: what must hold for it to be reached? Usually 3-7 observable
     truths; more is fine when each one has a check of its own.
     Each names the check that proves it: a test to write (Class#method), a command, a curl.
     "Endpoint implemented" is a task, not a truth. "A repeated POST with the same key
     returns the first order and inserts no row" is a truth. A truth with no check is a hope. -->

| # | Truth | Verified by |
|---|---|---|
| T1 | A repeated `POST /orders` with the same `Idempotency-Key` returns the first order and inserts no second row | `OrderControllerIT#repeatedKey_returnsFirstOrder` (new) |
| T2 | <observable result> | <test or command> |

## Must Not Happen

<!-- What the change must not break or do, each with the check that shows it did not. Typical:
     no change to a public API or event contract, no schema change without a migration,
     existing tests left unchanged, no new dependency, no external call inside a transaction. -->

| # | Prohibition | Checked by |
|---|---|---|
| P1 | No change to the `OrderResponse` JSON contract | `OrderContractTest` stays green and unchanged |

## Affected Files

| File | Change |
|---|---|
| `src/main/java/.../OrderController.java` | <what changes> |

## Implementation Steps

<!-- In order. Each step is small enough to check on its own and names the truths it serves.
     A step that serves no truth is scope creep, or a truth is missing above. Process steps
     (docs, commit and MR, rollout) serve no truth and are marked (process). -->

1. <step> (T1)
2. <step> (T1, T2)
3. <step> (process)

## Testing Checklist

- [ ] The check of each truth is written first and seen red where it can be (`rules/testing.md` § Test-First Changes)
- [ ] The check of each prohibition runs
- [ ] `mvn test` (`mvn verify` with integration tests): the whole suite is green
- [ ] <manual or environment checks, if any>

## Out of Scope

<What this plan leaves out on purpose, and whether the user agreed. A requested item left out without a line here is scope reduction.>

## Rollback Plan

<How to undo it: revert the commit, a forward-fix migration, a feature flag. What happens to data written in the meantime.>

## Benefits and Estimated Time

<Why the change is worth it; the estimate.>
