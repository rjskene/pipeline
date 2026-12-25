#!/bin/bash
set -euo pipefail

# Run from the consumer repo root (so `$(pwd)/pipeline.config` resolves), or
# export PIPELINE_PROJECT_ROOT to override the lookup directory.
source "${PIPELINE_PROJECT_ROOT:-$(pwd)}/pipeline.config"

# Logging gate helper (pipeline_logging_enabled).
source "$(dirname "${BASH_SOURCE[0]}")/_logging.sh"
# Shared closing read + Refs-only finalize (#1705): pr_closes_issue, refs_only_finalize.
# shellcheck source=scripts/_pr-closes-issue.sh
source "$(dirname "${BASH_SOURCE[0]}")/_pr-closes-issue.sh"

# Clean up a worktree after its PR has been merged/closed.
# Verifies PR is closed, closes the issue unless the PR is Refs-only (#1705:
# then the issue stays open with refs-only labels + a Refs comment),
# consolidates logs, removes worktree, and deletes the branch.
#
# A PR that was closed WITHOUT a merge does not mark its issue as merged: see
# unmerged_outcome below for what happens to the issue instead.
#
# Usage: bash ${CLAUDE_PLUGIN_ROOT}/scripts/cleanup-worktree.sh <issue-number> [--force] [--keep-issue]
#   --force       Skip the PR-closed check (for manual cleanup of abandoned worktrees)
#   --keep-issue  After a PR that was closed without a merge, leave the issue open
#                 where it would be closed as "not planned"

if [ $# -lt 1 ]; then
  echo "Usage: bash \${CLAUDE_PLUGIN_ROOT}/scripts/cleanup-worktree.sh <issue-number> [--force] [--keep-issue]"
  exit 1
fi

ISSUE_NUM="$1"
FORCE="" KEEP_ISSUE=""
for arg in "${@:2}"; do
  case "$arg" in
    --force) FORCE="--force" ;;
    --keep-issue) KEEP_ISSUE=1 ;;
  esac
done
MAIN_REPO="${PIPELINE_PROJECT_ROOT:-$(pwd)}"

# unmerged_outcome: what a PR that was closed without a merge means for its open
# issue. Prints one of:
#   refs      it only refers to the issue: the issue stays open
#   merged    another PR that closes the issue has merged: close it as completed
#   open <n>  PR <n> closes the issue and is open: leave the issue as it is
#   none      no other PR closes the issue: "not planned"
#   unread    a read failed: leave the issue as it is
# The other PRs come from the issue's timeline, and pr_closes_issue decides for
# each: GitHub links no PR to an issue on a base that is not the default branch.
# The timeline has the repository's name of today, the config may have an older one.
unmerged_outcome() {
  local name others n state open="" unread=""
  case "$(pr_closes_issue "$PR_NUM" "$ISSUE_NUM" "$PIPELINE_REPO")" in
    true) ;;
    false) echo refs; return 0 ;;
    *) echo unread; return 0 ;;
  esac
  name="$(gh api "repos/$PIPELINE_REPO" --jq .full_name 2>/dev/null)" || { echo unread; return 0; }
  others="$(gh api "repos/$PIPELINE_REPO/issues/$ISSUE_NUM/timeline" --paginate --jq '
    .[] | select(.event == "cross-referenced") | .source.issue
    | select(.pull_request != null and .repository.full_name == "'"$name"'")
    | if .pull_request.merged_at != null then "\(.number) merged" elif .state == "open" then "\(.number) open" else empty end' \
    2>/dev/null)" || { echo unread; return 0; }
  while read -r n state; do
    if [ -z "$n" ] || [ "$n" = "$PR_NUM" ]; then continue; fi
    case "$(pr_closes_issue "$n" "$ISSUE_NUM" "$PIPELINE_REPO" </dev/null)" in
      true) if [ "$state" = merged ]; then echo merged; return 0; fi; open="$n" ;;
      false) ;;
      *) unread=1 ;;
    esac
  done <<<"$others"
  if [ -n "$open" ]; then echo "open $open"; elif [ -n "$unread" ]; then echo unread; else echo none; fi
}

