#!/bin/bash
# next-waves.sh — which issues run together, and in what order. A thin caller of the
# copied plan-waves.sh and plan-campaign.sh, which read each issue's body and labels.
#
#   next-waves.sh plan [--campaign] <issue>...
#       LEG=<k> WAVE=<j> ISSUES=<csv>      in the order they run; waves count from 1 in
#                                          each leg. One leg without --campaign.
#       SKIP: issue=#N reason=<token>      an issue that cannot be placed:
#         blocked-by-#B          B is open outside the slate, or is itself skipped
#         blocker-not-found-#B   the repository has no issue B
#         dependency-cycle       it is on a cycle, or waits for an issue that is
#       Every issue is on exactly one line. If all are skipped there is no LEG line.
#
#   next-waves.sh recheck <issue>...       one wave after its acceptance stage, the
#                                          highest priority first
#       MOVE: issue=#N files=<csv>         a test file of its cases is one of an issue
#                                          kept before it. A space, a comma and a `%` in
#                                          a path are written %20, %2C and %25.
#       KEEP=<csv>                         the others, in the order given
#
#   next-waves.sh closure <issue> <slate issue>...
#       CLOSURE=<csv|none>                 the slate issues that plan-campaign.sh closure
#                                          finds behind the first one: those blocked by
#                                          it or naming a file it names, and so on
#
# Issues that name the same file go to different waves. PIPELINE_OPTIMISTIC_EXECUTE=true
# turns that off, here for `recheck` too: it then keeps every issue. Legs are cut by
# PIPELINE_CAMPAIGN_MAX_BC and PIPELINE_CAMPAIGN_MAX_AD, and by shared files always.
#
# Exit: 0 with a result, 1 failed, 2 usage error. A failure prints nothing on stdout.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  cat >&2 <<'USAGE'
Usage: next-waves.sh plan [--campaign] <issue>...
       next-waves.sh recheck <issue>...
       next-waves.sh closure <issue> <slate issue>...
USAGE
  exit 2
}
# Never call this inside $( ): only the subshell would end.
fail() { echo "next-waves.sh: $*" >&2; exit 1; }

MODE="${1:-}" CAMPAIGN="" ISSUES=()
declare -A IN=()
[[ "$MODE" =~ ^(plan|recheck|closure)$ ]] || usage
shift
for arg in "$@"; do
  if [ "$MODE $arg" = "plan --campaign" ]; then CAMPAIGN=1; continue; fi
  [[ "$arg" =~ ^[1-9][0-9]{0,14}$ ]] || usage
  [ -n "${IN[$arg]:-}" ] || ISSUES+=("$arg")
  IN[$arg]=1
done
[ "${#ISSUES[@]}" -gt 0 ] || usage

# --- The project and its config, found and loaded as usage-gate.sh does ---------
root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  root="$(dirname "$common")"
fi
root="${root:-$PWD}"
cfg="$root/pipeline.config"
if [ -f "$cfg" ]; then
  # Bash stops loading at a syntax error, and the caps after it would silently be lost.
  bash -n "$cfg" 2>/dev/null || fail "$cfg has a syntax error"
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
[ -n "${PIPELINE_REPO:-}" ] || fail "PIPELINE_REPO is not set"
export PIPELINE_REPO
# The copied planner's own default is true.
export PIPELINE_OPTIMISTIC_EXECUTE="${PIPELINE_OPTIMISTIC_EXECUTE:-false}"
# The planner completes short file names from the files of the folder it runs in.
cd -- "$root" || fail "no folder $root"

LINES_OUT=""
line() { LINES_OUT+="$*"$'\n'; }
csv() { local IFS=,; REPLY="$*"; }

