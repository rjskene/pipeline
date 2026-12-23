#!/bin/bash
# test-next-run — intake, waves, the step script and status of a run, in scratch projects
#
# Usage: test-next-run.sh [<part>...]   a part is intake, waves, step or status; default all.
# The step part takes minutes and the suite stops a file after 300 seconds. So in the suite this
# file leaves it out, and test-next-run-step-<k>.sh runs a quarter of it each (STEP_SLICE=k/4).
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
FIX="$REPO_ROOT/tests/fixtures/next-wp7"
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

# here: what a script or a played agent would change if it worked in this repository and not in
# its scratch project. All worktrees share the config, and git writes to it without a word.
here() { git -C "$REPO_ROOT" rev-parse HEAD; git -C "$REPO_ROOT" config --local --get-regexp '^(user|core)[.]'; }
BEFORE="$(here)"

if [ $# -eq 0 ]; then
  set -- intake waves step status
  [ -z "${PIPELINE_TEST_SUITE_RUN:-}" ] || set -- intake waves status
fi
# Each part has its own scratch project ($P) and gh stub, both under $T/$PART.
for PART in "$@"; do
  next_repo "$T/$PART" || { echo "FAIL: no scratch project"; exit 1; }
  next_gh_stub "$T/$PART"
  P="$T/$PART/project"
  next_has "$FIX/cases-$PART.sh" || continue
  ENDED=""; source <(cat "$FIX/cases-$PART.sh"; printf '\nENDED=1\n')
  [ -n "$ENDED" ] || next_check - "cases-$PART.sh runs to its end" false
done
next_check - "no part changed the commit, the identity or the core settings of this repository" '[ "$(here)" = "$BEFORE" ]'
next_done
