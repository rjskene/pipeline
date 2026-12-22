#!/bin/bash
# build-next-plugin — assemble the copied part of plugins/next/ (the
# `pipeline-next` plugin) from its sources in this repository. The plugin cache
# copies the folder and does not follow symlinks, so shared files are COPIED in
# and committed; CI runs `--check` to fail on drift. Same method as
# scripts/build-lite-plugin.sh.
#
# Usage:
#   bash scripts/build-next-plugin.sh           # assemble (idempotent)
#   bash scripts/build-next-plugin.sh --check   # exit 1 + `STALE: <dest>` on drift
#
# Ownership: build writes and prunes only the paths in the ledger
# `plugins/next/.assembled`. Everything else under plugins/next/ is hand-written,
# including the files that replace a root script at the same name (HAND_WRITTEN).
#
# Exit codes: 0 fresh/built, 1 stale (--check), 2 missing source / bad entry / bad usage.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
LEDGER="$NEXT/.assembled"

# Named here because tests/test-plan-issue-namespace.sh takes the name after a slash for
# a slash command without its plugin prefix.
REBASE_CHECK=evaluate-issue-pr-rebase-check.sh

# <source (repo-relative)>|<dest (relative to plugins/next)>, copied verbatim.
ASSEMBLY=(
  # Worktree
  "scripts/setup-worktree.sh|scripts/setup-worktree.sh"
  "scripts/cleanup-worktree.sh|scripts/cleanup-worktree.sh"
  "hooks/enforce-base-branch.py|hooks/enforce-base-branch.py"
  # Labels
  "scripts/transition-issue.sh|scripts/transition-issue.sh"
  "scripts/finalize-issue-labels.sh|scripts/finalize-issue-labels.sh"
  # Trust
  "scripts/plan-issue-trust-gate.sh|scripts/plan-issue-trust-gate.sh"
  "scripts/refuse-untrusted-opener.sh|scripts/refuse-untrusted-opener.sh"
  "scripts/filter-trusted-comments.sh|scripts/filter-trusted-comments.sh"
  "scripts/fetch-issue-attachments.sh|scripts/fetch-issue-attachments.sh"
  "hooks/enforce-comment-trust.py|hooks/enforce-comment-trust.py"
  # Scheduling
  "scripts/plan-waves.sh|scripts/plan-waves.sh"
  "scripts/_extract-body-paths.sh|scripts/_extract-body-paths.sh"
  "scripts/select-plan-comment.sh|scripts/select-plan-comment.sh"
  "scripts/plan-campaign.sh|scripts/plan-campaign.sh"
  # Usage (usage-gate.sh itself is hand-written: it loads pipeline.config, then runs this core)
  "scripts/usage-gate.sh|scripts/_usage-gate-core.sh"
  "scripts/arm-usage-resume-cron.sh|scripts/arm-usage-resume-cron.sh"
  # Preflight
  "scripts/pr-eval-preflight.sh|scripts/pr-eval-preflight.sh"
  "scripts/check-branch-cruft.sh|scripts/check-branch-cruft.sh"
  # Merge (auto-merge-gate.sh itself is hand-written: a wrapper around this core)
  "scripts/auto-merge-gate.sh|scripts/_auto-merge-gate-core.sh"
  "scripts/fullsend-merge-loop.sh|scripts/fullsend-merge-loop.sh"
  "scripts/await-pr-checks.sh|scripts/await-pr-checks.sh"
  "scripts/fullsend-merge-green.sh|scripts/fullsend-merge-green.sh"
  "scripts/fullsend-merge-rebase.sh|scripts/fullsend-merge-rebase.sh"
  "scripts/$REBASE_CHECK|scripts/$REBASE_CHECK"
  "scripts/detect-merge-overlap.sh|scripts/detect-merge-overlap.sh"
  "scripts/_fullsend-resolve-pr.sh|scripts/_fullsend-resolve-pr.sh"
  "scripts/check-conventional-title.sh|scripts/check-conventional-title.sh"
  "scripts/check-capability-refusal.sh|scripts/check-capability-refusal.sh"
  # Models
  "scripts/_high-uncertainty-match.sh|scripts/_high-uncertainty-match.sh"
  "scripts/_effort.sh|scripts/_effort.sh"
  # Other hooks and the modules every hook imports
  "hooks/check-ci-skip-markers.py|hooks/check-ci-skip-markers.py"
  "hooks/enforce-test-timeout.py|hooks/enforce-test-timeout.py"
  "hooks/permission-bridge.py|hooks/permission-bridge.py"
  "hooks/subagent_log_utils.py|hooks/subagent_log_utils.py"
  "hooks/command_mask.py|hooks/command_mask.py"
  "hooks/_pipeline_config.py|hooks/_pipeline_config.py"
  "hooks/_deny_log.py|hooks/_deny_log.py"
  # Helpers
  "scripts/_logging.sh|scripts/_logging.sh"
  "scripts/_resolve-config.sh|scripts/_resolve-config.sh"
  "scripts/_helper-parallel.sh|scripts/_helper-parallel.sh"
  "scripts/_pr-closes-issue.sh|scripts/_pr-closes-issue.sh"
  "scripts/lib/repo-contract-setup.sh|scripts/lib/repo-contract-setup.sh"
)

