#!/usr/bin/env bash
# pre-commit-verify-hook.sh — Claude Code PreToolUse hook (Bash matcher).
#
# When the Bash command being run is a `git commit`, lint the staged QA
# artefacts (test-report / test-plan / bug-report / pr-comment / ticket-comment
# / verification markdown) with .claude/scripts/verify-report.py.
#
# Coverage lint (verify-plan.py) additionally runs on every staged
# test-plan*.md AND on the sibling test-plan.md of every staged
# feature-spec*.md (a spec edited mid-ticket can strand the plan's
# traceability without the plan itself being touched). Only plans authored
# from the template are checked — marker: a "## Coverage dimensions"
# section; legacy-shaped plans pass through untouched.
#
# Also blocks a `git commit` / `git push` that would skip the project's git
# hooks (.claude/githooks): --no-verify, `commit -n`, a core.hooksPath override.
#
# Outcomes — explicit, never a silent pass when the gate could not run:
#   not a commit, or no QA artefact staged   -> exit 0, no output
#   linter found ERRORs                      -> exit 2: commit blocked, linter output shown
#   linter could not run (no working Python 3,
#     linter crashed, unreadable input)      -> exit 2: commit blocked, says the gate
#                                               did not run — never reported as lint ERRORs
# Only exit 2 blocks a tool call; any other non-zero exit is a non-blocking
# hook error in Claude Code, so the script never relies on one to block.
#
# Fails closed only on the commit path. The hook runs before EVERY Bash call,
# so settings.json deliberately does not set "onFailure": "block" — a broken
# hook would then block every command, not just commits.
#
# Known gaps: only the Bash tool is watched (a commit made through an MCP git
# server is not linted), and only what is already staged is checked (files
# that `git commit -a`, or a `git add` earlier in the same command line,
# would stage are not visible yet).
#
# Wired up in .claude/settings.json (hooks.PreToolUse). Test manually:
#   echo '{"tool_name":"Bash","tool_input":{"command":"git commit -m x"}}' \
#       | bash .claude/scripts/pre-commit-verify-hook.sh
#
# Adapted from `qa/scripts/pre-commit-verify-hook.sh` — mobile mixed-platform
# checklist branch dropped; script paths point at .claude/scripts/ (project
# convention for language packs), not scripts/.
#
# Keep it bash 3.2 compatible (macOS default): no mapfile, no associative
# arrays, never expand an empty array under `set -u`.
set -u

input=$(cat)

# Fast path: most Bash calls are neither commits nor pushes — decide without
# starting a process.
case "$input" in
  *commit*|*push*) : ;;
  *) exit 0 ;;
esac

# Linters read and print UTF-8 markdown; without UTF-8 mode, Python on Windows
# uses the ANSI code page and can crash on the first non-ASCII character.
export PYTHONUTF8=1

block() {
  printf '%s\n' "$@" >&2
  exit 2
}

# On Windows `python3` / `python` on PATH are often Microsoft Store aliases
# that only print an install hint and exit non-zero, so each candidate is
# run, not just looked up.
PY=()
py_ok=0
find_python() {
  [ "$py_ok" -eq 1 ] && return 0
  local c
  for c in python3 python "py -3"; do
    # $c unquoted on purpose: "py -3" is a command plus an argument
    if $c -c 'import sys; sys.exit(0 if sys.version_info >= (3, 8) else 1)' >/dev/null 2>&1; then
      read -r -a PY <<< "$c"
      py_ok=1
      return 0
    fi
  done
  return 1
}

# --- is this a git commit? ---------------------------------------------------
if command -v jq >/dev/null 2>&1; then
  cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)
elif find_python; then
  cmd=$(printf '%s' "$input" | "${PY[@]}" -c 'import json, sys; sys.stdout.write(json.load(sys.stdin).get("tool_input", {}).get("command", ""))' 2>/dev/null)
else
  # Neither jq nor Python: match on the raw JSON. It can only err towards
  # checking (a non-commit command that mentions "git commit"), and the check
  # below still needs staged QA artefacts before it blocks anything.
  cmd=$input
fi

# `git commit`, also after `cd x &&`, and with global options (`git -C dir commit`,
# `git -c k=v commit`, `git --no-pager commit`); not `git commit-tree`.
git_commit_re='(^|[^[:alnum:]_./-])git([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+commit([[:space:]]|$)'
git_push_re='(^|[^[:alnum:]_./-])git([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+push([[:space:]]|$)'
is_commit=0
[[ $cmd =~ $git_commit_re ]] && is_commit=1

