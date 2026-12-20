#!/bin/bash
set -uo pipefail
#
# tests/test-prompt-audit-stale-items.sh — stale prompt prose stays removed (#1724).
#
#   1  agents/tdd-implementer.md `description:` no longer claims every PATH C
#      task dispatches it; names PIPELINE_PATH_C_FANOUT and PATH D instead

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

# Case 1: tdd-implementer description.
desc="$(grep -m1 '^description:' "$ROOT/agents/tdd-implementer.md")"
if printf '%s' "$desc" | grep -qF 'every task dispatched on PATH C'; then
  fail_msg "1: tdd-implementer description still claims every PATH C task"
else
  pass_msg "1: tdd-implementer description drops the every-PATH-C claim"
fi
for tok in PIPELINE_PATH_C_FANOUT 'PATH D'; do
  if printf '%s' "$desc" | grep -qF -- "$tok"; then
    pass_msg "1: tdd-implementer description names $tok"
  else
    fail_msg "1: tdd-implementer description does not name $tok"
  fi
done

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
