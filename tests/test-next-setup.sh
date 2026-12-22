#!/bin/bash
# test-next-setup — next-doctor.sh and next-init.sh in a scratch project with a
# stubbed `gh` and `claude` (WP1 cases 3 to 5). The cases are in
# tests/fixtures/next-wp1/cases-{doctor,init}.sh; each builds what it needs under $T.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
FIX="$REPO_ROOT/tests/fixtures/next-wp1"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
source "$REPO_ROOT/tests/_lib/next-gh.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home"; mkdir -p "$HOME/.claude"
unset CLAUDE_CODE_EFFORT_LEVEL CLAUDE_CODE_SUBAGENT_MODEL CLAUDE_CODE_SUBAGENT_MODEL_FORCE CLAUDE_PLUGIN_ROOT CLAUDE_PROJECT_DIR

for part in doctor init; do
  next_has "$FIX/cases-$part.sh" && source "$FIX/cases-$part.sh"
done
next_done
