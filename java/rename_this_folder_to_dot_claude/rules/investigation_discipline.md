# Investigation Discipline — never guess, never write unverified causes as findings

Four rules for handling uncertainty in QA / debugging / bug-report / RCA work and in status claims about code. They apply to specs, test plans, test reports, bug reports, status notes, commit messages, PR descriptions — anywhere claims persist — and to statements made in conversation about those artefacts or about the state of the code ("tests pass", "fixed", "done").

Adapted from `qa/rules/investigation-discipline.md` for backend service work.

## Rule 1: Never guess missing data

If information is missing or unclear — **ask the ticket owner (dev or PM), do not invent or assume**.

**Why:** QA and debugging work demand accuracy. Fabricated details lead to wrong test coverage, wrong reproductions, and misleading bug reports. The risk is highest at kickoff of a new investigation, when many details are still implicit and the temptation is to "just start writing".

**How to apply:**
- **Before starting work** (test plan, bug report, RCA, PR description) — ask clarifying questions and explicitly list gaps in the requirements or repro. Do not silently fill gaps inside the artefact.
- **While writing** — if a detail wasn't explicitly provided, either leave it as an open question in the document or stop and ask. Never fill gaps with assumptions presented as facts.

## Rule 2: Never insert unverified causal claims into reports

When investigating logs, metrics, traces, stack traces, or other evidence, **never write an inferred cause into a report, plan, status note, or commit message as a confirmed finding** — even if the cause looks obvious from the shape of the evidence.

**Why:** the pattern that killed us historically (ported from a real incident in the QA-kit): two "obvious" root causes ("a flag persists and blocks the flow", "the OS retries because a permission is missing") both collapsed when questioned — one was deliberate as-designed behaviour, the other had a completely different cause (job-queue contention). Both had already been written into artefacts as confirmed root causes, and the cleanup was expensive.

The same failure mode appears in backend work as: `NullPointerException` "must be because config is missing" (was actually a race condition); `pg_query_error` "must be connection pool exhaustion" (was a schema drift); slow endpoint "must be N+1" (was JIT warmup on first 100 requests). Every case: a plausible-looking hypothesis promoted to root cause without a code / metric / log check.

**How to apply:**
1. **Record the observation** with exact timestamps, log excerpts, stack frames — that part is fact and goes into reports as-is.
2. **Do not write the inferred cause** into any artefact until either the source code confirms it, a dev confirms it, or the ticket owner explicitly says "yes, write it up that way".
3. **Surface the inference as a question**, not a finding. Format: "Observation: X. Most plausible cause looks like Y, but I haven't verified in the code — should I file this as a question for the dev?"
4. If a cause is uncertain but the report needs to ship, mark it explicitly as `(hypothesis — not yet verified)` and keep hypotheses in a **separate list** from confirmed findings — never mixed in the same numbered list.
5. The temptation is highest when 1–2 log lines look like a clean story. Resist — repeating lines can be logging from multiple threads / retries / debounce rather than the causal signal. Always cross-check against the code that emits them.

Chat-level acceptance is not the same as "write it into the report as fact" — get an explicit "yes, write it that way" before persisting.

## Rule 3: Never claim "it's documented in X" without checking X first

Any statement of the form "file/README/rule/config X says Y", "this is documented in X", "X covers this" must be backed by a **check run right before the claim** — not by memory of having written it, and not by knowing that Y exists *somewhere*.

**Why:** confident-but-unchecked citation is the same failure mode Rules 1–2 target, applied to the team's own artefacts instead of product behaviour. Common instances:
- "Our tests cover that path" — grep the tests; often they don't
- "The config has a timeout" — read the config; often it's the client-side that has one and the server does not
- "That's in the ADR" — open the ADR; often the ADR is silent on that specific point
- "The runbook says restart the pod" — read the runbook; often it says something more nuanced

**How to apply:**
- Before saying "X documents/contains/says Y" — grep/read X **in that turn**. If the check wasn't run, phrase it as unverified: "should be in X, let me check".
- Verify in the form the reader consumes: rendered markdown hides `<!-- HTML comments -->`; content only in a comment does not count as documented.
- If a check reveals the claim was wrong, say so explicitly before fixing — a silent after-the-fact edit that makes the claim retroactively true is worse than the original error.
- Applies symmetrically to negative claims ("nowhere do we document Y") — those need a search, not a recollection.

## Rule 4: Never claim "done", "fixed" or "passing" without fresh evidence

A status claim about the code (the tests pass, the build is green, the bug is fixed, the change plan is implemented) rests on a command **run after the last edit, in this turn**, whose output you have read. Not on an earlier run, not on "the change is obviously right", not on a subagent's report.

**Why:** "should pass now" is the most expensive sentence in a session. The user commits on it, the pipeline fails, and the next session starts from a false state. Running the check costs seconds.

