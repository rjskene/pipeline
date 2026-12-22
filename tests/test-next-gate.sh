#!/bin/bash
# test-next-gate — the gate wrapper auto-merge-gate.sh, fullsend-block-merge.sh, and the
# two copied merge scripts running on both, in a scratch project with a stubbed `gh` (WP6
# cases 7 and 8). The cases are in tests/fixtures/next-wp6/gate/cases-*.sh; the helpers
# they share are in project.sh there.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
FIX="$REPO_ROOT/tests/fixtures/next-wp6/gate"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
source "$REPO_ROOT/tests/_lib/next-gh.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home"; mkdir -p "$HOME"

source "$FIX/project.sh"
for part in arms calls lock block merge; do
  # `source` would only warn.
  [ -f "$FIX/cases-$part.sh" ] || { next_check - "cases-$part.sh is there, with its cases" false; continue; }
  source "$FIX/cases-$part.sh"
done
next_done
