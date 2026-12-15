#!/usr/bin/env bash
# install-git-hooks.sh: activate the project's git hooks (.claude/githooks) in
# this clone by setting the local core.hooksPath. Git never takes hooks from a
# repository on its own, so every clone runs this once. A person runs it, or
# Claude with that person's OK: it changes the clone's .git/config.
#
#   bash .claude/scripts/install-git-hooks.sh                  install
#   bash .claude/scripts/install-git-hooks.sh --force          replace another local core.hooksPath
#   bash .claude/scripts/install-git-hooks.sh --check          exit 0 when active, 1 when not
#   bash .claude/scripts/install-git-hooks.sh --uninstall      back to the previous setting
#   bash .claude/scripts/install-git-hooks.sh --session-check  for the Claude Code SessionStart hook:
#                                                             a reminder when not active, always exit 0
#
# Hooks that were active before (.git/hooks, a global core.hooksPath, or the
# local one that --force replaces) keep running: .claude/githooks/_run.sh
# calls them after its own checks. What the hooks check: .claude/githooks/_run.sh.
#
# Keep it bash 3.2 compatible (macOS default).

REL=.claude/githooks
mode=install
case "${1:-}" in
  "") ;;
  --force) mode=force ;;
  --check) mode=check ;;
  --uninstall) mode=uninstall ;;
  --session-check) mode=session ;;
  -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
  *) echo "Unknown option: $1 (see --help)" >&2; exit 2 ;;
esac

if ! root=$(git rev-parse --show-toplevel 2>/dev/null); then
  [ "$mode" = session ] && exit 0
  echo "Not inside a git work tree." >&2
  exit 1
fi
cd "$root" || exit 1
if [ ! -f "$REL/_run.sh" ]; then
  [ "$mode" = session ] && exit 0
  echo "$REL/_run.sh not found: is the clauderules pack installed in .claude/?" >&2
  exit 1
fi

current=$(git config --local --get core.hooksPath 2>/dev/null || true)
is_ours() {
  case "$1" in
    "$REL" | "./$REL" | "$REL/" | "$root/$REL" | "$root/$REL/") return 0 ;;
  esac
  return 1
}

case "$mode" in
  check)
    if is_ours "$current"; then
      echo "Git hooks active: core.hooksPath=$current"
      exit 0
    fi
    echo "Git hooks not active in this clone (core.hooksPath=${current:-unset}). Activate: bash .claude/scripts/install-git-hooks.sh"
    exit 1
    ;;
  session)
    is_ours "$current" && exit 0
    if [ -n "$current" ]; then
      how="this clone uses core.hooksPath=$current, so activating needs --force (those hooks keep running after ours)"
    else
      how="activate with: bash .claude/scripts/install-git-hooks.sh"
    fi
    echo "Git hooks of this project (.claude/githooks: format/lint before commit, unit tests before push) are not active in this clone; $how. Tell the user once. It changes their local git config: run it only with their OK."
    exit 0
    ;;
  uninstall)
    if ! is_ours "$current"; then
      echo "Not active in this clone (core.hooksPath=${current:-unset}): nothing to undo."
      exit 0
    fi
    prev=$(git config --local --get clauderules.previousHooksPath 2>/dev/null || true)
    if [ -n "$prev" ]; then
      git config --local core.hooksPath "$prev" || exit 1
      git config --local --unset clauderules.previousHooksPath
      echo "Git hooks off: core.hooksPath is back to $prev"
    else
      git config --local --unset core.hooksPath || exit 1
      echo "Git hooks off: core.hooksPath unset"
    fi
    exit 0
    ;;
esac

# install / force
if is_ours "$current"; then
  echo "Already active: core.hooksPath=$current"
elif [ -n "$current" ] && [ "$mode" != force ]; then
  echo "This clone already sets core.hooksPath=$current (husky, lefthook or a team setup?)." >&2
  echo "Re-run with --force to use $REL: the hooks in $current keep running after its checks," >&2
  echo "and --uninstall puts $current back." >&2
  exit 1
else
  if [ -n "$current" ]; then
    git config --local clauderules.previousHooksPath "$current" || exit 1
  fi
  git config --local core.hooksPath "$REL" || exit 1
  echo "Git hooks active: core.hooksPath=$REL${current:+ (previous $current still runs after it)}"
fi

# Git ignores a hook file without the executable bit (Linux / macOS)
chmod +x "$REL/pre-commit" "$REL/pre-push" 2>/dev/null || true
not_exec=$(git ls-files -s -- "$REL/pre-commit" "$REL/pre-push" 2>/dev/null | awk '$1 != "100755" { print $4 }')
if [ -n "$not_exec" ]; then
  echo "Note: committed without the executable bit, so Linux / macOS clones would ignore them. Fix once and commit:"
  echo "  git update-index --chmod=+x" $not_exec
fi
echo "Commits now run $REL/pre-commit, pushes $REL/pre-push. Settings: .claude/githooks.env (example in $REL/githooks.env.example)."
