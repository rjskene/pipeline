#!/bin/bash
# next-step.sh — drives a run from intake to merge. Each call reads the facts, does the
# script work that is due, saves the state and prints what the session does next. Every step
# can be repeated: a call that is killed loses nothing, and one too many changes nothing.
#
# Usage: next-step.sh --session <id> [<issue>...] [--campaign] [--resume] [--idle] [--start '[<words>]']
#   --start     the owner asks for a run, and <words> is all they typed: issues and flags
#               as below, or nothing. Without the brackets around them, in one argument, the
#               call is refused: to the shell an unquoted #12 begins a comment, which would
#               drop issues from the slate without a word, and it drops the ] with them.
#               Without --start a call starts nothing: after the end of a run it answers DONE
#               again, and in a session that never had one it fails. What was asked is kept
#               until the run is there, so a call that failed is repeated without it
#   <issue>...  the slate of a new run, --campaign its order in legs; ignored once it runs
#   --resume    take over the live runs of other sessions; with none, start a run that also
#               takes up the issues labelled in-progress and pr-open
#   --idle      no background agent of the session is running: whatever is out counts as back
#
# The first call of a run prints the routing table, a MISMATCH line if the session itself
# runs on another model or effort than the table says, the INTAKE lines and the plan.
# Every call ends with one kind of instruction, on its last lines:
#   DISPATCH agent=<type> PN-DISPATCH v=1 role= issue= attempt= task= worktree= branch=
#       base= model= effort= reason= search_model= search_effort=[ report=<path>]
#                                  one line for each agent to start
#   WAIT reason=agents             nothing to do until an agent returns
#   WAIT reason=ci                 call again at once
#   WAIT reason=call               an earlier call is still at work; what it prints counts
#   PAUSE resume_at=<time> cron=<path>    the usage gate; the file holds the cron to arm
#   DONE summary=<path>            the run has ended
#   REFUSED reason=no-ci           no run was started; the lines above say why. The next call
#                                  tries the same again
# Exit: 0 with an instruction, 1 on an error of its own (no instruction: call again),
# 2 usage error.
#
# State, in .claude/scratch/pipeline-next/ of the main checkout:
#   run-<session>.json   the waves, `out` (the agents that are out) and what became of every
#                        issue. Its .lock is held during a call and has the call's process id.
#   request-<session>.json  what the owner asked for, until run-<session>.json is written
#   issue-<N>.json       the issue's stage and its counters. `want` is an agent to start,
#                        `back` one that has returned and was not looked at yet.
#   setup-<N>.pid        the setup of the issue's worktree while it runs; a later call waits for it
# Stages: acceptance, accepted, execute, preflight, evaluate, merge, then merged; or parking,
# then parked. This script is the only place that parks.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOKS="$SELF_DIR/../hooks"
SLOW_BY=30          # a slow step starts only in the first seconds of a call ...
LIMIT=480           # ... and gets this many, so that both fit in the session's 600
MERGE_LIMIT=400     # The merge loop looks at its limit before it calls the gate, which can then
                    # wait three times 55 seconds: for the head, the checks and the merge state
PENDING_MAX=14400   # how long CI may stay pending for one commit
TRIES=3             # calls that repeat a step which failed for a passing reason
LAG=12              # ... which waits for GitHub to show a pushed commit or to answer again
STAGES='ready|in-progress|pr-open|block-failed'

note() { echo "next-step.sh: $*" >&2; }
# Never call this inside $( ): only the subshell would end.
die() { note "$@"; exit 1; }
usage() { echo "Usage: next-step.sh --session <id> [<issue>...] [--campaign] [--resume] [--idle] [--start '[<words>]']" >&2; exit 2; }

