---
name: summary
description: "Commit summary for the project's history: fills templates/commit-summary.template.md for one commit (HEAD unless the user names another) from its metadata, message and diff, and saves it as summaries/######-<slug>.md. Use when the user asks for a commit summary, usually right after committing. Never stages or commits the file. Not for uncommitted work, change plans or implementation logs (workflow.md)."
---

# /summary — commit summary

Writes one file to `summaries/` that records what a commit changed and why, in the form of `.claude/templates/commit-summary.template.md`. The user reviews the file and commits it; this skill does neither.

## 1. Which commit

The one the user named (a hash, `HEAD~2`, a tag), else `HEAD`; `<rev>` below. If the work the user means is not committed yet, say so and stop: a summary describes a commit, so it comes after one.

A summary of this commit may exist already: `grep -rl <first 7 characters of the hash> summaries/`. If one does, show its path and ask before writing another.

## 2. Facts

From the project root:

```bash
git log -1 --format='%H%n%an <%ae>%n%ci%n%n%B' <rev>   # hash, author, date, full message
git branch --show-current                              # the branch, for HEAD (empty: detached)
git diff --stat <rev>~1 <rev>                          # files; for a merge, all it brought in
git diff <rev>~1 <rev>                                 # the change itself
```

The first commit of a repository has no parent: use `git show --stat <rev>` and `git show <rev>`. For a large commit, read the stat, then the diff of the files that carry the change (`git diff <rev>~1 <rev> -- <path>`).

## 3. The file

**Name:** `summaries/<number>-<slug>.md`. `bash .claude/scripts/next-doc-number.sh summaries` prints the number (000001 when the folder does not exist yet; create it). The slug is 3–6 lowercase ASCII words from the commit subject, joined by hyphens: `000007-retry-only-idempotent-calls.md`.

**Placeholders:**

| Placeholder | Value |
|---|---|
| `{NUMBER}` | The number in the file name |
| `{HASH}` | Short hash: `git rev-parse --short <rev>` |
| `{DATE}` | Commit date (`%ci`) |
| `{AUTHOR}` | `%an <%ae>` |
| `{BRANCH}` | `git branch --show-current` for `HEAD`, `detached` when empty. For an older commit, the branch the user names, else `n/a` |
| `{COMMIT_MESSAGE}` | The full message, verbatim |
| `{AI_SUMMARY}` | Below |
| `{CHANGE_PLAN}`, `{IMPLEMENTATION_LOG}` | The `docs/01_change_plans/` and `docs/02_implementation_logs/` documents the commit implements: changed in it, or named in its message or branch. Their numbers are their own, not the summary's. None: `N/A` |

**Summary:** two to four sentences on what changed and why, then the key changes as bullets, grouped by area. Write it from the diff, not from the message alone: a message can be incomplete. A reason that neither the message, the code nor a linked plan gives is not invented; write that it is not stated (`rules/investigation_discipline.md`).

**Impact:** tick (`[x]`) each line the diff supports. Breaking change: a public API, database schema, config key, event or message format changed incompatibly, or the release needs a manual step.

**Language:** that of the existing files in `summaries/`, else the conversation's. The template's headings stay in English.

## 4. Report

Give the path and the summary's first sentence. Do not stage or commit the file: the user reviews it first (`workflow.md` § Commit Summary Generation).
