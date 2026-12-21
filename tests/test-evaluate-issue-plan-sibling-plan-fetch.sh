#!/usr/bin/env bash
# #1756 — plan-eval Step 1 tells the evaluator to read sibling/dependency plans
# with the same fetch-plan helper (a `gh issue view --comments` read is
# hook-blocked by the comment-trust hook).
#
# check_step1 <file>:
#   (a) the `1. **Fetch` heading line carries `sibling/dependency plans too`;
#   (b) the first ```bash fence after it invokes evaluate-issue-plan-fetch-plan.sh.

set -u
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
SKILL="$REPO_ROOT/skills/evaluate-issue-plan/SKILL.md"

PASS=0
FAIL=0
pass_msg() { echo "PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "FAIL: $1"; FAIL=$((FAIL + 1)); }

check_step1() {
  local file="$1" heading fence
  heading=$(grep -E '^1\. \*\*Fetch' "$file")
  if [ "$(grep -cE '^1\. \*\*Fetch' "$file")" != 1 ]; then
    echo "  step-1 heading: expected exactly one '1. **Fetch' line" >&2
    return 1
  fi
  if ! grep -qF 'sibling/dependency plans too' <<<"$heading"; then
    echo "  step-1 heading lacks 'sibling/dependency plans too' clause" >&2
    return 1
  fi
  fence=$(awk '/^1\. \*\*Fetch/{h=1; next} h && /^ *```bash/{f=1; next} f && /^ *```/{exit} f' "$file")
  if ! grep -qF 'scripts/evaluate-issue-plan-fetch-plan.sh' <<<"$fence"; then
    echo "  first bash fence after step-1 heading lacks evaluate-issue-plan-fetch-plan.sh" >&2
    return 1
  fi
  return 0
}

[ -f "$SKILL" ] || { echo "FAIL: skill file missing: $SKILL"; exit 1; }

# S1 — live skill carries the clause bound to the fetch-plan fence.
if check_step1 "$SKILL"; then
  pass_msg "S1: Step 1 heading names sibling/dependency plans and binds to the fetch-plan fence"
else
  fail_msg "S1: Step 1 sibling/dependency-plan clause missing"
fi

# S2 — negative control: deleting the clause must fail check_step1.
TMP=$(mktemp "${TMPDIR:-/tmp}/test-1756-sibling.XXXXXX")
trap 'rm -f "$TMP"' EXIT
sed 's#sibling/dependency plans too##' "$SKILL" > "$TMP"
if check_step1 "$TMP" 2>/dev/null; then
  fail_msg "S2: negative control — check_step1 still passes with the clause deleted"
else
  pass_msg "S2: negative control — check_step1 fails once the clause is deleted"
fi

echo "---"
echo "Passed: $PASS  Failed: $FAIL"
[ "$FAIL" -eq 0 ]
