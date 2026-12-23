#!/usr/bin/env bash
# fullsend-block-merge.sh — auto-merge-gate step 4: route every block-* GATE /
# MERGE line. Posts ONE `Auto-merge skipped:` comment on the PR (a
# block-base-mismatch comment adds the retarget suggestion, onto the next branch
# for an issue with a next label, and a block-labels-unread comment names the
# failed read), then applies the
# `manual-merge` label to the issue to record the opt-out. A no-verdict line
# (no `## Evaluation` verdict found) is not a blocking finding: its comment names
# the required heading and NO label is applied, so a re-run after the verdict is
# posted proceeds. When THIS run adds the label for block-verdict, an issue
# comment whose first line is the pipeline:manual-merge-by-loop marker records it,
# so fullsend-clear-block-label.sh can undo it after a newer Approved evaluation.
# Never flips lifecycle labels or closes the issue. The label is fail-open: a gh
# error only loses the label.
set -uo pipefail

usage() {
  cat <<'USAGE'
Usage: fullsend-block-merge.sh <N>:<reason>...

One arg per blocked issue, e.g. `fullsend-block-merge.sh 12:block-ci 14:block-base-mismatch`.
The PR is re-derived from the issue's worktree (fail-closed); with no PR the
comment is skipped and the label still applied. no-verdict applies no label
(label=skipped). Prints ONE line per issue:
  BLOCK: issue=#<N> pr=#<P> reason=<token> comment=<posted|skipped|failed> label=<applied|failed|skipped>
Exit 0 always.
Env: PIPELINE_REPO, PIPELINE_BASE_BRANCH, PIPELINE_NEXT_BRANCH, PIPELINE_NEXT_LABEL,
PIPELINE_PROJECT_ROOT, PIPELINE_WORKTREE_PREFIX.
USAGE
}
case "${1:-}" in -h|--help) usage; exit 0 ;; esac

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/_resolve-config.sh
[ -f "$SELF_DIR/_resolve-config.sh" ] && source "$SELF_DIR/_resolve-config.sh"
# shellcheck source=scripts/_fullsend-resolve-pr.sh
source "$SELF_DIR/_fullsend-resolve-pr.sh"

for ARG in "$@"; do
  ISSUE="${ARG%%:*}"
  REASON="${ARG#*:}"
  [ "$REASON" != "$ARG" ] || REASON="unknown"
  fullsend_resolve_pr "$ISSUE"
  HAD="" HAD_RC=0
  if [ "$REASON" != "no-verdict" ]; then
    # Read before labelling: a label already there is not the loop's. Unreadable counts as there.
    HAD=$(gh issue view "$ISSUE" --repo "$PIPELINE_REPO" --json labels --jq '.labels[].name' 2>/dev/null) || HAD_RC=1
  fi
  if [ -z "$PR_NUM" ]; then
    COMMENT=skipped
  elif [ "$REASON" = "block-labels-unread" ]; then
    if gh pr comment "$PR_NUM" --repo "$PIPELINE_REPO" \
      --body "Auto-merge skipped: block-labels-unread — the labels of issue #$ISSUE could not be read from GitHub in three tries. They say whether you hold this merge (\`manual-merge\`) and which branch the PR belongs on, so nothing was merged. This says nothing against the PR or its base.

Check that \`gh issue view $ISSUE --repo $PIPELINE_REPO --json labels\` answers. The pipeline now adds \`manual-merge\` to the issue: unless you want to hold the merge yourself, remove that label and re-run the merge loop, or run \`gh pr merge\` manually." >/dev/null; then
      COMMENT=posted
    else
      COMMENT=failed
    fi
  elif [ "$REASON" = "block-base-mismatch" ]; then
    TARGET="$PIPELINE_BASE_BRANCH"
    WHY="PR baseRefName diverges from \$PIPELINE_BASE_BRANCH ($TARGET)"
    # Same labels as auto-merge-gate.sh.
    if [ "$HAD_RC" -ne 0 ]; then
      TARGET="<branch>"
      WHY="the PR's base was not accepted, and the labels of issue #$ISSUE could not be read for this comment. <branch> is \`${PIPELINE_NEXT_BRANCH:-next}\` if the issue is labelled \`${PIPELINE_NEXT_LABEL:-next}\` or \`next-major-release\`, else \`$PIPELINE_BASE_BRANCH\`"
    elif grep -qxF -e "${PIPELINE_NEXT_LABEL:-next}" -e next-major-release <<<"$HAD"; then
      TARGET="${PIPELINE_NEXT_BRANCH:-next}"
      WHY="the PR's base was not accepted; issue #$ISSUE is labelled for \$PIPELINE_NEXT_BRANCH ($TARGET)"
    fi
    if gh pr comment "$PR_NUM" --repo "$PIPELINE_REPO" \
      --body "Auto-merge skipped: block-base-mismatch — $WHY.

Run \`\$CLAUDE_PLUGIN_ROOT/scripts/retarget-pr.sh $PR_NUM $TARGET\` to retarget (or \`gh pr edit $PR_NUM --base $TARGET\` if retarget-pr.sh is unavailable)." >/dev/null; then
      COMMENT=posted
    else
      COMMENT=failed
    fi
  elif [ "$REASON" = "no-verdict" ]; then
    if gh pr comment "$PR_NUM" --repo "$PIPELINE_REPO" \
      --body "Auto-merge skipped: no-verdict — no PR comment headed \`## Evaluation\` (or \`## PR Evaluation\`) carrying a \`**Verdict:**\` line with exactly one verdict (Approved or Flagged) was found. Post the verdict under that heading and re-run the merge loop; nothing is blocking." >/dev/null; then
      COMMENT=posted
    else
      COMMENT=failed
    fi
  else
    if gh pr comment "$PR_NUM" --repo "$PIPELINE_REPO" \
      --body "Auto-merge skipped: ${REASON}. Run \`gh pr merge\` manually." >/dev/null; then
      COMMENT=posted
    else
      COMMENT=failed
    fi
  fi
  if [ "$REASON" = "no-verdict" ]; then
    LABEL=skipped
  else
    if gh issue edit "$ISSUE" --repo "$PIPELINE_REPO" --add-label "manual-merge" >/dev/null 2>&1; then
      LABEL=applied
      if [ "$REASON" = "block-verdict" ] && [ "$HAD_RC" -eq 0 ] && ! grep -qx manual-merge <<<"$HAD"; then
        gh issue comment "$ISSUE" --repo "$PIPELINE_REPO" \
          --body "<!-- pipeline:manual-merge-by-loop -->
\`manual-merge\` applied by the merge loop: PR #${PR_NUM:-none} is block-verdict. The loop removes it once a newer evaluation is Approved; to hold the merge yourself, remove and re-add the label." >/dev/null \
          || echo "WARN: issue #$ISSUE manual-merge marker comment failed; the label must be cleared by hand" >&2
      fi
    else
      LABEL=failed
    fi
  fi
  echo "BLOCK: issue=#$ISSUE pr=#${PR_NUM:-none} reason=$REASON comment=$COMMENT label=$LABEL"
done
exit 0