# finish_unmerged <text>: stage labels off, never `merged`, and one comment.
finish_unmerged() {
  bash "$_PCI_DIR/finalize-issue-labels.sh" "$ISSUE_NUM" --repo "$PIPELINE_REPO" --refs-only \
    || echo "  WARNING: the stage labels of issue #${ISSUE_NUM} may be stale"
  if [ "$(gh issue view "$ISSUE_NUM" --repo "$PIPELINE_REPO" --json comments \
      --jq 'any(.comments[]; .body | test("^Closed without a merge: #'"$PR_NUM"'\\b"))' 2>/dev/null)" != true ]; then
    gh issue comment "$ISSUE_NUM" --repo "$PIPELINE_REPO" --body "Closed without a merge: #${PR_NUM}$1" >/dev/null \
      || echo "  WARNING: the comment on issue #${ISSUE_NUM} was not written"
  fi
}

# --- Discover worktree path from git worktree list ---
WORKTREE_PATH=""
while IFS= read -r line; do
  wt_path="$(echo "$line" | awk '{print $1}')"
  wt_base="$(basename "$wt_path")"
  if [[ "$wt_base" == "${PIPELINE_WORKTREE_PREFIX}-${ISSUE_NUM}" \
     || "$wt_base" == "${PIPELINE_WORKTREE_PREFIX}-${ISSUE_NUM}-"* ]]; then
    WORKTREE_PATH="$wt_path"
    break
  fi
done < <(git -C "$MAIN_REPO" worktree list)

if [ -z "$WORKTREE_PATH" ]; then
  echo "ERROR: No worktree found for issue #${ISSUE_NUM}"
  echo "Active worktrees:"
  git -C "$MAIN_REPO" worktree list
  exit 1
fi

BRANCH="$(git -C "$WORKTREE_PATH" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")"

# Discover the merged/closed PR number for this branch (used for checkpoint-tag annotation)
PR_NUM="$(gh pr list --repo "$PIPELINE_REPO" --head "$BRANCH" --state all \
  --json number --jq '.[0].number // empty' 2>/dev/null || echo "")"
if [ -z "$PR_NUM" ]; then
  PR_NUM="none"
fi

echo "=== Worktree Cleanup: Issue #${ISSUE_NUM} ==="
echo "  Worktree: $WORKTREE_PATH"
echo "  Branch:   $BRANCH"
echo "  PR:       ${PR_NUM}"
echo ""

# --- Step 1: Verify PR is merged or closed ---
PR_STATE="$(gh pr list --repo "$PIPELINE_REPO" --head "$BRANCH" --state all \
  --json state --jq '.[0].state // empty' 2>/dev/null || echo "")"
if [ "$FORCE" != "--force" ]; then
  echo "[1/6] Checking PR status..."

  if [ -z "$PR_STATE" ]; then
    echo "  WARNING: No PR found for branch '$BRANCH'"
    echo "  Use --force to clean up anyway."
    exit 1
  elif [ "$PR_STATE" = "OPEN" ]; then
    echo "  ERROR: PR for branch '$BRANCH' is still OPEN."
    echo "  Merge or close the PR first, or use --force."
    exit 1
  else
    echo "  PR state: $PR_STATE — OK"
  fi
else
  echo "[1/6] Skipping PR check (--force)"
fi

