#!/bin/bash
# next-check.sh — the check loop's one check of an executor's worktree: the lock, then
# the issue's locked acceptance tests, then PIPELINE_NEXT_CHECK_CMD if it is set. It
# stops at the first red and runs nothing else; the whole suite belongs to CI.
#
# Usage: next-check.sh <issue> <worktree>
#        next-check.sh --uncommitted <worktree>   list what is not committed, and stop
#
# Prints one line, with the log as the last field because its path may hold spaces:
#   CHECK=<green|red|error> issue=#N head=<sha> log=<path>
# Exit: 0 green, 1 red, 2 error (a usage error prints no line).
#   red    the executor can repair it: a changed locked file (LOCK=mismatch), a failing
#          command, the time limit, uncommitted files, a commit made during the check.
#   error  the executor cannot: LOCK=recheck (the acceptance agent looks again),
#          LOCK=error, no command to run, a broken config.
# A green line always speaks for the commit it names: the worktree was clean before and
# after. An issue with no locked acceptance file (review cases only) skips that step.
#
# The commands come from the main checkout's pipeline.config, never from the worktree's
# copy, and run in the worktree. PIPELINE_NEXT_ACCEPTANCE_CMD (default: PIPELINE_TEST_CMD)
# runs once for each file; with {files} in it, once with the whole list in that place.
# PIPELINE_NEXT_CHECK_TIMEOUT_SECS (600) bounds the run, and what a step started is
# killed with it. Not killed: a process that a step moved to its own session (setsid) and
# whose parent had ended by then.
#
# Written under the main checkout's .claude/scratch/pipeline-next/:
#   check-<N>-<sha>.log   what ran; its last block says why the check is not green
#   check-<N>.json        the receipt: {v, issue, head, tree_head, check, reason, step,
#                         lock, log, ts}. `head` is empty when the result does not hold
#                         for a commit; tree_head is then the commit it started from.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() { sed -n 's/^# \(Usage: .*\|       next-check.*\)$/\1/p' "${BASH_SOURCE[0]}" >&2; exit 2; }
mode=check
if [ "${1:-}" = --uncommitted ]; then mode=uncommitted; shift; set -- 0 "$@"; fi
[ $# -eq 2 ] && [[ "$1" =~ ^(0|[1-9][0-9]*)$ ]] && [ -n "$2" ] || usage
[ "$mode" = uncommitted ] || [ "$1" != 0 ] || usage
issue="$1"; head=none; log=none
no_run() { echo "next-check.sh: $1" >&2; [ "$mode" != check ] || echo "CHECK=error issue=#$issue head=$head log=$log"; exit 2; }

# A folder that is not itself a checkout would make git answer for the one around it.
wt="$(cd "$2" 2>/dev/null && pwd -P)" || no_run "no such folder: $2"
[ "$(git -C "$wt" rev-parse --show-toplevel 2>/dev/null)" = "$wt" ] || no_run "not a git worktree: $wt"

# --- The main checkout and its config, loaded as usage-gate.sh does ----------------
root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] || [ "$(cd "$root" 2>/dev/null && pwd -P)" = "$wt" ]; then
  root="$(dirname "$(git -C "$wt" rev-parse --path-format=absolute --git-common-dir)")"
fi
cfg="$root/pipeline.config"
cfg_ok=1
if [ -f "$cfg" ]; then
  bash -n "$cfg" 2>/dev/null || cfg_ok=0
  # `declare -px NAME` prints a re-runnable export of the caller's value.
  preset=""
  while IFS= read -r name; do
    preset+="$(declare -px "$name")"$'\n'
  done < <(compgen -e | grep '^PIPELINE_' || true)
  set +u -a
  # shellcheck disable=SC1090
  . "$cfg" >/dev/null 2>&1 </dev/null || true
  set -u +a
  eval "$preset"
fi

