#!/bin/bash
# run.sh — runs pipeline-next on the simulation suite's fixtures and grades what came out.
# dev/sim/README.md says how to use it and how to read a result file.
#
# Usage:
#   run.sh --bootstrap [--replay [--create]]
#   run.sh --reset     [--tier <t>] [--kind <k>] [--fixture <name>]... [--arm <a>] [--harness <checkout>]
#   run.sh --dry-run   [the same]
#   run.sh --run       [the same]
#   run.sh --compare <result file of arm A>... -- <result file of arm B>...
#   run.sh --usage     <result file>...
#
#   --bootstrap  put dev/sim/template/ into the sandbox repository, as the tag sim-base, and set
#                it up for pipeline-next. --replay does the setup of the replay repository
#                instead; --create lets it create that one, and only that one, when it is missing
#   --reset      put the sandbox back to sim-base and file the fixtures; prints SIM-ISSUES
#   --run        --reset, then one headless session, then the grades. Each replayed fixture is a
#                run of its own
#   --dry-run    print what --run would launch. Calls and changes nothing
#   --usage      read the transcripts of finished runs again: tokens by role and kind, blocked
#                calls and old reads. Writes nothing, and may run beside another run
#   --tier       smoke, core (smoke included) or full (core and the replayed). Default smoke
#   --kind       only the tier's fixtures of this kind: invented, outcome or replayed
#   --fixture    only the tier's fixture of this name. May be given more than once. One that names
#                another in its body needs that one named too
#   --arm        the settings of arms/<name>.env. Default defaults
#   --harness    the checkout whose plugins/next is under test. Default this one
#
# Environment:
#   SIM_REPO         the sandbox repository (default rjskene/pipeline-calib)
#   SIM_REPLAY_REPO  the repository of the replayed fixtures (default none)
#   SIM_DIR          the sandbox's clone (default ~/.claude/sim/<name of SIM_REPO>). Beside it:
#                    <SIM_DIR>-replay, the other clone, and <SIM_DIR>-harness, the plugin's copy
#   SIM_TIMEOUT      seconds one session may take (default 10800)
#   SIM_TEST_TIMEOUT seconds one reference test may take (default 600)
#   SIM_RETRY_WAIT   seconds before GitHub is asked again for something it did not have (default 10)
#   SIM_BASE_CI_WAIT seconds the CI of a replayed fixture's base may take to end green (default
#                    1800). 0: it is asked once
#   SIM_WEIGHTS      what a token of input, cache writes, cache reads and output counts in
#                    `weighted` (default 1,1.25,0.1,5)
#   SIM_OUT          folder of the result files (default docs/retros/sim/ of this checkout)
#
# Exit: 0 done, whatever the grades; 1 an error, or a run without a grade (SIM-ABORT); 2 usage.
set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_TERMINAL_PROMPT=0
SIM="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
TOP="$(cd "$SIM/../.." && pwd -P)"

say() { echo "sim: $*" >&2; }
die() { say "$@"; exit 1; }
usage() { [ $# -eq 0 ] || say "$@"; sed -n '6,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2; exit 2; }

MODE="" TIER=smoke ONLY_KIND="" ARM=defaults HARNESS="$TOP" REPLAY=0 CREATE=0 GIVEN=0 ONLY=() FILES=()
while [ $# -gt 0 ]; do
  case "$1" in
    --bootstrap|--reset|--dry-run|--run|--compare|--usage)
      [ -z "$MODE" ] || usage "one mode at a time"
      MODE="${1#--}"; shift
      if [ "$MODE" = compare ] || [ "$MODE" = usage ]; then FILES=("$@"); break; fi ;;
    --tier|--kind|--fixture|--arm|--harness)
      [ -n "${2:-}" ] || usage "$1 needs a value"
      case "$1" in
        --tier) TIER="$2" ;; --kind) ONLY_KIND="$2" ;; --fixture) ONLY+=("$2") ;;
        --arm) ARM="$2" ;; --harness) HARNESS="$2" ;;
      esac
      [ "$1" = --harness ] || GIVEN=1
      shift 2 ;;
    --replay) REPLAY=1; shift ;;
    --create) CREATE=1; shift ;;
    *) usage "unknown argument: $1" ;;
  esac
