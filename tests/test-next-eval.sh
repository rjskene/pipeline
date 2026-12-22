#!/bin/bash
# test-next-eval — the pr-eval context file, the evaluator's fix allowance and the
# verdict comment, in a scratch project with a stubbed `gh` (WP6 cases 1 to 6). The cases
# are in tests/fixtures/next-wp6/cases-{context,post}.sh; the gate has test-next-gate.sh.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
FIX="$REPO_ROOT/tests/fixtures/next-wp6"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
source "$REPO_ROOT/tests/_lib/next-gh.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

# run <script> [VAR=value...] [-- <args>]: sets OUT, ERR and RC. RUN_CWD overrides the
# folder, $P by default. A clean environment keeps the operator's PIPELINE_* out.
run() {
  local script="$1" vars=(); shift
  while [ $# -gt 0 ] && [ "$1" != -- ]; do vars+=("$1"); shift; done
  [ $# -eq 0 ] || shift
  OUT="$(cd "${RUN_CWD:-$P}" && env -i PATH="$T/$PART/bin:$PATH" HOME="$T" "${vars[@]}" \
    bash "$script" "$@" 2>"$T/err" </dev/null)"; RC=$?
  ERR="$(cat "$T/err")"
}

# Each part has its own scratch project ($P) and gh stub, both under $T/$PART.
for PART in context post; do
  [ -f "$FIX/cases-$PART.sh" ] || { next_check - "cases-$PART.sh is there, with its cases" false; continue; }
  next_repo "$T/$PART" || { echo "FAIL: no scratch project"; exit 1; }
  next_gh_stub "$T/$PART"
  P="$T/$PART/project"
  source "$FIX/cases-$PART.sh"
done
next_done