# uncommitted: one line for each change git sees. Untracked files that setup-worktree.sh
# or Claude Code put there are nobody's work: .claude/, the config, env files and venvs.
uncommitted() {
  local all line path skip
  all="$(git --no-optional-locks -C "$wt" -c core.quotePath=false status --porcelain --untracked-files=all)" || return 2
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    if [ "${line:0:3}" = "?? " ]; then
      path="${line:3}"; path="${path#\"}"; path="${path%\"}"; path="${path%/}"
      case "$path" in .claude/*|pipeline.config) continue ;; esac
      for skip in ${PIPELINE_SYNC_ENVS:-} ${PIPELINE_SYNC_VENVS:-}; do
        [ "$path" != "${skip%/}" ] || continue 2
      done
    fi
    printf '%s\n' "$line"
  done <<<"$all"
}
if [ "$mode" = uncommitted ]; then uncommitted; exit; fi

head="$(git -C "$wt" rev-parse --verify -q HEAD)" || { head=none; no_run "no commit in $wt"; }
state="$root/.claude/scratch/pipeline-next"
log="$state/check-$issue-${head:0:12}.log"
{ mkdir -p "$state" && : > "$log"; } 2>/dev/null || { log=none; no_run "cannot write in $state"; }

step=start; lock=none; clean=1
# finish <green|red|error> <reason> [text]: close the log, write the receipt, print the line.
finish() {
  local check="$1" reason="$2" sha="$head" tmp="$state/.check-$issue.$$"
  if [ "$check" = green ]; then
    printf '\n== green: %s\n' "$head" >> "$log"
  else
    printf '\n== %s: %s\n%s\n' "$check" "$reason" "${3:-}" >> "$log"
  fi
  [ "$clean" = 1 ] || sha=""
  if ! { jq -n --argjson issue "$issue" --arg head "$sha" --arg tree_head "$head" --arg check "$check" \
      --arg reason "$reason" --arg step "$step" --arg lock "$lock" --arg log "$log" \
      --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
      '{v:1, issue:$issue, head:$head, tree_head:$tree_head, check:$check, reason:$reason, step:$step, lock:$lock, log:$log, ts:$ts}' \
      > "$tmp" && mv -f "$tmp" "$state/check-$issue.json"; }; then
    rm -f "$tmp"; no_run "cannot write the receipt in $state"
  fi
  echo "CHECK=$check issue=#$issue head=$head log=$log"
  case "$check" in green) exit 0 ;; red) exit 1 ;; *) exit 2 ;; esac
}

# --- Running a step under the time limit --------------------------------------------
limit="${PIPELINE_NEXT_CHECK_TIMEOUT_SECS:-600}"
[[ "$limit" =~ ^0*[1-9][0-9]{0,6}$ ]] || limit=600
limit=$((10#$limit)); deadline=$((SECONDS + limit))

child=""
# kill_step: end the step's process group and every descendant that left it (a browser
# started by a test runner has its own group).
kill_step() {
  local tree pid sig
  [ -n "$child" ] || return 0
  tree="$(ps -eo pid=,ppid= | awk -v top="$child" '
    { kids[$2] = kids[$2] " " $1 }
    END { n = split(top, todo, " ")
          for (i = 1; i <= n; i++) { m = split(kids[todo[i]], k, " "); for (j = 1; j <= m; j++) todo[++n] = k[j] }
          for (i = 1; i <= n; i++) print todo[i] }')"
  for sig in TERM KILL; do
    kill -"$sig" -- "-$child" 2>/dev/null
    for pid in $tree; do kill -"$sig" "$pid" 2>/dev/null; done
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      local left=0
      kill -0 -- "-$child" 2>/dev/null && left=1
      for pid in $tree; do kill -0 "$pid" 2>/dev/null && left=1; done
      [ "$left" = 1 ] || return 0
      sleep 0.2
    done
  done
}
trap 'kill_step; finish error interrupted "The check was stopped before it ended."' TERM INT HUP

# bounded <output file> <command...>: run it in the worktree, output appended to the
# file. Returns its exit code; sets timed_out=1 when the time limit ended it. A file and
# not a pipe: a process left behind would keep a pipe open.
timed_out=0
bounded() {
  local out="$1" rc; shift
  set -m  # a process group of its own
  ( cd "$wt" && exec "$@" ) >> "$out" 2>&1 </dev/null &
  child=$!
  set +m
  while kill -0 "$child" 2>/dev/null; do
    if [ "$SECONDS" -ge "$deadline" ]; then timed_out=1; break; fi
    sleep 0.1
  done
  if [ "$timed_out" = 1 ] || kill -0 -- "-$child" 2>/dev/null; then kill_step; fi
  { wait "$child"; } 2>/dev/null; rc=$?
  child=""
  [ "$timed_out" = 0 ] || rc=124
  return "$rc"
}
# The project's commands. A step that fails ends the check.
run_step() { # <reason> <shell command>
  local rc
  printf '\n== %s: %s\n' "$step" "$2" >> "$log"
  bounded "$log" bash -c "$2"; rc=$?
  look_at_tree
  [ "$timed_out" = 0 ] || finish red timeout "The check has $limit seconds in all, and this command used up the rest: $2$note"
  [ "$rc" -eq 0 ] || finish red "$1" "Exit code $rc from: $2$note"
}
# look_at_tree: note uncommitted files and a moved branch; either way the result no
# longer speaks for $head.
note=""; dirty=""
look_at_tree() {
  local now
  now="$(uncommitted)" || finish error git-error "git status failed in $wt"
  if [ -n "$now" ]; then
    dirty="$now"; clean=0
    note=$'\nNot committed at the time:\n'"$(head -n 20 <<<"$now")"
  fi
  [ "$(git -C "$wt" rev-parse HEAD 2>/dev/null)" = "$head" ] || { clean=0; moved=1; }
}
moved=0

# --- The check ----------------------------------------------------------------------
[ "$cfg_ok" = 1 ] || finish error config-error "$cfg has a syntax error."
look_at_tree

step=lock
printf '== lock\n' >> "$log"
lines="$(mktemp "$state/.lock-$issue.XXXXXX")" || finish error no-scratch "cannot write in $state"
trap 'rm -f "$lines"' EXIT
bounded "$lines" bash "$SELF_DIR/next-lock.sh" verify "$issue"
cat "$lines" >> "$log"
line="$(grep -E "^LOCK=[a-z]+ issue=#$issue( |\$)" "$lines" | tail -n 1)"
lock="${line#LOCK=}"; lock="${lock%% *}"
[ "$timed_out" = 0 ] || lock=error
# The line writes a space, a comma and a percent sign in a name as %20, %2C and %25.
locked="$(sed 's/,/\n/g; s/%20/ /g; s/%2C/,/g; s/%25/%/g' <<<"${line##* files=}" | sed 's/^/  /')"
case "$lock" in
  ok) ;;
  mismatch) finish red lock-mismatch "A locked file has changed:
$locked
Restore each one to its version from before any executor's commit, then commit and push:
  git log --oneline -- <file>
  git checkout <commit> -- <file>
Never change, skip or delete a locked file. If a locked test is wrong, say so in your report." ;;
  recheck) finish error lock-recheck "The base branch changed a locked file:
$locked
The acceptance agent looks at the tests again. Nothing for an executor to repair." ;;
  *) lock=error; finish error lock-error "next-lock.sh could not verify the lock. Nothing for an executor to repair." ;;
esac

: > "$lines"
# shellcheck disable=SC2016
bounded "$lines" bash -c 'exec bash "$1" files "$2" --kind acceptance 2>> "$3"' _ "$SELF_DIR/next-lock.sh" "$issue" "$log" \
  || finish error lock-error "next-lock.sh could not list the locked files."
mapfile -t files < <(grep -v '^$' "$lines")

step=acceptance
if [ "${#files[@]}" -eq 0 ]; then
  printf '\n== acceptance: no locked acceptance file; skipped\n' >> "$log"
else
  cmd="${PIPELINE_NEXT_ACCEPTANCE_CMD:-${PIPELINE_TEST_CMD:-}}"
  [[ "$cmd" == *[![:space:]]* ]] || finish error no-command \
    "Neither PIPELINE_NEXT_ACCEPTANCE_CMD nor PIPELINE_TEST_CMD is set in $cfg."
  # Quoted for the shell, so that no file name can add a word or a command.
  quoted=()
  for f in "${files[@]}"; do
    case "$f" in -*) f="./$f" ;; esac
    quoted+=("$(printf '%q' "$f")")
  done
  if [[ "$cmd" == *"{files}"* ]]; then
    list="${quoted[*]}"
    cmd="${cmd//\"\{files\}\"/\{files\}}"; cmd="${cmd//\'\{files\}\'/\{files\}}"
    run_step acceptance-red "${cmd//\{files\}/"$list"}"
  else
    for f in "${quoted[@]}"; do run_step acceptance-red "$cmd $f"; done
  fi
fi

step=check
if [[ "${PIPELINE_NEXT_CHECK_CMD:-}" == *[![:space:]]* ]]; then
  run_step check-red "$PIPELINE_NEXT_CHECK_CMD"
fi

step=tree
[ -z "$dirty" ] || finish red uncommitted "The commands passed, but the check covers a commit and these files are in none.
Commit each one by name and push, add it to .gitignore, or delete it:
$(head -n 40 <<<"$dirty")"
[ "$moved" = 0 ] || finish red head-moved "The branch moved while the check ran. Leave the worktree alone until it ends."
step=end
finish green ok