words=()
while [ $# -gt 0 ]; do
  word="$1"; shift
  if [ "$word" = --start ]; then
    [[ "${1:-}" == "["*"]" ]] || { note "--start needs what the owner typed, in brackets and in quotes: '[#12 #13]', or '[]'"; usage; }
    words+=(--start) word="${1:1:-1}"; shift
  fi
  read -r -d '' -a split <<<"$word"
  words+=("${split[@]}")
done
set -- "${words[@]}"
session="" start=0 campaign=false resume=0 idle=0 named=()
while [ $# -gt 0 ]; do
  case "$1" in
    --session) [[ "${2:-}" =~ ^[A-Za-z0-9_-]+$ ]] || usage; session="$2"; shift ;;
    --start) start=1 ;;
    --campaign) campaign=true ;;
    --resume) resume=1 ;;
    --idle) idle=1 ;;
    *) [[ "$1" =~ ^#?[1-9][0-9]{0,14}$ ]] || usage; named+=("${1#\#}") ;;
  esac
  shift
done
[ -n "$session" ] || usage

# --- The project and its config, found and loaded as usage-gate.sh does ---------
root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  root="$(dirname "$common")"
fi
cfg="$root/pipeline.config"
[ -n "$root" ] && [ -f "$cfg" ] || die "no pipeline.config in ${root:-$PWD}"
bash -n "$cfg" 2>/dev/null || die "$cfg has a syntax error"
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
repo="${PIPELINE_REPO:-}" base="${PIPELINE_BASE_BRANCH:-}"
[ -n "$repo" ] && [ -n "$base" ] || die "PIPELINE_REPO or PIPELINE_BASE_BRANCH is not set in $cfg"
cd "$root" || die "$root cannot be entered"
export PIPELINE_PROJECT_ROOT="$root" PIPELINE_HEADLESS=true GIT_TERMINAL_PROMPT=0
# The gate must look at CI, and the merge must not call the script this plugin leaves out.
export PIPELINE_CI_CHECK_ENABLED=true PIPELINE_SCREENSHOT_REWRITE_ENABLED=false
# setup-worktree.sh reads these unguarded.
export PIPELINE_WORKTREE_PREFIX="${PIPELINE_WORKTREE_PREFIX:-wt}" \
  PIPELINE_INSTALL_CMD="${PIPELINE_INSTALL_CMD:-}" PIPELINE_SEED_CMD="${PIPELINE_SEED_CMD:-}"
unset MANUAL_MERGE CLAUDE_PLUGIN_ROOT

trees="$root/.claude/worktrees"
STATE="$root/.claude/scratch/pipeline-next"
RUN="$STATE/run-$session.json"
REQUEST="$STATE/request-$session.json"
SUMMARY="$STATE/summary-$session.md"
RECORDS="$STATE/dispatches.jsonl"
mkdir -p "$STATE" || die "cannot write in $STATE"
tmp="$(mktemp -d)" || die "no temporary folder"
trap 'rm -rf "$tmp"' EXIT
exec 9>>"$STATE/run-$session.lock"
if ! flock -w 2 9; then
  if [[ "$(ps -o args= -p "$(cat "$STATE/run-$session.lock")" 2>/dev/null)" == *next-step.sh* ]]; then
    note "another call is at work"; echo "WAIT reason=call"; exit 0
  fi
  # Its call was killed: the merge loop goes on for a while and keeps the lock.
  flock -w "$LIMIT" 9 || { note "the merge loop of a killed call is at work"; echo "WAIT reason=ci"; exit 0; }
fi
echo "$$" > "$STATE/run-$session.lock"

# shellcheck source=/dev/null
. "$SELF_DIR/_fullsend-resolve-pr.sh" || exit 1
# The core defines _AMG_EVAL_JQ: which comment is the verdict.
# shellcheck source=/dev/null
. "$SELF_DIR/_auto-merge-gate-core.sh" || exit 1

# --- Small tools ----------------------------------------------------------------------
# sib <script> [args]: a sibling script. Without the lock, so that nothing it leaves running
# can hold it.
sib() { bash "$SELF_DIR/$1" "${@:2}" </dev/null 9>&-; }
last_error() { tail -n 1 "$tmp/err" | head -c 300; }
# put <file> <jq filter> [jq args]: one change of a state file, whole or not at all.
put() {
  local file="$1" filter="$2" new="$1.$$" now; shift 2
  TZ=UTC0 printf -v now '%(%Y-%m-%dT%H:%M:%SZ)T' -1
  [ -s "$file" ] || echo '{}' > "$file"
  jq "$@" --arg now "$now" "$filter" "$file" > "$new" && mv -f "$new" "$file" \
    || die "cannot write $file"
}
r_put() { put "$RUN" "$1 | .updated=\$now" "${@:2}"; }
r_get() { jq -r "$1" "$RUN"; }
i_put() { put "$STATE/issue-$1.json" "$2" "${@:3}"; }
i_get() { jq -r "$2 // empty" "$STATE/issue-$1.json" 2>/dev/null; }
# used <issue> <counter> <limit>: whether the issue has none of these left.
used() { [ "$(jq -r --arg k "$2" '.count[$k] // 0' "$STATE/issue-$1.json")" -ge "$3" ]; }
# MOVED: an issue went on. LATER: work is left for the next call. RETRY: let some time pass first.
MOVED=0 LATER=0 RETRY=0
declare -A FAILED_NOW=()   # issues with a step that failed: they rest until the next call
to_stage() { i_put "$1" '.stage=$s | .errors={} | del(.back)' --arg s "$2"; MOVED=1; }
# settle <issue> <state> <reason> <link>: what the summary says of the issue. A merged one
# comes with the number of open points that its last evaluation named, if any.
settle() {
  local open=""; [ "$2" != merged ] || open="$(i_get "$1" .open_points)"
  r_put '.issues[$n]={state:$s, reason:$r, link:$l} + (if $o == "" then {} else {open:$o} end)' \
    --arg n "$1" --arg s "$2" --arg r "$3" --arg l "$4" --arg o "$open"
}
url() { echo "https://github.com/$repo/$1/$2"; }
slow() { [ "$SECONDS" -lt "$SLOW_BY" ] || { LATER=1; return 1; }; }
# transient <issue> <token> <why> [<tries>]: a step that failed for a reason that may pass.
transient() {
  note "#$1: $3"
  FAILED_NOW[$1]=1
  i_put "$1" '.errors[$k] = (.errors[$k] // 0) + 1' --arg k "$2"
  if [ "$(i_get "$1" ".errors[\"$2\"]")" -ge "${4:-$TRIES}" ]; then park "$1" "$2" "$3" "$tmp/err"
  else LATER=1 RETRY=1; fi
}
# load <issue>: WT, BR and the job that is back, in ROLE, TASK, ATTEMPT, LOST and REPORT.
load() {
  { read -r WT; read -r BR; read -r ROLE; read -r TASK; read -r ATTEMPT; read -r LOST; read -r REASON; read -r REPORT; } < <(
    jq -r '.worktree // "", .branch // "", (.back // {} | .role // "", .task // "", .attempt // 1, .lost // false, .reason // "", .report // "")' \
      "$STATE/issue-$1.json" 2>/dev/null)
  # `git -C ""` would work in the main checkout.
  WT="${WT:-$STATE/no-worktree}"
}

# relabel <issue> <label>: make it the issue's only stage label, and read that back.
relabel() {
  local n="$1" to="$2" labels from old pass
  for pass in 1 2; do
    labels="$(gh issue view "$n" --repo "$repo" --json labels --jq '.labels[].name' 2>"$tmp/err" </dev/null)" || return 1
    mapfile -t old < <(grep -xE "$STAGES" <<<"$labels" | grep -vxF "$to")
    if [ "${#old[@]}" -eq 0 ] && grep -qxF "$to" <<<"$labels"; then return 0; fi
    [ "$pass" = 1 ] || { echo "the labels of #$n did not change to $to" > "$tmp/err"; return 1; }
    [ "${#old[@]}" -gt 0 ] || old=("")
    for from in "${old[@]}"; do
      note "$(sib transition-issue.sh "$n" --to "$to" ${from:+--from "$from"} --repo "$repo" 2>"$tmp/err")"
    done
  done
}
# comments <issue>: the comments of people with write access, into COMMENTS.
comments() {
  COMMENTS="$(sib filter-trusted-comments.sh --json "$1" 2>"$tmp/err")" && jq -e .comments >/dev/null 2>&1 <<<"$COMMENTS"
}
last_comment() { # <heading>
  jq -r --arg h "$1" '[.comments | sort_by(.createdAt // "")[] | .body // "" | gsub("\r"; "")
    | select(startswith($h + "\n"))] | last // ""' <<<"$COMMENTS"
}
manifest_of() { jq -Rs '(split("\n```json\n")[1] // "") | split("\n```")[0] // "" | try fromjson catch null'; }
# post <issue> <heading> <file>: a comment, unless it is the last one under that heading.
post() {
  comments "$1" || return 1
  [ "$(last_comment "$2")" != "$(cat "$3")" ] || return 0
  gh issue comment "$1" --repo "$repo" --body-file "$3" >/dev/null 2>"$tmp/err" </dev/null
}
# drop_tree <issue>: its worktrees and local branches. Nothing of them is on GitHub yet.
drop_tree() {
  local path name
  for path in "$trees/$PIPELINE_WORKTREE_PREFIX-$1-"*; do
    [ ! -d "$path" ] || git worktree remove --force --force "$path" 2>"$tmp/err" || rm -rf -- "$path"
  done
  git worktree prune
  while IFS= read -r name; do git branch -q -D "$name" >&2; done \
    < <(git for-each-ref --format='%(refname:short)' "refs/heads/feature/$1-*")
}

# --- Sending an agent out ---------------------------------------------------------------
# job <issue> <role> <task> <attempt> <reason> <report> [<jq filter> [jq args]]: the agent the
# issue needs next. A verdict on the branch is withdrawn before the agent goes out.
job() {
  i_put "$1" '.want={role:$role, task:$task, attempt:$attempt, reason:$reason, report:$report}
    | .stage=({acceptance:"acceptance", pr_eval:"evaluate"}[$role] // "execute")
    | (if .stage == "execute" then .exec=.want + {head: $at} else . end)
    | .supersede=(.pr != null) | .errors={} | del(.back) | '"${7:-.}" \
    --arg at "$(git -C "$WT" rev-parse HEAD 2>/dev/null)" \
    --arg role "$2" --arg task "$3" --argjson attempt "$4" --arg reason "$5" --arg report "$6" "${@:8}"
  MOVED=1
}
clear_artifact() { # <issue> <role>: so that an old one is not taken for the agent's
  case "$2" in
    acceptance) rm -f -- "$WT/.claude/scratch/issue-$1/cases.md" "$root/.claude/scratch/issue-$1/cases.md" ;;
    pr_eval) rm -f -- "$WT/.claude/scratch/issue-$1/pr-eval-report.md" "$root/.claude/scratch/issue-$1/pr-eval-report.md" ;;
  esac
}
# failure_report <issue> <title> [<file>]: what an executor gets to read, into REPORT.
failure_report() {
  local text=""
  [ ! -s "${3:-}" ] || text="$(tail -c 20000 "$3")"
  REPORT="$WT/.claude/scratch/issue-$1/failure-report.md"
  mkdir -p "${REPORT%/*}" && printf '# %s\n\n%s\n' "$2" "$text" > "$REPORT" || die "cannot write $REPORT"
}
# shown <issue>: GitHub has the worktree's commit as the head of the pull request. A push takes a
# while to show there.
shown() {
  local head; head="$(git -C "$WT" rev-parse HEAD)"
  [ "$(gh pr view "$(i_get "$1" .pr)" --repo "$repo" --json headRefOid --jq .headRefOid 2>"$tmp/err" </dev/null)" = "$head" ] && return
  [ -s "$tmp/err" ] || echo "GitHub does not show $head yet" > "$tmp/err"
  return 1
}
pushed() { [[ "$(git -C "$WT" ls-remote origin "refs/heads/$BR" 2>/dev/null)" == "$(git -C "$WT" rev-parse HEAD)"* ]]; }
# send_eval: the old report goes first, or it would be posted for the new commit.
send_eval() { # <issue> <attempt> <reason> [<jq filter>]
  # What an evaluator committed and did not push would keep the next one from starting.
  pushed || git -C "$WT" push -q origin "HEAD:refs/heads/$BR" 2>"$tmp/err" 9>&- || note "#$1: its last commit is not on origin: $(last_error)"
  shown "$1" || { transient "$1" eval-missing "the evaluation cannot start: $(last_error)" "$LAG"; return; }
  clear_artifact "$1" pr_eval
  job "$1" pr_eval evaluate "$2" "$3" "" ".eval_dispatch_head=\$head | ${4:-.}" --arg head "$(git -C "$WT" rev-parse HEAD)"
}
# once_more <issue> <token> <why>: the agent left no artifact. One more of the same role goes
# out, on the fallback model. A job lost with its session goes out again as it was.
once_more() {
  local n="$1" attempt=2 reason=fallback count=".count[\"again-$ROLE\"]=1"
  note "#$n: $ROLE left no artifact: $3"
  if [ "$LOST" = true ]; then attempt="$ATTEMPT" reason="$REASON" count=.
  elif used "$n" "again-$ROLE" 1; then park "$n" "$2" "$3" "$tmp/err"; return; fi
  if [ "$ROLE" = pr_eval ]; then send_eval "$n" "$attempt" "$reason" "$count"; return; fi
  clear_artifact "$n" "$ROLE"
  if [ "$ROLE" != acceptance ] && [ -z "$REPORT" ] && [ "$LOST" != true ]; then
    failure_report "$n" "The executor before you did not finish: $3" "$tmp/err"
  fi
  job "$n" "$ROLE" "$TASK" "$attempt" "$reason" "$REPORT" "$count"
}
# fresh_executor <issue> <token> <why> <file>: the second and last executor, else a park.
fresh_executor() {
  if [ "$(i_get "$1" .fresh)" = true ]; then park "$1" "$2" "$3, after a fresh executor" "$4"; return; fi
  failure_report "$1" "$3" "$4"
  job "$1" executor_retry implement 2 default "$REPORT" .fresh=true
}
# recheck <issue>: the base changed a locked file.
recheck() {
  if used "$1" recheck "${PIPELINE_NEXT_LOCK_RECHECK_MAX:-2}"; then
    park "$1" lock-recheck-exhausted "the base branch changed a locked file again after every re-check" /dev/null; return
  fi
  clear_artifact "$1" acceptance
  job "$1" acceptance recheck 1 default "" '.count.recheck += 1'
}
# ci_fix <issue> <why> [<log>]: an executor for the failing checks named in FAILED.
ci_fix() {
  local names run
  names="$(jq -r '"- \(.name): \(.url)"' <<<"${FAILED:-}")"
  {
    printf 'Failing checks:\n%s\n' "${names:-none; $2}"
    while IFS= read -r run; do
      printf '\nThe end of run %s:\n\n' "$run"
      gh run view "$run" --repo "$repo" --log-failed 2>&1 </dev/null | tail -n "${PIPELINE_CI_FIX_LOG_LINES:-200}"
    done < <(jq -r .url <<<"${FAILED:-}" | grep -oE 'runs/[0-9]+' | cut -d/ -f2 | sort -u)
    [ ! -s "${3:-}" ] || { printf '\nThe end of the check:\n\n'; tail -n 200 "$3"; }
  } > "$tmp/ci"
  if used "$1" ci_fix "${PIPELINE_CI_FIX_RETRY_BUDGET:-2}"; then
    park "$1" ci-red "$2, after ${PIPELINE_CI_FIX_RETRY_BUDGET:-2} fixes" "$tmp/ci"; return
  fi
  failure_report "$1" "$2" "$tmp/ci"
  job "$1" executor ci-fix 1 default "$REPORT" '.count.ci_fix += 1'
}

# --- Parking ------------------------------------------------------------------------------
# park <issue> <token> <what was tried> [<file with the failure>]: here the comment is written
# once, so that a repeated post is the same text; stage_parking puts it on GitHub.
park() {
  local n="$1" agent said=""
  agent="$(i_get "$n" .last_agent)"
  [ -z "$agent" ] || said="$(jq -Rr 'fromjson? | select(.type == "assistant") | [.message.content[]? | .text // empty]
    | select(length > 0) | join("\n") | @json' "$HOME"/.claude/projects/*/"$session/subagents/agent-$agent.jsonl" 2>/dev/null | tail -n 1 | jq -r '.[:3000]')"
  note "#$n: parked, $2: $3"
  {
    printf '## Parked\n\nReason: `%s`\n\n**What happened:** %s.\n' "$2" "$(tr '\n`@' '   ' <<<"${3%.}" | sed 's/ *$//')"
    printf '**Tried:** %s. Session %s, %s.\n' "$(i_get "$n" '[(.exec // empty | "last executor job \(.task)"),
      (if .fresh then "a fresh executor" else empty end), (.count // {} | to_entries[] | "\(.key) \(.value)")] | join(", ")
      | if . == "" then "nothing before this" else . end')" "$session" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    # Indented, the text is code: it mentions nobody and closes no fence.
    [ ! -s "${4:-}" ] || { printf '\n**The end of the failure:**\n\n'; tail -n 40 "$4" | tail -c 4000 | tr -d '\r\000' | sed 's/^/    /'; echo; }
    [ -z "$said" ] || { printf "\n**The agent's own note:**\n\n"; tr -d '\r' <<<"$said" | sed 's/^/    /'; }
    printf '\nThe pull request, if there is one, stays open. To start over: fix the issue, then `/pipeline-next:run %s`.\n' "$n"
  } | iconv -c -f utf-8 -t utf-8 > "$STATE/parked-$n.md" || die "cannot write in $STATE"
  i_put "$n" '.stage="parking" | .token=$t | .errors={} | del(.back, .want, .supersede)' --arg t "$2"
  unset "FAILED_NOW[$n]"
  MOVED=1
}
stage_parking() {
  local n="$1" other open behind
  if ! { relabel "$n" block-failed && post "$n" "## Parked" "$STATE/parked-$n.md"; }; then
    note "#$n: the park is not on GitHub yet: $(last_error)"
    i_put "$n" '.errors.parking = (.errors.parking // 0) + 1'
    if [ "$(i_get "$n" .errors.parking)" -lt "$TRIES" ]; then FAILED_NOW[$n]=1 LATER=1 RETRY=1; return; fi
    r_put '.notes += ["#\($n) could not be marked as parked on GitHub: \($why)"]' --arg n "$n" --arg why "$(last_error)"
  fi
  # What depends on it is skipped, unless its executor has begun or an agent is at work on it.
  open=()
  for other in $(open_issues); do
    [ "$other" = "$n" ] || busy "$other" || [ "$(i_get "$other" .begun)" = true ] || open+=("$other")
  done
  if [ "${#open[@]}" -gt 0 ]; then
    if behind="$(sib next-waves.sh closure "$n" "${open[@]}" 2>"$tmp/err")" && [[ "$behind" == CLOSURE=* ]]; then
      behind="${behind#CLOSURE=}"
      for other in ${behind//,/ }; do
        [ "$other" = none ] || skip "$other" "$n"
      done
    else
      r_put '.notes += ["what depends on #\($n) could not be read and was not skipped: \($why)"]' --arg n "$n" --arg why "$(last_error)"
    fi
  fi
  settle "$n" parked "$(i_get "$n" .token)" "$(url issues "$n")"
  to_stage "$n" parked
}
skip() { # <issue> <the parked one>
  if [ -n "$(i_get "$1" .worktree)" ]; then
    relabel "$1" ready || r_put '.notes += ["#\($n) is skipped, but its label could not be set back to ready"]' --arg n "$1"
    drop_tree "$1"
  fi
  rm -f -- "$STATE/issue-$1.json"
  settle "$1" skipped "depends-on-#$2" ""
}

# --- Acceptance ------------------------------------------------------------------------------
# setup_script <issue> <branch>: setup-worktree.sh with a limit. A killed call may leave one at
# work, so the next call waits for it. A worktree that git had not filled yet is made again.
setup_script() {
  local pidfile="$STATE/setup-$1.pid" lock path rc
  while [[ "$(ps -o args= -p "$(cat "$pidfile" 2>/dev/null || echo 0)" 2>/dev/null)" == *setup-worktree.sh* ]]; do
    [ "$SECONDS" -lt "$LIMIT" ] || { LATER=1; return 1; }
    sleep 1
  done
  slow || return 1
  for lock in "$(git rev-parse --git-common-dir)"/worktrees/*/locked; do
    [ "$(cat "$lock" 2>/dev/null)" = initializing ] || continue
    path="$(cat "${lock%/locked}/gitdir" 2>/dev/null)"; path="${path%/.git}"
    [[ "$path" == "$trees/$PIPELINE_WORKTREE_PREFIX-$1-"* ]] || continue
    git worktree remove --force --force "$path" 2>/dev/null || { rm -rf -- "$path"; git worktree remove --force --force "$path"; }
  done
  timeout -k 5 "$LIMIT" bash "$SELF_DIR/setup-worktree.sh" --base "$base" "$2" "$1" > "$tmp/err" 2>&1 </dev/null 9>&- &
  echo "$!" > "$pidfile"
  wait "$!"; rc=$?
  rm -f -- "$pidfile"
  case "$rc" in 0) return ;; 124|137) echo "it was not done after $LIMIT seconds" >> "$tmp/err" ;; esac
  transient "$1" acceptance-failed "the worktree could not be set up: $(last_error)"; return 1
}
# setup_tree <issue>: the brief, the worktree and the branch.
setup_tree() {
  local n="$1" branch slug
  slow || return 1
  WT="$(i_get "$n" .worktree)"
  [ -d "$WT" ] || WT=""
  sib next-issue-brief.sh "$n" ${WT:+--worktree "$WT"} >/dev/null 2>"$tmp/err" \
    || { transient "$n" acceptance-failed "the brief could not be written: $(last_error)"; return 1; }
  branch="$(i_get "$n" .branch)"; branch="${branch:-$(branch_of "$n")}"
  if [ -z "$branch" ]; then
    slug="$(title_of "$n" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//' | cut -c1-40 | sed 's/-*$//')"
    branch="feature/$n-${slug:-issue}"
  elif ! git show-ref --verify --quiet "refs/heads/$branch"; then
    git branch -q "$branch" "origin/$branch" 2>/dev/null || true
  fi
  setup_script "$n" "$branch" || return 1
  for WT in "$trees/$PIPELINE_WORKTREE_PREFIX-$n-"*; do
    BR="$(git -C "$WT" branch --show-current 2>/dev/null)"
    [[ "$BR" != "$branch"* ]] || break
  done
  [ -n "$BR" ] || { transient "$n" acceptance-failed "no worktree on $branch"; return 1; }
  i_put "$n" '.worktree=$w | .branch=$b' --arg w "$WT" --arg b "$BR"
}
title_of() { sed -n "1s/^# Issue #$1: //p" "$root/.claude/scratch/issue-$1/brief.md"; }
branch_of() { # <issue>: the branch it has already, here or on origin
  git for-each-ref --format='%(refname:lstrip=2)' "refs/heads/feature/$1-*" | head -n 1 | grep . \
    || git for-each-ref --format='%(refname:lstrip=3)' "refs/remotes/origin/feature/$1-*" | head -n 1
}
# stage_unknown: an issue without a state file. What it has already says where it stands.
stage_unknown() {
  local n="$1" sha
  if [ -n "$(branch_of "$n")" ]; then
    setup_tree "$n" || return
    comments "$n" || { transient "$n" acceptance-failed "the comments could not be read: $(last_error)"; return; }
    last_comment "## Acceptance tests" | manifest_of > "$tmp/manifest"
    sha="$(jq -r '.acceptance_sha // empty' "$tmp/manifest")"
    if [ -n "$sha" ] && git -C "$WT" merge-base --is-ancestor "$sha" HEAD 2>/dev/null; then
      accepted "$n" execute '.begun=true | .back={role:"executor", task:"implement", attempt:1, reason:"default", report:"", lost:true}'
      return
    fi
    i_put "$n" '.back={role:"acceptance", task:"acceptance", attempt:1, reason:"default", report:"", lost:true}'
  fi
  i_put "$n" '.stage="acceptance"'; MOVED=1
}
# accepted <issue> <stage> <jq filter>: on the manifest in $tmp/manifest.
accepted() {
  i_put "$1" '.stage=$s | .errors={} | del(.back, .ran) | .accepted=true
    | .tests_only=(any($m[0].cases[]; .mode == "fail-first" or .mode == "review") | not) | '"$3" \
    --arg s "$2" --slurpfile m "$tmp/manifest"
  MOVED=1
}
# left_out <issue>: the cases of the issue that are not in $tmp/manifest, as "A2, A3".
left_out() {
  gh issue view "$1" --repo "$repo" --json body --jq '.body // ""' > "$tmp/body" 2>"$tmp/err" </dev/null || return 1
  sib next-validate-issue-body.sh --cases "$tmp/body" > "$tmp/cases" 2>"$tmp/err" || return 1
  comm -23 <(sort -u "$tmp/cases") <(jq -r '.cases[].id' "$tmp/manifest" | sort -u) \
    | sort -V | paste -sd, - | sed 's/,/, /g'
}
stage_acceptance() {
  local n="$1" cases rc dirty missing again=()
  load "$n"
  [ "$TASK" != recheck ] || again=(--recheck)
  if [ -z "$ROLE" ]; then
    setup_tree "$n" || return
    relabel "$n" in-progress || { transient "$n" acceptance-failed "the label could not be set: $(last_error)"; return; }
    clear_artifact "$n" acceptance
    job "$n" acceptance acceptance 1 default ""
    return
  fi
  dirty="$(sib next-check.sh --uncommitted "$WT" 2>"$tmp/err")" || { transient "$n" acceptance-failed "git status failed: $(last_error)"; return; }
  [ -z "$dirty" ] || { echo "$dirty" > "$tmp/err"; once_more "$n" acceptance-failed "it left files uncommitted"; return; }
  cases="$WT/.claude/scratch/issue-$n/cases.md"
  [ -s "$cases" ] || { : > "$tmp/err"; once_more "$n" acceptance-failed "there is no case table"; return; }
  # From here a failed record is the agent's, not GitHub's or the network's.
  git fetch -q origin "$base" 2>"$tmp/err" && comments "$n" \
    || { transient "$n" acceptance-failed "origin or the comments could not be read: $(last_error)"; return; }
  (cd "$WT" && sib next-lock.sh record "$n" --cases "$cases" "${again[@]}") \
    > "$tmp/comment" 2>"$tmp/err"; rc=$?
  case "$rc" in
    0) ;;
    3) park "$n" acceptance-blocked "a case cannot be made to fail for its reason" "$tmp/err"; return ;;
    *) once_more "$n" acceptance-failed "its tests could not be recorded: $(last_error)"; return ;;
  esac
  manifest_of < "$tmp/comment" > "$tmp/manifest"
  missing="$(left_out "$n")" || { transient "$n" acceptance-failed "the issue could not be read: $(last_error)"; return; }
  if [ -n "$missing" ]; then
    : > "$tmp/err"; once_more "$n" acceptance-failed "its case table leaves out $missing"; return
  fi
  if [ "$TASK" != recheck ]; then
    rerun "$n" || return
    if jq -e 'any(.cases[]; .mode == "fail-first" or .mode == "review") | not' "$tmp/manifest" >/dev/null \
      && [ "$(git -C "$WT" rev-list --count "origin/$base..HEAD")" = 0 ]; then
      : > "$tmp/err"; once_more "$n" acceptance-failed "it committed no test"; return
    fi
  fi
  post "$n" "## Acceptance tests" "$tmp/comment" \
    || { transient "$n" acceptance-failed "the manifest could not be posted: $(last_error)"; return; }
  if [ "$TASK" = recheck ]; then
    accepted "$n" execute '.back=((.exec // {role:"executor", task:"implement", attempt:1, reason:"default", report:""}) + {lost:true})'
  else
    accepted "$n" accepted .
  fi
}
# rerun <issue>: the test files of the cases, each run alone. One with a fail-first case must
# fail, one with regression cases only must pass. What ran is kept for the next call.
rerun() {
  local n="$1" cmd="${PIPELINE_NEXT_ACCEPTANCE_CMD:-${PIPELINE_TEST_CMD:-}}" head want file quoted run got rc
  head="$(git -C "$WT" rev-parse HEAD)"
  [[ "$cmd" == *[![:space:]]* ]] || { park "$n" acceptance-failed "no command runs a test file: neither PIPELINE_NEXT_ACCEPTANCE_CMD nor PIPELINE_TEST_CMD is set"; return 1; }
  [ "$(i_get "$n" .ran.head)" = "$head" ] || i_put "$n" '.ran={head:$h}' --arg h "$head"
  while IFS=$'\t' read -r want file; do
    got="$(jq -r --arg f "$file" '.ran.files[$f] // empty' "$STATE/issue-$n.json")"
    if [ -z "$got" ]; then
      slow || return 1
      quoted="$file"; [[ "$quoted" != -* ]] || quoted="./$quoted"; quoted="$(printf '%q' "$quoted")"
      # As next-check.sh does it: the name is quoted already.
      if [[ "$cmd" == *"{files}"* ]]; then
        run="${cmd//[\"\']\{files\}[\"\']/\{files\}}"; run="${run//\{files\}/"$quoted"}"
      else run="$cmd $quoted"; fi
      (cd "$WT" && timeout -k 5 "$LIMIT" bash -c "$run") > "$tmp/err" 2>&1 </dev/null 9>&-; rc=$?
      case "$rc" in 0) got=green ;; 124|126|127|137) got="not run (exit $rc)" ;; *) got=red ;; esac
      i_put "$n" '.ran.files[$f]=$g' --arg f "$file" --arg g "$got"
    fi
    [ "$got" = "$want" ] || { once_more "$n" acceptance-failed "$file should be $want before the change and is $got"; return 1; }
  done < <(jq -r '[.cases[] | select(.mode == "fail-first" or .mode == "regression")] | group_by(.path)[]
    | [(if any(.[]; .mode == "fail-first") then "red" else "green" end), .[0].path] | @tsv' "$tmp/manifest")
}

# --- Execute -------------------------------------------------------------------------------------
# open_tests_pr <issue>: every case passes already, so the tests are the whole change.
open_tests_pr() {
  local n="$1" have title
  git -C "$WT" push -q origin "HEAD:refs/heads/$BR" 2>"$tmp/err" 9>&- \
    && have="$(gh pr list --repo "$repo" --head "$BR" --json number --jq '.[0].number // empty' 2>"$tmp/err" </dev/null)" || return 1
  [ -z "$have" ] || return 0
  title="$(title_of "$n" | sed -E 's/^[a-z]+(\([^)]*\))?!?: *//')"
  cat > "$tmp/body" <<TEXT
Closes #$n

## Summary
Every acceptance case of the issue passes on the base already, so this adds their tests and changes nothing else.

**Assumptions:**
- none

## Pre-existing failures
- none
TEXT
  gh pr create --repo "$repo" --base "$base" --head "$BR" --title "test: ${title:-the acceptance cases of #$n}" \
    --body-file "$tmp/body" >/dev/null 2>"$tmp/err" </dev/null
}
# idle_fix <issue>: the executor that is back had a fix to make, was lost or left no record, and
# the branch is as it was. Its commit from before would pass for the fix.
idle_fix() {
  [ "$TASK" != implement ] || [ "$ROLE" = executor_retry ] || return 1
  [ "$LOST" = true ] || [ -z "$(i_get "$1" .last_agent)" ] || return 1
  [ "$(i_get "$1" .exec.head)" = "$(git -C "$WT" rev-parse HEAD)" ]
}
# titled <issue>: its pull request has a conventional title, or the executor goes out once more.
# The merge loop only remarks on the title, and the merge commit takes it.
titled() {
  local title
  find_pr "$1" && title="$(gh pr view "$PR" --repo "$repo" --json title --jq .title 2>"$tmp/err" </dev/null)" \
    || { transient "$1" executor-incomplete "the pull request's title could not be read: $(last_error)"; return 1; }
  ! sib check-conventional-title.sh "$title" || return 0
  printf '%s\n' "The title of pull request #$PR is not a conventional commit title: ${title:0:200}" \
    "Everything else is done. Correct the title, for example: gh pr edit $PR --title 'fix(export): quote every field'" > "$tmp/err"
  # A fresh executor's report is about the failure before it. A lost job goes out again with its own.
  [ "$LOST" = true ] || REPORT=""
  once_more "$1" executor-incomplete title
  # The title is no commit, so idle_fix must not take the next executor's work for none.
  i_put "$1" 'if .want then .exec.head="" else . end'
  return 1
}
stage_execute() {
  local n="$1" line reason log=""
  load "$n"
  if [ -z "$ROLE" ]; then
    if [ "$(i_get "$n" .tests_only)" != true ]; then job "$n" executor implement 1 default "" .begun=true; return; fi
    open_tests_pr "$n" || { transient "$n" executor-incomplete "the pull request could not be opened: $(last_error)"; return; }
    i_put "$n" '.begun=true | .back={role:"executor", task:"implement", attempt:1, reason:"default", report:""}'
    load "$n"
  fi
  if idle_fix "$n"; then : > "$tmp/err"; once_more "$n" executor-incomplete "it changed nothing"; return; fi
  slow || return
  line="$(PIPELINE_NEXT_CHECK_TIMEOUT_SECS="$(limit "${PIPELINE_NEXT_CHECK_TIMEOUT_SECS:-600}")" sib next-verify-executor.sh "$n" 2>"$tmp/err")"
  reason="${line#* reason=}"
  [[ "$reason" != *" log="* ]] || log="${reason#* log=}"
  reason="${reason%% *}"
  case "$line" in
    "EXEC=green "*) ! titled "$n" || to_stage "$n" preflight ;;
    "EXEC=red "*)
      if [ "$LOST" = true ]; then once_more "$n" check-red "$reason"
      elif [ "$TASK" = ci-fix ]; then FAILED=""; ci_fix "$n" "the check is red after a CI fix ($reason)" "$log"
      else fresh_executor "$n" check-red "the check is red ($reason)" "$log"; fi ;;
    "EXEC=incomplete "*)
      case "$reason" in
        no-pr|uncommitted|not-pushed|wrong-base|not-closing) once_more "$n" executor-incomplete "$reason" ;;
        lock-recheck) recheck "$n" ;;
        gh-error|git-error|lock-error|check-error|interrupted) transient "$n" executor-incomplete "the work could not be verified: $reason" ;;
        *) park "$n" executor-incomplete "the work could not be verified: $reason" "$tmp/err" ;;
      esac ;;
    *) transient "$n" executor-incomplete "next-verify-executor.sh gave no answer: $(last_error)" ;;
  esac
}
limit() { # <seconds> [<at most>]
  if [[ "$1" =~ ^[1-9][0-9]{0,2}$ ]] && [ "$1" -lt "${2:-$LIMIT}" ]; then echo "$1"; else echo "${2:-$LIMIT}"; fi
}

