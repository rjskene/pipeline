#!/bin/bash
# next-resolve-role.sh — the model and effort of each pipeline-next role. Dispatches,
# the routing table and the checks all take them from here.
#
# Usage: next-resolve-role.sh <ROLE> [<issue>]
#        next-resolve-role.sh --table [<issue>]
# Roles: AUTHOR REPRO ORCHESTRATOR ACCEPTANCE EXECUTOR EXECUTOR_RETRY PR_EVAL SEARCH
#
# Prints one line:
#   ROLE=<role> ISSUE=<number|-> MODEL=<haiku|sonnet|opus|fable> EFFORT=<low|medium|high|xhigh>
#   REASON=<why> SOURCE_MODEL=<user|default> SOURCE_EFFORT=<user|default> FLOOR=<ok|violated|n/a>
# REASON is about the model:
#   user            the role's own setting; nothing below changes it
#   keyword         the issue matches the security keywords and the role's default is Fable,
#                   which can decline such work, so the fallback model is used
#   keyword-unread  the same, because the issue could not be read or matched; stderr says why
#   floor           a default raised to the model of the work that the gate checks
#   default         the default
# SOURCE_* say whether the role's own setting is in use, not whether a fallback setting is.
#
# One half set by the user:
#   model only      the keyword rule is off for that role: the effort is the role's
#                   default, not the fallback's
#   effort only     the keyword rule still moves the model off Fable; the user's effort stays
#
# The gate floor compares models only, for PR_EVAL. The resolver does not know which
# executor built the pull request, so it takes the higher model of EXECUTOR and
# EXECUTOR_RETRY. FLOOR=violated flags a user setting that puts the gate below that, the
# role's or the fallback's, and leaves it alone. FLOOR=n/a: another role, the floor is off,
# or the default fallback model is below an executor the user raised.
#
# A dispatch takes only the four aliases. A full model id in a setting is mapped to its
# alias, with a line on stderr. Any other model, effort or switch value is an error.
#
# --table prints every role, with * on a cell the user set.
#
# Exit: 0 resolved, 1 a setting is not valid (it is named on stderr and nothing is
# resolved), 2 usage error.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- The project and its config, found and loaded as usage-gate.sh does ---------
root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  root="$(dirname "$common")"
fi
cfg="${root:-$PWD}/pipeline.config"

if [ -f "$cfg" ]; then
  # A PIPELINE_* variable that is already exported, even as empty, wins over the
  # file. `declare -px NAME` prints a re-runnable export of the caller's value.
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

# shellcheck source=/dev/null
. "$SELF_DIR/_effort.sh" || exit 1
# shellcheck source=/dev/null
. "$SELF_DIR/_high-uncertainty-match.sh"

ROLES=(AUTHOR REPRO ORCHESTRATOR ACCEPTANCE EXECUTOR EXECUTOR_RETRY PR_EVAL SEARCH)
declare -A DEFAULT_MODEL=(
  [AUTHOR]=fable [REPRO]=opus [ORCHESTRATOR]=opus [ACCEPTANCE]=fable
  [EXECUTOR]=opus [EXECUTOR_RETRY]=fable [PR_EVAL]=fable [SEARCH]=haiku
)
declare -A DEFAULT_EFFORT=(
  [AUTHOR]=high [REPRO]=high [ORCHESTRATOR]=medium [ACCEPTANCE]=high
  [EXECUTOR]=high [EXECUTOR_RETRY]=high [PR_EVAL]=high [SEARCH]=low
)
declare -A TIER=([haiku]=1 [sonnet]=2 [opus]=3 [fable]=4)

usage() {
  echo "Usage: next-resolve-role.sh <ROLE> [<issue>] | --table [<issue>]"
  echo "Roles: ${ROLES[*]}"
}

