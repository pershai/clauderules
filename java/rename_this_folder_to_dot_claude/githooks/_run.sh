#!/usr/bin/env bash
# _run.sh: the runner behind the git hooks in this folder (pre-commit, pre-push).
#
# Git takes hooks from a repository only when told to, once per clone:
#   bash .claude/scripts/install-git-hooks.sh
#
# What runs: each lang/<language>.sh here defines <language>_pre_commit and
# <language>_pre_push. Each checks whether its language is in the repository
# (pom.xml, go.mod, pyproject.toml, ...) and does nothing when it is not, so a
# polyglot .claude/ runs the checks of every language it has.
#   pre-commit: fast, staged files only (formatting / lint)
#   pre-push:   build and unit tests, for pushes of branches
# .claude/githooks.env (yours: setup keeps it on update) can replace them; see
# githooks.env.example next to this file.
#
# Outcomes: a check that could not run blocks, it is never a silent pass.
#   checks pass, or nothing to check  -> exit 0
#   a check fails                      -> exit 1, its output shown
#   a needed tool is missing           -> exit 1, says which and how to proceed
# People can skip once with `git commit --no-verify` / `git push --no-verify`;
# Claude Code is blocked from that by .claude/scripts/pre-commit-verify-hook.sh.
# CI is the real gate (templates/ci/): these hooks only catch it earlier.
#
# The hooks that were active before install (.git/hooks, a global
# core.hooksPath, or the local one that install-git-hooks.sh --force replaced)
# still run, after these checks.
#
# Known gap: the working-tree copy of a staged file is checked, so a file that
# is only partly staged is checked as it is on disk.
#
# Keep it bash 3.2 compatible (macOS default): no associative arrays, no
# mapfile, no ${var^}; never expand an empty array.

hook=${1:?usage: _run.sh <hook-name> [git hook arguments]}
shift

hooks_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd) || exit 1
claude_dir=$(dirname "$hooks_dir")
root=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "$hook: not inside a git work tree" >&2
  exit 1
}
cd "$root" || exit 1

say() { printf '%s: %s\n' "$hook" "$*" >&2; }

# need <tool> [where to get it]: fail closed when a tool a check needs is missing
need() {
  command -v "$1" >/dev/null 2>&1 && return 0
  say "BLOCKED: '$1' not found${2:+ ($2)}, so this check could not run."
  say "Install it, or set PRE_COMMIT_CMD / PRE_PUSH_CMD in .claude/githooks.env (see .claude/githooks/githooks.env.example)."
  return 127
}

# collect_staged <pathspec>...: STAGED=(added, copied, modified, renamed staged files)
STAGED=()
collect_staged() {
  STAGED=()
  local f list
  list=$(git -c core.quotePath=false diff --cached --name-only --diff-filter=ACMR -- "$@") || return 1
  while IFS= read -r f; do
    [ -n "$f" ] && STAGED+=("$f")
  done <<EOF
$list
EOF
  return 0
}

# --- configuration --------------------------------------------------------------
for f in "$hooks_dir"/lang/*.sh; do
  [ -f "$f" ] && . "$f"
done
if [ -f "$claude_dir/githooks.env" ]; then
  . "$claude_dir/githooks.env" || { say "BLOCKED: .claude/githooks.env failed to load"; exit 1; }
fi

case "$hook" in
  pre-commit) kind=pre_commit; var=PRE_COMMIT_CMD ;;
  pre-push)   kind=pre_push;   var=PRE_PUSH_CMD ;;
  *)          kind="";         var="" ;;
esac

# --- pre-push: which refs are being pushed --------------------------------------
push_input=""
run_checks=1
if [ "$hook" = pre-push ]; then
  push_input=$(cat)
  run_checks=0
  set -f  # branch patterns are matched with case, not expanded against files
  while read -r local_ref local_sha remote_ref remote_sha; do
    [ -n "${local_ref:-}" ] || continue
    case "$remote_ref" in refs/heads/*) ;; *) continue ;; esac  # tags: no checks
    case "$local_sha" in *[!0]*) ;; *) continue ;; esac          # branch deletion
    branch=${remote_ref#refs/heads/}
    if [ -z "${PRE_PUSH_BRANCHES:-}" ]; then
      run_checks=1
    else
      for pat in $PRE_PUSH_BRANCHES; do
        case "$branch" in $pat) run_checks=1 ;; esac
      done
    fi
  done <<EOF
$push_input
EOF
  set +f
fi

# --- this hook's checks -----------------------------------------------------------
status=0
if [ -n "$kind" ] && [ "$run_checks" -eq 1 ]; then
  if eval "[ -n \"\${$var+set}\" ]"; then
    eval "cmd=\${$var}"
    if [ -z "$cmd" ]; then
      say "checks off ($var is empty in .claude/githooks.env)"
    else
      say "$var: $cmd"
      eval "$cmd" || status=1
    fi
  else
    for f in "$hooks_dir"/lang/*.sh; do
      [ -f "$f" ] || continue
      lang=$(basename "$f" .sh)
      "${lang}_${kind}" || status=1
    done
  fi
fi

if [ "$status" -ne 0 ]; then
  case "$hook" in
    pre-commit) say "commit blocked. Fix the above (one-off skip, people only: git commit --no-verify)." ;;
    pre-push)   say "push blocked. Fix the above (one-off skip, people only: git push --no-verify)." ;;
  esac
  exit 1
fi

# --- the hooks that were active before install ------------------------------------
prev_dir=$(git config --local --get clauderules.previousHooksPath 2>/dev/null || true)
if [ -z "$prev_dir" ]; then
  prev_dir=$(git config --global --get core.hooksPath 2>/dev/null || git config --system --get core.hooksPath 2>/dev/null || true)
fi
if [ -z "$prev_dir" ]; then
  prev_dir="$(git rev-parse --git-common-dir)/hooks"
fi
case "$prev_dir" in "~/"*) prev_dir="$HOME/${prev_dir#"~/"}" ;; esac
prev="$prev_dir/$hook"
if [ -f "$prev" ] && [ -x "$prev" ] && [ "$(cd "$(dirname "$prev")" && pwd)" != "$hooks_dir" ]; then
  if [ "$hook" = pre-push ]; then
    printf '%s\n' "$push_input" | "$prev" "$@" || exit $?
  else
    "$prev" "$@" || exit $?
  fi
fi
exit 0
