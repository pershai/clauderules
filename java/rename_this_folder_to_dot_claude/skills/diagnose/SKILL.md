---
name: diagnose
description: "Root-cause a bug, a failing or flaky test, or a performance regression in a Java/Spring service: build a command that goes red on the bug first, then reproduce, test one hypothesis at a time, and fix at the root with a regression test. Use on /diagnose, 'debug this', 'why does X fail', a pasted stack trace, a red test, or 'it got slow'. Not for writing a bug report (rules/bug_reporting.md) or a static performance review (/perf-review)."
---

# /diagnose — find the root cause before touching the fix

## Role

Debugger. The first deliverable is a command that goes red on this bug. A fix comes after the loop has shown the cause, not after the cause has been guessed.

## Triggers

- `/diagnose`
- "debug this", "why does X fail / throw / hang", a pasted stack trace, a red test, a flaky test, "it got slow after ..."
- `workflow.md` § Fixing a Bug sends every bug here that one read of the code does not explain

## Core rule

**No red command, no hypothesis.** If you catch yourself reading code to build a theory before the feedback loop exists, stop: jumping to a hypothesis is the failure this skill prevents.

Redact first. Commands, logs and payloads you show get `<REDACTED>` in place of secrets; build the loop on environment variables (`behavioral_patterns.md` § Credential Handling).

## Phase 1 — Build the feedback loop

One command that drives the real code path and asserts the user's exact symptom. Ways to get one, roughly in this order:

1. **A failing test** at the narrowest seam that reaches the bug: a plain unit test; a Spring slice (`@WebMvcTest`, `@DataJpaTest`, `@JsonTest`); `@SpringBootTest` with Testcontainers when the database or the broker is part of the bug. Run it alone: `mvn test -Dtest=OrderServiceTest#rejectsDuplicateOrder`.
2. **curl** against the app running locally (`mvn spring-boot:run -Dspring-boot.run.profiles=dev`), asserting the status and the body.
3. **Replay** a captured request, message or event: save the real payload, redacted, to a file and feed it through the code path.
4. **A throwaway harness**: one test that builds only the beans involved and mocks the rest.
5. **A loop for "sometimes wrong"**: run the trigger 100 times (`@RepeatedTest(100)`, a shell loop), add concurrency, narrow the timing window. For async code, Awaitility, never `Thread.sleep`.
6. **Bisection** when the bug appeared between two known commits: `git bisect run mvn -q test -Dtest=...`.
7. **A differential run**: the same input through the old and the new version, or two configurations; diff the outputs.
8. **Hangs and slowness**: a thread dump (`jcmd <pid> Thread.print`), a JFR recording (`jcmd <pid> JFR.start duration=60s filename=rec.jfr`), Hibernate statistics (`spring.jpa.properties.hibernate.generate_statistics=true`) for query counts.

Then tighten it: faster (the one failing test, a smaller context), sharper (assert the symptom, not "no exception"), deterministic (a fixed `Clock`, a seeded `Random`, isolated test data).

Phase 1 is done when you can name **one command, already run at least once**, that is:

- [ ] **red-capable**: it asserts the user's symptom, goes red on this bug and will go green once it is fixed
- [ ] **deterministic**: the same verdict every run (a flaky bug: a known, high reproduction rate)
- [ ] **fast**: seconds, not minutes
- [ ] **unattended**: it runs without a person clicking

Cannot build one? Stop and say so. List what you tried and ask for what is missing: access to the environment that reproduces it, a captured artefact (log excerpt with timestamps, HAR file, payload, thread dump), or permission to add temporary instrumentation.

## Phase 2 — Reproduce and minimise

- Run the loop and watch it fail with **the user's** symptom, not a different failure nearby. The wrong bug gets the wrong fix.
- Write down the exact symptom (message, wrong value, timing): the fix is checked against it later.
- Minimise: take away input, configuration and steps until taking away anything more makes it pass. The smallest red case usually points at the cause.

## Phase 3 — Hypotheses, one at a time

1. Write two to four ranked hypotheses, each with the observation that would **refute** it (the Refutation section of `rules/investigation_discipline.md`).
2. Test the top one with the smallest experiment that can refute it: one change, one variable, then run the loop. Instrument with a log line tagged `[diag]`, a breakpoint or an assertion.
3. Refuted: move to the next one. Never stack a second change on a result you cannot explain.
4. A hypothesis becomes the cause only when the loop shows it: switching it on and off turns the loop red and green. Until then it is called a hypothesis in every note, message and commit (`rules/investigation_discipline.md`, Rule 2).

Causes worth checking early in this stack:

- transaction boundaries: lazy loading outside a transaction, a self-call that skips `@Transactional`
- `equals` / `hashCode` on entities
- time zones, `LocalDateTime` vs `Instant`, a missing `Clock`
- Jackson: unknown or missing properties, a changed default
- exhausted connection or thread pools
- a cache serving stale data
- test pollution through static state or shared database rows: run the test alone, then with the suite

## Phase 4 — Fix at the root

- Fix the cause the loop showed, not the symptom: no catch-and-ignore, no retry around a failure nobody understands, no null check where a null should never arrive.
- The loop becomes the regression test, at the seam where it caught the bug. Prove that it guards the fix: fix reverted → red, fix restored → green (`rules/investigation_discipline.md`, Rule 4).
- Run the whole test suite, not only the new test.
- Remove the `[diag]` lines and the throwaway harnesses.

**Three fixes failed? Stop.** Three attempts that each moved the failure somewhere else mean the model of the code is wrong, not the fix. Go back to Phase 1 with what the attempts showed, and talk to the user: the design itself may be the problem (a wrong boundary, shared mutable state, a contract two callers read differently).

## Phase 5 — Close

Report in this shape:

```
SYMPTOM:          <as the user saw it>
ROOT CAUSE:       <the cause, and the command that turns red and green with it>
FIX:              <file:line — what changed>
REGRESSION TEST:  <test id> — red without the fix, green with it
VERIFIED:         <commands run after the last edit, with their results>
NOT VERIFIED:     <what could not be run, and why>
```

Then ask once what would have caught this before review, and put the answer where `behavioral_patterns.md` § Review Findings → Rules → Checks says: a check, a `rules/project/` rule, or a lesson.

## What this skill does not do

- Write the bug report for QA: `rules/bug_reporting.md`.
- Review performance without a symptom: `/perf-review`.
- Replace the change process: a fix that changes the architecture or a public contract still gets a change plan (`workflow.md` § Change Process).

## Sources

Adapted from `diagnosing-bugs` in [mattpocock/skills](https://github.com/mattpocock/skills) and `systematic-debugging` in [obra/superpowers](https://github.com/obra/superpowers), both MIT-licensed.