done
[ -n "$MODE" ] || usage "name a mode"
[[ "$TIER" =~ ^(smoke|core|full)$ ]] || usage "--tier is smoke, core or full"
[[ "$ONLY_KIND" =~ ^(|invented|outcome|replayed)$ ]] || usage "--kind is invented, outcome or replayed"
[[ "$ARM" =~ ^[A-Za-z0-9._-]+$ ]] || usage "--arm is the name of a file in dev/sim/arms/"
[ "$MODE" = bootstrap ] || [ "$REPLAY$CREATE" = 00 ] || usage "--replay and --create go with --bootstrap"
[ "$MODE" != bootstrap ] || [ "$GIVEN" = 0 ] || usage "--bootstrap takes no tier, kind, fixture or arm"
[ "$CREATE" = 0 ] || [ "$REPLAY" = 1 ] || usage "--create goes with --replay: the sandbox repository is never created"

# shellcheck source=dev/sim/lib/compare.sh
. "$SIM/lib/compare.sh"
if [ "$MODE" = compare ]; then compare "${FILES[@]}"; exit; fi

SESSIONS="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"
SIM_WEIGHTS="${SIM_WEIGHTS:-1,1.25,0.1,5}"
[[ "$SIM_WEIGHTS," =~ ^([0-9]+(\.[0-9]+)?,){4}$ ]] || usage "SIM_WEIGHTS is four numbers with commas between them"
# Every line of a result goes through here. RESULT is the file, empty outside --run.
# Result and log are public, so both have ~/ for the home folder. What is printed keeps the path.
RESULT="" TILDE='~/'
emit() { printf '%s\n' "$1"; [ -z "$RESULT" ] || printf '%s\n' "${1//"$HOME/"/$TILDE}" >> "$RESULT"; }
# to_log: passes its input on, and writes each line of it to the log. Everything there comes from here.
to_log() {
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    printf '%s\n' "$line"; printf '%s\n' "${line//"$HOME/"/$TILDE}" >&7
  done 7>> "${RESULT%.txt}.log"
}
# shellcheck source=dev/sim/lib/grade.sh
. "$SIM/lib/grade.sh"
if [ "$MODE" = usage ]; then usage_of "${FILES[@]}"; exit; fi

SIM_REPO="${SIM_REPO:-rjskene/pipeline-calib}"
SIM_REPLAY_REPO="${SIM_REPLAY_REPO:-}"
for name in "$SIM_REPO" ${SIM_REPLAY_REPO:+"$SIM_REPLAY_REPO"}; do
  [[ "$name" =~ ^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$ ]] || usage "not an owner/name: $name"
