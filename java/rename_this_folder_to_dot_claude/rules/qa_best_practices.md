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

# QA best practices — 18 rules

Rules for designing test plans, writing test cases, executing tests, and writing reports for backend services. Eight sections: Requirements, Test design, Execution, Validation, Risk management, Coverage adequacy, Suite maintenance, Exit criteria.

Adapted from `qa/rules/qa-best-practices.md` — same 18 rules, backend-service framing (Testcontainers instead of `pm clear`, k8s pod instead of Android app process).

## Requirements

### 1. Requirements analysis before writing tests

Before writing any tests, analyse the provided documentation and code. Clarify ambiguities with the ticket owner. Surface logical contradictions in the requirements.

**How to apply:** read the spec / ticket in full before drafting any case; if code is available, verify the spec against the implementation (endpoint signatures, error paths, boundary values); for every ambiguity ask explicitly — do not invent a resolution; for every contradiction ("X should always Y" vs "X should Z under C") surface it as a question, not a guess.

## Test design

### 2. Coverage — use established test-design techniques

- **Boundary value analysis** — at, just below, just above each boundary: `0, 1, N-1, N, N+1` for counts / pagination / limits / list sizes
- **Equivalence partitioning** — group inputs into classes expected to behave the same (valid vs invalid email formats; auth roles; feature-flag branches); test one representative per class
- **Error guessing** — inputs experience says break things: empty strings, very long strings, unicode, whitespace, null / missing fields, wrong content-type, malformed JSON, network errors, races, timeout mid-transaction, revoked auth mid-request

**How to apply:** for each input / condition in the matrix note which technique applies; document the technique in the plan so reviewers see why each case exists.

### 3. Test types — positive, negative, and boundary scenarios

Every endpoint / use case in scope gets at least one positive case, one negative case (invalid input, missing auth, wrong content-type, downstream unreachable — verify graceful failure: correct status, meaningful error message, no state corruption), and one boundary case. If a category genuinely doesn't apply, note why explicitly — never omit silently.

### 4. Atomicity — one specific check per test case

If a case description contains "and" or "then verify also", split it. Atomic tests give precise failure attribution.

Example: **"POST /orders creates the order AND emits an event AND sends the email"** is 3 tests, not 1. Each one can fail independently, each surfaces a different defect.

### 5. Pass/fail criteria — measurable and observable

Each criterion must be verifiable from concrete evidence. Force it into a form like:
- "HTTP 200; response body matches `orderCreatedSchema`"
- "log contains `order.placed` structured event with `orderId` within 2 s"
- "row exists in `orders` where `user_id = X` and `status = 'placed'`"
- "metric `orders_created_total{status="success"}` incremented by 1"

If you find yourself writing "works as expected" — replace with a concrete observation. Every criterion should be greppable / queryable / assertable.

### 6. Risk-based prioritisation

Run highest-risk × highest-impact scenarios first; they determine test order, which scenarios get full vs sampled coverage, and what to drop if time runs short. Typical ordering:
- Core business flows (checkout, auth) > peripheral (settings, preferences) > cosmetic
- Money paths > data paths > read paths
- Areas known to fail in production > known-stable
- Regressions of recent changes > unchanged areas

## Test execution

### 7. Service-state hygiene — starting state is not incidental

Every test case must explicitly state the starting state. For backend services the starting-state axes are:

- **Cold start** — fresh process, no in-memory caches, empty connection pools (e.g. right after `docker run` or `kubectl rollout restart`)
- **Warm start** — process running, caches populated, pools open (steady-state prod)
- **Fresh data** — DB in a known clean state (e.g. Testcontainer just started, or after `TRUNCATE`)
- **Existing data** — DB has representative population
- **Recovery start** — process restarted after a crash / OOM / SIGKILL (partial state, replay from journal)

These are NOT interchangeable — a bug can exist only on cold start (e.g. connection pool warmup race), only on warm start (memoized value goes stale), or only with existing data (a migration path). A test labelled "cold start" run on a warm process measures something else.

If a result depends on cache state or pool warmth, capture that in the result row, not just pass/fail.

### 8. Stop, don't power through

If a step fails or behaves unexpectedly: stop and capture immediately — full log capture with timestamps, response body, request/response headers, trace ID, exact time, last action that worked. Only then decide: continue, restart, or escalate. Continuing past a failure pollutes the state, logs roll over, and the evidence is gone by the time anyone investigates.

Concrete backend example: an integration test failure that shows `500` — capture the response body, the app log for the request-id, the DB state (via `SELECT * FROM ...` on the relevant rows), and any downstream mock recording. Do not click "rerun" on CI without capturing first.

## Validation

### 9. Reproduction threshold — at least 3 same-condition runs

Before declaring a bug confirmed: 3 reproductions minimum on the same conditions (env, service version, data state, trigger); document each run.

For race-condition / timing bugs use 5–10 runs so frequency can be estimated. Same in reverse for fixes: 3 clean runs on the original failure conditions before "fixed". Always report the reproducibility rate (always / sometimes / once), not just pass/fail.

Two failure modes this rule alone doesn't cover:

- **Untested step necessity.** "3/3 with these steps" confirms the bug, not that every step is required. Before filing, try removing or simplifying a step and re-running — a step that turns out unnecessary misleads whoever reproduces from the report next.
- **Stale reproduction counts.** A rate reported once is a snapshot, not a permanent fact — if a later attempt under nominally same conditions fails to reproduce, update the reported rate (e.g. "3 of 4", downgrade confidence) rather than leaving the original count standing unchallenged.

### 10. Bug verification after fix

