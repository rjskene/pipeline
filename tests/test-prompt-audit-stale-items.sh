#!/bin/bash
set -uo pipefail
#
# tests/test-prompt-audit-stale-items.sh — stale prompt prose stays removed (#1724).
#
#   1  agents/tdd-implementer.md `description:` no longer claims every PATH C
#      task dispatches it; names PIPELINE_PATH_C_FANOUT and PATH D instead
#   2  skills/hotfix/SKILL.md carries no stale TODO(#655)
#   3  skills/init/SKILL.md drops the model-default history parenthetical and
#      keeps the `=sonnet` opt-down rule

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

# Case 2: hotfix stale TODO.
if grep -qF 'TODO(#655)' "$ROOT/skills/hotfix/SKILL.md"; then
  fail_msg "2: skills/hotfix/SKILL.md still carries TODO(#655)"
else
  pass_msg "2: skills/hotfix/SKILL.md carries no TODO(#655)"
fi

# Case 3: init model-default history.
INIT="$ROOT/skills/init/SKILL.md"
for needle in '#1420/#1428' 'two-agent execute lane'; do
  if grep -qF -- "$needle" "$INIT"; then
    fail_msg "3: skills/init/SKILL.md still carries '$needle'"
  else
    pass_msg "3: skills/init/SKILL.md drops '$needle'"
  fi
done
if grep -qF '=sonnet' "$INIT"; then
  pass_msg "3: skills/init/SKILL.md keeps the =sonnet opt-down rule"
else
  fail_msg "3: skills/init/SKILL.md lost the =sonnet opt-down rule"
fi

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