# --- Step 2: Close the GitHub issue ---
echo "[2/6] Closing issue #${ISSUE_NUM}..."
ISSUE_STATE="$(gh issue view "$ISSUE_NUM" --repo "$PIPELINE_REPO" --json state --jq '.state' 2>/dev/null || echo "")"
if [ "$ISSUE_STATE" = "OPEN" ]; then
  # The newest PR of the branch may be closed while an older one has merged: that
  # counts as merged. /pipeline:status picks a branch by its merged PR.
  OUTCOME=""
  if [ "$PR_STATE" = CLOSED ]; then
    MERGED_COUNT="$(gh pr list --repo "$PIPELINE_REPO" --head "$BRANCH" --state merged \
      --json number --jq length 2>/dev/null || echo "")"
    [[ "$MERGED_COUNT" =~ ^[1-9][0-9]*$ ]] || OUTCOME="$(unmerged_outcome)"
  fi
  if [ "$OUTCOME" = refs ]; then
    finish_unmerged " (Refs — issue left open)"
    echo "  Issue #${ISSUE_NUM} left open: PR #${PR_NUM} only references it, and was closed without a merge"
  elif [ "$OUTCOME" = none ] && [ -n "$KEEP_ISSUE" ]; then
    finish_unmerged ". No other pull request closes this issue. It stays open."
    echo "  Issue #${ISSUE_NUM} left open (--keep-issue): PR #${PR_NUM} was closed without a merge"
  elif [ "$OUTCOME" = none ]; then
    finish_unmerged ". No other pull request closes this issue, so it is closed as not planned. Reopen it if the work is still wanted."
    if gh issue close "$ISSUE_NUM" --repo "$PIPELINE_REPO" --reason "not planned"; then
      echo "  Issue #${ISSUE_NUM} closed as not planned: PR #${PR_NUM} was closed without a merge"
    else
      echo "  WARNING: issue #${ISSUE_NUM} could not be closed"
    fi
  elif [ "$OUTCOME" = unread ]; then
    echo "  WARNING: PR #${PR_NUM} was closed without a merge, and what closes issue #${ISSUE_NUM} could not be read. The issue is left as it is."
  elif [[ "$OUTCOME" == "open "* ]]; then
    echo "  Issue #${ISSUE_NUM} left as it is: PR #${OUTCOME#open } closes it and is open"
  # Refs-only PR (#1705): only an explicit `false` leaves the issue open; an
  # empty/failed read or PR_NUM=none keeps the legacy close.
  elif [ "$OUTCOME" != merged ] && [ "$(pr_closes_issue "$PR_NUM" "$ISSUE_NUM" "$PIPELINE_REPO")" = false ]; then
    refs_only_finalize "$ISSUE_NUM" "$PR_NUM" "$PIPELINE_REPO"
  else
    gh issue close "$ISSUE_NUM" --repo "$PIPELINE_REPO" --reason completed
    # Flip labels via the shared strip-set helper (issue #866): add `merged`, strip
    # the full pipeline lifecycle/path/priority set. Resolve via CLAUDE_PLUGIN_ROOT
    # when plugin-invoked, else relative to this script when run from the repo.
    bash "${CLAUDE_PLUGIN_ROOT:-$(dirname "${BASH_SOURCE[0]}")/..}/scripts/finalize-issue-labels.sh" "$ISSUE_NUM" --repo "$PIPELINE_REPO" 2>/dev/null || true
    echo "  Issue #${ISSUE_NUM} closed"
  fi
elif [ "$ISSUE_STATE" = "CLOSED" ]; then
  echo "  Issue #${ISSUE_NUM} already closed"
else
  echo "  WARNING: Could not determine issue state (got: '$ISSUE_STATE')"
fi

# --- Step 3: Consolidate tool-use logs ---
echo "[3/5] Consolidating tool-use logs..."
if pipeline_logging_enabled; then
  WORKTREE_LOG="$WORKTREE_PATH/.claude/logs/tool-use.log"
  ROOT_LOG_DIR="$MAIN_REPO/.claude/logs"
  mkdir -p "$ROOT_LOG_DIR"
  if [ -f "$WORKTREE_LOG" ]; then
    cp "$WORKTREE_LOG" "$ROOT_LOG_DIR/tool-use-issue-${ISSUE_NUM}.log"
    echo "  Copied to $ROOT_LOG_DIR/tool-use-issue-${ISSUE_NUM}.log"
  else
    echo "  No tool-use log found in worktree"
  fi
else
  echo "  Skipping tool-use log copy (PIPELINE_LOGS_ENABLED=false)"
fi

# --- Step 4: Remove the git worktree ---
echo "[4/5] Removing git worktree..."
git -C "$MAIN_REPO" worktree remove "$WORKTREE_PATH" --force 2>/dev/null \
  || { rm -rf "$WORKTREE_PATH" && git -C "$MAIN_REPO" worktree prune && echo "  Forced directory removal + prune"; }
echo "  Worktree removed"

# --- Step 5: Delete the remote branch ---
echo "[5/5] Cleaning up branch '$BRANCH'..."
if [ -n "$BRANCH" ] && [ "$BRANCH" != "main" ]; then
  git -C "$MAIN_REPO" push origin --delete "$BRANCH" 2>/dev/null && echo "  Remote branch deleted" || echo "  Remote branch already deleted or not found"
  git -C "$MAIN_REPO" branch -D "$BRANCH" 2>/dev/null && echo "  Local branch deleted" || echo "  Local branch already deleted"
else
  echo "  Skipping branch cleanup (branch: '$BRANCH')"
fi

echo ""
echo "=== Cleanup complete for issue #${ISSUE_NUM} ==="

# Machine-readable summary line — parsed by the pipeline skill orchestrator
# to batch a single checkpoint tag per full-send run.
echo "CLEANUP-SUMMARY: issue=${ISSUE_NUM} pr=${PR_NUM} branch=${BRANCH}"
