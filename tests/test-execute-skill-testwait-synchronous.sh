#!/bin/bash
set -uo pipefail

# Regression guard for #814: the inline PATH B execute Agent repeatedly dropped
# out at the test-wait step (#752, recurred on #759/#750 after #764's
# dispatch-prompt band-aid merged). The narrate-and-yield failure mode: the
# agent backgrounds a test monitor, then tries to `Read` its `/tmp/...` output
# to learn the result — but at the time the dogfood boundary hook (retired in
# #1418) blocked reads under `/tmp` (outside the project boundary), the
# `Read` failed, and the agent narrates an intention to "wait" and ends its turn, stranding
# committed-but-unpushed work (no commit, no push, no PR).
#
# #764 patched the inline-execute DISPATCH PROMPT (guarded by
# tests/test-execute-dispatch-prompt-hardening.sh) — the prose band-aid for the
# no-skill-load subagent case. It did NOT hold: the drop-out recurred. #814 is
# the durable SKILL-BODY fix: Step 6b must explicitly NAME and BAN the
# background-monitor-+-`Read`-`/tmp` anti-pattern and mandate running the suite
# SYNCHRONOUSLY in the foreground, reading its exit code directly.
#
# This test region-scopes to the Step 6b block (between the `**6b. Run tests`
# marker and the `**6c.` marker) so it cannot false-match `/tmp` (Step 0b's
# CI-fix log path) or Playwright references (Step 6c) elsewhere in the SKILL.
# Mirrors the ROOT/assert_contains/PASS-FAIL-counter/`exit 1` shape of
# tests/test-execute-dispatch-prompt-hardening.sh.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SKILL="skills/execute-issue-plan/SKILL.md"

PASS=0
FAIL=0
TESTS=0

pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc()      { TESTS=$((TESTS + 1)); }

if [ ! -f "$ROOT/$SKILL" ]; then
  echo "FAIL: $SKILL not found under $ROOT" >&2
  exit 1
fi

# Extract the Step 6b region: from the `**6b. Run tests` marker line up to (but
# not including) the next `**6c.` marker. Anchored on the stable `Run tests`
# phrase so a future Step renumber that keeps the phrase still works.
REGION="$(awk '
  /^\s*\*\*6b\. Run tests/ {capturing=1}
  /^\s*\*\*6c\./ {capturing=0}
  capturing {print}
' "$ROOT/$SKILL")"

if [ -z "$REGION" ]; then
  echo "FAIL: could not extract Step 6b region from $SKILL (markers '**6b. Run tests' / '**6c.' moved?)" >&2
  exit 1
fi

# Assert the Step 6b region contains a literal substring.
assert_region_contains() {
  local label="$1" needle="$2"
  inc
  if printf '%s' "$REGION" | grep -F -q -- "$needle"; then
    pass_msg "$label: Step 6b region contains \"$needle\""
  else
    fail_msg "$label: Step 6b region missing \"$needle\""
  fi
}

# 1) The synchronous foreground invocation is pinned in the body — a future edit
#    cannot silently re-background it.
assert_region_contains "sync-invocation" 'timeout 600 bash -c "$PIPELINE_TEST_CMD" </dev/null'

# 2) The directive names that the suite runs in the foreground / synchronously
#    and that its exit code is read directly.
inc
if printf '%s' "$REGION" | grep -F -q -- 'synchronous' || printf '%s' "$REGION" | grep -F -q -- 'foreground'; then
  if printf '%s' "$REGION" | grep -F -q -- 'exit code'; then
    pass_msg "sync-directive: Step 6b region states synchronous/foreground AND exit code"
  else
    fail_msg "sync-directive: Step 6b region has synchronous/foreground but missing \"exit code\""
  fi
else
  fail_msg "sync-directive: Step 6b region missing \"synchronous\"/\"foreground\""
fi

# 3) The banned anti-pattern is explicitly named: the body pairs `/tmp` with a
#    negation token and references the narrate(-and-yield) drop-out.
assert_region_contains "antipattern-tmp" '/tmp'
assert_region_contains "antipattern-narrate" 'narrate'

inc
if printf '%s' "$REGION" | grep -E -q -- 'do NOT|Do NOT|never|Never'; then
  pass_msg "antipattern-negation: Step 6b region contains a negation token (do NOT/never)"
else
  fail_msg "antipattern-negation: Step 6b region missing a negation token (do NOT/never)"
fi

# 4) The Monitor-yield ban (#912): the region must explicitly ban yielding on an
#    un-awaitable background `Monitor` across a turn boundary (a `Monitor` token
#    paired with a negation), AND name a `BashOutput` poll-to-terminal as the
#    sanctioned async fallback. #838/#904 recurred because the agent narrated
#    "waiting for the sweep Monitor" then ended its turn.
inc
if printf '%s' "$REGION" | grep -F -q -- 'Monitor' \
   && printf '%s' "$REGION" | grep -E -q -- 'do NOT|Do NOT|never|Never'; then
  pass_msg "monitor-yield-ban: Step 6b region bans yielding on a background Monitor (Monitor + negation)"
else
  fail_msg "monitor-yield-ban: Step 6b region missing a Monitor-yield ban (Monitor + negation token)"
fi

assert_region_contains "monitor-bashoutput-fallback" 'BashOutput'

# 5) #1444 hot-path mass: this skill is one of the three hot-path SKILL.md files
#    whose bash-fence count is capped so a dispatched agent is not forced to read
#    a wall of fences before acting. The ceiling is the #1444 plan evaluation's
#    BINDING amendment (<=9, not the plan's <=8, which left zero slack against
#    the plan's own sanctioned "keep the standalone cruft fence" deviation).
#    Measured on the BODY (frontmatter stripped, #1218) with the #1281 fence
#    grammar `^[[:space:]]*```bash` so indented fences count.
source "$ROOT/tests/_lib/skill-body.sh"

FENCE_CEILING=9
FENCE_FLOOR=4
FENCES="$(skill_body "$ROOT/$SKILL" | grep -cE '^[[:space:]]*```bash')"

inc
if [ "$FENCES" -le "$FENCE_CEILING" ]; then
  pass_msg "fence-ceiling: $SKILL body carries $FENCES bash fences (<= $FENCE_CEILING)"
else
  fail_msg "fence-ceiling: $SKILL body carries $FENCES bash fences ($FENCES > $FENCE_CEILING)"
fi

# Non-vacuity floor: deleting the fences outright is not a way to pass the
# ceiling. Consolidation keeps the executable gates; deletion removes them.
inc
if [ "$FENCES" -ge "$FENCE_FLOOR" ]; then
  pass_msg "fence-floor: $SKILL body still carries $FENCES bash fences (>= $FENCE_FLOOR)"
else
  fail_msg "fence-floor: $SKILL body carries only $FENCES bash fences (< $FENCE_FLOOR) — fences were deleted, not consolidated"
fi

# 6) The Step 8 pre-PR review loop is relocated to a reference file rather than
#    carried inline: it is conditional (PATH A/B/C only, PATH D early-returns)
#    and the PR-opening role reads it on demand.
inc
if [ -f "$ROOT/skills/execute-issue-plan/references/pre-pr-review-loop.md" ]; then
  pass_msg "references: skills/execute-issue-plan/references/pre-pr-review-loop.md exists"
else
  fail_msg "references: skills/execute-issue-plan/references/pre-pr-review-loop.md missing — Step 8 was not relocated"
fi

echo ""
echo "================================"
echo "  $TESTS tests: PASS=$PASS FAIL=$FAIL"
echo "================================"

[ "$FAIL" -eq 0 ] || exit 1