# --- plan -------------------------------------------------------------------------
declare -A BLOCKERS=() WHY=() STATES=() TIERS=()
read_edges() {
  local out row
  out="$(bash "$SELF_DIR/plan-waves.sh" --stage=execute --emit-edges "${ISSUES[@]}" </dev/null)" \
    || fail "plan-waves.sh could not read the issues"
  while IFS= read -r row; do
    [[ "$row" =~ ^EDGE\ \#([0-9]+)\ blockers=(-|[0-9,]+)\  ]] || fail "not an edge: $row"
    BLOCKERS[${BASH_REMATCH[1]}]="${BASH_REMATCH[2]//[-,]/ }"
  done <<<"$out"
}
# state_of <issue outside the slate>: sets REPLY to open, closed or missing.
state_of() {
  local out err
  if [ -z "${STATES[$1]:-}" ]; then
    err="$(mktemp)" || fail "no temporary file"
    if out="$(gh issue view "$1" --repo "$PIPELINE_REPO" --json state 2>"$err" </dev/null)"; then
      out="$(jq -r .state <<<"$out" 2>/dev/null)"
    else
      out="$(cat "$err")"
    fi
    rm -f "$err"
    case "$out" in
      OPEN) STATES[$1]=open ;;
      CLOSED|MERGED) STATES[$1]=closed ;;
      *"Could not resolve to an issue"*) STATES[$1]=missing ;;
      *) fail "the blocker #$1 could not be read: $out" ;;
    esac
  fi
  REPLY="${STATES[$1]}"
}
# tier_of <issue>: sets REPLY to its priority tier, 0 to 3, as plan-waves.sh reads it.
tier_of() {
  local out
  if [ -z "${TIERS[$1]:-}" ]; then
    out="$(gh issue view "$1" --repo "$PIPELINE_REPO" --json labels </dev/null)" \
      && TIERS[$1]="$(jq -er '[.labels[].name | select(test("^priority/P[0-3]$"))[-1:] | tonumber] | min // 3' <<<"$out")" \
      || fail "the labels of issue #$1 could not be read"
  fi
  REPLY="${TIERS[$1]}"
}

# skip_unplaceable: sets WHY for each issue the planner would run too early, because it
# takes any blocker outside its input as met, or would stop at, because of a cycle.
skip_unplaceable() {
  local n b more=1 ready
  local -A met=()
  while [ -n "$more" ]; do
    more=""
    for n in "${ISSUES[@]}"; do
      [ -z "${WHY[$n]:-}" ] || continue
      for b in ${BLOCKERS[$n]}; do
        if [ -n "${IN[$b]:-}" ]; then
          [ -n "${WHY[$b]:-}" ] || continue
        else
          state_of "$b"
          [ "$REPLY" != closed ] || continue
          [ "$REPLY" != missing ] || { WHY[$n]="blocker-not-found-#$b"; more=1; break; }
        fi
        WHY[$n]="blocked-by-#$b"; more=1; break
      done
    done
  done
  more=1
  while [ -n "$more" ]; do
    more=""
    for n in "${ISSUES[@]}"; do
      [ -z "${WHY[$n]:-}${met[$n]:-}" ] || continue
      ready=1
      for b in ${BLOCKERS[$n]}; do
        [ -z "${IN[$b]:-}" ] || [ -n "${met[$b]:-}" ] || ready=""
      done
      [ -z "$ready" ] || { met[$n]=1; more=1; }
    done
  done
  for n in "${ISSUES[@]}"; do
    [ -n "${WHY[$n]:-}${met[$n]:-}" ] || WHY[$n]=dependency-cycle
  done
}

