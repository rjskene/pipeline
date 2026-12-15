#!/bin/bash
# finalize-issue-labels.sh — single source of truth for the merge-completion
# label strip-set (issue #866).
#
# WHY: three sites flip an issue to its terminal "merged" state — the auto-merge
# path in `evaluate-issue-pr` Step 11, the hand-merge recovery helper
# `finish-manual-merge.sh`, and the worktree teardown `cleanup-worktree.sh`.
# Each one used to inline its own (divergent) `--add-label merged --remove-label
# ...` flip, so the set of labels actually stripped DRIFTED between sites. This
# helper centralizes that flip: add `merged`, then remove only the intersection
# of the present labels with the pipeline-managed lifecycle / path / priority
# strip-set — querying the issue's present labels first so an absent label can
# never 422 the whole edit (issues #963/#967). The three call sites pass only the
# issue number, so the strip-set cannot drift.
#
# STRIP-SET CONTRACT (asserted by tests/test-finalize-issue-labels.sh):
#   IN  — all lifecycle labels (plan-pending, plan-reviewed, plan-approved,
#         in-progress, pr-open, manual-merge), all path labels (docs-only,
#         multi-task, quick-fix), all priority tiers (priority/P0..P3).
#   OUT — `merged` (the terminal marker render-status-table.sh reads — KEEP it),
#         non-pipeline type labels `bug`/`enhancement` (CHANGELOG signal read by
#         derive-pr-title.sh), and `tracker` (trackers are never merge-completed by these paths).
# The strip-set is hardcoded, NOT derived from doctor.sh's LABEL_TABLE — that
# table also holds EXCLUDED/LATER/HUMAN/BRAINSTORM triage labels that must NOT
# be stripped. A new lifecycle/path label registered later must be added to the
# STRIP_LABELS array below (and to the contract test).
#
# REFS-ONLY MODE (#1680): `--refs-only` is for a merged PR that only `Refs` the
# issue (a multi-round issue stays open for its next round). It strips ONLY the
# lifecycle subset (plan-pending, plan-reviewed, plan-approved, in-progress,
# pr-open, manual-merge), keeps path/priority labels for the next round, and
# NEVER adds `merged`. No present lifecycle label => no edit at all.
#
# Usage:
#   bash finalize-issue-labels.sh <issue> [--repo <owner/repo>] [--refs-only]
#
# Repo resolution order: --repo flag > $PIPELINE_REPO env > `gh repo view`
# current-repo (git remote) fallback (#888). One of these must resolve.
#
# Emits one audit line to stdout:
#   FINALIZED: issue=<N> labels=merged stripped=<count>
#   FINALIZED: issue=<N> labels=refs-only stripped=<count>   (--refs-only)
# where <count> is the ACTUAL number of strip-set labels removed (the present
# intersection size), not the strip-set size — and 0 on a combined-edit failure.
set -euo pipefail

REPO="${PIPELINE_REPO:-}"
ISSUE=""
REFS_ONLY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) REPO="$2"; shift 2 ;;
    --refs-only) REFS_ONLY=1; shift ;;
    -h|--help)
      echo "Usage: finalize-issue-labels.sh <issue> [--repo <owner/repo>] [--refs-only]" >&2
      exit 0 ;;
    -*)
      echo "finalize-issue-labels.sh: unknown arg: $1" >&2
      echo "Usage: finalize-issue-labels.sh <issue> [--repo <owner/repo>] [--refs-only]" >&2
      exit 2 ;;
    *)
      if [ -z "$ISSUE" ]; then ISSUE="$1"
      else
        echo "finalize-issue-labels.sh: unexpected extra arg: $1" >&2
        exit 2
      fi
      shift ;;
  esac
done

if [ -z "$ISSUE" ]; then
  echo "Usage: finalize-issue-labels.sh <issue> [--repo <owner/repo>] [--refs-only]" >&2
  exit 2
fi

