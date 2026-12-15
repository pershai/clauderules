---
name: qa-verify
description: "Adversarial fact-check of a finished QA artefact (test report, bug report, test plan, PR comment): linter, then fresh-context verifiers try to refute every claim against evidence in results/. Use before a PR comment, commit, or PASS/CLOSED verdict. Not for coverage gaps before execution (/qa-plan-review)."
---

# /qa-verify — adversarial verification of backend QA artefacts

Purpose: catch the classic QA-artefact failure modes — inferred causes written as confirmed findings, claims with no evidence behind them, invented method / class / config names, wrong environment data — **before** they reach the tracker or a commit.

See `rules/investigation_discipline.md` for the underlying discipline (hypotheses ≠ findings; cite-after-checking).

Adapted from `qa/skills/qa-verify/SKILL.md` for backend service work. Mobile-specific bits (device tier files, marker specs, `assert-markers.py`) omitted — the same fresh-context refutation pattern applied to backend test-artefacts.

## Core principle

**The verifier must not see the author's reasoning.** All verification happens in fresh-context subagents that receive only (a) the extracted claims and (b) paths to raw evidence. Never paste the main conversation's analysis, hypotheses, or the report's own narrative into a verifier prompt — a verifier primed with the author's story will confirm the story.

## Input

`/qa-verify <path-to-artefact>` — one or more markdown artefacts (test-report, bug-report, test-plan findings section, PR-comment). If no path is given, target the artefact being worked on in the current conversation; if ambiguous, ask.

## Artefact-type policy

The bar differs by artefact type — in *formality*, never in *accuracy*:

- **test-report / test-plan findings / bug report / RCA** — full procedure below: every claim verified against raw evidence, evidence pointers expected on findings.
- **PR-comment / ticket-comment** — it is a summary of an already-verified report. Do NOT require evidence pointers (evidence lives in the linked report; the linter skips the no-evidence check for `*pr-comment*` / `*ticket-comment*` / `*comment*` files). Instead verify **summary consistency**: every claim in the comment must trace to a claim in the verified report at the same or weaker strength. Dropping caveats is fine only while the claim stays true — a not-run, deferred, or inherited-coverage item must never surface as verified in the comment.

Order of work follows: verify the report first, then check the summary against it.

## Procedure

### Step 1 — deterministic lint

```bash
python3 .claude/scripts/verify-report.py <artefact> [<artefact> ...]
```

Fix ERRORs (broken links, frontmatter status contradicts body verdict) immediately — they are mechanical. Carry WARNs (missing evidence pointers, speculative wording) into Step 3 as claims needing extra scrutiny.

A ticket should finish with **0 warnings standing**: each is either resolved (name the case / trace ID / results pointer in the item — preferred) or consciously suppressed with `no-evidence-ok`. A warning left standing means nobody adjudicated it.

### Step 2 — claim extraction and evidence inventory

1. Read the artefact. Extract every discrete factual claim into a numbered list C1..Cn, **quoted verbatim**: each finding, each result-summary bullet, the verdict itself, each resolved open question, each environment/version statement. A compound bullet is several claims.
2. Inventory the evidence in the ticket folder (default `results/`): raw application logs, structured log excerpts, HTTP request/response captures, DB snapshots (`SELECT` output), trace exports, metric snapshots, screenshots. Classify each file:
   - **Raw / machine-captured** — logs, response bodies, `curl -i` output, DB SELECT output, metric dashboard exports
   - **Recorded / tester-written** — observation notes, dev-answer records, table cells filled by hand
3. Map each claim to the evidence file(s) that should support it. A claim that maps to nothing is already the answer: **UNSUPPORTED** — no agent needed.

### Step 3 — fresh-context adversarial verification

Group claims by evidence source and spawn verifier subagents (Agent tool, `general-purpose`). Batch: one agent per evidence group, 2–3 agents for a normal ticket, up to 6 for a large campaign — not one per claim.

Each verifier prompt contains ONLY:
- the claims of its group, verbatim, with IDs;
- absolute paths to the mapped evidence files (and log-slicing hints for logs > 1000 lines: grep-based errors digest → time-window slice → jq for structured JSON — see `rules/qa_workflow.md` §4);
- the instruction:

    > Your job is to REFUTE each claim from the evidence. For every claim
    > return a verdict with a citation (file + line numbers or timestamps).
    > Do not assume anything not present in the files. If the evidence neither
    > confirms nor contradicts, say so — do not fill the gap.

Verdicts:

- **CONFIRMED** — raw evidence supports the claim; citation attached.
- **RECORDED-ONLY** — backed only by tester-written notes / observation cells. Acceptable for API-response observations by hand, but flag it: the report must not present it as log-verified.
- **UNSUPPORTED** — no evidence found for the claim.
- **CONTRADICTED** — evidence says otherwise; citation attached.

