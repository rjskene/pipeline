#!/bin/bash
set -uo pipefail
#
# tests/test-prompt-history-phrasing.sh — prompts state present-tense rules.
#
# Skill bodies are prompts: a rule reads as a rule, not as a change log
# ("since #N", "as of #N", "now", "retired the ..."), and pressure markers
# ("(mandatory)", bold "ALWAYS", "NEVER" caps) add no information to a rule the
# agent already must follow. This guard pins the absence of each removed
# phrasing at its site, and the plain `## Wave plan` heading.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo ""; echo "-- $1 --"; }

# absent <repo-relative file> <literal needle>
absent() {
  local f="$ROOT/$1" n="$2"
  if [ ! -f "$f" ]; then fail_msg "$1 missing"; return; fi
  if grep -qF -- "$n" "$f"; then
    fail_msg "$1 still carries '$n' (line $(grep -nF -- "$n" "$f" | head -1 | cut -d: -f1))"
  else
    pass_msg "$1 carries no '$n'"
  fi
}

scenario "P1: history phrasing is gone"
absent skills/status/SKILL.md 'since #1485'
absent skills/status/SKILL.md 'As of #416'
absent skills/status/SKILL.md 'now surfaces'
absent skills/status/references/housekeeping.md 'Routing is now'
absent skills/tokenomics/SKILL.md 'retired the split-role'
absent skills/tokenomics/SKILL.md 'since #1420'
absent skills/tokenomics/SKILL.md 'after #1420'

scenario "P2: pressure markers are gone"
absent skills/fullsend/SKILL.md '(mandatory)'
absent skills/fullsend/SKILL.md '**ALWAYS pass'
absent skills/doctor/SKILL.md 'NEVER overwrites'
absent skills/doctor/SKILL.md 'ALWAYS in'

scenario "P3: 'pre-think' is gone from skills/; '## Wave plan' is a plain heading"
HITS="$(grep -rnF 'pre-think' "$ROOT/skills" || true)"
if [ -z "$HITS" ]; then pass_msg "no 'pre-think' under skills/"; else fail_msg "'pre-think' under skills/: $(printf '%s' "$HITS" | cut -c1-200)"; fi
if grep -qx '## Wave plan' "$ROOT/skills/fullsend/SKILL.md"; then
  pass_msg "fullsend carries the exact heading '## Wave plan'"
else
  fail_msg "fullsend lacks the exact heading '## Wave plan'"
fi

scenario "P4: every relocated fullsend block stays reachable from the body"
# Each block moved out of skills/fullsend/SKILL.md keeps its bold label in the
# receiving reference; the body keeps ONE line naming both the reference file
# and that label, so the orchestrator knows to read it. Pairs: <file>|<label>.
FS="$ROOT/skills/fullsend/SKILL.md"
FS_BODY="$(awk 'NR==1 && /^---$/ {fm=1; next} fm && /^---$/ {fm=0; next} !fm' "$FS")"
for pair in \
  'dispatch-routing.md|Dispatch prompt contract' \
  'dispatch-routing.md|Plan gate' \
  'dispatch-routing.md|Split dispatch' \
  'dispatch-routing.md|Inline execute dispatch prompt contract' \
  'post-dispatch-verification.md|Per-dispatch clean-main attribution' \
  'pr-eval-preflight.md|Inline PR-eval dispatch prompt contract' \
  'auto-merge-gate.md|block-base-mismatch'; do
  ref="${pair%%|*}"; label="${pair#*|}"
  # Capture first: under pipefail an early-exiting `grep -q` can SIGPIPE the producer.
  REF_LINES="$(grep -F -- "references/$ref" <<<"$FS_BODY" || true)"
  if grep -qF -- "**$label**" <<<"$REF_LINES"; then
    pass_msg "fullsend body points at references/$ref **$label**"
  else
    fail_msg "fullsend body has no line naming both references/$ref and **$label** — the moved block is unreachable"
  fi
  if grep -qF -- "**$label" "$ROOT/skills/fullsend/references/$ref"; then
    pass_msg "references/$ref carries the **$label** block"
  else
    fail_msg "references/$ref lacks the **$label** block the body points at"
  fi
done

scenario "P5: the status body points at its references"
for ref in references/housekeeping.md references/status-table.md; do
  if grep -qF -- "$ref" "$ROOT/skills/status/SKILL.md"; then
    pass_msg "status body names $ref"
  else
    fail_msg "status body does not name $ref — the relocated detail is unreachable"
  fi
done

echo ""
echo "=============================="
echo "  PASS: $PASS   FAIL: $FAIL"
echo "=============================="
[ "$FAIL" -eq 0 ]
