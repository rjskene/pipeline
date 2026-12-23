#!/usr/bin/env bash
# fullsend-merge-green.sh — auto-merge-gate step 3: the green merge loop, ONE
# call per wave over the issues whose Step 7 GATE line read reason=green.
#
# LINE ORDER IS LOAD-BEARING — do not reorder:
#   PR derivation (fail-closed) -> TOCTOU baseRefName re-read (refuses all but
#   the base branch and the next branch) -> head commit read (before the gate,
#   so a later push is never merged unjudged) -> re-gate
#   (auto_merge_should_fire on live PR state; it alone decides whether the issue
#   is routed to the next branch, so that rule has no copy here;
#   non-green => MERGE: reason=<token>, no merge) -> guarded
#   `gh pr merge --merge --delete-branch --match-head-commit <the head read>`
#   (synchronous, never auto-merge; GitHub refuses it for any other head; a
#   "Head branch is out of date" refusal sleeps, re-reads the head, re-gates and
#   retries, bounded by PIPELINE_MERGE_RETRY_MAX) -> merge
#   SHA capture -> screenshot-URL rewrite (after the SHA it pins to, before the
#   footer) -> `Auto-merged:` footer -> green MERGE: line (before the label flip,
#   so the fail-loud exit below can never hide a completed merge) -> closing
#   check (#1680: closingIssuesReferences OR a closing keyword for #N in the PR
#   body; an explicit `false` => `finalize-issue-labels.sh --refs-only` + a
#   `Merged via #<P> (Refs — issue left open)` comment, NO close — both via the
#   shared `_pr-closes-issue.sh` lib, #1705) ->
#   finalize-issue-labels.sh -> issue close (an "already closed" stderr is
#   benign: gh pr merge auto-closes via closingIssuesReferences).
# A genuine close failure exits 1 and ABORTS the remaining merges; Step 8's
# fallback pass re-gates any pr-open issue left unmerged.
set -uo pipefail

usage() {
  cat <<'USAGE'
Usage: fullsend-merge-green.sh <N>...

Merges each greenlit issue's PR, at the head commit read before the gate's last check
(--match-head-commit), and prints ONE line per issue:
  MERGE: issue=#<N> pr=#<P> reason=<green|block-base-mismatch|block-no-pr|block-merge-failed|<any fullsend-gate.sh block-* token or no-verdict>> [sha=<sha>] [detail="<first stderr line, <=120 chars>"]
Every block-* / no-verdict line still needs fullsend-block-merge.sh. Exit 1 only on a
genuine `gh issue close` failure (fail-loud).
A PR must target PIPELINE_BASE_BRANCH, or PIPELINE_NEXT_BRANCH and nothing else when its
issue carries PIPELINE_NEXT_LABEL or `next-major-release`; any other base is
block-base-mismatch. Labels that cannot be read are block-labels-unread.
Env: PIPELINE_REPO, PIPELINE_BASE_BRANCH, PIPELINE_NEXT_BRANCH (default next),
PIPELINE_NEXT_LABEL (default next), PIPELINE_PROJECT_ROOT, PIPELINE_WORKTREE_PREFIX,
PIPELINE_SCREENSHOT_REWRITE_ENABLED (default true),
PIPELINE_MERGE_RETRY_MAX (default 3), PIPELINE_MERGEABILITY_POLL_SECS (default 5).
USAGE
}
case "${1:-}" in -h|--help) usage; exit 0 ;; esac

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/_resolve-config.sh
[ -f "$SELF_DIR/_resolve-config.sh" ] && source "$SELF_DIR/_resolve-config.sh"
# shellcheck source=scripts/_fullsend-resolve-pr.sh
source "$SELF_DIR/_fullsend-resolve-pr.sh"
# shellcheck source=scripts/_pr-closes-issue.sh
source "$SELF_DIR/_pr-closes-issue.sh"

source "$SELF_DIR/auto-merge-gate.sh"
CR_LINE=$(bash "$SELF_DIR/check-capability-refusal.sh" --resolve-sources)
CR_STATE=${CR_LINE%% *}; CR_STATE=${CR_STATE#SOURCES=}
case "$CR_STATE" in
  resolved)                     export PIPELINE_CAPABILITY_REFUSAL_SOURCES="${CR_LINE##*DIR=}" ;;
  no-log-dir|unresolvable-root) echo "NOTE: capability arm skipped/DORMANT: $CR_LINE" >&2 ;;
esac

# head_commit <pr>: the commit at the PR's head; nothing after three failed reads.
head_commit() {
  local oid try
  for try in 1 2 3; do
    [ "$try" = 1 ] || sleep "${PIPELINE_MERGEABILITY_POLL_SECS:-5}"
    oid=$(gh pr view "$1" --repo "$PIPELINE_REPO" --json headRefOid --jq .headRefOid 2>/dev/null) || continue
    [ -z "$oid" ] || { printf '%s\n' "$oid"; return 0; }
  done
  return 1
}

