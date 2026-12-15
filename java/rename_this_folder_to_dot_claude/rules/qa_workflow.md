---
paths:
  - "**/feature-spec*.md"
  - "**/test-plan*.md"
  - "**/test-report*.md"
  - "**/test-case*.md"
  - "**/pr-comment*.md"
  - "**/ticket-comment*.md"
  - "**/bug-report*.md"
  - "docs/tests/**"
  - "docs/05_bug_reports/**"
  - "docs/06_test_plans/**"
---

# QA ticket workflow — layout, document flow, evidence discipline

The standard shape of a QA ticket for backend service work. Deviate only when the ticket is genuinely smaller (single-day spike, ad-hoc verify) — and deviate consciously.

Adapted from `qa/rules/qa-workflow.md` for backend services. Mobile / Android log-pipeline pieces omitted (see the QA-kit source if the project has mobile tests too).

## "Deviate consciously" — what that means

Dropping process ceremony (no feature-spec, no formal plan) is fine for a same-day ad hoc check. What's NOT fine is silently picking a testing scope. A request like "test the login endpoint" with no other context is ambiguous across layers that don't overlap:

- Contract (OpenAPI schema conformance)
- Functional (does it authenticate correctly for valid creds)
- Validation (does it reject malformed inputs correctly)
- Security (rate limiting, timing attacks, token handling)
- Observability (are the right events / metrics emitted)
- Performance (does it hold up under load)

Picking one and running with it is the same gap `rules/investigation_discipline.md` Rule 1 names for product requirements, applied to the shape of the check. Ask which layer(s) are wanted before starting.

## 1. Folder layout

```
docs/tests/<feature-name>/            OR   <ticket-id>/
├── feature-spec.md       ← requirements capture: what the feature must do, distilled
│                           from the ticket/docs/dev answers BEFORE the test plan
├── test-plan.md          ← methodology, matrix, pass/fail criteria, Findings, Conclusion
├── test-report.md        ← executive summary, per-scenario results, recommendations
├── pr-comment.md         ← short summary for the PR / tracker
└── results/              ← raw logs, derived logs, capture files, DB snapshots — evidence
```

Alternative locations per project convention:
- `docs/05_bug_reports/NNNNNN-<feature>/` — if the ticket produces a bug
- `docs/06_test_plans/NNNNNN-<feature>/` — if the project separates plans from reports

**Artefacts are created from `templates/`** — don't write them from a blank page; the templates encode the required sections and cross-reference the rules.

## 2. Document order

0. **feature-spec.md** (first) — the requirements artefact: Overview, Affected modules / endpoints, Related documentation, **R-numbered requirements (R1..Rn** — test-plan cases map to these ids per `rules/qa_best_practices.md` §12), Open questions. Written and clarified BEFORE the test plan — requirement gaps surface here, not mid-execution.

1. **test-plan.md** (before execution) — Background, Scope, Risk areas, Environment (service versions, env, data snapshot), Test matrix (**with a Req column** mapping each case to an R-id or `regression` / `exploratory`, §12), **Coverage dimensions table** (one row per dimension from `rules/qa_best_practices.md` §13, each decided: covered / not applicable / excluded), Pass/fail criteria, Open questions, empty Findings + Conclusion (filled as evidence accumulates).

