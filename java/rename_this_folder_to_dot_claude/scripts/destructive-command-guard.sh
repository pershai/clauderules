#!/usr/bin/env bash
# destructive-command-guard.sh — Claude Code PreToolUse hook (matcher
# "Bash|PowerShell").
#
# Stops a shell command that destroys work or data before it runs. Text in
# CLAUDE.md is followed most of the time; this is the part that must hold
# every time. Two outcomes besides letting the command through:
#
# block (exit 2, the reason goes to Claude): the loss cannot be undone, so
# running it is the user's call, made outside Claude Code.
#   git push --force / -f / --force-with-lease / --mirror / +ref; a remote
#     branch delete (--delete, -d, :ref)
#   git reset --hard; git clean -f (not with -n); git checkout or restore of
#     the whole tree (. or :/); git checkout -f; git switch --discard-changes
#   git filter-branch, git filter-repo
#   rm -r of /, ~, $HOME, ., .., * or a drive root (also Remove-Item -Recurse,
#     rd /s)
#   through a SQL client (psql, mysql, sqlcmd, ...): DROP TABLE / DATABASE /
#     SCHEMA, TRUNCATE, DELETE FROM without WHERE; dropdb; redis-cli FLUSHALL /
#     FLUSHDB; Mongo dropDatabase(), .drop()
#   flyway clean, mvn flyway:clean, gradle flywayClean, liquibase dropAll
#   Format-Volume, Clear-Disk, Initialize-Disk
#
# ask (Claude Code asks the user to confirm): legitimate often enough, costly
# when wrong.
#   rm -r / Remove-Item -Recurse / rd /s of anything but build output and temp
#     folders (target, build, dist, out, node_modules, .gradle, /tmp/...)
#   find -delete; git branch -D; git stash drop / clear; git worktree remove -f
#   docker ... prune, docker volume rm, docker compose down -v
#   kubectl delete, helm uninstall, terraform destroy, aws / gcloud / az
#     delete (not with --dry-run)
#   iex / Invoke-Expression, powershell -EncodedCommand: cannot be inspected
#
# Anything else: exit 0, no output.
#
# Best effort: it matches the command text. A command built at runtime (a
# variable, a script file, psql -f file.sql, a path with spaces) is not seen.
# For a hard stop on a command shape, add a permission deny rule to
# settings.json, e.g. "deny": ["Bash(git push --force:*)"]. Quoted commit
# messages (-m "...", --message='...') are taken out first, so a message may
# mention these commands.
#
# Pure bash, no jq or Python: it runs before every Bash and PowerShell call.
#
# Wired up in .claude/settings.json (hooks.PreToolUse). Test manually:
#   echo '{"tool_name":"Bash","tool_input":{"command":"git reset --hard"}}' \
#       | bash .claude/scripts/destructive-command-guard.sh
#
# Keep it bash 3.2 compatible (macOS default): no mapfile, no associative
# arrays, no ${var,,}, never expand an empty array under `set -u`.
set -u

# the builtin, not $(cat): no process started (a fork costs ~40 ms in Git Bash)
input=""
IFS= read -r -d '' input || true

block() {
  printf '%s\n' "Blocked: $1" \
    "destructive-command-guard (.claude/scripts/) stops commands whose damage cannot be undone." \
    "Look for a reversible way first: a new commit instead of a force-push, git stash instead of reset --hard, a migration instead of DROP." \
    "If the command is really needed, tell the user the exact command and why; running it is their call, outside Claude Code." \
    "(A false match, the text only inside a message or a heredoc? Quoted -m \"...\" messages are ignored; otherwise rephrase.)" >&2
  exit 2
}

ASK=""
ask_for() {
  [ -n "$ASK" ] || ASK=$1
}

# --- the command, read from the hook's JSON without jq or Python -------------
# Sets CMD to the unescaped value of "command" (tool_input.command for Bash and
# PowerShell); returns 1 when there is none. \uXXXX becomes "?": the patterns
# below are ASCII.
CMD=""
json_command() {
  local s=$1 chunk c
  case $s in *'"command"'*) ;; *) return 1 ;; esac
  s=${s#*'"command"'}
  s=${s#"${s%%[![:space:]]*}"}
  case $s in :*) s=${s#:} ;; *) return 1 ;; esac
  s=${s#"${s%%[![:space:]]*}"}
  case $s in '"'*) s=${s#'"'} ;; *) return 1 ;; esac
  while [ -n "$s" ]; do
    chunk=${s%%[\\\"]*}
    CMD+=$chunk
    s=${s#"$chunk"}
    case $s in
      '"'*|'') break ;;
    esac
    c=${s:1:1}
    case $c in
      n) CMD+=$'\n' ;;
      t) CMD+=$'\t' ;;
      r) ;;
      u) CMD+='?'; s=${s:6}; continue ;;
      *) CMD+=$c ;;
    esac
    s=${s:2}
  done
  return 0
}