# --- the project's git hooks are not Claude's to skip ---------------------------
# (.claude/githooks, activated by scripts/install-git-hooks.sh): --no-verify, a
# core.hooksPath override, and for a commit -n, alone or in a group (-an, -nm).
# Quoted commit messages (-m "...", -am '...', --message="...") are taken out
# first, so a message may mention these flags. Matched on the rest of the
# command line, so a message the quotes don't delimit (quotes inside a heredoc)
# or another command after && can still match: the block message says so.
if [ "$is_commit" -eq 1 ] || [[ $cmd =~ $git_push_re ]]; then
  rest=$cmd
  if [ "$is_commit" -eq 1 ]; then
    msg_re="(^|[[:space:]])(-[[:alpha:]]*m|--message)(=|[[:space:]]*)(\"[^\"]*\"|'[^']*')"
    # each pass replaces the first quoted message by its flag, so this ends
    # (%% and # with a quoted pattern: literal, the same in bash 3.2 and 5)
    while [[ $rest =~ $msg_re ]]; do
      match=${BASH_REMATCH[0]} flag=${BASH_REMATCH[2]}
      rest="${rest%%"$match"*} $flag ${rest#*"$match"}"
    done
  fi
  skip_re='--no-verify|[Cc][Oo][Rr][Ee]\.[Hh][Oo][Oo][Kk][Ss][Pp][Aa][Tt][Hh]'
  [ "$is_commit" -eq 1 ] && skip_re="$skip_re|(^|[[:space:]])-[[:alpha:]]*n[[:alpha:]]*([[:space:]]|\$)"
  if [[ $rest =~ $skip_re ]]; then
    block "Blocked: this command skips the project's git hooks (--no-verify, -n or a core.hooksPath override)." \
          "If a hook fails, fix what it reports. If the hook itself is wrong or a tool is missing, tell the user:" \
          "skipping it is their call, made outside Claude Code." \
          "(Only a mention in the commit message? Put the message in plain -m \"...\" quotes, or reword it.)"
  fi
fi

[ "$is_commit" -eq 1 ] || exit 0

cd "${CLAUDE_PROJECT_DIR:-$(pwd)}" 2>/dev/null || exit 0

# Locate scripts — prefer .claude/scripts/ (installed pack), fall back to
# scripts/ (some projects keep them at repo root).
scripts_dir=""
for candidate in .claude/scripts scripts; do
  if [ -f "$candidate/verify-report.py" ]; then
    scripts_dir="$candidate"
    break
  fi
done
if [ -z "$scripts_dir" ]; then
  # Pack not installed in this project — nothing to enforce
  exit 0
fi

staged_all=$(git -c core.quotePath=false diff --cached --name-only --diff-filter=ACMR 2>/dev/null || true)

reports=$(printf '%s\n' "$staged_all" \
  | grep -E '(test-report|test-plan|bug-report|pr-comment|ticket-comment|verification)[^/]*\.md$' || true)

# Coverage lint targets: staged plans + plans whose sibling feature-spec is staged
plans=$(printf '%s\n' "$staged_all" | grep -E 'test-plan[^/]*\.md$' || true)
specs=$(printf '%s\n' "$staged_all" | grep -E 'feature-spec[^/]*\.md$' || true)
while IFS= read -r spec; do
  [ -n "$spec" ] || continue
  sibling="$(dirname "$spec")/test-plan.md"
  [ -f "$sibling" ] && plans=$(printf '%s\n%s' "$plans" "$sibling")
done <<EOF
$specs
EOF
plans=$(printf '%s\n' "$plans" | sed '/^$/d' | sort -u)

[ -z "$reports" ] && [ -z "$plans" ] && exit 0

if ! find_python; then
  block "Commit blocked: the QA artefact lint could not run — no working Python 3.8+ found" \
        "(tried python3, python, py -3; on Windows python3/python may be the Microsoft Store alias)." \
        "Staged QA artefacts were NOT checked:" \
        "$reports" "$plans" \
        "Install Python 3, or have the user commit outside Claude Code after checking the artefacts."
fi

# run_lint <label> <script> <args...>: returns on success, blocks otherwise —
# separating "linter found ERRORs" (exit 1) from "linter did not run"
# (exit 2 = bad input, or a Python traceback, which also exits 1).
run_lint() {
  local label=$1; shift
  local out status
  out=$("${PY[@]}" "$@" 2>&1)
  status=$?
  [ "$status" -eq 0 ] && return 0
  if [ "$status" -eq 1 ] && ! printf '%s' "$out" | grep -q 'Traceback (most recent call last)'; then
    block "Commit blocked: $1 found ERRORs in $label." \
          "$out" \
          "Fix the errors (or unstage the artefact), then retry the commit."
  fi
  block "Commit blocked: $1 could not run (exit $status) — NOT checked: $label." \
        "$(printf '%s\n' "$out" | tail -n 20)" \
        "This is a failure of the lint gate, not a finding about the artefact — fix the cause, or have the user commit outside Claude Code."
}

# --- report lint on staged QA artefacts ---------------------------------------
if [ -n "$reports" ]; then
  files=()
  while IFS= read -r f; do
    [ -n "$f" ] && files+=("$f")
  done <<EOF
$reports
EOF
  run_lint "staged QA artefacts" "$scripts_dir/verify-report.py" "${files[@]}"
fi

# --- coverage lint on template-authored plans ---------------------------------
while IFS= read -r plan; do
  [ -n "$plan" ] && [ -f "$plan" ] || continue
  # template-authored plans only; legacy shapes (no dimensions section) pass
  grep -q '^## Coverage dimensions' "$plan" || continue
  run_lint "$plan" "$scripts_dir/verify-plan.py" "$plan"
done <<EOF
$plans
EOF

exit 0
