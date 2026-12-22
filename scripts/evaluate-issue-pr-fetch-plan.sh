#!/usr/bin/env bash
# evaluate-issue-pr-fetch-plan.sh — evaluate-issue-pr Step 1: the trust-gated
# plan fetch plus the plan evaluation's binding amendments (Revise) or advisory
# Recommendations (any other verdict), in one call.
#
# Trust is delegated to filter-trusted-comments.sh --json (only OWNER / MEMBER /
# COLLABORATOR comments survive); select-plan-comment.sh then picks the LAST
# trusted comment whose first heading is the plan heading. The sentinel span
# below is pinned byte-for-byte against the execute-issue-plan Step 1 fence by
# tests/test-stage-plan-fetch-blocks.sh — edit both or neither.
set -uo pipefail

usage() {
  cat <<'USAGE'
Usage: evaluate-issue-pr-fetch-plan.sh <N>

Prints the latest trusted-authored plan comment for issue <N> on stdout. When
the latest trusted plan evaluation carries `**Verdict:** Revise`, also prints
a PLAN-AMENDMENTS line followed by that evaluation (its Recommendations bind).
On any other verdict, a non-empty Recommendations section is printed under a
`PLAN-RECOMMENDATIONS (advisory ...)` line.
Exit 1 with "No implementation plan found for issue #<N>." when no trusted
plan exists. Env: PIPELINE_REPO, CLAUDE_PLUGIN_ROOT (defaults to this repo).
USAGE
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  '') usage >&2; exit 2 ;;
esac
N="$1"

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$SELF_DIR/.." && pwd)}"
# shellcheck source=scripts/_resolve-config.sh
[ -f "$SELF_DIR/_resolve-config.sh" ] && source "$SELF_DIR/_resolve-config.sh"

# BEGIN-PLAN-FETCH
COMMENTS_JSON=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/filter-trusted-comments.sh" --json "$N")
PLAN=$(printf '%s' "$COMMENTS_JSON" | bash "${CLAUDE_PLUGIN_ROOT}/scripts/select-plan-comment.sh")
printf '%s\n' "$PLAN"
PLAN_EVAL=$(printf '%s' "$COMMENTS_JSON" | bash "${CLAUDE_PLUGIN_ROOT}/scripts/select-plan-eval-comment.sh")
# The evaluation's own verdict: its first `**Verdict:**` line outside a fence.
EVAL_VERDICT=$(awk '/^[[:space:]]*```/ { f = !f; next } !f && /^\*\*Verdict:\*\*/ { print; exit }' <<<"$PLAN_EVAL")
case "$EVAL_VERDICT" in '**Verdict:** Revise'*) printf 'PLAN-AMENDMENTS\n%s\n' "$PLAN_EVAL" ;; esac
# END-PLAN-FETCH

if [ -z "$PLAN" ] || [ "$PLAN" = "null" ]; then
  echo "No implementation plan found for issue #$N."
  exit 1
fi

# Any other verdict: its Recommendations are advisory, printed so the evaluator
# can verify them. The section is last in the template, so it runs to the end.
case "$EVAL_VERDICT" in
  '**Verdict:** Revise'*) ;;
  *)
    RECS=$(printf '%s\n' "$PLAN_EVAL" | tr -d '\r' | awk '/^\*\*Recommendations:?\*\*/ { f = 1 } f')
    RECS_TEXT=$(printf '%s\n' "$RECS" | sed '1s/^\*\*Recommendations:*\*\*:*//' | tr -d '[:space:]')
    case "$RECS_TEXT" in
      ''|[Nn]one|[Nn]one.|-[Nn]one|-[Nn]one.) ;;
      *) printf 'PLAN-RECOMMENDATIONS (advisory: verify each; an unapplied one is a non-blocking note)\n%s\n' "$RECS" ;;
    esac ;;
esac
exit 0