json_command "$input" || exit 0

# Fast path: none of the words below, nothing to check.
shopt -s nocasematch
case $CMD in
  *git*|*rm*|*rd*|*ri\ *|*del*|*erase*|*remove*|*drop*|*truncate*|*flush*|*flyway*|*liquibase*|\
  *docker*|*podman*|*kubectl*|*oc\ *|*helm*|*terraform*|*tofu*|*aws*|*gcloud*|*az\ *|\
  *format-volume*|*clear-disk*|*initialize-disk*|*iex*|*invoke-expression*|*pwsh*|*powershell*|*mongo*) : ;;
  *) exit 0 ;;
esac
shopt -u nocasematch

# --- helpers ------------------------------------------------------------------

UPPER=ABCDEFGHIJKLMNOPQRSTUVWXYZ
LOWERS=abcdefghijklmnopqrstuvwxyz
LOWER=""
lower() {  # sets LOWER; bash 3.2 has no ${var,,}
  local s=$1 c p i=0 n=${#1}
  LOWER=""
  while [ "$i" -lt "$n" ]; do
    c=${s:$i:1}
    case $UPPER in
      *"$c"*) p=${UPPER%%"$c"*}; c=${LOWERS:${#p}:1} ;;
    esac
    LOWER+=$c
    i=$((i + 1))
  done
}

# has_word <word> <args...>: an argument is <word> or <word>=...
has_word() {
  local w=$1 a
  shift
  for a in "$@"; do
    case $a in "$w"|"$w"=*) return 0 ;; esac
  done
  return 1
}

# has_short <letter> <args...>: a single-dash option group holds <letter>
# (-f, -fd, -uf). Case-sensitive: git's -D is not -d.
has_short() {
  local l=$1 a
  shift
  for a in "$@"; do
    case $a in
      --*) ;;
      -*"$l"*) return 0 ;;
    esac
  done
  return 1
}

# The whole working tree as a pathspec: . ./ :/ *
has_tree_pathspec() {
  local a
  for a in "$@"; do
    case $a in .|./|:/|:/.|'*'|'./*') return 0 ;; esac
  done
  return 1
}

sanitize() {  # for the JSON reason: no quotes, no backslashes
  local s=$1
  s=${s//\\//}
  s=${s//\"/}
  printf '%s' "$s"
}

# --- git ----------------------------------------------------------------------

check_git_push() {
  local a
  if has_short n "$@" || has_word --dry-run "$@"; then
    return 0
  fi
  if has_short f "$@" || has_word --force "$@" || has_word --force-with-lease "$@" || has_word --mirror "$@"; then
    block "git push --force (or -f, --force-with-lease, --mirror) rewrites remote history that others may have pulled."
  fi
  if has_short d "$@" || has_word --delete "$@" || has_word --prune "$@"; then
    block "git push --delete (or -d, --prune) deletes branches on the remote."
  fi
  for a in "$@"; do
    case $a in
      +?*) block "git push $a: a +refspec force-pushes." ;;
      :?*) block "git push $a: a :refspec deletes the remote branch." ;;
    esac
  done
}