Re-run the **exact** original failing scenario (3× per rule 9) AND a regression sweep of adjacent scenarios — same code path, neighbouring endpoints, sibling trigger paths. A fix in shared code (a validator, a repository, a serializer) verified only on the original scenario misses regressions; when the change touches a shared component, re-run **all** flows through it, not only the one where the bug surfaced.

Document explicitly: `PASS — original conditions 3×, adjacent paths X/Y/Z also PASS`.

## Risk management

### 11. Identify and communicate risk, not just defects

- **Before testing:** identify risk areas in the plan (which endpoints changed, which shared code was touched, which upstream/downstream contracts might drift, which config knobs are new). Drive the matrix from that model.
- **During testing:** update the risk model — promote confirmed hypotheses, retire non-issues, surface newly discovered risks.
- **In reports:** always include an explicit **Out of scope / Not tested** section with reasons — that is how residual risk is communicated. Rank findings by impact, not chronologically. Observations without a confirmed cause are hypotheses, not findings (see `rules/investigation_discipline.md` Rule 2).
- **Ongoing risks** that can't be covered in the current run are filed as open questions or out-of-scope items — never dropped silently.

## Coverage adequacy

**Framing:** testing shows the presence of defects, never their absence — no plan can prove nothing is missed. These rules raise the floor: every *stated* requirement demonstrably covered, every *known* dimension explicitly decided, every *historical* failure mode consciously revisited. Unknown-unknowns are handled by rule 17's feedback loop, not by pretending the plan is complete.

### 12. Requirements traceability — both directions

Number the requirements / acceptance criteria (R1..Rn) in the requirements artefact; tag every test case with the requirement id(s) it covers.

Before execution: every requirement has ≥1 case in every applicable mode, or appears in Out of scope with a reason; every case maps back to a requirement or is explicitly labelled `regression` / `exploratory` (catches scope drift).

Gaps must be visible in the plan itself, not discovered after execution. Mechanical once IDs exist on both sides — lint it.

### 13. Coverage dimensions checklist — covered, not applicable, or explicitly excluded

Walk a fixed checklist of environment / state dimensions and record a decision for each: covered (by which cases) / not applicable (why) / excluded (why). For backend services the dimensions typically include:

- **API tier** — happy path, validation, auth (missing / invalid / expired), rate limit, content-type variants, request-body size limits
- **Persistence tier** — empty DB, single-row, many-row (pagination), constraint violations, concurrent-write races, transaction boundaries
- **Upstream / downstream** — dep available, dep timeout, dep 4xx, dep 5xx, dep flapping
- **Runtime env** — cold start, warm start, resource limits reached (CPU / memory / connection pool), graceful shutdown
- **Feature flags** — all combinations of relevant flags, if any
- **Migration state** — pre-migration, mid-migration, post-migration
- **Multi-tenancy** — tenant isolation checked
- **Observability** — logs / metrics / traces emitted with expected shapes

Silence is the only wrong answer; "excluded because X" is legitimate. The checklist is a living artefact — rule 17 feeds it.

### 14. Model-based coverage — state transitions and parameter combinations

When behaviour depends on state (order lifecycle, subscription phase, user tier): draw the state model, cover every valid transition at least once plus key invalid transitions. When behaviour depends on interacting parameters (auth-level × subscription-tier × region): decision table for small spaces, pairwise above that — never an unexamined subset of the cartesian product.

Show the model in the plan and mark which case covers which transition / combination — an explicit model makes coverage reviewable; without it "covered the flows" is unfalsifiable.

### 15. Defect clustering — weight coverage by failure history

Areas with past defects get disproportionate coverage. Before finalizing a matrix, search the project's `docs/05_bug_reports/`, issue tracker, and postmortems for the components the ticket touches; every historical failure mode becomes either a case or an explicit exclusion.

Prior bug tickets on the same component are input material — their reproduction scenarios are candidate regression cases. New fragile areas discovered during execution flow back into the knowledge base so the next plan inherits them.

## Suite maintenance

### 16. Pesticide paradox — refresh recurring checks

A regression check re-run unchanged catches fewer bugs over time; a suite that always passes is losing power, not proving safety. When an endpoint's contract changes, revising its regression set is part of the ticket. Rotate representatives within equivalence classes instead of pinning the same fixture values forever.

A check that has never failed across many runs is a review candidate: still relevant, or testing a tautology?

### 17. Escaped-defect feedback loop — every escape improves the checklist

Every bug arriving from outside planned testing (customer complaint, dev-found, incidental in a later ticket, prod incident) triggers a coverage retro: which requirement, dimension, or technique would have caught it at plan time?

Route the answer to a concrete artefact update — a dimension row (rule 13), a knowledge-base failure mode (rule 15), a template change, or a new rule here — in the same commit as the escape analysis; retro without the diff doesn't count. If the escape was genuinely unforeseeable, record that too — it calibrates residual-risk statements (rule 11).

## Exit criteria

### 18. Exit criteria — completion is explicit

Testing is complete only when every planned case is executed or explicitly deferred by the ticket owner with a recorded reason; no final artefact (report verdict, PR comment, "ready to merge") is produced from partial coverage without the deferral visible in it.

"No defects found so far" ≠ "tested" — the absence-of-errors fallacy. Reconcile the matrix first: every cell PASS / FAIL / BLOCKED / DEFERRED-by-owner, deferred and blocked cells listed in Out of scope with reasons.

Deferral authority sits with the ticket owner — proposing to defer is fine, deciding is not.

## Priority Context

- `rules/investigation_discipline.md` — Rules 1-3 that underpin best-practices §11, §17
- `rules/bug_reporting.md` — how findings from these rules get written up
- `rules/qa_workflow.md` — folder layout, evidence discipline, verification gates
- `rules/testing.md` — language-specific test-writing conventions (frameworks, coverage tools)
- QA-kit source: `qa/rules/qa-best-practices.md`
