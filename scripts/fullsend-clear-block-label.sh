#!/usr/bin/env bash
# fullsend-clear-block-label.sh — undo the merge loop's own `manual-merge` label.
#
# fullsend-block-merge.sh applies the label on block-verdict and records that in
# an issue comment whose FIRST line is the pipeline:manual-merge-by-loop marker.
# The label is removed only when that marker exists (trusted author), the label
# was not re-applied after it, and the latest evaluation newer than it reads
# Approved. Anything else, a failed read included, leaves the label in place: it
# may be an operator hold. Never merges; the caller still runs the gate.
set -uo pipefail

usage() {
  cat <<'USAGE'
Usage: fullsend-clear-block-label.sh <N>...

Per issue, remove a merge-loop-applied `manual-merge` label once a newer
Approved evaluation supersedes the block-verdict one. Prints ONE line per issue:
  CLEAR: issue=#<N> pr=#<P> label=<absent|cleared|kept|failed> reason=<token>
Reasons: none, approved, no-pr, no-marker, relabeled, no-approved-eval,
read-failed, edit-failed. Exit 0 always.
Env: PIPELINE_REPO, PIPELINE_PROJECT_ROOT, PIPELINE_WORKTREE_PREFIX.
USAGE
}
case "${1:-}" in -h|--help) usage; exit 0 ;; esac

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/_resolve-config.sh
[ -f "$SELF_DIR/_resolve-config.sh" ] && source "$SELF_DIR/_resolve-config.sh"
# shellcheck source=scripts/_fullsend-resolve-pr.sh
source "$SELF_DIR/_fullsend-resolve-pr.sh"
# shellcheck source=scripts/auto-merge-gate.sh
source "$SELF_DIR/auto-merge-gate.sh"
export PIPELINE_REPO

trusted() { bash "$SELF_DIR/filter-trusted-comments.sh" --json "$1" 2>/dev/null; }

# clear_one <N> — sets PR_NUM, LABEL, REASON.
clear_one() {
  local labels doc marked events labeled body
  PR_NUM=""; LABEL=kept; REASON=read-failed
  labels=$(gh issue view "$1" --repo "$PIPELINE_REPO" --json labels --jq '.labels[].name' 2>/dev/null) || return
  grep -qx manual-merge <<<"$labels" || { LABEL=absent; REASON=none; return; }
  fullsend_resolve_pr "$1"
  [ -n "$PR_NUM" ] || { REASON=no-pr; return; }
  doc=$(trusted "$1") || return
  marked=$(jq -r '[.comments[] | select(.body | startswith("<!-- pipeline:manual-merge-by-loop"))] | last | .createdAt // empty' <<<"$doc") || return
  [ -n "$marked" ] || { REASON=no-marker; return; }
  # The loop labels first and comments second, so a later `labeled` event is
  # somebody else's. ISO-8601 UTC timestamps compare as strings.
  events=$(gh api "repos/$PIPELINE_REPO/issues/$1/events" --paginate \
    --jq '.[] | select(.event == "labeled" and .label.name == "manual-merge") | .created_at' 2>/dev/null) || return
  labeled=$(sort <<<"$events" | tail -1)
  [ -n "$labeled" ] || return
  [[ "$labeled" > "$marked" ]] && { REASON=relabeled; return; }
  doc=$(trusted "$PR_NUM") || return
  body=$(jq -c --arg m "$marked" '{comments: [.comments[] | select(.createdAt > $m)]}' <<<"$doc" | jq -r "$_AMG_EVAL_JQ") || return
  [ "$(grep -oE "$_AMG_VERDICT_RE" <<<"$body" | head -1 | awk '{print $2}' | tr -d '\r')" = Approved ] || { REASON=no-approved-eval; return; }
  if gh issue edit "$1" --repo "$PIPELINE_REPO" --remove-label manual-merge >/dev/null 2>&1; then
    LABEL=cleared; REASON=approved
  else
    LABEL=failed; REASON=edit-failed
  fi
}

for N in "$@"; do
  clear_one "$N"
  echo "CLEAR: issue=#$N pr=#${PR_NUM:-none} label=$LABEL reason=$REASON"
done
exit 0