# --- Preflight ------------------------------------------------------------------------------------
# find_pr <issue>: its open pull request, into PR.
find_pr() {
  fullsend_resolve_pr "$1" 2>"$tmp/err"
  PR="$PR_NUM"
  [[ "$PR" =~ ^[0-9]+$ ]] || { [ -s "$tmp/err" ] || echo "no open pull request found" > "$tmp/err"; return 1; }
  [ "$(i_get "$1" .pr)" = "$PR" ] || i_put "$1" '.pr=$p' --argjson p "$PR"
}
# read_ci <PR>: CI is failed, pending, green, none, odd (a check that will never be green) or
# unread, for the worktree's commit; FAILED has one object for each failed check. Of two entries
# with one name the last counts, as in the gate and the preflight: the other is a run before it.
read_ci() {
  local view
  CI=unread FAILED=""
  view="$(gh pr view "$1" --repo "$repo" --json headRefOid,statusCheckRollup 2>"$tmp/err" </dev/null)" || return
  [ "$(jq -r .headRefOid <<<"$view")" = "$(git -C "$WT" rev-parse HEAD)" ] || { echo "its head is not the worktree's commit" > "$tmp/err"; return; }
  view="$(jq '.statusCheckRollup |= (group_by(.name // .context) | map(last))' <<<"$view")"
  FAILED="$(jq -c '.statusCheckRollup[] | {name: (.name // .context), url: (.detailsUrl // .targetUrl // ""), state: (.conclusion // .state // "")}
    | select(.state | IN("FAILURE", "ERROR", "CANCELLED", "TIMED_OUT", "ACTION_REQUIRED", "STARTUP_FAILURE"))' <<<"$view")"
  CI="$(jq -r --arg failed "$FAILED" '[.statusCheckRollup[] | if (.status // "COMPLETED") != "COMPLETED" then "PENDING" else .conclusion // .state // "" end]
    | if $failed != "" then "failed" elif length == 0 then "none" elif any(. == "PENDING" or . == "EXPECTED") then "pending"
      elif all(. == "SUCCESS") then "green" else "odd" end' <<<"$view")"
}
stage_preflight() {
  local n="$1" line token
  load "$n"
  slow || return
  find_pr "$n" || { transient "$n" gate-no-pr "$(last_error)"; return; }
  line="$(sib pr-eval-preflight.sh "$n" --pr "$PR" --worktree "$WT" 2>"$tmp/err" | tail -n 1)"
  token="${line#* REASON=}"; token="${token%% *}"
  case "$line" in
    "PREFLIGHT=ok "*) ;;
    "PREFLIGHT=block REASON=ci-red "*)
      read_ci "$PR"
      if [ "$CI" = failed ]; then ci_fix "$n" "CI is red on the pull request"
      elif [ "$CI" = unread ]; then transient "$n" gate-ci "the checks could not be read: $(last_error)" "$LAG"
      else transient "$n" gate-ci "the checks could not be settled: $CI"; fi
      return ;;
    *) transient "$n" "gate-${token:-preflight}" "the preflight says ${token:-nothing}: $(last_error)"; return ;;
  esac
  line="$(cd "$WT" && sib next-lock.sh verify "$n" 2>"$tmp/err")"
  case "$line" in
    LOCK=ok\ *) to_stage "$n" evaluate ;;
    LOCK=mismatch\ *) park "$n" lock-mismatch "changed since they were locked: ${line##* files=}" "$tmp/err" ;;
    LOCK=recheck\ *) recheck "$n" ;;
    *) transient "$n" gate-lock-error "the lock could not be verified: $(last_error)" ;;
  esac
}