check_git() {
  local sub
  # global options: -C <dir>, -c <k=v>, --git-dir=..., --no-pager, ...
  while [ $# -gt 0 ]; do
    case $1 in
      -C|-c|--git-dir|--work-tree|--namespace|--exec-path|--config-env)
        shift
        [ $# -gt 0 ] && shift ;;
      -*) shift ;;
      *) break ;;
    esac
  done
  [ $# -gt 0 ] || return 0
  sub=$1
  shift
  case $sub in
    push) check_git_push "$@" ;;
    reset)
      has_word --hard "$@" && block "git reset --hard discards uncommitted changes for good: they are in no commit, no stash and no reflog." ;;
    clean)
      if has_short f "$@" || has_word --force "$@"; then
        has_short n "$@" || has_word --dry-run "$@" || block "git clean -f deletes untracked files for good: git never had them."
      fi ;;
    checkout)
      if has_short f "$@" || has_word --force "$@" || has_tree_pathspec "$@"; then
        block "git checkout of the whole tree (. or :/), or with -f, discards uncommitted changes for good."
      fi ;;
    restore)
      if has_tree_pathspec "$@"; then
        if { has_short S "$@" || has_word --staged "$@"; } && ! { has_short W "$@" || has_word --worktree "$@"; }; then
          :  # only unstages
        else
          block "git restore of the whole tree (. or :/) discards uncommitted changes for good."
        fi
      fi ;;
    switch)
      if has_word --discard-changes "$@" || has_short f "$@" || has_word --force "$@"; then
        block "git switch --discard-changes (or -f) discards uncommitted changes for good."
      fi ;;
    filter-branch|filter-repo)
      block "git $sub rewrites history." ;;
    stash)
      case ${1-} in drop|clear) ask_for "git stash $1 deletes stashed changes." ;; esac ;;
    branch)
      if has_short D "$@" || { { has_short d "$@" || has_word --delete "$@"; } && { has_short f "$@" || has_word --force "$@"; }; }; then
        ask_for "git branch -D deletes a branch even when it is not merged."
      fi ;;
    worktree)
      if [ "${1-}" = remove ] && { has_short f "$@" || has_word --force "$@"; }; then
        ask_for "git worktree remove --force deletes the worktree with its uncommitted changes."
      fi ;;
  esac
}

# --- recursive delete ---------------------------------------------------------

NT=""
norm_target() {  # sets NT: trailing / \ /* \* taken off
  local t=$1
  while :; do
    case $t in
      ?*/\*|?*\\\*) t=${t%??} ;;
      ?*/|?*\\) t=${t%?} ;;
      *) break ;;
    esac
  done
  NT=$t
}

