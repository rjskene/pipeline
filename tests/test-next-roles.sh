#!/bin/bash
# test-next-roles — next-resolve-role.sh and next-run-summary.sh in a scratch project with
# a stubbed `gh` (WP2 cases 1 to 6). The cases are in
# tests/fixtures/next-wp2/cases-{resolve,summary}.sh.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
FIX="$REPO_ROOT/tests/fixtures/next-wp2"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
source "$REPO_ROOT/tests/_lib/next-gh.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

next_repo "$T" || { echo "FAIL: no scratch project"; exit 1; }
next_gh_stub "$T"
P="$T/project"

# run <script> [VAR=value...] [-- <args>]: sets OUT, ERR and RC. RUN_CWD overrides the
# folder. A clean environment keeps the operator's PIPELINE_* out.
run() {
  local script="$1" vars=(); shift
  while [ $# -gt 0 ] && [ "$1" != -- ]; do vars+=("$1"); shift; done
  [ $# -eq 0 ] || shift
  OUT="$(cd "${RUN_CWD:-$P}" && env -i PATH="$T/bin:$PATH" HOME="$T" "${vars[@]}" \
    bash "$script" "$@" 2>"$T/err" </dev/null)"; RC=$?
  ERR="$(cat "$T/err")"
}

for part in resolve summary; do
  [ ! -f "$FIX/cases-$part.sh" ] || source "$FIX/cases-$part.sh"
done
next_done
