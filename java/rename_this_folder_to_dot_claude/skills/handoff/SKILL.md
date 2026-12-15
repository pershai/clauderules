---
name: handoff
description: "Write a handoff document so a fresh session, or a colleague, can continue the current work without this conversation: the goal, the state of the branch, what is done and the evidence for it, what is next, decisions and dead ends. Saved to the OS temp folder, never the repo. Use on /handoff, 'hand this off', 'save the context for a new session', before /clear, or when the context is nearly full. Also how to pick one up. Not a completion report (workflow.md) or a commit summary (/summary)."
---

# /handoff — let a fresh session pick up where this one stops

## Why

A new session knows only what is written down. The conversation holds what the repo does not: why an approach was dropped, what was verified and how, what the user decided. A compaction summary keeps the story. A handoff keeps what the next session needs in order to act, and points to where the rest already lives.

## Input

`/handoff [focus]`: what the next session will do, if that differs from the current task. Tailor the document to it.

## Step 1 — collect the state: run it, don't recall it

```bash
git rev-parse --abbrev-ref HEAD
git log --oneline -5
git status --short
git stash list
```

Also: the change plan, ADR or bug report the work belongs to (paths); the last test command and its result, if it ran after the last edit. If it did not, the document says "not run since the last edit".

## Step 2 — write the document

Where: the OS temp folder, not the workspace. A handoff is not a project document and must not end up in a commit. `${TMPDIR:-/tmp}/handoff-<repo>-<yyyymmdd-hhmm>.md` in bash, `$env:TEMP\handoff-<repo>-<yyyymmdd-hhmm>.md` in PowerShell. A place the user names wins.

```markdown
# Handoff: <the task in one line>

Written <yyyy-mm-dd hh:mm>, branch `<branch>` at `<short sha>`. Everything below was true at that time.
Check the state (git status, the tests) before acting on it.

## Goal
<What the work is for and what "done" means: the checks the change plan names, or one sentence.>

## State
- Branch, last commit, uncommitted and untracked files (from Step 1)
- Running: <servers, containers, background jobs the next session will find, and how to stop them>

## Done
- <item>: <command and result, run after the last edit> | not verified

## In Progress
- <what was under way when the session stopped: file:line, the next edit>

## Next Steps
1. <the first action, concrete enough to start without asking>
2. ...

## Decisions
- <decision>: why; decided by the user, or proposed by Claude and approved

## Dead Ends
- <approach tried>: why it failed, with the evidence. Do not retry unless <condition>.

## Open Questions
- <for the user>

## Pointers
- Change plan: `docs/01_change_plans/######-*.md` (read it before acting; this document does not repeat it)
- ADR, bug report, the failing test, log files, PR or ticket links

## Suggested Skills
- <the skills the next step needs, e.g. /qa for the missing tests>
```

Rules for the content:

- **Reference, don't copy.** A plan, an ADR, an issue or a diff already on disk is linked by path or URL, not pasted.
- **Evidence, not memory.** "Tests pass" only with the command and the fact that it ran after the last edit (`rules/investigation_discipline.md`, Rule 4); otherwise "not verified".
- **Facts apart from guesses.** A hypothesis not yet shown by a check is marked as one.
- **No secrets.** Tokens, passwords, connection strings and personal data from logs become `<redacted>`: the file sits in a shared temp folder and may become a prompt.
- **Short.** What the next session needs to act, not the history of this one.

## Step 3 — hand it over

Give the user the full path and the line to start the next session with:

> Read `<path>` and continue from Next Steps. Check the State section against the repo first.

Do not commit the file or copy it into the repo.

## Picking up a handoff

A session that starts from a handoff document:

1. Reads it, then the pointers it names.
2. Compares State with `git status` and `git log`. A mismatch (other commits, files gone, another branch) goes to the user before anything else.
3. Treats Done as claims: re-runs the check of anything the next step depends on.
4. Does not retry a Dead End unless its condition has changed.

## Sources

Follows `handoff` in [mattpocock/skills](https://github.com/mattpocock/skills), MIT-licensed.
