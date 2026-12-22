#!/usr/bin/env bash
# _pr-closes-issue.sh — sourced lib (#1705): the shared closing read + the
# Refs-only finalize, used by all three merge-completion sites
# (fullsend-merge-green.sh, cleanup-worktree.sh, finish-manual-merge.sh) so the
# closing regex can never drift between them.
#
#   pr_closes_issue <pr> <issue> <repo>
#     Prints `true` when the merged PR closes #<issue> — closingIssuesReferences
#     OR a closing keyword for #<issue> in the PR body (on a non-default base
#     GitHub leaves closingIssuesReferences empty, so the body arm decides) —
#     else `false`. Prints NOTHING when either number is non-numeric (no gh
#     call) or the read fails. Callers take the Refs path ONLY on an explicit
#     `false`; empty keeps the legacy close (fail toward pre-change, #1680).
#
#   refs_only_finalize <issue> <pr> <repo>
#     finalize-issue-labels.sh --refs-only (lifecycle strip, never `merged`) +
#     an idempotent `Merged via #<pr> (Refs — issue left open)` comment; the
#     issue is NOT closed. Every failure is a WARN; always returns 0.
#
# Safe to source under `set -euo pipefail`: no bare `var=$(gh …)` assignment.
# No `set -e` here — this file is sourced.

_PCI_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

pr_closes_issue() {
  local pr="$1" issue="$2" repo="$3"
  if [[ "$issue" =~ ^[0-9]+$ ]] && [[ "$pr" =~ ^[0-9]+$ ]]; then
    gh pr view "$pr" --repo "$repo" --json closingIssuesReferences,body \
      --jq 'any(.closingIssuesReferences[]?; .number == '"$issue"') or ((.body // "") | test("\\b(close[sd]?|fix(e[sd])?|resolve[sd]?):?[ \t]+#'"$issue"'\\b"; "i"))' 2>/dev/null \
      || true
  fi
  return 0
}

refs_only_finalize() {
  local issue="$1" pr="$2" repo="$3"
  bash "$_PCI_DIR/finalize-issue-labels.sh" "$issue" --repo "$repo" --refs-only \
    || echo "WARN: finalize-issue-labels --refs-only exited non-zero for issue #${issue}; labels may be stale (merge already completed)."
  if [ "$(gh issue view "$issue" --repo "$repo" --json comments --jq 'any(.comments[]; .body | startswith("Merged via #'"$pr"' (Refs"))' 2>/dev/null)" = true ]; then :; else gh issue comment "$issue" --repo "$repo" --body "Merged via #${pr} (Refs — issue left open)" >/dev/null || echo "WARN: Refs comment failed for issue #${issue} (merge already completed)." >&2; fi
  echo "Issue #${issue} left open: PR #${pr} only references it."
  return 0
}
