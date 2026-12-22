#!/bin/bash
# fullsend-block-merge.sh — reports a pull request the merge gate blocked, and changes
# nothing: no label, no comment. The copied merge loop calls this script for every
# blocking token, also for one that does not end the issue; next-step.sh reads the loop's
# `LOOP:` line and is the only place that parks.
#
# Usage: fullsend-block-merge.sh <N>:<token>...
#
# Prints one line per argument:
#   BLOCK: issue=#<N> pr=#<P> reason=<token> comment=skipped label=skipped
# P is the open pull request of the issue's worktree, or `none` when there is none or it
# could not be read. An argument without a token gets `unknown`. Exit 0 always.
set -uo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# The main checkout, also when called from one of its worktrees.
if [ -z "${PIPELINE_PROJECT_ROOT:-}" ] \
  && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  PIPELINE_PROJECT_ROOT="$(dirname "$common")"
fi
# shellcheck source=/dev/null
source "$SELF_DIR/_resolve-config.sh"
# shellcheck source=/dev/null
source "$SELF_DIR/_fullsend-resolve-pr.sh"

for arg in "$@"; do
  issue="${arg%%:*}" token=""
  [[ "$arg" != *:* ]] || token="${arg#*:}"
  fullsend_resolve_pr "$issue"
  [[ "$PR_NUM" =~ ^[0-9]+$ ]] || PR_NUM=none
  echo "BLOCK: issue=#$issue pr=#$PR_NUM reason=${token:-unknown} comment=skipped label=skipped"
done
exit 0
