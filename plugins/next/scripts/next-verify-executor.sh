#!/bin/bash
# next-verify-executor.sh — prove that an issue's executor finished, from git, GitHub and
# the check receipt, never from what the agent said. When it did, label the issue pr-open.
#
# Usage: next-verify-executor.sh <issue>
#
# Prints one line:
#   EXEC=<green|red|incomplete> issue=#N reason=<token>[ log=<path>]
# log is there for a red, last because its path may hold spaces: the check's log, whose
# end holds the failure for the next executor's report or for another try of this one.
# Exit: 0 green, 1 red, 2 incomplete (a usage error prints no line).
#   green       reason=ok, or label-failed when only the label change failed
#   red         the check's own reason: acceptance-red, check-red, timeout, lock-mismatch,
#               head-moved
#   incomplete  no-worktree, no-branch, no-pr, pr-ambiguous, uncommitted, not-pushed,
#               wrong-base, not-closing, or something no executor can repair:
#               gh-error, git-error, config-error, lock-recheck, lock-error, no-command,
#               no-scratch, interrupted, check-error
#
# Green needs: one open pull request from the worktree's branch, into the base branch,
# that closes the issue; the pushed branch at the worktree's commit; nothing uncommitted;
# and a green receipt for that commit. With no receipt for it the check runs here, which
# can take PIPELINE_NEXT_CHECK_TIMEOUT_SECS. A red check is reported before a fault of the
# pull request, because its failure is what the next executor needs.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

[ $# -eq 1 ] && [[ "$1" =~ ^[1-9][0-9]*$ ]] || { echo "Usage: next-verify-executor.sh <issue>" >&2; exit 2; }
issue="$1"
result() { # <verdict> <reason> [log]
  echo "EXEC=$1 issue=#$issue reason=$2${3:+ log=$3}"
  case "$1" in green) exit 0 ;; red) exit 1 ;; *) exit 2 ;; esac
}

# --- The main checkout and its config, loaded as usage-gate.sh does ----------------
root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  root="$(dirname "$common")"
fi
root="${root:-$PWD}"
cfg="$root/pipeline.config"
if [ -f "$cfg" ]; then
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
export PIPELINE_PROJECT_ROOT="$root"
repo="${PIPELINE_REPO:-}"; base="${PIPELINE_BASE_BRANCH:-}"
[ -n "$repo" ] && [ -n "$base" ] || result incomplete config-error

# --- The worktree and its pull request ----------------------------------------------
# shellcheck source=/dev/null
source "$SELF_DIR/_fullsend-resolve-pr.sh"
# shellcheck source=/dev/null
source "$SELF_DIR/_pr-closes-issue.sh"
fullsend_resolve_pr "$issue"
[ -z "$PR_REFUSED" ] || result incomplete pr-ambiguous
[ -n "$WT" ] || result incomplete no-worktree
[ -n "$BR" ] || result incomplete no-branch
if ! [[ "$PR_NUM" =~ ^[0-9]+$ ]]; then
  # The resolver does not tell a failed read from an empty list.
  gh pr list --repo "$repo" --head "$BR" --json number >/dev/null 2>&1 || result incomplete gh-error
  result incomplete no-pr
fi
head="$(git -C "$WT" rev-parse --verify -q HEAD)" || result incomplete git-error

# --- The check ------------------------------------------------------------------------
receipt="$root/.claude/scratch/pipeline-next/check-$issue.json"
# from_receipt <jq path>: a field of the receipt, empty if there is none.
from_receipt() { jq -r "$1 // empty" "$receipt" 2>/dev/null; }

dirty="$(bash "$SELF_DIR/next-check.sh" --uncommitted "$WT")" || result incomplete git-error
if [ -n "$dirty" ]; then
  # Commands that failed on these same uncommitted files are the better report.
  if [ "$(from_receipt .check)" = red ] && [ "$(from_receipt .tree_head)" = "$head" ] \
     && [ "$(from_receipt .reason)" != uncommitted ]; then
    result red "$(from_receipt .reason)" "$(from_receipt .log)"
  fi
  result incomplete uncommitted
fi
check="$(from_receipt .check)"
if [ "$(from_receipt .head)" != "$head" ] || { [ "$check" != green ] && [ "$check" != red ]; }; then
  line="$(bash "$SELF_DIR/next-check.sh" "$issue" "$WT")"
  check="${line#CHECK=}"; check="${check%% *}"
  # The receipt is read again only as the record of this run.
  [ "$(from_receipt .check)" = "$check" ] && [ "$(from_receipt .tree_head)" = "$head" ] || check=none
fi
case "$check" in
  green) ;;
  red)
    [ "$(from_receipt .reason)" != uncommitted ] || result incomplete uncommitted
    result red "$(from_receipt .reason)" "$(from_receipt .log)" ;;
  error) result incomplete "$(from_receipt .reason)" ;;
  *) result incomplete check-error ;;
esac

# --- The pushed branch and what the pull request says -----------------------------------
pushed="$(git -C "$WT" ls-remote origin "refs/heads/$BR" 2>/dev/null)" || result incomplete git-error
[ "${pushed%%[[:space:]]*}" = "$head" ] || result incomplete not-pushed
pr="$(gh pr view "$PR_NUM" --repo "$repo" --json state,baseRefName,isCrossRepository 2>/dev/null)" || result incomplete gh-error
# A fork's branch can have the same name.
[ "$(jq -r '"\(.state) \(.isCrossRepository // false)"' <<<"$pr" 2>/dev/null)" = "OPEN false" ] || result incomplete no-pr
[ "$(jq -r .baseRefName <<<"$pr")" = "$base" ] || result incomplete wrong-base
case "$(pr_closes_issue "$PR_NUM" "$issue" "$repo")" in
  true) ;;
  false) result incomplete not-closing ;;
  *) result incomplete gh-error ;;
esac

label="$(bash "$SELF_DIR/transition-issue.sh" "$issue" --to pr-open --from in-progress --repo "$repo")"
case "$label" in
  "TRANSITION=ok "*) result green ok ;;
  *) result green label-failed ;;
esac