# leg <k> <issue>...: adds the leg's waves. The planner places the priority tiers one
# after another and stops at an issue whose blocker is in a lower tier. Such an issue,
# and what waits for it, goes to a second call, where its blocker is no longer pending.
leg() {
  local k="$1" wave=0 n b more out row own; shift
  local -a left=("$@") now later
  local -A take
  while [ "${#left[@]}" -gt 0 ]; do
    take=(); for n in "${left[@]}"; do take[$n]=1; done
    more=1
    while [ -n "$more" ]; do
      more=""
      for n in "${left[@]}"; do
        [ -n "${take[$n]}" ] || continue
        for b in ${BLOCKERS[$n]}; do
          [ -n "${take[$b]+x}" ] || continue
          tier_of "$n"; own="$REPLY"; tier_of "$b"
          [ -z "${take[$b]}" ] || [ "$REPLY" -gt "$own" ] || continue
          take[$n]=""; more=1; break
        done
      done
    done
    now=() later=()
    for n in "${left[@]}"; do
      if [ -n "${take[$n]}" ]; then now+=("$n"); else later+=("$n"); fi
    done
    [ "${#now[@]}" -gt 0 ] || fail "no order for the issues ${left[*]}"
    out="$(bash "$SELF_DIR/plan-waves.sh" --stage=execute "${now[@]}" </dev/null)" \
      || fail "plan-waves.sh could not plan the issues ${now[*]}"
    # What follows the list may name a file or an issue: "(serial — shares x with #1)".
    while IFS= read -r row; do
      [[ "$row" =~ ^Wave\ [0-9]+:\ execute\ (#[0-9]+(,\ #[0-9]+)*)\ (in\ parallel$|\(serial\ ) ]] \
        || fail "not a wave: $row"
      wave=$((wave + 1)); row="${BASH_REMATCH[1]//#/}"
      line "LEG=$k WAVE=$wave ISSUES=${row// /}"
    done <<<"$out"
    left=("${later[@]}")
  done
}

plan() {
  local n row out k members placed
  local -a run=()
  read_edges
  skip_unplaceable
  for n in "${ISSUES[@]}"; do
    [ -n "${WHY[$n]:-}" ] || run+=("$n")
  done
  if [ "${#run[@]}" -gt 0 ] && [ -z "$CAMPAIGN" ]; then
    leg 1 "${run[@]}"
  elif [ "${#run[@]}" -gt 0 ]; then
    out="$(bash "$SELF_DIR/plan-campaign.sh" "${run[@]}" </dev/null)" \
      || fail "plan-campaign.sh could not make legs"
    while IFS= read -r row; do
      [[ "$row" =~ ^Leg\ ([0-9]+):\ (#[0-9]+(,\ #[0-9]+)*)\ \(BC= ]] || fail "not a leg: $row"
      k="${BASH_REMATCH[1]}" members="${BASH_REMATCH[2]//[#,]/}"
      # shellcheck disable=SC2086
      leg "$k" $members
    done <<<"$out"
  fi
  for n in "${ISSUES[@]}"; do
    [ -z "${WHY[$n]:-}" ] || line "SKIP: issue=#$n reason=${WHY[$n]}"
  done
  placed="$(sed -nE 's/^LEG=.* ISSUES=//p; s/^SKIP: issue=#([0-9]+) .*/\1/p' <<<"$LINES_OUT" \
    | tr ',' '\n' | sort -n)"
  [ "$placed" = "$(printf '%s\n' "${ISSUES[@]}" | sort -n)" ] \
    || fail "the plan does not hold each issue once: planned ${placed//$'\n'/ }, given ${ISSUES[*]}"
}

# --- recheck ----------------------------------------------------------------------
recheck() {
  local n list path
  local -a keep=() shared
  local -A taken=()
  if [ "$PIPELINE_OPTIMISTIC_EXECUTE" = true ]; then
    keep=("${ISSUES[@]}")
  else
    for n in "${ISSUES[@]}"; do
      list="$(bash "$SELF_DIR/next-lock.sh" files "$n" --kind acceptance </dev/null)" \
        || fail "the acceptance files of issue #$n could not be read"
      shared=()
      while IFS= read -r path; do
        [ -n "$path" ] && [ -n "${taken["$path"]:-}" ] || continue
        path="${path//%/%25}"; path="${path// /%20}"; shared+=("${path//,/%2C}")
      done <<<"$list"
      if [ "${#shared[@]}" -gt 0 ]; then
        csv "${shared[@]}"; line "MOVE: issue=#$n files=$REPLY"
        continue
      fi
      keep+=("$n")
      while IFS= read -r path; do
        [ -z "$path" ] || taken["$path"]=1
      done <<<"$list"
    done
  fi
  csv "${keep[@]}"; line "KEEP=$REPLY"
}

# --- closure ----------------------------------------------------------------------
# The parked issue is part of the set the script gets: its files count only then.
closure() {
  local out n
  local -a behind=()
  if [ "${#ISSUES[@]}" -gt 1 ]; then
    out="$(bash "$SELF_DIR/plan-campaign.sh" closure "${ISSUES[0]}" "${ISSUES[@]}" </dev/null)" \
      || fail "plan-campaign.sh could not find what depends on issue #${ISSUES[0]}"
    while IFS= read -r n; do
      [[ "$n" =~ ^[0-9]+$ && -n "${IN[$n]:-}" ]] || fail "not an issue of the slate: $n"
      [ "$n" = "${ISSUES[0]}" ] || behind+=("$n")
    done <<<"$out"
  fi
  csv "${behind[@]}"; line "CLOSURE=${REPLY:-none}"
}

"$MODE"
printf '%s' "$LINES_OUT"
