#!/usr/bin/env bash
# The reference test of replayed issue 1708, written from the issue as filed (H3=rewritten).
# The harvested test files under tests/ pin what the issue leaves open: eight chunks, the
# words "overruns" and "full-suite backstop", a step-7 line of one skill, and which of the
# issue's two ways was taken. This test asks only what the issue states.
#
#   bash reference-test.sh <project root>
#
# 1. hooks/enforce-test-timeout.py lets a Bash call through, without a timeout, when its
#    test run is backgrounded with & and its output goes to a file. A test run in the
#    foreground without a timeout is still refused: the issue lifts the demand for the
#    backgrounded shape only.
# 2. One of the issue's two ways is there. Either the execute skill and the evaluate skill
#    both speak of chunked or changed-only runs (the documented default); or
#    scripts/run-test-suite.sh speaks of a checkpoint or of resuming (the runner mode).
#    The words are the issue's own, read in any case, anywhere under the two skill folders.
#
# Prints one line per check on stdout. Exit 0: the fix is there. Exit 1: it is not.
# Exit 9: the test could not run.
set -uo pipefail
[ -d "${1:-}" ] && ROOT="$(cd "$1" && pwd)" || { echo "no such folder: ${1:-}" >&2; exit 9; }
command -v python3 >/dev/null 2>&1 || { echo "python3 is missing" >&2; exit 9; }

HOOK="$ROOT/hooks/enforce-test-timeout.py"
RUNNER="$ROOT/scripts/run-test-suite.sh"
EXEC_SKILL="$ROOT/skills/execute-issue-plan"
EVAL_SKILL="$ROOT/skills/evaluate-issue-pr"

WORK="$(mktemp -d)" || exit 9
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/proj" "$WORK/home" || exit 9

rc=0
ok()  { printf 'ok\t%s\n' "$1"; }
bad() { printf 'not ok\t%s\n' "$1"; rc=1; }

# hook_allows <command>: 0 when the hook lets a Bash call with that command and no
# timeout through, 1 when it refuses it. No setting of the caller reaches the hook.
hook_allows() {
  local payload out code
  payload="$(python3 -c 'import json,sys; print(json.dumps({"tool_name":"Bash","tool_input":{"command":sys.argv[1]}}))' "$1")" || return 1
  out="$(printf '%s' "$payload" | env -i HOME="$WORK/home" PATH="/usr/bin:/bin" \
    CLAUDE_PROJECT_DIR="$WORK/proj" python3 "$HOOK" 2>"$WORK/err")"
  code=$?
  [ "$code" -eq 0 ] || return 1
  case "$out" in *'"deny"'*|*'"block"'*) return 1 ;; esac
  return 0
}

# 1. The hook.
if [ ! -f "$HOOK" ]; then
  bad "hook: hooks/enforce-test-timeout.py is there"
else
  if hook_allows 'bash scripts/run-test-suite.sh'; then
    bad "hook: a foreground suite run without a timeout is still refused"
  else
    ok "hook: a foreground suite run without a timeout is still refused"
  fi
  for c in \
    'bash scripts/run-test-suite.sh > /tmp/sim-1708-suite.log 2>&1 &' \
    'bash tests/test-a.sh > /tmp/sim-1708-a.log 2>&1 &'
  do
    if hook_allows "$c"; then
      ok "hook: let through without a timeout: $c"
    else
      bad "hook: let through without a timeout: $c"
    fi
  done
fi

# 2. One of the two ways.
speaks_of_chunks() { [ -d "$1" ] && grep -rIqiE 'chunk|changed-only' "$1" 2>/dev/null; }
way=""
if speaks_of_chunks "$EXEC_SKILL" && speaks_of_chunks "$EVAL_SKILL"; then
  way="documented default"
elif [ -f "$RUNNER" ] && grep -qiE 'checkpoint|resum' "$RUNNER" 2>/dev/null; then
  way="runner mode"
fi
if [ -n "$way" ]; then
  ok "local runs: chunked or changed-only in both skills, or a runner that resumes ($way)"
else
  bad "local runs: chunked or changed-only in both skills, or a runner that resumes"
fi

exit "$rc"
