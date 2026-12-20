#!/bin/bash
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"
# Grep for any bare /<skill> reference across source tree, then filter out lines
# whose match is actually the namespaced form (pipeline:plan-issue, etc.) or a
# false-positive like pipeline.config, /tmp/pipeline-cleanup, pipeline-calib, skills/pipeline.
# filter_namespaced: stdin -> stdin; drops lines whose match is a namespaced form
# or a known false-positive. Never fails (|| true) so set -e/pipefail stay quiet.
filter_namespaced() {
  grep -vE 'pipeline:plan-issue|pipeline:classify-issue|pipeline:execute-issue-plan|pipeline:evaluate-issue-plan|pipeline:evaluate-issue-pr|pipeline:create-issues|pipeline:worktree-sync|pipeline:doctor|pipeline:status|pipeline:run|pipeline:fullsend|pipeline:campaign|pipeline:hotfix|pipeline:analyze-issues|pipeline:init|pipeline-lite:[a-z][a-z0-9-]*|pipeline:tokenomics|pipeline:visualize|pipeline:evolve|pipeline:\$\{SKILL\}|pipeline\.config|pipeline-cleanup|pipeline-calib|/tmp/pipeline|/pipeline/SKILL|skills/pipeline|/proc/sys|skills/plan-issue|scripts/plan-issue-|skills/classify-issue|skills/execute-issue-plan|scripts/execute-issue-plan-|scripts/evaluate-issue-plan-|skills/evaluate-issue-plan|skills/evaluate-issue-pr|skills/create-issues|skills/worktree-sync|skills/status|skills/fullsend|skills/hotfix|skills/evolve|claude-pipeline/pipeline|claude-pipeline-local/pipeline|<marketplace>/pipeline|rjskene/pipeline' || true
}

# Self-checks: the filter must recognise any pipeline-lite:<skill> as namespaced,
# but must still leave a bare /pipeline-lite reference visible.
if [ -n "$(printf '%s\n' 'README.md:1:run /pipeline-lite:create-issues' | filter_namespaced)" ]; then
  echo "FAIL: pipeline-lite:<skill> not recognised as namespaced"
  exit 1
fi
if [ -z "$(printf '%s\n' 'README.md:1:run /pipeline-lite now' | filter_namespaced)" ]; then
  echo "FAIL: bare /pipeline-lite not flagged"
  exit 1
fi

HITS=$(grep -rEn '/plan-issue|/classify-issue|/execute-issue-plan|/evaluate-issue-plan|/evaluate-issue-pr|/create-issues|/worktree-sync|/pipeline\b' \
  skills/ scripts/ hooks/ agents/ README.md CLAUDE.md 2>/dev/null \
  | filter_namespaced || true)
if [ -n "$HITS" ]; then
  echo "FAIL: non-namespaced slash-command references found:"
  echo "$HITS"
  exit 1
fi
echo "PASS: zero non-namespaced slash-command references"
