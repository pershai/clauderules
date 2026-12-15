---
name: change-review
description: "Review a finished change before its completion report or PR: three fresh-context reviewers in parallel check the diff against its change plan (missing, unasked, wrong), against the project's rules, and for changed behaviour no test would catch. Use on /change-review, 'review my changes', before a PR, or after the last step of a change plan. Reports only, never edits code. Not for the quick style pass after an edit (code-reviewer agent)."
---

# /change-review — the diff against its plan, its rules and its tests

## Why

The author of a change, a person or Claude, reviews it with the plan in mind and sees what was meant. A reviewer that starts from a fresh context sees what was written. Each of the three reviewers here has one question, so none drifts into the others' work:

| Reviewer | Question | Checked against |
|---|---|---|
| Spec | Does the diff do what the change plan asked: all of it, only it, correctly? | the change plan in `docs/01_change_plans/` |
| Standards | Does the diff follow this project's rules? | `coding_standards.md`, the matching rules, `rules/project/` |
| Verification gaps | Which changed behaviour could break with no test failing? | the tests |

The `code-reviewer` agent (Haiku) stays the fast style pass after an edit. This skill is the review before the completion report or the PR.

## Input

`/change-review [base] [plan]`

- **base**: the commit, branch or tag the change started from. Default: the remote's default branch, `origin/HEAD` (e.g. `origin/master`). Not every clone has it set; then the first that exists of `origin/main`, `origin/master`, `origin/develop`, `main`, `master`, `develop`. A remote branch comes before a local one: the local copy may be behind.
- **plan**: the path of the change plan. Default: found in Step 2.

## Step 1 — pin the diff

No base given: take the default.

```bash
for b in $(git symbolic-ref --short -q refs/remotes/origin/HEAD) origin/main origin/master origin/develop main master develop; do
  git rev-parse -q --verify "$b^{commit}" >/dev/null && { echo "$b"; break; }
done
```

Then:

```bash
BASE=$(git merge-base <base> HEAD)      # a bad ref fails here, not inside three agents
git diff "$BASE" --stat                 # committed and uncommitted changes since the base
git ls-files --others --exclude-standard
git log --oneline "$BASE"..HEAD
```

An empty diff: say so and stop.

## Step 2 — find the spec and the claims

The spec, in this order:

1. The plan path the user gave.
2. A `######` number in the branch name or a commit message: `docs/01_change_plans/######-*.md`.
3. A plan in `docs/01_change_plans/` named after the branch or the feature.
4. An inline `PLAN:` block in this conversation (`workflow.md` § Fast Track (Low-Risk Changes)).
5. Ask. No plan at all: the Spec reviewer is skipped, and the report says "no spec: completeness and scope not checked".

The claims: the commit messages, and the completion report (`docs/01_change_plans/######-<title>-report.md`) or the implementation log, if there is one. They are the author's account of the change: testimony, not evidence.

## Step 3 — collect the standards

- `coding_standards.md`
- `rules/critical_invariants.md`, for any change to Java code
- every rule in `rules/` whose `paths:` frontmatter matches a changed file, and every rule in `rules/project/`
- the Lessons Learned section of `context.md`

Pass the paths, not the contents: each reviewer reads them itself.

## Step 4 — three reviewers, one batch

Spawn the three at once (Agent tool, `general-purpose`, in parallel), each with a fresh context. Give each the base commit and the commands that show the diff, the paths it needs, and its brief. Do not give it this conversation or your opinion of the change. Do not use Haiku: these are reasoning tasks.

Every brief ends with:

> Report each finding as: location (file:line), what is wrong, the evidence (quote the plan line, the rule, or the code), a severity: must-fix (a bug, a broken rule or plan requirement), should-fix, or consider, and an origin: introduced (the change added it or made it worse) or pre-existing (the same at the base: check with `git show <base>:<file>`). Read before you claim: open a test before saying what it covers, search before saying something does not exist. Say what you checked and how far you looked. No findings is a valid result: do not pad.

### Spec reviewer

Gets the plan path, the diff commands and the paths of the claims, to be read last.

> Trace the diff against the plan and report: (a) plan steps or testing-checklist items that are missing or done only in part; (b) behaviour in the diff that the plan did not ask for (scope creep), quoting the hunk; (c) steps that look done but are done wrong. Quote the plan line for each.
> If the plan has the tables Must Be True When Done and Must Not Happen (`templates/change-plan.md`): for each truth, find the code that makes it true and the check the plan names, and confirm the check exists and asserts that truth; for each prohibition, check whether the diff breaks it. A truth with no check, or a check that asserts something weaker, is a finding.
> Then, and only then, read the claims (commit messages, completion report). Check each checkable claim ("handles empty input", "covered by tests", "no API change") against the code. Report the false ones; a claim that holds produces nothing.