| Claim | Evidence it needs | Not enough |
|---|---|---|
| Tests pass | the test command's output after the last edit: 0 failures, exit 0 | an earlier run; "only a comment changed" |
| It compiles / builds | the build command: exit 0 | the linter passing; no red in the editor |
| Bug fixed | the original symptom, re-run: gone | the code changed, so it must be fixed |
| The regression test guards the fix | red-green: fix reverted → the test fails; fix restored → it passes | the test passed once |
| A subagent did the task | the diff shows the change, and you ran the checks yourself | the agent said "done" |
| The change plan is implemented | each plan step and testing-checklist item checked against the diff | "all tests pass" |

**How to apply:**
- Before writing "done", "fixed", "passes", "works", "ready" or a synonym: name the command that proves it, run it, read the whole output (exit code, failure count). Then state the claim with its receipt: "test command: 214 passed, 0 failed".
- What you could not run (no database, no network, too slow) is said as such: "compiles; integration tests not run, they need Docker". Never round "not run" up to "passes".
- A failing or partial result is reported as it is, with the output. It is not softened, and not retried quietly until it turns green.
- Completion reports, commit messages and PR descriptions follow the same rule: "Tested" lists what was run, not what should work.

## The distinction that matters in backend work

| Kind | Shape | Where it goes |
|---|---|---|
| **Fact** | Verifiable now against a source — code, config, log capture, metric query | Report body, unmarked |
| **Finding** | Fact discovered during this investigation, with the citation | Report body, cite the source |
| **Hypothesis** | Something plausible but not checked | Marked `(hypothesis)` — or moved to Open Questions |
| **Assumption** | Something we take on faith to move forward | Called out explicitly; not implied |
| **Speculation** | Prediction claimed as fact | Never — downgrade to hypothesis or delete |

**In a bug report §Actual behaviour or a test report §Findings, only facts and findings survive.** Hypotheses belong in a separate `## Hypotheses (not yet verified)` list.

## Cite-after-checking — the operational rule

The move that separates disciplined work from confident-looking prose:

1. You're about to write "the endpoint returns 500 when `X-User-Id` is missing"
2. **Before typing,** verify. Run the request; check the handler code; read the test that covers this case.
3. If confirmed → write the sentence with the file:line anchor OR the reproduction receipt (`curl` output, timestamped)
4. If not verifiable now → write "the endpoint appears to return 500 when `X-User-Id` is missing (hypothesis — no test covering this case as of {commit sha})" AND file a follow-up
5. Never: write the confident sentence first, add the citation later. You'll forget, or shape the citation to fit.

**The order is:** search → find (or not) → write. Not: write → search-for-support → find-something-adjacent → cite.

## Refutation, not confirmation

When checking a claim, try to prove it wrong, not right. Confirmation bias:
- You want the claim to be true (yours or a colleague's)
- You search until you find one supporting log line / one green test run
- You stop
- You cite that piece

The claim may still be false — one green test doesn't rule out failing ones. One matching log line doesn't rule out the many that contradict.

**Refutation:** search for what would show the claim is wrong. If nothing found after a reasonable search, only then mark it supported.

Concrete: "handles 1000 rps at p95 300 ms" — a confirmation-bias check finds one clean load-test; a refutation-bias check looks for the worst load-test in the history, the p99, the cold-cache scenario, the load on the day of the incident.

## What NOT to Do

- ❌ "The comment says thread-safe" without grepping locks / atomic operations
- ❌ "The test covers this" without opening the test file
- ❌ "The config is right" without reading the applied config (env vars, runtime)
- ❌ Promote a hypothesis to fact across drafts of the same document
- ❌ Cite a Slack message as authoritative — cite the ADR / code the Slack referred to
- ❌ Post-hoc rationalise a fix by inventing a "why" that fits the outcome
- ❌ Silently fill a requirement gap because "it's probably X"

## Checklist — before finalizing any bug report / test report / RCA / PR description

- [ ] Every factual claim has a citation (file:line, log timestamp, test id, metric query, ADR-N)
- [ ] Every hypothesis is marked hypothesis (not implied fact)
- [ ] Speculative wording ("might", "could", "seems", "possibly", "probably") absent from findings sections
- [ ] Coverage boundary explicit: "what I could not check"
- [ ] Cited primary sources — code / logs / metrics — not derived summaries
- [ ] Missing information filed as open questions, not silently guessed
- [ ] Every "tested / passes / fixed" claim rests on a command run after the last edit (Rule 4); what was not run is named

## Priority Context

- `rules/bug_reporting.md` — how a bug report looks when this discipline holds
- `rules/qa_workflow.md` — where reports and evidence live
- `rules/qa_best_practices.md` — 18 rules that include §11 "risk not just defects"
- `behavioral_patterns.md` — Assumption Surfacing block; adjacent discipline
- QA-kit source: `qa/rules/investigation-discipline.md`
