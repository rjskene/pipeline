#!/bin/bash
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DOC="$REPO_ROOT/docs/release-cadence.md"
CLAUDE_MD="$REPO_ROOT/CLAUDE.md"
PASS=0; FAIL=0
assert() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1"; FAIL=$((FAIL+1)); fi; }

# Two-branch model with release-please — content lives in docs/release-cadence.md
assert "Release cadence header exists" "grep -qE '^# Release cadence' '$DOC'"
assert "mentions release-please" "grep -qiE 'release-please' '$DOC'"
assert "documents auto Release PR on push to main" "grep -qE 'Release PR.*main|main.*Release PR' '$DOC'"
assert "documents plugin reload note retained" "grep -qE '/plugin (un)?install pipeline@claude-pipeline' '$DOC'"
assert "describes staging as dev trunk" "grep -qiE 'staging[^\\n]*dev trunk|dev trunk[^\\n]*staging' '$DOC'"
assert "mentions merge-based back-sync to staging" "grep -qiE 'merges the release commit onto staging' '$DOC'"

# Branches section is kept in CLAUDE.md (load-bearing rule)
assert "CLAUDE.md Branches section mentions staging" "grep -qE '\`staging\`' '$CLAUDE_MD'"
assert "CLAUDE.md Branches section mentions main" "grep -qE '\`main\`' '$CLAUDE_MD'"
assert "CLAUDE.md points to docs/release-cadence.md" "grep -q 'docs/release-cadence.md' '$CLAUDE_MD'"

# Legacy pre-#106 manual ritual must stay gone (check both files)
assert "removes 'release/vX.Y.Z' branch ritual (docs)" "! grep -qE 'release/vX\\.Y\\.Z' '$DOC'"
assert "removes 'chore/sync-vX.Y.Z-to-staging' wording (docs)" "! grep -qE 'chore/sync-vX\\.Y\\.Z-to-staging' '$DOC'"
assert "removes 'release/vX.Y.Z' branch ritual (claude.md)" "! grep -qE 'release/vX\\.Y\\.Z' '$CLAUDE_MD'"
assert "removes 'chore/sync-vX.Y.Z-to-staging' wording (claude.md)" "! grep -qE 'chore/sync-vX\\.Y\\.Z-to-staging' '$CLAUDE_MD'"

# Where the checks of the Release PR are: on its commit (release 0.27.3 showed it)
WORKFLOW="$REPO_ROOT/.github/workflows/release-please.yml"
# holds <text> [<file>] — the file (the release document) has the text as it stands.
holds() { grep -qF -- "$1" "${2:-$DOC}"; }
assert "the release checks are read from the commit" "holds 'gh run watch <run-id> --exit-status' && holds '--event workflow_dispatch --commit' && holds '/check-runs'"
assert "the first wait of step 4 is not gh pr checks" "! holds 'Wait for the checks on the Release PR' && holds '\`no checks reported\`'"
assert "the way out waits with gh pr checks" "holds 'the checks of that run do show on the PR: wait for them with' && holds '\`gh pr checks <n> --watch\`'"
assert "the merge names the checked commit" "holds '--merge --match-head-commit <sha>' && holds 'prints the commit'"
assert "the document does not say the checks show on the Release PR" "! holds 'those checks show on the Release PR' && holds 'on the commit and not on the Release PR'"
assert "the release auto-merge is said to read the pull request" "holds 'reads the PR, not the commit' && ! holds 'Release PR whose checks are all green'"
assert "the release workflow says where its checks are" "! holds 'its checks show on the PR' '$WORKFLOW' && holds 'its checks are on the commit, not on the PR' '$WORKFLOW'"

# What the release session does when the run of the release commit is red
assert "the head is read after the release-please run has ended" "holds 'has ended well' && holds 'commits/main --jq .sha' && holds '--workflow release-please.yml --commit <head-of-main> --json status,conclusion' && holds 'Until then the Release PR may still be at the commit it had before that push'"
assert "a red run is not merged and its cause is read" "holds 'When the run is red,** do not merge' && holds 'gh run view <run-id> --log-failed'"
assert "a flake is re-run once on the same commit" "holds 'gh run rerun <run-id> --failed' && holds 'a run that is red twice has a real cause' && holds 'starts no run for a commit that has one'"
assert "a real cause is fixed on staging and promoted again" "holds 'a second promotion PR (step 2)' && holds 'The Release PR stays open all the while' && holds 'push nothing to its branch' && holds 'report what it says to the lead'"
assert "the release session does not write the fix" "holds 'not the release session' && holds 'keeps its lease, reports the failed case to the lead'"

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
