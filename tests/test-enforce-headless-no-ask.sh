#!/bin/bash
set -uo pipefail

# Tests for hooks/enforce-headless-no-ask.py (issue #1722).
#
# Headless mode (PIPELINE_HEADLESS, env first, then pipeline.config) is on by
# default since #1785: the PreToolUse hook denies the AskUserQuestion tool
# (exit 2) and points at the headless contract's named defaults. Every other
# tool, an explicit `false`, and any malformed event stay exit 0.

HOOK="$(cd "$(dirname "$0")/.." && pwd)/hooks/enforce-headless-no-ask.py"

PASS=0
FAIL=0

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT
ERR="$WORKDIR/err.txt"

ASK='{"session_id":"s1","tool_name":"AskUserQuestion","tool_input":{"questions":[]}}'
BASH_CALL='{"session_id":"s1","tool_name":"Bash","tool_input":{"command":"ls"}}'

# expect <want-rc> <description> <stdin> <config-line> [ENV=value...]
expect() {
  local want="$1" desc="$2" payload="$3" config="$4" rc
  shift 4
  printf '%s\n' "$config" > "$WORKDIR/pipeline.config"
  printf '%s' "$payload" | env -u PIPELINE_HEADLESS CLAUDE_PROJECT_DIR="$WORKDIR" \
    PIPELINE_LOGS_ENABLED=false "$@" python3 "$HOOK" >/dev/null 2>"$ERR"
  rc=$?
  # A deny must be the hook's own: python exits 2 on a missing file too.
  if [ "$rc" = "$want" ] && { [ "$want" != 2 ] || grep -qF 'HEADLESS-DEFAULT' "$ERR"; }; then
    echo "  PASS: exit $want ($desc)"; PASS=$((PASS + 1))
  else
    echo "  FAIL: $desc: expected exit $want, got $rc; stderr=$(cat "$ERR")"; FAIL=$((FAIL + 1))
  fi
}

expect 2 "env true denies the ask tool" "$ASK" "" PIPELINE_HEADLESS=true
expect 2 "config true, env unset" "$ASK" 'PIPELINE_HEADLESS="true"  # unattended'
expect 2 "knob unset" "$ASK" ""
expect 0 "config false, env unset" "$ASK" 'PIPELINE_HEADLESS="false"'
expect 0 "env false" "$ASK" "" PIPELINE_HEADLESS=false
expect 0 "env false over config true" "$ASK" 'PIPELINE_HEADLESS="true"' PIPELINE_HEADLESS=false
expect 0 "another tool" "$BASH_CALL" "" PIPELINE_HEADLESS=true
expect 0 "malformed JSON" "{not json" "" PIPELINE_HEADLESS=true
expect 0 "non-object JSON" "[]" "" PIPELINE_HEADLESS=true

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] || exit 1