for N in "$@"; do
  ISSUE="$N"
  fullsend_resolve_pr "$N"
  [ -n "$PR_NUM" ] || { echo "MERGE: issue=#$ISSUE pr=#none reason=block-no-pr"; continue; }
  BASE_RECHECK=$(gh pr view "$PR_NUM" --repo "$PIPELINE_REPO" --json baseRefName --jq .baseRefName 2>/dev/null)
  # The next branch passes here only as far as the re-gate below, which reads the base
  # again and refuses it unless the issue's labels route it there.
  if [ -z "$BASE_RECHECK" ] || [ -z "$PIPELINE_BASE_BRANCH" ] || { [ "$BASE_RECHECK" != "$PIPELINE_BASE_BRANCH" ] \
      && [ "$BASE_RECHECK" != "${PIPELINE_NEXT_BRANCH:-next}" ]; }; then
    REASON="block-base-mismatch"
    echo "MERGE: issue=#$ISSUE pr=#$PR_NUM reason=$REASON"; continue
  fi
  HEAD_OID=$(head_commit "$PR_NUM") \
    || { echo "MERGE: issue=#$ISSUE pr=#$PR_NUM reason=block-merge-failed detail=\"head commit not read\""; continue; }
  REGATE=$(auto_merge_should_fire "$ISSUE" "$PR_NUM")
  [ "$REGATE" = green ] || { echo "MERGE: issue=#$ISSUE pr=#$PR_NUM reason=$REGATE"; continue; }
  MAX=${PIPELINE_MERGE_RETRY_MAX:-3}; SECS=${PIPELINE_MERGEABILITY_POLL_SECS:-5}; k=0
  while :; do
    # stderr-only capture: gh stdout stays on stdout (fd 3), MERR gets stderr.
    { MERR=$(gh pr merge "$PR_NUM" --repo "$PIPELINE_REPO" --merge --delete-branch --match-head-commit "$HEAD_OID" 2>&1 1>&3 3>&-); MRC=$?; } 3>&1
    [ -n "$MERR" ] && printf '%s\n' "$MERR" >&2
    [ "$MRC" -eq 0 ] && break
    if grep -qi 'head branch is out of date' <<<"$MERR" && [ "$k" -lt "$MAX" ]; then
      k=$((k + 1))
      echo "fullsend-merge-green: pr=#$PR_NUM merge refused (head out of date), retry $k/$MAX in ${SECS}s" >&2
      sleep "$SECS"
      HEAD_OID=$(head_commit "$PR_NUM") \
        || { echo "MERGE: issue=#$ISSUE pr=#$PR_NUM reason=block-merge-failed detail=\"head commit not read\""; continue 2; }
      REGATE=$(auto_merge_should_fire "$ISSUE" "$PR_NUM")
      [ "$REGATE" = green ] || { echo "MERGE: issue=#$ISSUE pr=#$PR_NUM reason=$REGATE"; continue 2; }
      continue
    fi
    DETAIL=$(printf '%s\n' "$MERR" | head -1 | tr -d '"\r' | sed 's/ reason=/ reason:/g' | cut -c1-120)
    if [ -n "$DETAIL" ]; then
      echo "MERGE: issue=#$ISSUE pr=#$PR_NUM reason=block-merge-failed detail=\"$DETAIL\""
    else
      echo "MERGE: issue=#$ISSUE pr=#$PR_NUM reason=block-merge-failed"
    fi
    continue 2
  done
  SHA=$(gh pr view "$PR_NUM" --repo "$PIPELINE_REPO" --json mergeCommit --jq .mergeCommit.oid)
  if [ -n "$SHA" ] && [ "${PIPELINE_SCREENSHOT_REWRITE_ENABLED:-true}" = "true" ]; then
    bash "$SELF_DIR/rewrite-eval-screenshot-urls.sh" "$PR_NUM" "$SHA" \
      || echo "WARN: post-merge URL rewrite failed for PR #${PR_NUM}"
  fi
  TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  FOOTER="Auto-merged: eval Approved + CI SUCCESS + MERGEABLE/CLEAN at ${TS}"
  gh pr comment "$PR_NUM" --repo "$PIPELINE_REPO" --body "$FOOTER"
  echo "MERGE: issue=#$ISSUE pr=#$PR_NUM reason=green sha=${SHA:-none}"
  # Closing check (#1680): does the merged PR close #ISSUE? closingIssuesReferences
  # OR a closing keyword for #ISSUE in the body (the list-open-prs.sh regex; on a
  # non-default base closingIssuesReferences is empty, so the body arm decides).
  # Only an explicit `false` takes the Refs path; an empty/failed read falls
  # through to the legacy close path. Shared lib: scripts/_pr-closes-issue.sh.
  CLOSES=$(pr_closes_issue "$PR_NUM" "$ISSUE" "$PIPELINE_REPO")
  if [ "$CLOSES" = false ]; then
    refs_only_finalize "$ISSUE" "$PR_NUM" "$PIPELINE_REPO"
    continue
  fi
  bash "$SELF_DIR/finalize-issue-labels.sh" "$ISSUE" --repo "$PIPELINE_REPO" \
    || echo "WARN: finalize-issue-labels exited non-zero for issue #${ISSUE}; labels may be stale (merge already completed)."
  CLOSE_SUFFIX=$([ -n "$SHA" ] && echo " (${SHA})" || echo "")
  CLOSE_ERR=$(gh issue close "$ISSUE" --repo "$PIPELINE_REPO" --comment "Merged via #${PR_NUM}${CLOSE_SUFFIX}. ${FOOTER}" 2>&1)
  if [ $? -ne 0 ]; then
    if grep -qi 'already closed' <<<"$CLOSE_ERR"; then
      echo "Issue #${ISSUE} already closed by gh pr merge (closingIssuesReferences) — benign."
    else
      echo "$CLOSE_ERR" >&2
      exit 1
    fi
  fi
done
exit 0