done
[ "${SIM_REPO,,}" != "${SIM_REPLAY_REPO,,}" ] || usage "SIM_REPO and SIM_REPLAY_REPO are the same repository"
SIM_DIR="${SIM_DIR:-$HOME/.claude/sim/${SIM_REPO#*/}}"
[[ "$SIM_DIR" == /* ]] || SIM_DIR="$PWD/$SIM_DIR"
SIM_TIMEOUT="${SIM_TIMEOUT:-10800}" SIM_TEST_TIMEOUT="${SIM_TEST_TIMEOUT:-600}" SIM_BASE_CI_WAIT="${SIM_BASE_CI_WAIT:-1800}"
[[ "$SIM_TIMEOUT" =~ ^[1-9][0-9]*$ ]] || usage "SIM_TIMEOUT is a number of seconds"
[[ "$SIM_TEST_TIMEOUT" =~ ^[1-9][0-9]*$ ]] || usage "SIM_TEST_TIMEOUT is a number of seconds"
[[ "$SIM_BASE_CI_WAIT" =~ ^(0|[1-9][0-9]*)$ ]] || usage "SIM_BASE_CI_WAIT is a number of seconds"
SIM_OUT="${SIM_OUT:-$TOP/docs/retros/sim}"
HARNESS="$(cd "$HARNESS" 2>/dev/null && pwd -P)" && [ -f "$HARNESS/plugins/next/.claude-plugin/plugin.json" ] \
  || usage "--harness is no checkout with plugins/next"
NEXT="$HARNESS/plugins/next"
WORK="$(mktemp -d)" || die "no temporary folder"
trap 'rm -rf "$WORK"' EXIT
# The session and the plugin's scripts get their settings from the clone's pipeline.config. What
# this shell exports would win over it, a SIM_ name would tell the session what it is in, and
# when the driver itself runs inside a session, that one's CLAUDE names would change the new one.
# What an alias such as opus means is the arm's to say.
CLEAN=()
while IFS= read -r name; do CLEAN+=(-u "$name"); done < <(compgen -e | grep -E '^(PIPELINE_|SIM_|CLAUDE|ANTHROPIC_DEFAULT_(OPUS|SONNET|HAIKU|FABLE)_MODEL$)' \
  | grep -vE '^CLAUDE_(CONFIG_DIR|CODE_(OAUTH_TOKEN|USE_[A-Z_]+|SKIP_[A-Z_]+_AUTH))$')
clean() { env "${CLEAN[@]}" "$@"; }

ABORTED=0
abort_run() { emit "SIM-ABORT reason=$1${2:+ fixture=$2}"; ABORTED=1; }

# shellcheck source=dev/sim/lib/fixtures.sh
. "$SIM/lib/fixtures.sh"
# shellcheck source=dev/sim/lib/sandbox.sh
. "$SIM/lib/sandbox.sh"

# --- The session ------------------------------------------------------------------------

# A session without anyone to ask reads and runs only what lies in its project and under
# ~/.claude. A harness anywhere else is copied beside the clone, and the copy is loaded.
LOAD="$NEXT"
[[ "$NEXT/" == "$(cd "$HOME/.claude" 2>/dev/null && pwd -P)/"* ]] || LOAD="$SIM_DIR-harness"
stage_harness() {
  [ "$LOAD" != "$NEXT" ] || return 0
  if [ -e "$LOAD" ]; then
    [ "$(jq -r .name "$LOAD/.claude-plugin/plugin.json" 2>/dev/null)" = pipeline-next ] \
      || die "$LOAD is not a copy of the plugin; it is in the way"
    rm -rf -- "$LOAD"
  fi
  mkdir -p "$(dirname "$LOAD")" && cp -R "$NEXT" "$LOAD" || die "the plugin could not be copied to $LOAD"
}
# commit_of <checkout> <folder>: its commit, with -changed when the folder is not as committed.
commit_of() {
  local sha; sha="$(git -C "$1" rev-parse --short=12 HEAD 2>/dev/null)"
  [ -z "$(git -C "$1" status --porcelain -- "$2" 2>/dev/null)" ] || sha+="-changed"
  echo "${sha:-unknown}"
}

cli_version() { local v; v="$(clean claude --version </dev/null 2>/dev/null 9>&-)"; v="${v%% *}"; echo "${v:-unknown}"; }

# launch_command <clone> <issue>...: the session for these issues, in LAUNCH, and its id, in SESSION.
launch_command() {
  local line clone="$1"; shift
  line="$(resolve_roles ORCHESTRATOR)" && [[ "$line" =~ MODEL=([a-z]+)\ EFFORT=([a-z]+) ]] \
    || die "no model for the orchestrator: $line"
  SESSION="$(python3 -c 'import uuid; print(uuid.uuid4())')" || die "no session id"
  LAUNCH=(env "${CLEAN[@]}" "${PIN_ENV[@]}" CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0 timeout -k 60 "$SIM_TIMEOUT"
    claude -p "/pipeline-next:run $*" --plugin-dir "$LOAD" --session-id "$SESSION"
    --model "${BASH_REMATCH[1]}" --effort "${BASH_REMATCH[2]}"
    --permission-mode auto --permission-prompts none
    # Of all MCP servers only the project's own, and not those of who runs the suite.
    --strict-mcp-config)
  [ -d "$clone" ] && [ ! -f "$clone/.mcp.json" ] || LAUNCH+=(--mcp-config "$clone/.mcp.json")
}

# session <fixture>...: runs the filed fixtures in one session and grades them.
session() {
  local name numbers=() began rc reason alone=""
  for name in "$@"; do numbers+=("${ISSUE[$name]}"); done
  [ "${KIND[$1]}" != replayed ] || alone="$1"
  launch_command "$CLONE" "${numbers[@]}"
  emit "SIM-NOTE session=$SESSION harness=$(commit_of "$HARNESS" plugins/next) driver=$(commit_of "$TOP" dev/sim) cli=$(cli_version) user_md=excluded mcp=project pins=$PINS${alone:+ fixture=$alone}"
  began="$(date +%s)"
  (cd "$CLONE" && "${LAUNCH[@]}" </dev/null 9>&-) 2>&1 | tee "$WORK/said" | to_log
  rc="${PIPESTATUS[0]}"
  WALL=$(($(date +%s) - began))
  if [ "$rc" = 124 ] || [ "$rc" = 137 ]; then abort_run timeout "$alone"; return; fi
  if [ ! -s "$STATE/run-$SESSION.json" ]; then
    # The session's last message may leave the line out, so its transcript is searched as well.
    reason="$(cat "$WORK/said" "$SESSIONS"/*/"$SESSION.jsonl" 2>/dev/null \
      | grep -oE 'REFUSED reason=[a-z0-9-]+' | tail -n 1)"
    if [ -n "$reason" ]; then abort_run "refused-${reason#*=}" "$alone"; else abort_run no-run-file "$alone"; fi
    return
  fi
  grade "$@"
}

