#!/usr/bin/env bash
# #1462 — plan-eval executable verification runs EXISTING artifacts only.
#
# Shape checks on the `## Executable verification` section of
# skills/evaluate-issue-plan/SKILL.md (tokens only, no prose pinning):
#   1. the section carries the `not-executed: proposed artifact` token;
#   2. the plan-eval scope bullet (clause (b)) contains `never`;
#   3. a write-arm sentence names `--dry-run` or `fixture`.

set -u
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
SKILL="$REPO_ROOT/skills/evaluate-issue-plan/SKILL.md"

PASS=0
FAIL=0
pass_msg() { echo "PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "FAIL: $1"; FAIL=$((FAIL + 1)); }

section=$(awk '/^## Executable verification/{f=1; print; next} f && /^## /{exit} f' "$SKILL")
if [ -n "$section" ]; then
  pass_msg "found ## Executable verification section"
else
  fail_msg "## Executable verification section missing"
fi

if grep -qF 'not-executed: proposed artifact' <<<"$section"; then
  pass_msg "section carries the 'not-executed: proposed artifact' token"
else
  fail_msg "section lacks the 'not-executed: proposed artifact' token"
fi

# clause_b_has_never <scope-line> — true when clause (b) itself contains `never`.
# Slices clause (b) first (text from `(b)` to its first sentence end) so a later
# `never` elsewhere in the bullet cannot satisfy the check.
clause_b_has_never() {
  local clause
  clause=$(sed -E 's/.*\(b\)//; s/\. .*//' <<<"$1")
  grep -qE '[Nn]ever' <<<"$clause"
}

scope=$(grep -F '**Scope at plan-eval time.**' <<<"$section")
if [ -z "$scope" ]; then
  fail_msg "scope-at-plan-eval-time bullet missing"
elif clause_b_has_never "$scope"; then
  pass_msg "clause (b) of the scope bullet contains 'never'"
else
  fail_msg "clause (b) of the scope bullet lacks 'never'"
fi

# Negative control: deleting the clause-(b) "never materialise" rule must fail the check.
mutated=$(sed -E 's/never materiali[sz]e[^.]*deleted after//' <<<"$scope")
if [ "$mutated" = "$scope" ]; then
  fail_msg "negative control vacuous: mutation removed nothing from the scope bullet"
elif ! clause_b_has_never "$mutated"; then
  pass_msg "negative control: clause (b) check fails once the 'never materialise' rule is deleted"
else
  fail_msg "negative control: clause (b) check still passes after the 'never materialise' rule is deleted"
fi

writearm=$(grep -iE 'write[- ]arm' <<<"$section")
if [ -z "$writearm" ]; then
  fail_msg "no write-arm sentence in section"
elif grep -qE -- '--dry-run|fixture' <<<"$writearm"; then
  pass_msg "write-arm sentence names --dry-run or fixture"
else
  fail_msg "write-arm sentence names neither --dry-run nor fixture"
fi

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