# --- Evaluate -----------------------------------------------------------------------------------------
# approved <PR>: whether its last verdict approves the worktree's commit. The gate reads it again.
# OPEN is the number of open points in it, nothing where there are none. The evaluator's own report
# stands below the marker and may hold the same words.
approved() {
  local verdict
  verdict="$(gh pr view "$1" --repo "$repo" --json comments 2>/dev/null </dev/null \
    | jq -r ".comments |= map(select(.authorAssociation | IN(\"OWNER\", \"MEMBER\", \"COLLABORATOR\"))) | $_AMG_EVAL_JQ // empty")"
  OPEN="$(sed -n '/^<!-- pipeline-next: /q; s/^\*\*Open points:\*\* \([1-9][0-9]*\).*/\1/p' <<<"$verdict")"
  [[ "$verdict" == *"<!-- pipeline-next: "*" head=$(git -C "$WT" rev-parse HEAD) verdict=Approved "* ]]
}
# keep_open <issue> <n or "">: the number of open points of its last evaluation, for the summary.
keep_open() { i_put "$1" 'if $o == "" then del(.open_points) else .open_points=$o end' --arg o "$2"; }
stage_evaluate() {
  local n="$1" line token report
  load "$n"
  slow || return
  if [ -z "$ROLE" ]; then
    find_pr "$n" || { transient "$n" gate-no-pr "$(last_error)"; return; }
    if approved "$PR"; then keep_open "$n" "$OPEN"; to_stage "$n" merge; else send_eval "$n" 1 default; fi
    return
  fi
  report="$WT/.claude/scratch/issue-$n/pr-eval-report.md"
  [ -s "$report" ] || { : > "$tmp/err"; once_more "$n" eval-missing "there is no report"; return; }
  line="$(PIPELINE_NEXT_CHECK_TIMEOUT_SECS="$(limit "${PIPELINE_NEXT_CHECK_TIMEOUT_SECS:-600}")" sib next-post-eval.sh "$n" "$report" 2>"$tmp/err")"
  token="${line#* reason=}"
  case "$line" in
    EVAL=approved\ *|EVAL=flagged\ *) keep_open "$n" "$(sed -n 's/.* open=\([0-9]*\) reason=.*/\1/p' <<<"$line")" ;;
  esac
  case "${line%% *} $token" in
    "EVAL=approved "*) to_stage "$n" merge ;;
    "EVAL=flagged lock-mismatch") park "$n" lock-mismatch "a locked file has changed" "$report" ;;
    "EVAL=flagged lock-error")
      if used "$n" lock_error 1; then park "$n" gate-lock-error "the lock could not be verified, twice" "$report"
      else send_eval "$n" 1 default .count.lock_error=1; fi ;;
    "EVAL=flagged "*) flagged "$n" "$token" ;;
    "EVAL=error lock-recheck") recheck "$n" ;;
    "EVAL=error not-pushed")
      if pushed; then transient "$n" eval-missing "GitHub does not show the last push yet" "$LAG"
      else once_more "$n" eval-missing "$token: $(last_error)"; fi ;;
    "EVAL=error "report-*|"EVAL=error "worktree-dirty|"EVAL=error "check-red|"EVAL=error "fix-check-failed)
      once_more "$n" eval-missing "$token: $(last_error)" ;;
    "EVAL=error "config-error|"EVAL=error "no-pr|"EVAL=error "pr-ambiguous) park "$n" eval-missing "$token" "$tmp/err" ;;
    *) transient "$n" eval-missing "the verdict could not be posted: $(last_error)" ;;
  esac
}
flagged() { # <issue> <token>
  fresh_executor "$1" eval-flagged "the evaluation flagged it: $2" "$WT/.claude/scratch/issue-$1/pr-eval-report.md"
}