# --- The modes --------------------------------------------------------------------------

take_lock() {
  local tool
  for tool in jq gh git python3 flock $([ "$MODE" != run ] || echo claude); do
    command -v "$tool" >/dev/null || die "$tool is not installed"
  done
  mkdir -p "$(dirname "$SIM_DIR")" || die "cannot write in $(dirname "$SIM_DIR")"
  exec 9>>"$SIM_DIR.lock"; flock -n 9 || die "another run holds $SIM_DIR.lock"
}
if [ "$MODE" = bootstrap ]; then
  take_lock
  if [ "$REPLAY" = 1 ]; then bootstrap_replay; else bootstrap; fi
  exit
fi

if [ "$TIER" = full ] && [ -z "$SIM_REPLAY_REPO" ]; then
  NO_REPLAY=1 TIER=core
else NO_REPLAY=0; fi
note_replay() { [ "$NO_REPLAY" = 0 ] || emit "SIM-NOTE replay=skipped reason=no-repository"; }
read_arm
select_fixtures

if [ "$MODE" = dry-run ]; then
  note_replay
  [ "${#SHARED[@]}" -eq 0 ] || guard_local "$SIM_REPO"
  [ "${#REPLAYED[@]}" -eq 0 ] || guard_local "$SIM_REPLAY_REPO"
  for name in "${SHARED[@]}" "${REPLAYED[@]}"; do
    emit "SIM-PLAN fixture=$name kind=${KIND[$name]} expect=${EXPECT[$name]} title=$(cat "${DIR[$name]}/title.txt")"
  done
  plan() { # <clone> <fixture>...
    local where="$1"; shift
    launch_command "$where" "${@/%/>}"
    emit "SIM-LAUNCH cwd=$where $(printf '%q ' "${LAUNCH[@]}")"
  }
  [ "${#SHARED[@]}" -eq 0 ] || plan "$SIM_DIR" "${SHARED[@]/#/<}"
  for name in "${REPLAYED[@]}"; do plan "$SIM_DIR-replay" "<$name"; done
  exit 0
fi

take_lock
if [ "$MODE" = run ]; then
  RESULT="$SIM_OUT/$(date -u +%Y-%m-%dT%H%MZ)-$TIER-$ARM.txt"
  mkdir -p "$SIM_OUT" && [ ! -e "$RESULT" ] || die "$RESULT is there already"
  : > "$RESULT" && : > "${RESULT%.txt}.log" || die "cannot write $RESULT"
  stage_harness
fi
note_replay
if [ "${#SHARED[@]}" -gt 0 ]; then
  use_repo "$SIM_REPO" "$SIM_DIR" main
  reset_sandbox
  file_issues "${SHARED[@]}"
  [ "$MODE" != run ] || session "${SHARED[@]}"
fi
for name in "${REPLAYED[@]}"; do
  [ "$MODE" = run ] || { emit "SIM-NOTE replay=not-filed fixture=$name reason=one-run-each"; continue; }
  use_repo "$SIM_REPLAY_REPO" "$SIM_DIR-replay" staging
  reset_replay "$name" || continue
  file_issues "$name"
  session "$name"
done
[ "$MODE" != run ] || total
exit "$ABORTED"
