#!/bin/bash
set -uo pipefail

# Regression guard: planner and plan evaluator confine fixed-name temp files to
# a per-issue scratch dir (SCRATCH=), and the fullsend dispatcher relays that dir
# into the plan and plan-eval prompts. Concurrent planners otherwise collide on
# shared names (e.g. t.json) in the session scratchpad.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PLAN="$ROOT/skills/plan-issue/SKILL.md"
EVAL="$ROOT/skills/evaluate-issue-plan/SKILL.md"
ROUTING="$ROOT/skills/fullsend/references/dispatch-routing.md"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo "--- $1"; }

# has_all <file> <needle>... -> one "missing '<needle>'" line per absent needle.
has_all() {
  local f="$1"; shift
  local n
  for n in "$@"; do
    grep -qF -- "$n" "$f" || echo "missing '$n'"
  done
}

# line_has_all <file> <line-regex> <needle>... -> checks the first matching line.
line_has_all() {
  local f="$1" re="$2"; shift 2
  local line n
  line="$(grep -m1 -- "$re" "$f" || true)"
  if [ -z "$line" ]; then echo "missing line '$re'"; return; fi
  for n in "$@"; do
    case "$line" in
      *"$n"*) ;;
      *) echo "missing '$n'" ;;
    esac
  done
}

report() {
  local label="$1" out="$2"
  if [ -z "$out" ]; then pass_msg "$label"; else fail_msg "$label: $out"; fi
}

scenario "S1 plan-issue carries the per-issue scratch rule"
report "S1 plan-issue SCRATCH rule" \
  "$(has_all "$PLAN" 'SCRATCH=' '.claude/scratch/plan-<N>/' 'session scratchpad')"

scenario "S2 evaluate-issue-plan carries the per-issue scratch rule"
report "S2 evaluate-issue-plan SCRATCH rule" \
  "$(has_all "$EVAL" 'SCRATCH=' '.claude/scratch/plan-eval-<N>/' 'session scratchpad')"

scenario "S3 dispatch-routing relays SCRATCH= into plan and plan-eval prompts"
report "S3a plan dispatch prompt contract relays SCRATCH=" \
  "$(line_has_all "$ROUTING" '^\*\*Dispatch prompt contract\.\*\*' 'SCRATCH=' '.claude/scratch/plan-<N>')"
report "S3b plan-eval terminal contract relays SCRATCH=" \
  "$(line_has_all "$ROUTING" '^\*\*Plan-eval terminal contract' 'SCRATCH=' '.claude/scratch/plan-eval-<N>')"

scenario "S4 negative control: contract line without SCRATCH= is rejected"
FIX="$(mktemp -d)"
trap 'rm -rf "$FIX"' EXIT
printf '%s\n' '**Dispatch prompt contract.** terminal states only' > "$FIX/routing-1704.md"
out="$(line_has_all "$FIX/routing-1704.md" '^\*\*Dispatch prompt contract\.\*\*' 'SCRATCH=' '.claude/scratch/plan-<N>')"
case "$out" in
  *"missing 'SCRATCH='"*) pass_msg "S4 fixture without SCRATCH= reported missing" ;;
  *) fail_msg "S4 fixture without SCRATCH= not rejected (got: '$out')" ;;
esac

echo
echo "PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ] || exit 1
