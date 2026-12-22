#!/bin/bash
# test-next-authoring — how pipeline-next writes issues (WP3): the body validator and the
# template, and the skills create-issues, repro and consolidate with the repro agent.
# A skill's commands are tested by running the fences of the skill file itself, their
# placeholders filled in, against a stubbed `gh`. The cases are in
# tests/fixtures/next-wp3/cases-*.sh; each builds what it needs under $T.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
FIX="$REPO_ROOT/tests/fixtures/next-wp3"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
source "$REPO_ROOT/tests/_lib/next-gh.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
unset CLAUDE_PLUGIN_ROOT CLAUDE_PROJECT_DIR

for part in "$FIX"/cases-*.sh; do
  source "$part"
done
next_done