# Repo resolution order: --repo flag > $PIPELINE_REPO env > pipeline.config
# (self-resolved) > gh's current-repo config (the git remote). The config tier
# self-resolves PIPELINE_REPO when the caller sourced pipeline.config but did
# not export it into this subshell (#1022); the `gh repo view` tier remains the
# final fallback (#888). The `--repo` flag (parsed above) still beats config.
if [ -z "$REPO" ]; then
  _fil_dir="$(dirname "${BASH_SOURCE[0]}")"
  if [ -f "${_fil_dir}/_resolve-config.sh" ]; then
    # shellcheck disable=SC1090,SC1091
    source "${_fil_dir}/_resolve-config.sh"
  fi
  REPO="${PIPELINE_REPO:-}"
fi
if [ -z "$REPO" ]; then
  REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null || true)"
fi
if [ -z "$REPO" ]; then
  echo "finalize-issue-labels.sh: PIPELINE_REPO (or --repo, or a gh-resolvable current repo) is required" >&2
  exit 2
fi

# The merge-completion strip-set — the single source of truth. priority/* is
# enumerated as the four literal tiers (priority/P0..P3) because
# `gh issue edit --remove-label` takes literal names, not globs.
STRIP_LABELS=(
  plan-pending plan-reviewed plan-approved in-progress pr-open manual-merge
  docs-only multi-task quick-fix
  priority/P0 priority/P1 priority/P2 priority/P3
)
# --refs-only strip-set: the lifecycle subset only (#1680).
REFS_ONLY_LABELS=(plan-pending plan-reviewed plan-approved in-progress pr-open manual-merge)
if [ "$REFS_ONLY" = 1 ]; then STRIP_LABELS=("${REFS_ONLY_LABELS[@]}"); fi

# Query the labels actually present, then strip ONLY the intersection with the
# strip-set. gh applies a combined `--remove-label` set all-or-nothing and 422s
# the WHOLE edit if ANY single target is already absent (issues #963/#967), so
# we never pass an absent label: we read the present labels first and remove only
# those that are both present AND in the strip-set. The intersection size IS the
# accurate `stripped=` count (no longer the fictitious hardcoded array length).
# PRESENT holds one present label per line; REMOVE_ARGS is the intersection.
PRESENT="$(gh issue view "$ISSUE" --repo "$REPO" --json labels --jq '.labels[].name' 2>/dev/null || true)"
REMOVE_ARGS=()
STRIPPED=0
for l in "${STRIP_LABELS[@]}"; do
  if printf '%s\n' "$PRESENT" | grep -qxF "$l"; then
    REMOVE_ARGS+=(--remove-label "$l")
    STRIPPED=$((STRIPPED + 1))
  fi
done

# --refs-only: remove-only edit, never `merged`; a failure is a WARN (exit 0).
if [ "$REFS_ONLY" = 1 ]; then
  if [ "$STRIPPED" -gt 0 ] && ! EDIT_ERR="$(gh issue edit "$ISSUE" --repo "$REPO" "${REMOVE_ARGS[@]}" 2>&1)"; then
    STRIPPED=0
    echo "WARN: finalize-issue-labels: refs-only strip failed for issue=${ISSUE} repo=${REPO}; labels may be stale. gh: ${EDIT_ERR}" >&2
  fi
  echo "FINALIZED: issue=${ISSUE} labels=refs-only stripped=${STRIPPED}"
  exit 0
fi

# Single edit: always add `merged`; remove only the present strip-set labels.
# Because every --remove-label target is known-present, this no longer 422s on
# absent labels. A genuine failure (bad repo, API error) still surfaces a WARN
# via the merged-only fallback so the strip is never silently swallowed (#888):
# the strip count resets to 0 (nothing was removed), and the fallback re-runs the
# `merged` add alone so the terminal marker is never dropped (idempotent re-run).
if ! gh issue edit "$ISSUE" --repo "$REPO" --add-label merged "${REMOVE_ARGS[@]}" 2>/dev/null; then
  STRIPPED=0
  EDIT_ERR="$(gh issue edit "$ISSUE" --repo "$REPO" --add-label merged 2>&1)" \
    && echo "WARN: finalize-issue-labels: combined add+strip failed for issue=${ISSUE} repo=${REPO}; applied 'merged' only, lifecycle labels may be stale." >&2 \
    || echo "WARN: finalize-issue-labels: label finalization failed for issue=${ISSUE} repo=${REPO}; labels may be stale. gh: ${EDIT_ERR}" >&2
fi

echo "FINALIZED: issue=${ISSUE} labels=merged stripped=${STRIPPED}"
