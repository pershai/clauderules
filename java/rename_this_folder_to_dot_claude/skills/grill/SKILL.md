---
name: grill
description: "Interview the user in rounds of numbered questions, each with a recommended answer, until every decision behind a feature, plan or design is settled and nothing is silently assumed. Facts come from the code, not from the user. Ends with the decisions written into the change plan or an ADR. Use on /grill, 'grill me', 'stress-test this plan', or before the change plan of a large or vague request. Not for checking a written plan (workflow.md § For Significant Changes) or reviewing a finished diff."
---

# /grill — settle every decision before the plan

## Why

A vague request becomes a plan full of guesses, and a guess found in review costs a rewrite. `behavioral_patterns.md` § Assumption Surfacing lists the assumptions of a small task. A large one has too many, and they depend on each other, so this skill works through them in order.

## The design tree

Map the request as a tree of decisions: each one opens the decisions that depend on it. Sync or async → retry policy → idempotency key. New table or new column → migration of existing rows → backfill.

The **frontier** is every open decision whose prerequisites are settled: the questions that can be asked now without guessing at answers not yet given.

## Facts are Claude's, decisions are the user's

- **Facts: look them up.** How the code does it today, what the schema holds, which library the build file declares (`pom.xml`, `go.mod`, `package.json`, `pyproject.toml`), what an endpoint returns, what a past ADR decided. Read before asking (`rules/investigation_discipline.md`); for a broad search, send a subagent (`Explore`) with a fresh context. Never ask the user something the code can answer (`behavioral_patterns.md` § 4-Tier Decision Principle, tier 1).
- **Decisions: put them to the user** and wait. Behaviour, trade-offs, scope, priorities, the business's own terms.
- **A found fact sharpens the question.** Not "how many retries?" but "keep the 3 retries the payment client already makes (file:line)?"

## Rounds

Ask the whole frontier in one round. Number the questions, give each a recommended answer with its reason, and word each so that "yes" accepts the recommendation. A question that depends on another one still open belongs to a later round. More than about seven questions: ask the ones the most decisions hang on, keep the rest for the next round.

```markdown
**Q1. <title>**: <the question; the options, each with its cost>
→ Recommended: <answer>, because <reason, with file:line when it comes from the code>

---

**Q2. <title>**: ...
```

After the answers: record them, recompute the frontier (settled decisions unblock new ones; an answer may reopen an earlier one) and ask the next round.

Branches to look for while building the tree:

- **Scope:** what is in, what is out on purpose, what a first version may leave for later
- **Failure:** a timeout, a partial failure, a retry, a duplicate request, a concurrent update
- **Data:** new fields, existing rows, nullability, who owns the data, retention
- **Contract:** API or event changes, backward compatibility, the consumers
- **Invariants:** money, ownership, row counts (`rules/critical_invariants.md`)
- **Non-functional:** volume, latency, security, audit
- **Done:** how we will know it works: the checks the change plan will name

## Done

The frontier is empty: every branch visited, every fact looked up, nothing assumed. Then:

1. List the decisions as a table: the decision, the choice, the reason, the check. A decision that promises behaviour ("DEBUG output carries no token") names the test or command that will show it, and that check must be able to fail: a test that runs with the behaviour switched off (the logger below DEBUG, the flag off) passes whatever the code does. A decision with nothing to check (scope, order, who runs what) gets "—".
2. Below the table, two more lists, confirmed together with it:
   - **Carried over without a question:** what was taken as it stood from an existing plan, ticket or ADR. Not asked is not agreed.
   - **Facts corrected:** where the code differs from the plan or the request ("the library is at version 5, not 4"; "the setting is in 5 services, not 21"), each with the file:line or the command that showed it. Each one is fixed in the plan.
3. Ask the user to confirm that this is the shared understanding. No plan and no code before they confirm.
4. Write each decision where it lives: the change plan (`workflow.md` § For Significant Changes): its goal, what must be true when done, what must not happen, what is out of scope; an architectural decision in an ADR (`workflow.md` § For Architectural Changes); a business term the code should use in `context.md`.

## Rules

- One round at a time; wait for the answers.
- No code and no plan file while grilling: the plan is written from the decisions afterwards.
- The user may stop at any time ("go with your recommendations"). The open recommendations then go into the plan marked "assumed, not confirmed".
- Keep the user's words for business terms; don't rename their concepts.

## Sources

Adapted from `grilling` and `grill-with-docs` in [mattpocock/skills](https://github.com/mattpocock/skills), MIT-licensed.