**Circularity rule:** the artefact under verification (and its own conclusions) is never evidence for itself. Test-plan expectations are not evidence of outcomes.

### Step 4 — convention check (one extra agent, same fresh-context rule)

One subagent receives the artefact path plus the project's convention sources (whatever the project defines: OpenAPI spec, protobuf files, service README, `rules/api_docs.md` output) and checks:

- **Hypotheses mixed into findings lists** — causal claims need dev / source-code confirmation or an explicit `(hypothesis — not yet verified)` marker. See `rules/investigation_discipline.md` Rule 2. Generic — run always.
- **Domain vocabulary** — every method / class / config-key / endpoint / error-code named in the artefact must exist in the codebase or documented in the API spec. Invented names are a known failure mode. Grep the code / spec; flag names not found.
- **Service versions / commit SHAs / environment identifiers** — every version reference in the Environment section must be plausible (looks like a semver, a git sha, or a documented env label). This is a syntactic sanity check, not deep validation.

### Step 5 — verdict and write-up

1. Write `verification.md` next to the artefact (English):

    ```markdown
    ---
    artefact: docs/tests/orders/test-report.md
    date: YYYY-MM-DD
    verdicts: 12 confirmed / 2 recorded-only / 1 unsupported / 0 contradicted
    ---

    ## Claim verdicts
    | # | Claim (verbatim) | Verdict | Citation |
    |---|---|---|---|
    | C1 | ...              | CONFIRMED | results/A1-response.log:12 |
    | C2 | ...              | UNSUPPORTED | no artefact found in results/ |
    | ... | ...             | ... | ... |

    ## Convention check
    - hypotheses mixed into findings: none / list
    - unknown vocabulary: none / list ({name, file:line, closest match in code})
    - version references: OK / suspicious ({item, reason})
    ```

2. Summarize in the conversation, leading with UNSUPPORTED / CONTRADICTED.

3. **Gate:** while any claim is UNSUPPORTED or CONTRADICTED, the artefact is not final — no PR comment, no commit, no PASS/CLOSED status. Resolve each by:
   - Fixing the artefact (correcting the claim to match evidence)
   - Gathering the missing evidence (re-run scenario, capture the log this time)
   - Downgrading to an explicit `(hypothesis — not yet verified)` line, moved to the Hypotheses section

RECORDED-ONLY claims stay, but the report wording must not imply log-level proof.

## Examples

**CONFIRMED:**
- Claim C3: "POST /orders returns 400 with `error.code = VALIDATION_FAILED` on missing `userId`"
- Evidence: `results/case-N2-response.log`
- Citation: line 1-4 (HTTP/1.1 400, response body JSON `{"error":{"code":"VALIDATION_FAILED",...}}`)

**CONTRADICTED:**
- Claim C7: "The service handled 1000 rps at p95 < 300 ms"
- Evidence: `results/loadtest-2026-08-30.json`
- Citation: p95 was 340 ms at the 800 rps sample; 1000 rps sample not captured

**UNSUPPORTED:**
- Claim C11: "Cache-hit rate improved by 15%"
- Evidence: no dashboard export, no metric snapshot in `results/`

**RECORDED-ONLY:**
- Claim C4: "The response body was correctly formatted"
- Evidence: tester's observation cell in the results table; no raw response body saved. Flag: rephrase as observation, not log-verified.

## What this skill does NOT do

- It does not re-run tests — it checks that written claims trace to existing evidence.
- It does not judge test coverage or strategy (that is `/qa-plan-review`, a different skill).
- It cannot validate claims whose evidence was never captured; those become RECORDED-ONLY or UNSUPPORTED — which is exactly the signal that evidence should have been saved at execution time (see `rules/qa_workflow.md` §3 Evidence capture).

## Priority Context

- `rules/investigation_discipline.md` — Rules 1-3 that this skill enforces mechanically
- `rules/bug_reporting.md` — what a well-formed bug report looks like
- `rules/qa_workflow.md` §3 Evidence capture — where the evidence lives
- `rules/qa_workflow.md` §6 Verification before finalizing — when this skill runs
- `rules/qa_best_practices.md` §18 Exit criteria — the gate this skill implements
- `.claude/scripts/verify-report.py` — the deterministic linter Step 1 runs
- `.claude/scripts/pre-commit-verify-hook.sh` — the commit gate: a Claude Code hook (`.claude/settings.json`) that lints the staged QA artefacts before Claude runs `git commit`. Not CI: a commit made outside Claude is not checked
- `skills/qa-plan-review/SKILL.md` — companion, runs BEFORE execution
- QA-kit source: `qa/skills/qa-verify/SKILL.md`