# Replaced at the same name by a hand-written file: never a dest.
HAND_WRITTEN=(
  "scripts/usage-gate.sh"
  "scripts/auto-merge-gate.sh"
  "scripts/fullsend-block-merge.sh"
  "scripts/fullsend-clear-block-label.sh"
  "scripts/check-cross-cutting-guards.sh"
)

MODE=build
case "${1:-}" in
  "") ;;
  --check) MODE=check ;;
  *) echo "usage: bash scripts/build-next-plugin.sh [--check]" >&2; exit 2 ;;
esac

cd "$REPO_ROOT"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

# Copy every entry into the staging tree.
missing=0
DESTS=()
for entry in "${ASSEMBLY[@]}"; do
  IFS='|' read -r src dest <<< "$entry"
  if [ ! -f "$src" ]; then
    echo "MISSING-SOURCE: $src" >&2
    missing=1
    continue
  fi
  for hand in "${HAND_WRITTEN[@]}"; do
    [ "$dest" != "$hand" ] || { echo "HAND-WRITTEN: $dest is not a copy ($src)" >&2; exit 2; }
  done
  mkdir -p "$STAGE/$(dirname "$dest")"
  cp "$src" "$STAGE/$dest"
  DESTS+=("$dest")
done
[ "$missing" = 0 ] || exit 2

printf '%s\n' "${DESTS[@]}" | LC_ALL=C sort -u > "$STAGE/.assembled"

# Previous ledger entries no longer assembled are orphans (pruned by build).
# Unsafe entries (absolute, `..`) are ignored — the ledger never escapes NEXT.
ORPHANS=()
if [ -f "$LEDGER" ]; then
  while IFS= read -r old; do
    [ -z "$old" ] && continue
    case "$old" in /*|*..*) continue ;; esac
    # A copy that became hand-written leaves the ledger, not the folder.
    printf '%s\n' "${HAND_WRITTEN[@]}" | grep -xF -- "$old" >/dev/null && continue
    grep -qxF -- "$old" "$STAGE/.assembled" || ORPHANS+=("$old")
  done < "$LEDGER"
fi

if [ "$MODE" = check ]; then
  stale=0
  for dest in "${DESTS[@]}"; do
    if ! cmp -s "$STAGE/$dest" "$NEXT/$dest"; then
      echo "STALE: $dest"; stale=1
    fi
  done
  for old in "${ORPHANS[@]:-}"; do
    [ -z "$old" ] && continue
    echo "STALE: $old"; stale=1
  done
  if ! cmp -s "$STAGE/.assembled" "$LEDGER"; then
    echo "STALE: .assembled"; stale=1
  fi
  if [ "$stale" = 1 ]; then
    echo "plugins/next is stale against its sources — run: bash scripts/build-next-plugin.sh"
    exit 1
  fi
  echo "build-next-plugin: fresh"
  exit 0
fi

mkdir -p "$NEXT"
for dest in "${DESTS[@]}"; do
  if ! cmp -s "$STAGE/$dest" "$NEXT/$dest"; then
    mkdir -p "$NEXT/$(dirname "$dest")"
    cp "$STAGE/$dest" "$NEXT/$dest"
    echo "assembled: $dest"
  fi
done
for old in "${ORPHANS[@]:-}"; do
  [ -z "$old" ] && continue
  rm -f "$NEXT/$old"
  # Drop now-empty parent dirs, never NEXT itself.
  d="$(dirname "$old")"
  while [ "$d" != "." ] && rmdir "$NEXT/$d" 2>/dev/null; do d="$(dirname "$d")"; done
  echo "pruned: $old"
done
cmp -s "$STAGE/.assembled" "$LEDGER" || cp "$STAGE/.assembled" "$LEDGER"
echo "build-next-plugin: ok"
