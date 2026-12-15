---
name: qa-plan-review
description: "Adversarial coverage review of a test plan before execution: plan linter, then blind fresh-context agents hunt gaps from the feature spec, coverage dimensions, and past bugs. Use after a test plan is drafted and before the first scenario runs. Not for checking results after execution (/qa-verify)."
---

# /qa-plan-review — adversarial coverage review of a backend test plan

Purpose: catch coverage gaps while they are still cheap — before execution, not in a customer complaint. Counterpart of `/qa-verify`, which checks that written claims trace to evidence *after* execution; this skill checks that the plan's coverage decisions are complete and defensible *before* it.

Adapted from `qa/skills/qa-plan-review/SKILL.md` for backend service work.

## Honest boundary

Per `rules/qa_best_practices.md` Coverage adequacy preamble: **no review can prove nothing is missed.** This skill raises the floor — every stated requirement covered, every known dimension decided, every historical failure mode revisited. What it cannot do is conjure unknown-unknowns; those are handled over time by the escaped-defect loop (§17).

## Core principle

**The gap-finder must not see the plan.** An agent that reads the plan first will anchor on its structure and confirm its choices. Independent derivation, then diff.

## Input

`/qa-plan-review <path-to-test-plan>` — the requirements artefact is auto-detected next to it (`feature-spec.md`) or named explicitly. If the plan is still being drafted in the current conversation, target that draft.

## Procedure

### Step 1 — deterministic lint

```bash
python3 .claude/scripts/verify-plan.py <test-plan.md> [--spec feature-spec.md]
```

Fix ERRORs immediately — they are mechanical:
- unmapped cases (matrix case with no R-id / regression / exploratory label)
- uncovered R-ids (spec requirement absent from matrix and Out-of-scope)
- undecided dimensions (Coverage dimensions row with empty decision cell)
- missing Out-of-scope section

WARNs are adjudicated the same way as in `/qa-verify` Step 1: each one either resolved in the plan or consciously suppressed with `plan-lint-ok` — **0 warnings standing** before Step 2.

### Step 2 — fresh-context gap hunting (three agents, one batch)

Spawn in parallel (Agent tool, `general-purpose`):

#### Agent 1 — Blind gap-finder

Receives ONLY the requirements artefact (path, verbatim content) — NOT the plan, not the ticket discussion, not this conversation's reasoning.

Instruction:

> You are designing test coverage for this spec from scratch. List everything
> that must be verified: per requirement, the positive / negative / boundary
> cases (rules/qa_best_practices.md §2, §3), state transitions and parameter
> combinations (§14), and the environment dimensions that plausibly affect it
> (§13 — API tier / persistence / upstream / runtime / feature flags / migration
> state / multi-tenancy / observability). Return a flat numbered list of
> checks, each one sentence, no prose.

The main context then diffs that list against the plan's matrix + dimensions table. Anything the agent derived that the plan neither covers nor explicitly excludes is a candidate **GAP**.

#### Agent 2 — Dimensions and model walker

Receives the plan AND the coverage-dimension catalog from `rules/qa_best_practices.md` §13 (the plan's own dimensions section plus the standard backend dimensions).

Checks the *quality* of each decision, not just its presence (the linter did that):

- A dimension marked `covered` must name cases that actually exercise it (e.g. "API — auth: covered by A2, A3" — verify A2 and A3 actually test auth)
- `not applicable` / `excluded` reasons must not contradict the spec (e.g. "not applicable — no auth on this endpoint" is a gap if the spec says the endpoint requires auth)
- Where behaviour is state- or combination-driven (§14), the model must exist in the plan and every transition maps to a case

#### Agent 3 — Failure-history agent

Receives the affected components (grepped from the spec / plan Background) plus the paths to prior bug reports (`docs/05_bug_reports/`) and postmortems.

Instruction:

> List every known failure mode, trap, or past defect relevant to these
> components, each with its source file. For each, note whether it would
> require a specific test-case shape (input, sequencing, timing, environment
> state) to reproduce.

The main context diffs against the plan: each known failure mode is either exercised by a case, explicitly excluded, or a **GAP** (§15 Defect clustering).

Skip this agent if the project has no `docs/05_bug_reports/` folder or no equivalent knowledge base — the skill degrades, it doesn't block.

### Step 3 — verdicts and adjudication

Each candidate finding gets one verdict:

- **GAP** — the plan neither covers it nor names it in Out of scope / dimension exclusions. Must be adjudicated by the QA owner: add a case, add an explicit exclusion with a reason, or reject the finding (agent over-reach happens — a rejected finding is recorded with the rejection reason, not deleted).
- **DECIDED** — already covered or explicitly excluded; cite the case id / exclusion line.

Write `plan-review.md` next to the plan (English):

```markdown
---
plan: docs/tests/orders/test-plan.md
date: YYYY-MM-DD
verdicts: 5 gaps / 12 decided
---

## Findings
| # | Category   | Finding | Verdict | Citation |
|---|------------|---------|---------|----------|
| G1 | Blind      | Missing case for empty items[] on POST /orders | GAP | agent 1, item 3 |
| G2 | Dimensions | Persistence — constraint violation marked `covered by A5` but A5 tests happy path | GAP | agent 2 |
| D1 | History    | Race condition BUG-000042 relevant to /orders — covered by C3 | DECIDED | C3 |
```

### Step 4 — gate

**Execution does not start while any GAP is unadjudicated.** Adjudication authority is the QA owner's (deferral discipline per `rules/qa_best_practices.md` §18 Exit criteria) — the skill proposes, never decides.

## Examples

**GAP (blind agent):**
- Agent 1 derived from feature-spec: "verify tenant isolation on POST /orders — user of tenant A cannot create order visible to tenant B"
- Plan: no such case; Out-of-scope: no such mention
- Adjudication needed: add a case, exclude with reason, or reject the finding

**DECIDED:**
- Agent 3 raised: "past bug BUG-000042 — connection pool exhaustion under 500+ concurrent requests"
- Plan matrix: case L3 covers "load test at 800 rps sustained for 60s" — same code path
- No action; note the linkage in the review doc

**REJECTED (agent over-reach):**
- Agent 1 raised: "verify UI rendering under RTL locale"
- Reason for rejection: backend service, no UI
- Recorded, not deleted — future runs will see the rejection reason

## What this skill does NOT do

- It does not judge the *results* of testing — that is `/qa-verify`, after execution.
- It does not prove completeness — it exhausts the *known* sources of coverage (spec, dimensions checklist, failure history).
- It does not replace the QA owner's judgement on scope: cost/benefit of covering a gap is an adjudication decision, not an agent verdict.

## Priority Context

- `rules/qa_best_practices.md` §12-15 (traceability / dimensions / model / defect clustering) — coverage anchors the agents work against
- `rules/qa_best_practices.md` §17 Escaped-defect loop — where gaps missed by this skill get fed back
- `rules/qa_best_practices.md` §18 Exit criteria — the gate this skill implements pre-execution
- `rules/qa_workflow.md` §2 Document order — where this skill fits (after plan drafted, before execution)
- `rules/investigation_discipline.md` — Rules 1-3, discipline underlying every agent verdict
- `.claude/scripts/verify-plan.py` — the deterministic linter Step 1 runs
- `skills/qa-verify/SKILL.md` — companion, runs AFTER execution
- QA-kit source: `qa/skills/qa-plan-review/SKILL.md`
