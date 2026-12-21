#!/usr/bin/env bash
# Test: the pre-PR verification SKILL prose wires in the cross-cutting-guards
# aggregator (scripts/check-cross-cutting-guards.sh) across the three stages that
# perform pre-PR / pre-greenlight verification (#1132).
#
# Mirror of tests/test-execute-issue-plan-config-drift-step9.sh.
#
# The aggregator is the FAST always-run floor that catches diff-independent
# repo invariants even when only an affected-tests subset was verified. Each
# stage that can open/merge a PR must invoke it so a dispatched subagent that
# never loads the skill body still runs it (defense-in-depth).
#
# Asserts:
#  (a) skills/execute-issue-plan/SKILL.md references 'check-cross-cutting-guards.sh'
#      inside Step 9 (the Open a pull request block).
#  (b) skills/execute-issue-plan/SKILL.md carries an ALWAYS-RUN note: the
#      cross-cutting guards subset runs pre-PR even when only an affected-tests
#      subset was verified.
#  (c) the pr-eval path reaches the aggregator through a two-link chain (#1445):
#      scripts/pr-eval-preflight.sh references it AND skills/evaluate-issue-pr/SKILL.md
#      references scripts/pr-eval-preflight.sh.
#  (d) skills/fullsend/SKILL.md references 'check-cross-cutting-guards.sh' in its
#      dispatch-site verification directives.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

EXECUTE_SKILL="$ROOT/skills/execute-issue-plan/SKILL.md"
PREVAL_SKILL="$ROOT/skills/evaluate-issue-pr/SKILL.md"
# The execute dispatch contract lives in fullsend's dispatch-routing reference (#1725).
FULLSEND_SKILL="$ROOT/skills/fullsend/references/dispatch-routing.md"

PASS=0
FAIL=0
TESTS=0

pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc()      { TESTS=$((TESTS + 1)); }

for f in "$EXECUTE_SKILL" "$PREVAL_SKILL" "$FULLSEND_SKILL"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: required SKILL.md not found: $f" >&2
    exit 1
  fi
done

REF="check-cross-cutting-guards.sh"

# --- (a) execute-issue-plan Step 9 references the aggregator ---
#
# Extract Step 9 region: from "9. **Open a pull request" up to (but not
# including) "10. **Mark as pr-open" (same window as the config-drift mirror).
inc
STEP9="$(awk '/^9\. \*\*Open a pull request/{f=1} /^10\. \*\*Mark as pr-open/{f=0} f' "$EXECUTE_SKILL")"
if [ -z "$STEP9" ]; then
  fail_msg "could not extract Step 9 region from execute-issue-plan/SKILL.md"
elif grep -qF "$REF" <<<"$STEP9"; then
  pass_msg "execute-issue-plan Step 9 references $REF"
else
  fail_msg "execute-issue-plan Step 9 does NOT reference $REF"
fi

# --- (b) execute-issue-plan has the ALWAYS-RUN note ---
#
# Accept the note anywhere in the skill body: it must tie the cross-cutting
# guards to running pre-PR even when only an affected-tests subset was verified.
# Match a line that mentions the aggregator/cross-cutting guards AND an
# always-run qualifier (always-run / always run / even when).
inc
if _gq="$(grep -niE 'cross-cutting' "$EXECUTE_SKILL")" && grep -qiE 'always[- ]run|always|even when|regardless' <<<"$_gq"; then
  pass_msg "execute-issue-plan carries the cross-cutting always-run note"
elif _gq="$(grep -iE 'always[- ]run|even when only|regardless of' "$EXECUTE_SKILL")" && grep -qiF "$REF" <<<"$_gq"; then
  pass_msg "execute-issue-plan carries the cross-cutting always-run note"
else
  fail_msg "execute-issue-plan missing always-run note for the cross-cutting guards subset"
fi

# --- (c) the pr-eval path still reaches the aggregator, via a TWO-LINK CHAIN ---
#
# #1445 moved the pr-eval-time aggregator call out of the evaluator's Phase 2
# and into scripts/pr-eval-preflight.sh, which the orchestrator runs BEFORE any
# evaluator dispatch (fullsend Step 7) and which the evaluator re-runs itself
# when no preflight line is in its prompt. The guard follows the wiring to its
# new home instead of being deleted: BOTH links must hold, so this arm is not
# weaker than the single grep it replaces — it fails if either the preflight
# stops invoking the aggregator or the evaluator stops invoking the preflight.
# The executable layer under it is tests/test-pr-eval-preflight.sh case 17
# (a stubbed aggregator exiting 1 -> `PREFLIGHT=block REASON=guards`).
PREFLIGHT_SCRIPT="$ROOT/scripts/pr-eval-preflight.sh"
PREFLIGHT_REF="pr-eval-preflight.sh"

inc
if [ ! -f "$PREFLIGHT_SCRIPT" ]; then
  fail_msg "scripts/pr-eval-preflight.sh does not exist — the pr-eval aggregator chain has no first link"
elif grep -qF "$REF" "$PREFLIGHT_SCRIPT"; then
  pass_msg "link 1: scripts/pr-eval-preflight.sh references $REF"
else
  fail_msg "link 1: scripts/pr-eval-preflight.sh does NOT reference $REF (the pr-eval aggregator call was dropped, not relocated)"
fi

inc
if grep -qF "$PREFLIGHT_REF" "$PREVAL_SKILL"; then
  pass_msg "link 2: evaluate-issue-pr references $PREFLIGHT_REF"
else
  fail_msg "link 2: evaluate-issue-pr does NOT reference $PREFLIGHT_REF (pre-greenlight wiring missing)"
fi

# --- (d) fullsend dispatch directives reference the aggregator ---
inc
if grep -qF "$REF" "$FULLSEND_SKILL"; then
  pass_msg "fullsend dispatch directives reference $REF"
else
  fail_msg "fullsend does NOT reference $REF in its dispatch-site verification directives"
fi

echo ""
echo "================================"
echo "  $TESTS tests: PASS=$PASS FAIL=$FAIL"
echo "================================"

[ "$FAIL" -eq 0 ] || exit 1