case "${1:-}" in --help|-h) usage; exit 0 ;; esac
[ $# -ge 1 ] && [ $# -le 2 ] || { usage >&2; exit 2; }
role="$1"; issue="${2:-}"
[ "$role" = --table ] || { [ -n "$role" ] && [ -n "${DEFAULT_MODEL[$role]:-}" ]; } || { usage >&2; exit 2; }
[ $# -eq 1 ] || [[ "$issue" =~ ^[1-9][0-9]*$ ]] || { usage >&2; exit 2; }

# say <message>: on stderr, once per run. The table reads some settings twice.
declare -A SAID=()
say() {
  [ -z "${SAID[$1]:-}" ] || return 0
  SAID[$1]=1
  echo "next-resolve-role: $1" >&2
}

# --- Reading one setting ----------------------------------------------------------
# read_model <setting> <default>: sets ALIAS. `quiet` keeps the mapping line back when the
# setting belongs to another role than the one asked for.
read_model() {
  local value="${!1:-$2}" word family=""
  case "$value" in haiku|sonnet|opus|fable) ALIAS="$value"; return 0 ;; esac
  if [[ "-$value" == *[!a-z]claude-* && "$value" != *[[:space:]]* ]]; then
    for word in ${value//[!a-z0-9]/ }; do
      case "$word" in
        haiku|sonnet|opus|fable)
          [ -z "$family" ] || [ "$family" = "$word" ] || { family=""; break; }
          family="$word" ;;
      esac
    done
  fi
  if [ -z "$family" ]; then
    say "error: $1=$(printf %q "$value") is not haiku, sonnet, opus or fable, nor a full id of one of them"
    return 1
  fi
  ALIAS="$family"
  [ -n "${quiet:-}" ] || say "$1=$value: a dispatch takes only the alias, so it runs on $family, whatever version that is"
}

# read_effort <setting> <default>: sets EFFORT.
read_effort() {
  EFFORT="${!1:-$2}"
  [ "$(effort_source "$EFFORT")" = explicit ] && return 0
  say "error: $1=$(printf %q "$EFFORT") is not low, medium, high or xhigh"
  return 1
}

# read_switch <setting>: sets SWITCH. Both switches are on by default.
read_switch() {
  SWITCH="${!1:-true}"
  case "$SWITCH" in true|false) return 0 ;; esac
  say "error: $1=$(printf %q "$SWITCH") is not true or false"
  return 1
}

# --- The rules --------------------------------------------------------------------
# match_issue: sets KEYWORD to yes, no or unread, reading the issue once per run. The text
# is matched whole, paths included: a match too many costs a move to Opus, a match too few
# costs a refusal in the middle of a run.
KEYWORD=""
match_issue() {
  local text err="" rc
  [ -z "$KEYWORD" ] || return 0
  KEYWORD=unread
  if [ -z "${HIGH_UNCERTAINTY_RE:-}" ]; then
    err="the keyword matcher did not load"
  elif [ -z "${PIPELINE_REPO:-}" ]; then
    err="PIPELINE_REPO is not set"
  # On failure `text` holds gh's error, so stderr is taken in. The marker tells an answer
  # from a success that printed only a notice.
  elif ! text="$(gh issue view "$issue" --repo "$PIPELINE_REPO" --json title,body,labels \
      --jq '"issue-text:", .title, .body, .labels[].name' 2>&1 </dev/null)"; then
    err="$(tr -s '\r\n\t ' ' ' <<<"${text:-gh failed without a message}")"
  elif [[ "$text" != *issue-text:* ]]; then
    err="gh returned no issue"
  else
    grep -iqE "$HIGH_UNCERTAINTY_RE" <<<"$text"; rc=$?
    case $rc in
      0) KEYWORD=yes ;;
      1) KEYWORD=no ;;
      *) err="the keyword match failed" ;;
    esac
  fi
  [ -z "$err" ] || say "warning: issue #$issue could not be checked for security keywords, so it is treated as a match: $err"
}

# role_model <ROLE>: sets MODEL, SOURCE_MODEL and REASON, before the floor.
role_model() {
  local setting="PIPELINE_NEXT_${1}_MODEL"
  MODEL="${DEFAULT_MODEL[$1]}"; SOURCE_MODEL=default; REASON=default
  if [ -n "${!setting:-}" ]; then
    read_model "$setting" "" || return 1
    MODEL="$ALIAS"; SOURCE_MODEL=user; REASON=user
  elif [ "$MODEL" = fable ] && [ "$fallback" = true ] && [ -n "$issue" ]; then
    match_issue
    [ "$KEYWORD" != no ] || return 0
    read_model PIPELINE_NEXT_KEYWORD_FALLBACK_MODEL opus || return 1
    MODEL="$ALIAS"; REASON=keyword
    [ "$KEYWORD" = yes ] || REASON=keyword-unread
  fi
}