# --- Merge ------------------------------------------------------------------------------------------------
# merge_wave <issue>...: one round of the merge loop. It keeps the lock: a loop that outlives
# a killed call must not meet a second one.
merge_wave() {
  local n line log wall wait
  slow || return
  wall="$(limit "${PIPELINE_MERGE_LOOP_WALL_SECS:-540}" "$MERGE_LIMIT")"
  # The loop puts a pull request off when a whole wait for CI does not fit into its limit any
  # more. A longer wait would never fit, so it gets three quarters of the limit at most.
  wait="$(limit "${PIPELINE_MERGE_LOOP_CI_WAIT_SECS:-300}" $(((wall * 3 + 3) / 4)))"
  PIPELINE_MERGE_LOOP_WALL_SECS="$wall" PIPELINE_MERGE_LOOP_CI_WAIT_SECS="$wait" \
    bash "$SELF_DIR/fullsend-merge-loop.sh" "$@" > "$tmp/loop" 2>"$tmp/loop-err" </dev/null
  grep -E '^(ORDER|MERGE|BLOCK|LOOP): ' "$tmp/loop"
  log="$(sed -n 's/^LOOP: log=//p' "$tmp/loop" | tail -n 1)"
  for n in "$@"; do
    load "$n"
    tail -n 40 "$tmp/loop-err" > "$tmp/err"
    line="$(grep "^LOOP: issue=#$n " "$tmp/loop" | tail -n 1)"
    PR="$(i_get "$n" .pr)"
    merge_outcome "$n" "${line#* outcome=}" "${log:-/dev/null}"
  done
}
merge_outcome() { # <issue> <outcome> <the loop's log>
  local n="$1" token="${2%% *}"
  case "$token" in
    merged|already-merged) merged "$n" ;;
    needs-fix)
      if used "$n" rebase_fix "${PIPELINE_REBASE_FIX_MAX:-3}"; then park "$n" rebase-conflict "$2" "$tmp/err"
      else job "$n" executor rebase-fix 1 default "" '.count.rebase_fix += 1'; fi ;;
    block-mergeable)
      if grep -q "^REBASE: pr=#$PR repeat=" "$3"; then park "$n" rebase-conflict "the rebase fixes did not settle the conflict" "$tmp/err"
      else park "$n" gate-mergeable "GitHub does not call the pull request mergeable" "$tmp/err"; fi ;;
    block-ci|block-browser-ci)
      read_ci "$PR"
      [ "$CI" = unread ] || tail -n 40 "$tmp/loop-err" > "$tmp/err"
      case "$CI $token" in
        "failed "*) ci_fix "$n" "CI is red at the merge" ;;
        "pending "*) pending "$n" ;;
        "unread "*) transient "$n" "gate-${token#block-}" "the checks could not be read: $(last_error)" "$LAG" ;;
        # Not about CI: GitHub did not show the gate the comments, the checks or the new head.
        "green block-ci") transient "$n" gate-ci "the checks are green, but the gate could not read the pull request: $(grep -F 'block-ci: ' "$tmp/err" | tail -n 1 | head -c 300)" "$LAG" ;;
        *) transient "$n" "gate-${token#block-}" "the checks are not green, and none has failed or runs: $CI" ;;
      esac ;;
    deferred) pending "$n" ;;
    block-no-ci) park "$n" no-ci "the pull request's head has no check" "$tmp/err" ;;
    block-lock-mismatch) park "$n" lock-mismatch "a locked file changed since it was locked" "$tmp/err" ;;
    block-lock-recheck) recheck "$n" ;;
    block-lock-error) transient "$n" gate-lock-error "the gate could not verify the lock" 2 ;;
    no-verdict)
      if used "$n" no_verdict 1; then park "$n" gate-no-verdict "the gate finds no verdict after a second evaluation" "$tmp/err"
      else send_eval "$n" 1 default .count.no_verdict=1; fi ;;
    block-verdict) flagged "$n" "the gate read a Flagged verdict" ;;
    block-no-pr)
      fullsend_resolve_merged_pr "$n" 2>/dev/null
      if [ -n "$PR_NUM" ]; then merged "$n"; else park "$n" gate-no-pr "there is no open pull request" "$tmp/err"; fi ;;
    *) park "$n" "gate-$(sed 's/[^A-Za-z0-9_-]//g' <<<"${token#block-}" | grep . || echo no-answer)" "the merge loop answered: ${2:-nothing}" "$tmp/err" ;;
  esac
}
merged() { # <issue>
  local pr; pr="$(i_get "$1" .pr)"
  sib cleanup-worktree.sh "$1" > "$tmp/err" 2>&1 || note "#$1: its worktree is still there: $(last_error)"
  settle "$1" merged none "$([ -z "$pr" ] || url pull "$pr")"
  to_stage "$1" merged
}
# pending <issue>: CI, or GitHub's merge state, is not settled. The copied loop has no end for it.
pending() {
  local head now; head="$(git -C "$WT" rev-parse HEAD)"; now="$(date +%s)"
  [ "$(i_get "$1" .pending.head)" = "$head" ] || i_put "$1" '.pending={head:$h, since:$t}' --arg h "$head" --argjson t "$now"
  if [ $((now - $(i_get "$1" .pending.since))) -ge "$PENDING_MAX" ]; then
    park "$1" gate-ci-pending "the merge was not settled $((PENDING_MAX / 3600)) hours after the first try" "$tmp/err"
  else LATER=1 RETRY=1; fi
}