# rm / Remove-Item (ri, del, erase, rd, rmdir) <args...>; $1 is the word, lower case
check_delete() {
  local w=$1 a recursive=0 unknown="" n=0 last
  shift
  shopt -s nocasematch
  for a in "$@"; do
    case $a in
      -whatif|-wi) shopt -u nocasematch; return 0 ;;
      --recursive|-r|-re|-rec|-recu|-recur|-recurs|-recurse) recursive=1 ;;
      -[fivdr]*)
        # rm's grouped letters (-rf, -fr, -Rfv); not PowerShell's -Force, -Filter
        case $a in -*[!fivdr]*) ;; *[r]*) recursive=1 ;; esac ;;
      /s) case $w in rd|rmdir|del|erase) recursive=1 ;; esac ;;
    esac
  done
  if [ "$recursive" -eq 0 ]; then
    shopt -u nocasematch
    return 0
  fi
  for a in "$@"; do
    case $a in
      -*) continue ;;
      /?) case $w in rd|rmdir|del|erase) continue ;; esac ;;
    esac
    n=$((n + 1))
    norm_target "$a"
    case $NT in
      /|/\*|.|..|../..|\*|\~|'$HOME'|'${HOME}'|'"$HOME"'|'$env:USERPROFILE'|'$env:HOME'|'%USERPROFILE%'|\
      [a-z]:|/[a-z]|/home|/users|/root|/etc|/usr|/var|/opt|/bin|/lib|/boot|/srv)
        shopt -u nocasematch
        block "a recursive delete of $a would wipe a root, home or working folder." ;;
    esac
    last=${NT##*[/\\]}
    case $last in
      target|build|dist|out|node_modules|.gradle|coverage|__pycache__|.pytest_cache|.mypy_cache|.ruff_cache|\
      .next|.nuxt|.turbo|.parcel-cache|.angular|tmp|temp|.tmp) continue ;;
    esac
    case $NT in
      /tmp/*|/var/tmp/*|'$TMPDIR'*|'${TMPDIR'*|'$env:TEMP'*|'$env:TMP'*|%TEMP%*|%TMP%*|*/AppData/Local/Temp/*|*\\AppData\\Local\\Temp\\*) continue ;;
    esac
    unknown="$unknown $a"
  done
  shopt -u nocasematch
  if [ "$n" -eq 0 ]; then
    ask_for "a recursive delete ($w) whose targets come from elsewhere (xargs, find -exec): confirm what it removes."
  elif [ -n "$unknown" ]; then
    ask_for "a recursive delete ($w) of$(sanitize "$unknown"): not build output or a temp folder."
  fi
}

# --- other tools --------------------------------------------------------------

check_find() {
  local a
  while [ $# -gt 0 ]; do
    a=$1
    shift
    case $a in
      -delete) ask_for "find -delete removes every file it matches." ;;
      -exec|-execdir|-ok|-okdir) check_words "$@"; return ;;
    esac
  done
}

check_shell() {
  local w=$1 a
  shift
  shopt -s nocasematch
  while [ $# -gt 0 ]; do
    a=$1
    shift
    case $w in
      cmd)
        case $a in /c|/k) shopt -u nocasematch; check_words "$@"; return ;; esac ;;
      pwsh|powershell)
        case $a in
          -c|-com*) shopt -u nocasematch; check_words "$@"; return ;;
          -e|-ec|-en*) shopt -u nocasematch
            ask_for "powershell -EncodedCommand runs code the guard cannot inspect."; return ;;
        esac ;;
      *)
        case $a in --*) ;; -*c*) shopt -u nocasematch; check_words "$@"; return ;; esac ;;
    esac
  done
  shopt -u nocasematch
}

check_migrations() {
  local w=$1 a
  shift
  shopt -s nocasematch
  for a in "$@"; do
    case $w:$a in
      flyway:clean|*:flyway:clean|*:*:flyway:clean|*:flywayclean|liquibase:dropall|liquibase:drop-all|*:liquibase:dropall|*:*:liquibase:dropall)
        shopt -u nocasematch
        block "$w $a drops every object in the database schemas." ;;
    esac
  done
  shopt -u nocasematch
}

check_docker() {
  if has_word down "$@" && { has_word -v "$@" || has_word --volumes "$@"; }; then
    ask_for "docker compose down -v deletes the named volumes, and local database data with them."
  fi
  if has_word prune "$@"; then
    ask_for "docker ... prune deletes unused volumes, images or containers for good."
  fi
  if has_word volume "$@" && { has_word rm "$@" || has_word remove "$@"; }; then
    ask_for "docker volume rm deletes the volume and its data."
  fi
}

check_cloud() {
  local w=$1 a
  shift
  if has_word --dry-run "$@" || has_word --dryrun "$@"; then
    return 0
  fi
  for a in "$@"; do
    case $a in
      delete|delete-*|rm|rb|remove|purge|terminate-*)
        ask_for "$w $a deletes cloud resources."
        return ;;
    esac
  done
}

# check_words <words...>: one simple command, quotes taken off its words
check_words() {
  local w
  while [ $# -gt 0 ]; do
    case $1 in
      [A-Za-z_]*=*) shift ;;
      sudo|doas|command|exec|nohup|time|nice|env)
        shift
        while [ $# -gt 0 ]; do
          case $1 in -*) shift ;; *) break ;; esac
        done ;;
      *) break ;;
    esac
  done
  [ $# -gt 0 ] || return 0
  w=${1##*/}
  w=${w##*\\}
  lower "$w"
  w=${LOWER%.exe}
  w=${w%.cmd}
  w=${w%.bat}
  shift
  case $w in
    git) check_git "$@" ;;
    rm|remove-item|ri|del|erase|rd|rmdir) check_delete "$w" "$@" ;;
    find) check_find "$@" ;;
    xargs)
      while [ $# -gt 0 ]; do
        case $1 in -*) shift ;; *) break ;; esac
      done
      check_words "$@" ;;
    bash|sh|zsh|dash|ksh|pwsh|powershell|cmd) check_shell "$w" "$@" ;;
    dropdb) block "dropdb deletes a whole database." ;;
    flyway|mvn|mvnw|gradle|gradlew|liquibase) check_migrations "$w" "$@" ;;
    docker|podman|docker-compose|podman-compose) check_docker "$@" ;;
    kubectl|oc)
      if has_word delete "$@" && ! has_word --dry-run "$@"; then
        ask_for "$w delete removes cluster resources."
      fi ;;
    helm)
      if { has_word uninstall "$@" || has_word delete "$@"; } && ! has_word --dry-run "$@"; then
        ask_for "helm uninstall removes a release."
      fi ;;
    terraform|tofu)
      if has_word destroy "$@" || { has_word apply "$@" && has_word -destroy "$@"; }; then
        ask_for "$w destroy deletes the infrastructure it manages."
      fi ;;
    aws|gcloud|az) check_cloud "$w" "$@" ;;
    format-volume|clear-disk|initialize-disk) block "$w erases a disk." ;;
    iex|invoke-expression) ask_for "Invoke-Expression runs code the guard cannot inspect." ;;
    redis-cli)
      shopt -s nocasematch
      if has_word flushall "$@" || has_word flushdb "$@"; then
        shopt -u nocasematch
        block "redis-cli FLUSHALL / FLUSHDB deletes every key."
      fi
      shopt -u nocasematch ;;
  esac
}