# role_effort <ROLE>: sets EFFORT and SOURCE_EFFORT. Call it after role_model.
role_effort() {
  local setting="PIPELINE_NEXT_${1}_EFFORT"
  SOURCE_EFFORT=default
  if [ -n "${!setting:-}" ]; then
    SOURCE_EFFORT=user
    read_effort "$setting" ""
  elif [[ "$REASON" == keyword* ]]; then
    read_effort PIPELINE_NEXT_KEYWORD_FALLBACK_EFFORT xhigh
  else
    EFFORT="${DEFAULT_EFFORT[$1]}"
  fi
}

# gate_floor: sets FLOOR for the PR_EVAL model just resolved, and raises a default one.
# CHECKED and CHECKED_MODEL name the executor it is compared with.
gate_floor() {
  local model="$MODEL" source="$SOURCE_MODEL" reason="$REASON" quiet=1 worker
  CHECKED=""; CHECKED_MODEL=""
  for worker in EXECUTOR EXECUTOR_RETRY; do
    role_model "$worker" || return 1
    if [ -z "$CHECKED" ] || [ "${TIER[$MODEL]}" -gt "${TIER[$CHECKED_MODEL]}" ]; then
      CHECKED="$worker"; CHECKED_MODEL="$MODEL"
    fi
  done
  MODEL="$model"; SOURCE_MODEL="$source"; REASON="$reason"; FLOOR=ok
  [ "${TIER[$MODEL]}" -lt "${TIER[$CHECKED_MODEL]}" ] || return 0
  case "$REASON" in
    user) FLOOR=violated ;;
    keyword*) FLOOR=n/a; [ -z "${PIPELINE_NEXT_KEYWORD_FALLBACK_MODEL:-}" ] || FLOOR=violated ;;
    *) MODEL="$CHECKED_MODEL"; REASON=floor ;;
  esac
}

resolve() {
  local ok=0
  FLOOR=n/a
  role_model "$1" || ok=1
  role_effort "$1" || ok=1
  [ $ok -eq 0 ] || return 1
  [ "$1" != PR_EVAL ] || [ "$floor" != true ] || gate_floor
}

bad=0
read_switch PIPELINE_NEXT_KEYWORD_FALLBACK || bad=1; fallback="$SWITCH"
read_switch PIPELINE_NEXT_GATE_FLOOR || bad=1; floor="$SWITCH"

# --- One role -----------------------------------------------------------------------
if [ "$role" != --table ]; then
  resolve "$role" && [ $bad -eq 0 ] || exit 1
  echo "ROLE=$role ISSUE=${issue:--} MODEL=$MODEL EFFORT=$EFFORT REASON=$REASON" \
    "SOURCE_MODEL=$SOURCE_MODEL SOURCE_EFFORT=$SOURCE_EFFORT FLOOR=$FLOOR"
  exit 0
fi

# --- The routing table --------------------------------------------------------------
mark() { [ "$2" != user ] && echo "$1" || echo "$1*"; }
row() { printf '%-16s%-10s%-10s%-16s%s\n' "$@"; }
rows=""; notes=""
for role in "${ROLES[@]}"; do
  resolve "$role" || { bad=1; continue; }
  rows+="$(row "$role" "$(mark "$MODEL" "$SOURCE_MODEL")" "$(mark "$EFFORT" "$SOURCE_EFFORT")" "$REASON" "$FLOOR")"$'\n'
  [ "$FLOOR" != violated ] ||
    notes+="Gate floor violated: $role on $MODEL is below $CHECKED on $CHECKED_MODEL, whose work it can check."$'\n'
done
if [ "$fallback" = true ]; then
  # Read here also when no role uses them, so that a bad value shows before an issue matches.
  read_model PIPELINE_NEXT_KEYWORD_FALLBACK_MODEL opus || bad=1
  read_effort PIPELINE_NEXT_KEYWORD_FALLBACK_EFFORT xhigh || bad=1
  notes+="Keyword fallback: a default on fable becomes $ALIAS at $EFFORT for an issue that matches."$'\n'
else
  notes+="Keyword fallback: off."$'\n'
fi
[ $bad -eq 0 ] || exit 1

title="Routing table"
[ -z "$issue" ] || title+=" for issue #$issue"
echo "$title"
row ROLE MODEL EFFORT REASON FLOOR
printf '%s' "$rows"
echo "* set by the user. ORCHESTRATOR is the expected value; the plugin cannot set it."
printf '%s' "$notes"
