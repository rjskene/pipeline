#!/usr/bin/env bash
# evaluate-issue-pr-checks.sh — evaluate-issue-pr Step 4 (Phase 2): typecheck
# plus a CI-aware test run, in one call.
#
# The CI verdict comes from the dispatched PREFLIGHT= line (scripts/
# pr-eval-preflight.sh already read the settled statusCheckRollup); this helper
# never queries the rollup itself — that row would arm hooks/enforce-ci-wait.py.
#   green rollup (PREFLIGHT=ok + REASON=none|mergeable, PIPELINE_CI_CHECK_ENABLED
#   not false) -> skip the full local PIPELINE_TEST_CMD re-run.
#   anything else -> run tests locally, scoped to the touched shell tests
#   (tests/test*.sh) from the PR diff, each run as bash. Fixtures and other
#   non-test files under tests/ are never run. A touched non-shell test
#   (e.g. tests/test_x.py), or no touched test at all -> the full
#   PIPELINE_TEST_CMD (the repo's own runner owns non-shell tests).
# Run it at most once per eval, in the foreground — never via run_in_background
# (no overlapping or duplicate full-suite sweeps).
set -uo pipefail

usage() {
  cat <<'USAGE'
Usage: evaluate-issue-pr-checks.sh <PR> --preflight "<PREFLIGHT line>"

Typecheck (only when PIPELINE_TYPECHECK_CMD is set), then tests:
  [PREFLIGHT issue=#<N>] PREFLIGHT=ok REASON=none|mergeable
                                      -> prints the green-rollup skip line
  any other line, or CI checks off    -> run tests locally: touched shell tests
                                         (tests/test*.sh, timeout 300 each);
                                         a touched non-shell test, or none
                                         touched -> the full PIPELINE_TEST_CMD
Env: PIPELINE_REPO, PIPELINE_TEST_CMD, PIPELINE_TYPECHECK_CMD,
     PIPELINE_CI_CHECK_ENABLED (default true).
USAGE
}

PR=""
PREFLIGHT_LINE=""
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --preflight) PREFLIGHT_LINE="${2:-}"; shift 2 ;;
    *) PR="$1"; shift ;;
  esac
done
[ -n "$PR" ] || { usage >&2; exit 2; }

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/_resolve-config.sh
[ -f "$SELF_DIR/_resolve-config.sh" ] && source "$SELF_DIR/_resolve-config.sh"
# Tests run with no PIPELINE_* but the PIPELINE_TEST_CMD-style runner knobs (CI parity):
# the config sourced above is for this helper's own reads only.
# shellcheck source=scripts/_scrub-pipeline-env.sh
. "$SELF_DIR/_scrub-pipeline-env.sh"

# (a) typecheck
if [ -n "${PIPELINE_TYPECHECK_CMD:-}" ]; then
  $PIPELINE_TYPECHECK_CMD 2>&1 | head -50
else
  echo "typecheck: skipped (PIPELINE_TYPECHECK_CMD unset)"
fi

# (b) tests
# Read the verdict by PREFLIGHT= token, not position: the fullsend wrapper
# prefixes `PREFLIGHT issue=#<N>` before it.
PF_VERDICT=$(sed -nE 's/.*PREFLIGHT=([a-z]+).*/\1/p' <<<"$PREFLIGHT_LINE")
PF_REASON=${PREFLIGHT_LINE##*REASON=}; PF_REASON=${PF_REASON%% *}
ROLLUP_GREEN=false
case "$PF_VERDICT:$PF_REASON" in
  ok:none|ok:mergeable) ROLLUP_GREEN=true ;;
esac
if [ "$ROLLUP_GREEN" = "true" ] && [ "${PIPELINE_CI_CHECK_ENABLED-true}" = "true" ]; then
  echo "CI: green rollup — trusting CI suite verdict; skipping full local PIPELINE_TEST_CMD re-run"
  exit 0
fi

# Fallback — not green, no CI, or CI checks disabled: run tests locally.
CHANGED=$(gh pr diff "$PR" --repo "${PIPELINE_REPO:-}" --name-only || true)
# Touched shell tests: direct children of a tests dir named test*.sh (fixtures
# in subdirs never match).
SHELL_TESTS=$(grep -E '(^|/)tests?/test[^/]*\.sh$' <<<"$CHANGED" || true)
# Touched non-shell tests (test_x.py, x_test.go, ...) outside fixtures: the
# repo's own runner owns them, never bash.
OTHER_TESTS=$(grep -E '(^|/)tests?/' <<<"$CHANGED" | grep -vE '(^|/)fixtures/' \
  | grep -E '(^|/)(test[^/]*|[^/]*_test)\.[A-Za-z0-9]+$' | grep -vE '\.sh$' || true)
RC=0
if [ -n "$SHELL_TESTS" ] && [ -z "$OTHER_TESTS" ]; then
  while IFS= read -r t; do
    [ -f "$t" ] || continue
    ( scrub_pipeline_env; timeout 300 bash "$t" </dev/null ) || { RC=1; echo "FAILED: $t"; }
  done <<< "$SHELL_TESTS"
else
  _TEST_CMD="${PIPELINE_TEST_CMD:?PIPELINE_TEST_CMD unset}"
  ( scrub_pipeline_env; timeout 600 bash -c "$_TEST_CMD" </dev/null ) 2>&1 | tail -30
  RC=${PIPESTATUS[0]}
fi
exit "$RC"