# --- SQL through a client: the statement can be anywhere in the command,
# in -c "...", a heredoc or a pipe ----------------------------------------------
check_sql() {
  local c=$1 rest stmt
  local client_re='(^|[^[:alnum:]_.-])(psql|mysql|mariadb|sqlplus|sqlcmd|sqlite3|duckdb|clickhouse-client|cqlsh|mongosh|mongo|cockroach)(\.exe)?([^[:alnum:]_.-]|$)'
  local drop_re='(^|[^[:alnum:]_])drop[[:space:]]+(table|database|schema|keyspace|owned)([^[:alnum:]_]|$)'
  local truncate_re='(^|[^[:alnum:]_])truncate[[:space:]]+[^[:space:]-]'
  local delete_re='(^|[^[:alnum:]_])delete[[:space:]]+from[[:space:]]+([^;"'\'']*)'
  local where_re='(^|[^[:alnum:]_])where([^[:alnum:]_]|$)'
  local mongo_re='dropDatabase[[:space:]]*[(]|[.]drop[[:space:]]*[(]|deleteMany[[:space:]]*[(][[:space:]]*[{][[:space:]]*[}]'
  shopt -s nocasematch
  if [[ $c =~ $client_re ]]; then
    [[ $c =~ $drop_re ]] && { shopt -u nocasematch; block "DROP ${BASH_REMATCH[2]} through a SQL client deletes it with its data."; }
    [[ $c =~ $truncate_re ]] && { shopt -u nocasematch; block "TRUNCATE through a SQL client deletes every row."; }
    [[ $c =~ $mongo_re ]] && { shopt -u nocasematch; block "dropDatabase() / drop() / deleteMany({}) deletes the data."; }
    rest=$c
    while [[ $rest =~ $delete_re ]]; do
      stmt=${BASH_REMATCH[2]}
      if ! [[ $stmt =~ $where_re ]]; then
        shopt -u nocasematch
        block "DELETE FROM without WHERE through a SQL client deletes every row."
      fi
      rest=${rest#*"${BASH_REMATCH[0]}"}
    done
  fi
  shopt -u nocasematch
}

# --- quoted commit messages out: -m "...", -am '...', --message="..." -------------
msg_re="(^|[[:space:]])(-[[:alpha:]]*m|--message)(=|[[:space:]]*)(\"[^\"]*\"|'[^']*')"
while [[ $CMD =~ $msg_re ]]; do
  match=${BASH_REMATCH[0]} flag=${BASH_REMATCH[2]}
  CMD="${CMD%%"$match"*} $flag ${CMD#*"$match"}"
done

check_sql "$CMD"

# --- one simple command per line: split at && || ; | & $( ` and "{ " ----------
nl=$'\n'
segs=$CMD
segs=${segs//&&/$nl}
segs=${segs//||/$nl}
segs=${segs//;/$nl}
segs=${segs//|/$nl}
segs=${segs//&/$nl}
segs=${segs//\$(/$nl}
segs=${segs//\`/$nl}
segs=${segs//\{ /$nl}

q="[\"'()]"
while IFS= read -r seg; do
  read -r -a toks <<< "$seg" || true
  [ "${#toks[@]}" -gt 0 ] || continue
  words=()
  for t in "${toks[@]}"; do
    t=${t#$q}; t=${t#$q}; t=${t%$q}; t=${t%$q}
    [ -n "$t" ] && words+=("$t")
  done
  [ "${#words[@]}" -gt 0 ] || continue
  check_words "${words[@]}"
done <<EOF
$segs
EOF

if [ -n "$ASK" ]; then
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"destructive-command-guard: %s"}}\n' "$(sanitize "$ASK")"
fi
exit 0
