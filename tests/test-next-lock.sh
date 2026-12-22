#!/bin/bash
# test-next-lock — next-lock.sh in a scratch project with a stubbed `gh`, and the text of
# the acceptance agent (WP4). The cases are in tests/fixtures/next-wp4/cases-*.sh; the
# helpers they share are in project.sh there.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
FIX="$REPO_ROOT/tests/fixtures/next-wp4"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
source "$REPO_ROOT/tests/_lib/next-gh.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home"; mkdir -p "$HOME"

source "$FIX/project.sh"
for part in record verify manifest agent; do
  next_has "$FIX/cases-$part.sh" && source "$FIX/cases-$part.sh"
done
next_done