2. **results/** (during execution) — raw artefacts as they come in; keep raw and derived side by side so any parse can be redone.

3. **test-report.md** (end of execution) — the artefact a stakeholder reads end-to-end without scrolling logs: executive summary, per-scenario results table, numbered evidence-based findings, recommendations ranked by impact, open dev questions, out of scope.

4. **pr-comment.md** (last) — **strictly derivative of the verified test-report, written after it, introducing no new claims**: every statement must trace to the report at the same or weaker strength. Dropping caveats for brevity is fine only while the claim stays true — items the report marks as not-run / deferred / inherited must never surface in the comment as verified.

## 3. Evidence capture during execution — not reconstructed later

Every executed scenario that produces a PASS/FAIL entry must leave **at least one machine-captured artefact** in `results/`, saved at the moment of execution. Tester-typed table cells are observations, not evidence: they cannot be independently re-checked.

- Create `results/` at ticket open, before the first scenario runs.
- Match the capture to the observation channel:
  - HTTP-response outcome → save response body + headers (via `curl -i` output or the test's response object serialised)
  - Persistence outcome → `SELECT` output showing the DB state, or the migration diff
  - Log-observed outcome → structured log capture (raw JSON + a grep-filtered slice)
  - Metric-observed outcome → the metric query + captured value at timestamp
  - Trace-observed outcome → the trace ID + a link to the trace viewer OR a pastebin of the spans
- For crashes, hangs, or 5xx from the service specifically: capture *every* available channel (app logs, request/response, downstream mocks, trace) — the causal signal often lives in a different channel than the symptom.
- Name artefacts so they map back to the matrix: `<case-id>-<env>-<short-what>.log|.json|.txt`.
- A voided / re-run attempt is part of the record — keep the failed attempt's artefact too.
- Dev answers that resolve open questions: record verbatim with attribution and date (`dev-confirmed ({name}, YYYY-MM-DD): …`). Legitimately textual evidence.
- If capture is genuinely impossible for a scenario, say so in the results doc at execution time and why — an explicit gap is a finding-grade fact; a silent gap looks like skipped discipline.

## 4. Log intake — read files, not inline paste

Any log above ~1000 lines must be passed as a file path in `results/`, not pasted into chat / issue tracker. Line-count first, then greppable slices, then read.

Command-line intake patterns per language ecosystem — see `rules/testing.md` for language-specific tooling; generic shapes:

```bash
# 1. size check first
wc -l results/case-A1-app.log

# 2. errors digest — surface stack traces / error-level entries
grep -iE '^(ERROR|FATAL|Exception|panic)' results/case-A1-app.log > results/case-A1-errors.log

# 3. time-window slice once a timeframe is known
awk '$1 >= "10:15:00" && $1 <= "10:16:00"' results/case-A1-app.log > results/case-A1-slice.log

# 4. structured JSON logs — jq for filter+project
jq 'select(.level=="error") | {time,msg,trace_id}' results/case-A1-app.jsonl
```

Save derived slices next to the raw log in `results/` so reports can point at them.

## 5. Large logs / captures: file paths, never chat attachments

Logs above ~200 KB must be passed as file paths, not pasted/attached into an AI-assistant chat — an attachment gets inlined into the prompt before any tool can run and fails on size. A file on disk has no such limit: the tools stream it and only derived slices enter context. Same discipline for the assistant: never load a whole raw log into context — line-count first, then filter, then read the derived files.

When a log arrives through chat: save it to `results/` before any analysis (chat attachments are ephemeral).

## 6. Verification before finalizing

Before a PR comment, commit, or PASS/CLOSED verdict on any QA artefact:

1. Run the deterministic doc-linter if the project has one (checks broken links, findings without evidence, speculative wording in Findings sections — see `rules/investigation_discipline.md`).
2. Run `/qa-verify` skill (if present) or an equivalent adversarial fact-check pass — fresh-context refutation of every claim against raw evidence.
3. UNSUPPORTED / CONTRADICTED claims block finalization. 0 lint warnings standing — each resolved or consciously suppressed.

A test-report that hasn't been verified is a draft, regardless of how polished it looks.

## 7. Escaped-defect coverage retro

Every defect arriving from outside planned testing (customer complaint, dev-found, incidental in a later ticket, prod incident) gets a coverage retro as part of handling it (`rules/qa_best_practices.md` §17):

- Name in one sentence which requirement, dimension, or technique would have caught it at plan time
- Land the fix as an artefact diff in the same commit as the escape analysis:
  - A new / sharpened row in the dimensions checklist
  - A knowledge-base failure mode
  - A template change
  - A new best-practice rule
- Retro without the diff doesn't count
- A genuinely unforeseeable escape is recorded as such — it calibrates residual-risk statements

## 8. Rendered-view rule — no reader-facing content in HTML comments

Team documents that people *read* — rules, reference docs, READMEs, standing checklists — must carry all their content in visible markdown. Rendered previews hide `<!-- HTML comments -->`; anything inside one does not exist for the reader.

HTML comments are legitimate in exactly one place: **fillable templates**, as author-facing scaffolding that is seen while editing the raw copy and disappears from the rendered filled artefact.

Corollary: when checking whether something "is documented", check the rendered view the reader consumes — raw text and rendered output are different documents (see `rules/investigation_discipline.md` Rule 3).

## Priority Context

- `rules/investigation_discipline.md` — the discipline all documents in this workflow follow
- `rules/bug_reporting.md` — the report shape for bugs found
- `rules/qa_best_practices.md` — the 18 rules cases and reports must honor
- `rules/testing.md` — language-specific test-writing (frameworks, fixtures, containers)
- `templates/test-plan.md`, `templates/test-report.md`, `templates/bug-report.md` — the skeletons
- QA-kit source: `qa/rules/qa-workflow.md`