# --- The waves -----------------------------------------------------------------------------------------------
declare -A OUT=()
busy() { [ -n "${OUT[$1]:-}" ] || [ -n "$(i_get "$1" .want)" ]; }
# open_issues [<wave>]: those that are not settled, in the order of the waves.
open_issues() {
  jq -r --argjson w "${1:--1}" '.issues as $i | .waves | if $w < 0 then .[] else .[$w] end
    | .issues[] | select($i["\(.)"].state == "open")' "$RUN"
}
step_issue() { # <issue>
  local n="$1" line stage
  [ -z "${FAILED_NOW[$n]:-}" ] || return
  if [ "$(i_get "$n" .supersede)" = true ]; then
    line="$(sib next-post-eval.sh "$n" --supersede 2>"$tmp/err")"
    case "$line" in
      EVAL=superseded\ *|EVAL=none\ *|*" reason=no-pr") i_put "$n" 'del(.supersede)' ;;
      *) transient "$n" gate-supersede "the old verdict could not be withdrawn: $(last_error)" ;;
    esac
    return
  fi
  ! busy "$n" || return
  stage="$(i_get "$n" .stage)"
  case "${stage:-unknown}" in
    accepted|merge) ;; # the whole wave goes on from here
    parked|merged) settle "$n" "$stage" "$(i_get "$n" '.token // "none"')" "$(url issues "$n")"; MOVED=1 ;;
    unknown|acceptance|execute|preflight|evaluate|parking) "stage_${stage:-unknown}" "$n" ;;
    *) die "$STATE/issue-$n.json has the unknown stage $stage" ;;
  esac
}
# after_acceptance <wave> <issue>...: once the wave has its tests, an issue whose tests touch a
# file of an issue before it goes to a wave of its own, and its acceptance stage runs again.
after_acceptance() {
  local w="$1" n stage begun=() ready=() list moves="" n_moved again=() once=(); shift
  for n in "$@"; do
    stage="$(i_get "$n" .stage)"
    case "$stage" in
      accepted) ready+=("$n") ;;
      ''|acceptance|parking) return ;;
      *) begun+=("$n") ;;
    esac
  done
  [ "${#ready[@]}" -gt 0 ] || return
  if [ $((${#begun[@]} + ${#ready[@]})) -gt 1 ] && [ "$(r_get ".waves[$w].checked // false")" != true ]; then
    if ! list="$(sib next-waves.sh recheck "${begun[@]}" "${ready[@]}" 2>"$tmp/err")"; then
      note "the tests of the wave could not be compared: $(last_error)"
      r_put ".waves[$w].tries += 1"
      if [ "$(r_get ".waves[$w].tries")" -lt "$TRIES" ]; then LATER=1 RETRY=1; return; fi
      r_put '.notes += ["the tests of wave \($w + 1) could not be compared, so two of its issues may touch one file"]' --argjson w "$w"
    fi
    moves="$(grep '^MOVE: ' <<<"$list")"
  fi
  for n in "${ready[@]}"; do
    n_moved="$(grep "^MOVE: issue=#$n " <<<"$moves")" || continue
    echo "$n_moved"
    if [ "$(r_get ".moved[\"$n\"] // 0")" = 0 ]; then once+=("$n"); else again+=("$n"); fi
  done
  # The waves and the list of who starts over are one write; begin_again can then be repeated.
  r_put '($once + $again) as $m | .waves[$w].checked=true
    | .waves[$w].issues -= $m
    | .waves = .waves[:$w + 1] + (if $once == [] then [] else [{issues: $once}] end) + [$again[] | {issues: [.]}] + .waves[$w + 1:]
    | .redo = $m | reduce $m[] as $n (.; .moved["\($n)"] += 1)' \
    --argjson w "$w" --argjson once "$(json_list "${once[@]}")" --argjson again "$(json_list "${again[@]}")"
  begin_again
  for n in "${ready[@]}"; do
    [[ " ${once[*]} ${again[*]} " == *" $n "* ]] || to_stage "$n" execute
  done
  MOVED=1
}
json_list() { jq -cn '$ARGS.positional | map(tonumber)' --args "$@"; }
begin_again() {
  local n
  for n in $(r_get '.redo[]?'); do
    drop_tree "$n"
    rm -f -- "$STATE/issue-$n.json"
  done
  r_put 'del(.redo)'
}
# advance: all script work that is due. Stops where an agent, CI or the usage gate is waited for.
advance() {
  local w n open ready
  while w="$(r_get .wave)"; [ "$w" -lt "$(r_get '.waves | length')" ]; do
    mapfile -t open < <(open_issues "$w")
    if [ "${#open[@]}" -eq 0 ]; then r_put '.wave += 1'; continue; fi
    if [ "$(r_get ".waves[$w].begun // false")" != true ]; then
      usage_gate; [ "$GATE" = proceed ] || return
      git fetch -q origin 2>"$tmp/err" 9>&- || die "origin could not be fetched: $(last_error)"
      r_put ".waves[$w].begun=true"
    fi
    MOVED=0 ready=()
    for n in "${open[@]}"; do step_issue "$n"; done
    if [ "$MOVED" = 0 ]; then after_acceptance "$w" "${open[@]}"; fi
    if [ "$MOVED" = 0 ]; then
      for n in "${open[@]}"; do [ "$(i_get "$n" .stage)" != merge ] || ready+=("$n"); done
      if [ "${#ready[@]}" -eq "${#open[@]}" ] && [ "$LATER" = 0 ]; then merge_wave "${ready[@]}"; fi
    fi
    [ "$MOVED" = 1 ] || return
  done
}

# --- The usage gate --------------------------------------------------------------------------------------------
# usage_gate: GATE is proceed, pause or halt, read once in a call. Only a clear no stops a run.
GATE="" RESUME_AT=""
usage_gate() {
  local line
  [ -z "$GATE" ] || return 0
  line="$(sib usage-gate.sh 2>&1 | grep '^usage-gate: decision=' | tail -n 1)"
  RESUME_AT="${line##* resume_at=}"
  case "$line" in *decision=pause-5h*) GATE=pause ;; *decision=halt-7d*) GATE=halt ;; *) GATE=proceed ;; esac
  [ "$GATE" = proceed ] || echo "$line"
}
# stop_for_usage: no agent is out and none may start.
stop_for_usage() {
  local cron="$STATE/cron-$session.txt" command="/pipeline-next:run --resume" direct block
  [ "$GATE" = pause ] || finish halted
  [[ "$RESUME_AT" == [0-9]* ]] || RESUME_AT="$(date -u -d '+1 hour' +%Y-%m-%dT%H:%M:%SZ)"
  block="$(sib arm-usage-resume-cron.sh --resume-command "$command" --resume-at "$RESUME_AT" 2>"$tmp/err")" \
    || die "the cron block could not be written: $(last_error)"
  direct="(From a cron, run it as: bash \"$SELF_DIR/next-step.sh\" --session $session --resume, in the foreground with the Bash timeout at 600000, and follow the lines it prints.)"
  # The cron's shell knows no plugin folder.
  # shellcheck disable=SC2016
  block="${block//'${CLAUDE_PLUGIN_ROOT}/scripts'/$SELF_DIR}"
  L="$direct" C="$command" awk '{ print; text = $0; sub(/^ */, "", text)
    if (text == ENVIRON["C"]) { print substr($0, 1, length($0) - length(text)) ENVIRON["L"] } }' <<<"$block" > "$cron" \
    && grep -qF "$direct" "$cron" && grep -qF "$SELF_DIR/usage-gate.sh" "$cron" || die "$cron could not be written"
  r_put '.status="paused"'
  echo "PAUSE resume_at=$RESUME_AT cron=$cron"
  exit 0
}

# --- Who is out, and who is back ----------------------------------------------------------------------------------
# collect: moves the agents that have returned from `out` to their issues. The stop hook writes
# a record for each when it stops the first time. After that it runs an executor's check and may
# send it on, so an executor is back when its check is not red, or red for the last time.
collect() {
  local entry n role since record ts back check
  while IFS= read -r entry; do
    { read -r n; read -r role; read -r since; } < <(jq -r '.issue, .role, .since' <<<"$entry")
    if [ "$(jq .printed <<<"$entry")" = false ]; then # its line was not shown, so it was not started
      i_put "$n" ".want=(\$e | $JOB)" --argjson e "$entry"; came_back "$n"; continue
    fi
    record="$(tail -c "+$((since + 1))" "$RECORDS" 2>/dev/null | jq -cR --argjson e "$entry" --arg s "$session" 'fromjson?
      | select(.session == $s and .role == $e.role and .issue == $e.issue and .attempt == $e.attempt and .task == $e.task)' | tail -n 1)"
    back="$idle"
    if [ -n "$record" ] && [ "$back" = 0 ]; then
      if [[ "$role" != executor* ]]; then back=1
      else
        ts="$(jq -r .ts <<<"$record")"
        check="$(jq -r --arg ts "$ts" --argjson cap "$(retry_max)" 'if .ts < $ts then "old"
          elif .check != "red" or (.tries // 0) >= $cap then "over" else "red" end' "$STATE/check-$n.json" 2>/dev/null)"
        [ "$check" != over ] || back=1
      fi
    fi
    if [ "$back" = 0 ]; then OUT[$n]=1; continue; fi
    i_put "$n" ".back=(\$e | $JOB) | .last_agent=\$a" --argjson e "$entry" --arg a "$(jq -r '.agent_id // ""' <<<"${record:-null}")"
    came_back "$n"
  done < <(jq -c '.out[]' "$RUN")
}
came_back() { r_put '.out |= map(select(.issue != $n))' --argjson n "$1"; }
JOB='{role, task, attempt, reason, report}'
retry_max() { if [[ "${PIPELINE_NEXT_CHECK_RETRY_MAX:-}" =~ ^0*[1-9][0-9]*$ ]]; then echo "$((10#$PIPELINE_NEXT_CHECK_RETRY_MAX))"; else echo 3; fi; }

role_of() { # <ROLE> <issue> <reason>: MODEL, EFFORT and WHY
  local line fallback=()
  [ "$3" != fallback ] || fallback=("PIPELINE_NEXT_${1}_MODEL=${PIPELINE_NEXT_KEYWORD_FALLBACK_MODEL:-opus}"
    "PIPELINE_NEXT_${1}_EFFORT=${PIPELINE_NEXT_KEYWORD_FALLBACK_EFFORT:-xhigh}")
  line="$(env "${fallback[@]}" bash "$SELF_DIR/next-resolve-role.sh" "$1" ${2:+"$2"} 2>"$tmp/err" </dev/null 9>&-)" \
    || die "no model for $1: $(last_error)"
  [[ "$line" =~ MODEL=([a-z]+)\ EFFORT=([a-z]+)\ REASON=([a-z-]+) ]] || die "no model for $1: $line"
  MODEL="${BASH_REMATCH[1]}" EFFORT="${BASH_REMATCH[2]}" WHY="${BASH_REMATCH[3]}"
  [ "$3" != fallback ] || WHY=fallback
}
# dispatch <issue>...: each issue's `want` becomes an entry of `out` with its line. The lines are
# printed last, so a call killed before that prints them the next time.
dispatch() {
  local n want role task attempt reason report agent line search since
  role_of SEARCH "" ""; search="search_model=$MODEL search_effort=$EFFORT"
  for n in "$@"; do
    load "$n"
    want="$(jq -c .want "$STATE/issue-$n.json")"
    { read -r role; read -r task; read -r attempt; read -r reason; read -r report; } < <(jq -r '.role, .task, .attempt, .reason, .report' <<<"$want")
    role_of "${role^^}" "$n" "$reason"
    agent="$(python3 "$HOOKS/next-run-guard.py" --agent-type "$role")" || die "no agent for the role $role"
    line="DISPATCH agent=$agent PN-DISPATCH v=1 role=$role issue=$n attempt=$attempt task=$task worktree=$WT branch=$BR base=$base model=$MODEL effort=$EFFORT reason=$WHY $search${report:+ report=$report}"
    since="$(stat -c %s "$RECORDS" 2>/dev/null || echo 0)"
    r_put '.out += [$want + {issue: $n, line: $line, since: $since, printed: false}]' \
      --argjson want "$want" --argjson n "$n" --arg line "$line" --argjson since "$since"
    i_put "$n" 'del(.want)'
  done
  snapshot
  r_get '.out[] | select(.printed | not) | .line'
  r_put '.out |= map(.printed=true)'
}

# --- Writes into the main checkout ---------------------------------------------------------------------------------
# What changes there while agents are out is listed, never repaired. The run's own folders and
# the logs, which the hooks write, are left out, but for the state of each issue that is out
# with an agent: this script alone writes it, and not while the agent is out.
main_state() {
  local n own=.claude/scratch/pipeline-next
  git -c core.quotePath=false status --porcelain --untracked-files=all | grep -vE '^.. "?\.claude/(scratch/pipeline-next|worktrees|logs)/'
  echo "   pipeline.config $(cksum < "$cfg")"
  for n in $(r_get '.out[].issue'); do
    [ ! -e "$STATE/issue-$n.json" ] || echo "   $own/issue-$n.json $(cksum < "$STATE/issue-$n.json")"
  done
}
snapshot() { r_put '.snapshot={state:$s, issues:[.out[].issue]}' --arg s "$(main_state)"; }
leak_check() {
  local paths
  [ "$(r_get '.snapshot != null')" = true ] || return 0
  paths="$(comm -3 <(r_get .snapshot.state | sort -u) <(main_state | sort -u) | sed -E 's/^\t//; s/^...//; s#^(pipeline\.config|\.claude/scratch/pipeline-next/issue-[0-9]+\.json) [0-9 ]+$#\1#' \
    | sort -u | sed 's/%/%25/g; s/ /%20/g; s/,/%2C/g' | paste -sd, -)"
  r_put '(if $p == "" then . else .leaks += [{issues: .snapshot.issues, paths: $p}] end) | del(.snapshot)' --arg p "$paths"
}

# --- The end of a run -------------------------------------------------------------------------------------------------
# finish <done|halted>: the summary has every issue the run ever saw.
finish() {
  {
    printf '# Run %s: %s\n' "$session" "$1"
    jq -r '.issues as $all | ([.waves[].issues[]] + ($all | keys | map(tonumber)) | reduce .[] as $n ([]; if index([$n]) then . else . + [$n] end)) as $order
      | (["merged", "Merged"], ["parked", "Parked"], ["skipped", "Skipped"], ["held", "Held back"], ["refused", "Refused"], ["open", "Still open"]) as [$state, $title]
      | [$order[] | select($all["\(.)"].state == $state)] | select(length > 0)
      | "\n## \($title)\n", (.[] | $all["\(.)"] as $i | "- #\(.)" + (if $i.reason == "none" then "" else ": \($i.reason)" end) + (if $i.link == "" then "" else " \($i.link)" end)
          + (if $i.open then " (open points: \($i.open))" else "" end))' "$RUN"
    [ "$(r_get '.issues | length')" -gt 0 ] || printf '\nNo issue was ready.\n'
    r_get '(.notes // [])[] | "\nNOTE: \(.)"'
    [ "$(r_get '.leaks | length')" = 0 ] || printf '\n## Written into the main checkout while agents were out\n\nNothing was repaired. A change of your own looks the same.\n\n'
    r_get '(.leaks // [])[] | "LEAK: issues=\(.issues | join(",")) paths=\(.paths)"'
    printf '\n## Dispatches\n\n'
    sib next-run-summary.sh "$session" 2>&1
    # By name: --resume would take every issue that is ready.
    [ "$1" != halted ] || printf '\nThe weekly usage limit stopped the run. Go on with: /pipeline-next:run %s%s\n' \
      "$(open_issues | paste -sd' ')" "$(r_get 'if .campaign then " --campaign" else "" end')"
  } > "$SUMMARY.$$" && mv -f "$SUMMARY.$$" "$SUMMARY" || die "cannot write $SUMMARY"
  r_put '.status=$s' --arg s "$1"
  echo "DONE summary=$SUMMARY"
  exit 0
}

# --- Starting ---------------------------------------------------------------------------------------------------------------
live='(.status | IN("running", "paused", "stalled"))'
orchestrator_line() {
  local model="" want="" line="" files
  files="$(ls "$HOME"/.claude/projects/*/"$session.jsonl" 2>/dev/null | head -n 1)"
  [ -z "$files" ] || model="$(tail -n 400 "$files" | jq -Rr 'fromjson? | select(.type == "assistant") | .message.model // empty | select(startswith("<") | not)' | tail -n 1)"
  line="$(sib next-resolve-role.sh ORCHESTRATOR 2>/dev/null)"
  [[ "$line" =~ MODEL=([a-z]+)\ EFFORT=([a-z]+) ]] && [ -n "$model" ] && [ -n "${CLAUDE_EFFORT:-}" ] || return 0
  want="${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"
  if [[ "-$model-" == *"-${BASH_REMATCH[1]}-"* ]] && [ "$CLAUDE_EFFORT" = "${BASH_REMATCH[2]}" ]; then return 0; fi
  echo "MISMATCH orchestrator expected=$want actual=$model/$CLAUDE_EFFORT"
}
# leftover <issue>: an issue that starts new must not take up a branch from before. One without
# work goes; for one with work, LEFT names it and nothing is changed.
leftover() {
  local n="$1" path name sha
  LEFT=""
  for path in "$trees/$PIPELINE_WORKTREE_PREFIX-$n-"*; do
    [ -d "$path" ] || continue
    [ -z "$(sib next-check.sh --uncommitted "$path" 2>&1)" ] || { LEFT="$path"; return 1; }
  done
  while read -r sha name; do
    [ "$(git rev-list --count "origin/$base..$sha" 2>/dev/null)" = 0 ] || { LEFT="${name#refs/heads/}"; return 1; }
  done < <(git for-each-ref --format='%(objectname) %(refname)' "refs/heads/feature/$n-*"; grep " refs/heads/feature/$n-" "$tmp/remote")
  drop_tree "$n"
}
start_run() {
  local out n state reason line others=() slate=() waves='[]' issues='{}' args=()
  if ! out="$(sib next-doctor.sh --only ci 2>&1)"; then echo "$out"; echo "REFUSED reason=no-ci"; exit 0; fi
  # Two sessions that start together must not both take an issue.
  exec 8>>"$STATE/start.lock"; flock -w 60 8 || die "another session is starting a run"
  [ "$resume" = 0 ] || args+=(--resume)
  out="$(sib next-intake.sh "${args[@]}" "${named[@]}" 8>&-)" || die "intake failed"
  echo "$out"
  mapfile -t others < <(jq -r --arg me "$session" "select(.session != \$me and $live) | .issues | to_entries[] | select(.value.state == \"open\") | .key" "$STATE"/run-*.json 2>/dev/null)
  git fetch -q origin 2>"$tmp/err" 8>&- 9>&- && git ls-remote origin 'refs/heads/feature/*' > "$tmp/ls" 2>"$tmp/err" \
    || die "origin could not be read: $(last_error)"
  tr '\t' ' ' < "$tmp/ls" > "$tmp/remote"
  while read -r n state reason; do
    line=""
    case "$state" in
      held|refused) ;;
      *)
        if [[ " ${others[*]} " == *" $n "* ]]; then state=held reason=in-other-run
        elif [ "$state" = resumed ]; then
          # The label says that it goes on, so an end in its file is out of date.
          case "$(i_get "$n" .stage)" in parked|merged) rm -f -- "$STATE/issue-$n.json" ;; esac
          state=open reason=none slate+=("$n")
        elif leftover "$n"; then
          rm -f -- "$STATE/issue-$n.json" "$STATE/check-$n.json"
          state=open reason=none slate+=("$n")
        else state=held reason=leftover-branch line="$LEFT"; echo "HELD: issue=#$n reason=leftover-branch branch=$LEFT"; fi ;;
    esac
    issues="$(jq -c --arg n "$n" --arg s "$state" --arg r "$reason" --arg l "$line" '.[$n]={state:$s, reason:$r, link:$l}' <<<"$issues")"
  done < <(sed -nE 's/^INTAKE: issue=#([0-9]+) state=([a-z]+) reason=(.*)$/\1 \2 \3/p' <<<"$out")
  if [ "${#slate[@]}" -gt 0 ]; then
    args=(); [ "$campaign" = false ] || args=(--campaign)
    out="$(sib next-waves.sh plan "${args[@]}" "${slate[@]}" 8>&-)" || die "the waves could not be planned"
    echo "$out"
    waves="$(sed -nE 's/^LEG=[0-9]+ WAVE=[0-9]+ ISSUES=([0-9,]+)$/{"issues":[\1]}/p' <<<"$out" | jq -sc .)"
    while read -r n reason; do
      issues="$(jq -c --arg n "$n" --arg r "$reason" '.[$n]={state:"skipped", reason:$r, link:""}' <<<"$issues")"
    done < <(sed -nE 's/^SKIP: issue=#([0-9]+) reason=(.*)$/\1 \2/p' <<<"$out")
    # Whatever the plan left out would be waited for by nobody.
    issues="$(jq -c --argjson w "$waves" '[$w[].issues[]] as $in
      | with_entries(if .value.state == "open" and (.key | tonumber | IN($in[]) | not) then .value |= (.state="skipped" | .reason="not-planned") else . end)' <<<"$issues")"
  fi
  rm -f -- "$RUN"
  r_put '{v:1, session:$s, status:"running", slate:$slate, campaign:$c, waves:$w, wave:0, issues:$i, out:[], leaks:[], notes:[]}' \
    --arg s "$session" --argjson slate "$(json_list "${slate[@]}")" --argjson c "$campaign" --argjson w "$waves" --argjson i "$issues"
  exec 8>&-
}
# take_over: the live runs of other sessions become this one's. This run's file is written first,
# with what is still to be settled: `lost`, the agents of those sessions, and `took`. An issue
# that is open in one of the runs is open; another may have it as held or as parked before.
take_over() {
  local files=() locks=() file fd n line
  exec 8>>"$STATE/start.lock"; flock -w 60 8 || die "another session is starting a run"
  for file in "$STATE"/run-*.json; do
    ! jq -e --arg me "$session" "select(.session != \$me and $live)" "$file" >/dev/null 2>&1 || files+=("$file")
  done
  [ "${#files[@]}" -gt 0 ] || { exec 8>&-; return 1; }
  for file in "${files[@]}"; do
    exec {fd}>>"${file%.json}.lock"; flock -w 5 "$fd" || die "$file is in use"
    locks+=("$fd")
  done
  jq -s 'sort_by(.updated) | {slate: [.[].slate[]] | unique, campaign: any(.[]; .campaign),
    issues: (map(.issues) + map(.issues | with_entries(select(.value.state == "open"))) | add),
    waves: [.[] | .issues as $i | .waves[.wave:][] | .issues |= map(select($i["\(.)"].state == "open"))],
    leaks: [.[].leaks[]?], notes: [.[].notes[]?], redo: [.[].redo[]?], moved: (map(.moved // {}) | add), lost: [.[].out[]], took: [.[].session]}' "${files[@]}" > "$tmp/take" \
    || die "the runs to take over could not be read"
  rm -f -- "$RUN"
  r_put '{v:1, session:$s, status:"running", wave:0, out:[]} + $t[0]' --arg s "$session" --slurpfile t "$tmp/take"
  settle_takeover
  for fd in "${locks[@]}"; do exec {fd}>&-; done
  exec 8>&-
  echo "TAKEOVER: sessions=$(r_get '.took | join(",")') issues=$(open_issues | paste -sd, -)"
  for n in "${named[@]}"; do
    [ "$(r_get ".issues[\"$n\"].state")" != open ] || continue
    line="#$n was named, but this run goes on with those of other sessions and does not take it up. After it: /pipeline-next:run $n"
    echo "NOTE: $line"; r_put '.notes += [$l]' --arg l "$line"
  done
}
# Their agents are not waited for; what they left is looked at all the same.
settle_takeover() {
  local entry n other
  while IFS= read -r entry; do
    n="$(jq -r .issue <<<"$entry")"
    i_put "$n" "if \$e.printed then .back=(\$e | $JOB + {lost:true}) | del(.want) else .want=(\$e | $JOB) end" --argjson e "$entry"
  done < <(jq -c '.lost[]?' "$RUN")
  for other in $(r_get '.took[]?'); do
    put "$STATE/run-$other.json" '.status="done" | .out=[] | .taken_by=$me | .updated=$now' --arg me "$session"
  done
  r_put 'del(.lost)'
}

# --- The call ------------------------------------------------------------------------------------------------------------------
# ended: this session's run is over and no other was asked for. Its summary once more.
ended() {
  local taker; taker="$(jq -r '.taken_by // empty' "$RUN" 2>/dev/null)"
  [ "${#named[@]}" -eq 0 ] && [ "$campaign" = false ] || note "the run of this session has ended; only --start begins another"
  if [ -n "$taker" ]; then
    printf '# Run %s\n\nSession %s has taken this run over.\n' "$session" "$taker" > "$SUMMARY"
  elif [ ! -f "$SUMMARY" ]; then
    [ -n "$status" ] || die "$RUN cannot be read"
    finish "$status"
  fi
  echo "DONE summary=$SUMMARY"; exit 0
}
# ask: what this call shall start, from its own arguments or from those kept in REQUEST.
ask() {
  if [ "$start" = 0 ] && jq -e .named "$REQUEST" >/dev/null 2>&1; then
    [ "${#named[@]}" -eq 0 ] && [ "$campaign" = false ] || note "the run asked for first is started; the issues and --campaign are ignored"
    { read -r resume; read -r campaign; read -ra named; } < <(jq -r '.resume, .campaign, (.named | join(" "))' "$REQUEST")
    return
  fi
  if [ "$start" = 0 ]; then
    [ ! -e "$RUN" ] && [ ! -e "$SUMMARY" ] || ended
    die "this session has no run, and only --start begins one"
  fi
  put "$REQUEST" '{named: $n, campaign: $c, resume: $r}' --argjson n "$(json_list "${named[@]}")" --argjson c "$campaign" --argjson r "$resume"
}

status="$(jq -r '.status // empty' "$RUN" 2>/dev/null)"
case "$status" in
  running|paused|stalled)
    [ "${#named[@]}" -eq 0 ] && [ "$campaign" = false ] || note "the run is under way; the issues and --campaign are ignored"
    # A call that fails must not look like progress: the Stop hook counts by .updated.
    [ "$status" = running ] || r_put '.status="running"'
    [ "$(r_get '.lost != null')" != true ] || settle_takeover ;;
  *)
    ask
    sib next-resolve-role.sh --table || die "a routing setting is not valid"
    orchestrator_line
    idle=0
    [ "$resume" = 1 ] && take_over || start_run ;;
esac
rm -f -- "$REQUEST"

leak_check
[ "$(r_get '.redo != null')" != true ] || begin_again
collect
advance

mapfile -t wanted < <(for n in $(open_issues); do [ -z "$(i_get "$n" .want)" ] || echo "$n"; done)
if [ "$LATER" = 1 ]; then
  if [ "${#OUT[@]}" -gt 0 ]; then snapshot; else r_put .; fi
  [ "$RETRY" = 0 ] || sleep "${PIPELINE_MERGEABILITY_POLL_SECS:-5}"
  echo "WAIT reason=ci"; exit 0
fi
if [ "${#wanted[@]}" -gt 0 ]; then
  usage_gate
  if [ "$GATE" = proceed ]; then dispatch "${wanted[@]}"; exit 0; fi
fi
if [ "${#OUT[@]}" -gt 0 ]; then snapshot; echo "WAIT reason=agents"; exit 0; fi
[ -n "$(open_issues)" ] || finish "done"
[ "${GATE:-proceed}" != proceed ] || die "nothing is due, and these issues are still open: $(open_issues | paste -sd, -)"
stop_for_usage