### Standards reviewer

Gets the diff commands, the standards paths from Step 3, and this brief:

> For every changed hunk, report each violation of a documented rule, citing the file and the rule; keep hard violations apart from judgement calls. A documented rule always wins over the baseline below, and what a linter already enforces is skipped.
> Baseline, each a judgement call: a name that does not say what the thing does; logic duplicated within the change; a method that uses another object's data more than its own; the same few parameters travelling together (a type waiting to be born); a primitive standing in for a domain concept; abstractions or parameters for needs the plan does not have; a class that only delegates.
> Removed code: for each removed or replaced block, did it carry behaviour or a contract (a check, a header, an event, a guard clause) that the change neither restored nor retired on purpose? Report regressions and orphaned references.

### Verification-gap reviewer

Gets the diff commands, the test folders (`src/test/`) and the plan path, if there is one, read only for what it defers.

> Find behaviour this change altered that could break later with no test failing. Skip parts that change no behaviour (formatting, renames, comments) and parts the build checks by itself. The gap shapes:
> 1. Regression gap: changed code with no test that fails when it regresses.
> 2. Missing adoption: a place that should use the new behaviour still handles the case its own way, and no test notices. Where the change fixes a defect in one code path, search for the other paths with the same shape (the same parse, call or check), including those the plan defers or lists as not changed, and report each with the input that still breaks it. A deferral in the plan makes the risk known, not safe.
> 3. Broken verification: a test that looks like it covers the change but does not. It is disabled, never runs in the normal build, asserts inside an `if`, an `ifPresent` or a loop that may not run (`rules/testing.md` § Assertions That Cannot Fail), or is too weak to see the regression.
> 4. Stale verification: a test the change made wrong or pointless. It may still pass.
> A gap finding names the specific regression one new or changed test would catch. If no test is worth writing, there is no finding.

## Step 5 — verify, merge, report

- Check every finding against the code yourself before it goes into the report. One you cannot confirm is dropped or listed as unconfirmed: reviewers over-reach (`rules/investigation_discipline.md`, Rule 2).
- Merge duplicates across reviewers and keep the strongest evidence.
- Check the origin of each finding against the base. A pre-existing finding is must-fix only when the plan set out to fix it; otherwise it goes under Should fix or Consider with its tag, as material for a separate change, and does not hold up the completion report.
- Report:

```markdown
## Change review: <branch> since <base short sha>
Spec: <plan path | none: completeness and scope not checked>

### Must fix
- `path/File.java:42` [Spec, introduced]: step 3 "reject a duplicate order with 409" is not implemented, the handler returns 200. Plan: "..."
### Should fix
- `path/Client.java:17` [Standards, pre-existing]: no read timeout, the Feign default of 60 s is above the gateway's 29 s. Rule: ...
### Consider
- ...
### Verification gaps
- `OrderService.cancel` [introduced]: the refund path changed and no test fails if the refund is skipped. Test: cancel a paid order, assert one refund call
- `WebhookService.fetch` [pre-existing, deferred by the plan]: parses the error body the way the fixed REST path did; a JSON array body still throws. Test: an array error body, assert FAILED with a readable reason
### Claims that did not hold
- commit a1b2c3 "no API change": `OrderResponse` gained a required field
### Prevent the class
- {finding} → {test, lint or architecture rule, CI step, or a `rules/project/` rule}. Repeatable defect classes only (`behavioral_patterns.md` § Review Findings → Rules → Checks)
### Checked
Reviewers: spec, standards, verification gaps. Not checked: <what, and why>.
```

## Step 6 — after the report

- Do not edit code here. Ask which findings to fix; a fix goes through the normal change process.
- While a must-fix finding is open, the change is not done, and the completion report waits (`workflow.md` § Change Process).
- If the user wants the review kept, append it to the completion report as `## Review`.

## Sources

The split into a Spec and a Standards reviewer follows `code-review` in [mattpocock/skills](https://github.com/mattpocock/skills). The verification-gap shapes, the claims check and the removed-code check follow the code-review prompts of [bmad-code-org/BMAD-METHOD](https://github.com/bmad-code-org/BMAD-METHOD). Both MIT-licensed.
