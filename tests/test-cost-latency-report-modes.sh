#!/bin/bash
set -uo pipefail
#
# Tests for scripts/cost-latency-report.sh, part 2: Scenarios 42-53
# (--emit-day-json, large captures, role splits, --by-session). Split out of
# tests/test-cost-latency-report.sh (Scenarios 1-41) by #1763 so the two halves
# run in parallel. Same static fixture dir, fixture mode only, no live `gh`.
#

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
HELPER="$REPO_ROOT/scripts/cost-latency-report.sh"
FIXTURE_DIR="$REPO_ROOT/tests/fixtures/cost-latency-report"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

inc_scenario() { echo ""; echo "-- $1 --"; }

# --- Scenario 42: --emit-day-json per-day aggregate mode (#832) ---
# Builds a 2-day fixture window. Day 2026-05-31 has two PRICED opus records
# (input-only + output-only) plus one UNPRICED (model:"") record; Day
# 2026-06-01 has one PRICED opus record plus one explicit usage_complete:false
# lower-bound (excluded from totals but flips the floor flag). Issue 250 is the
# in-window LOC join (PR 150, loc 10).
inc_scenario "Scenario 42: --emit-day-json per-day aggregates (#832)"
TMP42="$(mktemp -d)"
printf '%s\n' '[{"number":150,"title":"feat: day-json","additions":7,"deletions":3,"body":"Closes #250","mergedAt":"2026-05-31T12:00:00Z","labels":[]}]' > "$TMP42/prs.json"
printf '%s\n' '{"number":150,"additions":7,"deletions":3,"comments":[]}' > "$TMP42/pr-150.json"
printf '%s\n' '{"number":250,"labels":[],"comments":[]}' > "$TMP42/issue-250.json"
{ echo '{"schema_version":1,"issue":"250","stage":"plan","session_id":"s42a","model":"claude-opus-4-8","agent_kind":"inline","usage_complete":true,"record_key":"K42A","ts_start":"2026-05-31T09:00:00Z","tokens":{"input":1000,"output":0,"cache_creation":0,"cache_read":0,"total":1000},"duration_ms":1000}'
  echo '{"schema_version":1,"issue":"250","stage":"execute","session_id":"s42b","model":"claude-opus-4-8","agent_kind":"inline","usage_complete":true,"record_key":"K42B","ts_start":"2026-05-31T10:00:00Z","tokens":{"input":0,"output":2000,"cache_creation":0,"cache_read":0,"total":2000},"duration_ms":1000}'
  echo '{"schema_version":1,"issue":"250","stage":"pr-eval","session_id":"s42c","model":"","agent_kind":"inline","usage_complete":true,"record_key":"K42C","ts_start":"2026-05-31T11:00:00Z","tokens":{"input":500,"output":0,"cache_creation":0,"cache_read":0,"total":500},"duration_ms":1000}'
  echo '{"schema_version":1,"issue":"250","stage":"execute","session_id":"s42d","model":"claude-opus-4-8","agent_kind":"inline","usage_complete":true,"record_key":"K42D","ts_start":"2026-06-01T10:00:00Z","tokens":{"input":4000,"output":0,"cache_creation":0,"cache_read":0,"total":4000},"duration_ms":1000}'
  echo '{"schema_version":1,"issue":"250","stage":"execute","session_id":"s42e","model":"claude-opus-4-8","agent_kind":"inline","usage_complete":false,"record_key":"K42E","ts_start":"2026-06-01T11:00:00Z","tokens":{"input":9999,"output":0,"cache_creation":0,"cache_read":0,"total":9999},"duration_ms":1000}'
} > "$TMP42/capture.jsonl"

DJ42="$(bash "$HELPER" --fixture "$TMP42" --emit-day-json --since 2026-05-31 --until 2026-06-01 2>/dev/null)"
DJ42_RC=$?
if [ "$DJ42_RC" -eq 0 ]; then pass_msg "--emit-day-json exits 0"; else fail_msg "--emit-day-json exited non-zero (rc=$DJ42_RC)"; fi

if printf '%s' "$DJ42" | jq -se 'length==2' >/dev/null 2>&1; then
  pass_msg "--emit-day-json emits valid JSON Lines, 2 day objects"
else
  fail_msg "--emit-day-json expected 2 JSON-Lines day objects (got: $(printf '%s' "$DJ42" | head -3))"
fi

# Schema-key presence on the first day object.
KEYS42="$(printf '%s' "$DJ42" | head -1 | jq -r '[paths(scalars==null or true)] | length' 2>/dev/null)"
if printf '%s' "$DJ42" | head -1 | jq -e '
    has("date") and has("n") and (.tokens|has("input") and has("output") and has("cache_creation") and has("cache_read") and has("total"))
    and (.per_n|has("input") and has("output") and has("cache_creation") and has("cache_read") and has("total"))
    and has("active_loc") and has("per_loc")
    and has("priced_n")
    and (.cost|has("input") and has("output") and has("cache_creation") and has("cache_read") and has("total"))
    and has("cost_per_n") and has("cost_per_loc") and has("usage_complete_floor")' >/dev/null 2>&1; then
  pass_msg "day object carries the full schema keys"
else
  fail_msg "day object missing schema keys (got: $(printf '%s' "$DJ42" | head -1))"
fi

dj_field() { printf '%s' "$DJ42" | jq -r --arg d "$1" 'select(.date==$d) | '"$2" 2>/dev/null; }

# Day 2026-05-31: 3 records (2 priced + 1 unpriced); tokens.total=1000+2000+500=3500; priced_n=2.
if [ "$(dj_field 2026-05-31 '.n')" = "3" ]; then pass_msg "05-31 n==3 (all records incl. unpriced)"; else fail_msg "05-31 n expected 3, got $(dj_field 2026-05-31 '.n')"; fi
if [ "$(dj_field 2026-05-31 '.tokens.total')" = "3500" ]; then pass_msg "05-31 tokens.total==3500"; else fail_msg "05-31 tokens.total expected 3500, got $(dj_field 2026-05-31 '.tokens.total')"; fi
# tokens.input sums ALL records (priced + unpriced): 1000 (K42A) + 500 (K42C unpriced) = 1500.
if [ "$(dj_field 2026-05-31 '.tokens.input')" = "1500" ]; then pass_msg "05-31 tokens.input==1500 (incl. unpriced)"; else fail_msg "05-31 tokens.input expected 1500, got $(dj_field 2026-05-31 '.tokens.input')"; fi
if [ "$(dj_field 2026-05-31 '.tokens.output')" = "2000" ]; then pass_msg "05-31 tokens.output==2000"; else fail_msg "05-31 tokens.output expected 2000, got $(dj_field 2026-05-31 '.tokens.output')"; fi
if [ "$(dj_field 2026-05-31 '.priced_n')" = "2" ]; then pass_msg "05-31 priced_n==2 (excludes model:\"\")"; else fail_msg "05-31 priced_n expected 2, got $(dj_field 2026-05-31 '.priced_n')"; fi
if [ "$(dj_field 2026-05-31 '.usage_complete_floor')" = "false" ]; then pass_msg "05-31 usage_complete_floor==false (clean day)"; else fail_msg "05-31 floor expected false, got $(dj_field 2026-05-31 '.usage_complete_floor')"; fi
# cost.total = 1000/1e6*5 + 2000/1e6*25 = 0.005 + 0.05 = 0.055
if awk -v c="$(dj_field 2026-05-31 '.cost.total')" 'BEGIN{exit !(c>0.054 && c<0.056)}'; then pass_msg "05-31 cost.total ~= 0.055"; else fail_msg "05-31 cost.total expected ~0.055, got $(dj_field 2026-05-31 '.cost.total')"; fi
# active_loc: issue 250 has records on 05-31, loc=10 → active_loc=10
if [ "$(dj_field 2026-05-31 '.active_loc')" = "10" ]; then pass_msg "05-31 active_loc==10 (issue 250 LOC join)"; else fail_msg "05-31 active_loc expected 10, got $(dj_field 2026-05-31 '.active_loc')"; fi

# Day 2026-06-01: usage_complete:false record excluded from totals (4000 only); floor flips true.
if [ "$(dj_field 2026-06-01 '.n')" = "1" ]; then pass_msg "06-01 n==1 (lower-bound excluded from substrate)"; else fail_msg "06-01 n expected 1, got $(dj_field 2026-06-01 '.n')"; fi
if [ "$(dj_field 2026-06-01 '.tokens.total')" = "4000" ]; then pass_msg "06-01 tokens.total==4000 (lower-bound excluded)"; else fail_msg "06-01 tokens.total expected 4000, got $(dj_field 2026-06-01 '.tokens.total')"; fi
if [ "$(dj_field 2026-06-01 '.usage_complete_floor')" = "true" ]; then pass_msg "06-01 usage_complete_floor==true (day still has a lower-bound)"; else fail_msg "06-01 floor expected true, got $(dj_field 2026-06-01 '.usage_complete_floor')"; fi
rm -rf "$TMP42"

# --- Scenario 43: --history renders the persisted store, no gh (#832) ---
inc_scenario "Scenario 43: --history render mode (#832)"
TMP43="$(mktemp -d)"
STORE43="$TMP43/tokenomics-history.jsonl"
{ echo '{"date":"2026-05-30","n":4,"tokens":{"input":100,"output":50,"cache_creation":0,"cache_read":200,"total":350},"per_n":{"input":25,"output":12.5,"cache_creation":0,"cache_read":50,"total":87.5},"active_loc":40,"per_loc":{"input":2.5,"output":1.25,"cache_creation":0,"cache_read":5,"total":8.75},"priced_n":4,"cost":{"input":0.0015,"output":0.00375,"cache_creation":0,"cache_read":0.0003,"total":0.00555},"cost_per_n":0.0013875,"cost_per_loc":0.000138,"usage_complete_floor":false}'
  echo '{"date":"2026-05-31","n":2,"tokens":{"input":1000,"output":2000,"cache_creation":0,"cache_read":0,"total":3000},"per_n":{"input":500,"output":1000,"cache_creation":0,"cache_read":0,"total":1500},"active_loc":null,"per_loc":null,"priced_n":2,"cost":{"input":0.015,"output":0.15,"cache_creation":0,"cache_read":0,"total":0.165},"cost_per_n":0.0825,"cost_per_loc":null,"usage_complete_floor":true}'
} > "$STORE43"
HIST43="$(bash "$HELPER" --history "$STORE43" 2>/dev/null)"
HIST43_RC=$?
if [ "$HIST43_RC" -eq 0 ]; then pass_msg "--history exits 0"; else fail_msg "--history exited non-zero (rc=$HIST43_RC)"; fi
if grep -qi 'HISTORY (persisted per-day)' <<<"$HIST43"; then pass_msg "--history prints the HISTORY table header"; else fail_msg "--history missing HISTORY header"; fi
if grep -q '2026-05-30' <<<"$HIST43" && grep -q '2026-05-31' <<<"$HIST43"; then pass_msg "--history renders one row per stored day"; else fail_msg "--history missing a stored day row"; fi
# null per_loc / cost_per_loc render as --
if _gq="$(printf '%s' "$HIST43" | grep -E '2026-05-31')" && grep -q -- '--' <<<"$_gq"; then pass_msg "--history renders null per-LOC as --"; else fail_msg "--history did not render null per-LOC as --"; fi
# Absent store → graceful empty notice, exit 0, no gh.
HIST43B="$(bash "$HELPER" --history "$TMP43/does-not-exist.jsonl" 2>/dev/null)"
HIST43B_RC=$?
if [ "$HIST43B_RC" -eq 0 ]; then pass_msg "--history absent store exits 0 (graceful)"; else fail_msg "--history absent store exited non-zero (rc=$HIST43B_RC)"; fi
if grep -qi 'no persisted store' <<<"$HIST43B"; then pass_msg "--history absent store prints empty notice"; else fail_msg "--history absent store missing empty notice (got: $HIST43B)"; fi
rm -rf "$TMP43"

# --- Scenario 44: --help documents --emit-day-json + --history (#832) ---
inc_scenario "Scenario 44: --help documents --emit-day-json + --history (#832)"
HELP44="$(bash "$HELPER" --help 2>&1 || true)"
if grep -q -- '--emit-day-json' <<<"$HELP44"; then pass_msg "--help documents --emit-day-json"; else fail_msg "--help missing --emit-day-json"; fi
if grep -q -- '--history' <<<"$HELP44"; then pass_msg "--help documents --history"; else fail_msg "--help missing --history"; fi

# --- Scenario 45: --tokenomics split-role red/green cost split (#1098) ---
# Under --tokenomics, emit a role-split table (red vs green vs single) reading
# the new schema-v1 `role` field. Records with no `role` bucket as `single`.
#   RED   (opus,   output 1,000,000) → $25.00
#   GREEN (sonnet, output 1,000,000) → $15.00
# Assert: the role-split section renders a 'red' row with $25 and a 'green' row
# with $15; the section is ABSENT (or carries no red/green rows) without
# split-role records; and DEFAULT (no --tokenomics) output never shows it.
inc_scenario "Scenario 45: --tokenomics split-role red/green cost split (#1098)"

TMP45="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP45/" 2>/dev/null
# One eligible PATH B feature PR → issue #245 with a split-role RED + GREEN pair.
printf '%s\n' '[
  {"number":145,"title":"feat: split-role cost split issue","additions":300,"deletions":100,"body":"Closes #245","mergedAt":"2026-05-13T12:00:00Z","labels":[]}
]' > "$TMP45/prs.json"
printf '%s\n' '{"number":145,"additions":300,"deletions":100,"comments":[]}' > "$TMP45/pr-145.json"
printf '%s\n' '{"number":245,"labels":[],"comments":[]}' > "$TMP45/issue-245.json"
{
  echo '{"schema_version":1,"issue":"245","stage":"execute","session_id":"s45r","model":"claude-opus-4-8","role":"red","agent_kind":"inline","record_key":"K245R","tokens":{"input":0,"output":1000000,"cache_read":0,"cache_creation":0,"total":1000000},"duration_ms":1000}'
  echo '{"schema_version":1,"issue":"245","stage":"execute","session_id":"s45g","model":"claude-sonnet-4-6","role":"green","agent_kind":"inline","record_key":"K245G","tokens":{"input":0,"output":1000000,"cache_read":0,"cache_creation":0,"total":1000000},"duration_ms":2000}'
} > "$TMP45/capture.jsonl"

# Default (no --tokenomics): NO role-split table.
DEF45="$(bash "$HELPER" --fixture "$TMP45" 2>/dev/null)"
if grep -qiE 'ROLE.*(SPLIT|cost)' <<<"$DEF45"; then
  fail_msg "default output (no --tokenomics) leaked a ROLE split table"
else
  pass_msg "default output has no role-split table (gated behind --tokenomics)"
fi

TOK45="$(bash "$HELPER" --fixture "$TMP45" --tokenomics 2>/dev/null)"

# Role-split section header present under --tokenomics.
if grep -qiE 'ROLE.*(SPLIT|cost)' <<<"$TOK45"; then
  pass_msg "--tokenomics renders a split-role cost table"
else
  fail_msg "--tokenomics missing split-role cost table header"
fi

# Locate the role-split block (after its header) so 'red'/'green' rows don't
# collide with any other table that might happen to contain those words.
ROLE_BLOCK45="$(printf '%s\n' "$TOK45" | awk 'BEGIN{IGNORECASE=1} /ROLE/{f=1} f')"
RED_ROW45="$(printf '%s\n' "$ROLE_BLOCK45" | grep -E '^red[[:space:]]*\|' | head -1)"
GREEN_ROW45="$(printf '%s\n' "$ROLE_BLOCK45" | grep -E '^green[[:space:]]*\|' | head -1)"

if [ -n "$RED_ROW45" ]; then
  pass_msg "role-split table has a 'red' row"
else
  fail_msg "role-split table missing 'red' row (block: $ROLE_BLOCK45)"
fi
if [ -n "$GREEN_ROW45" ]; then
  pass_msg "role-split table has a 'green' row"
else
  fail_msg "role-split table missing 'green' row (block: $ROLE_BLOCK45)"
fi

# The red row carries its $25.00 (opus output) and green its $15.00 (sonnet output).
case "$RED_ROW45" in
  *25*) pass_msg "role-split 'red' row carries its priced \$ (25)" ;;
  *) fail_msg "role-split 'red' row missing priced \$25 (row: $RED_ROW45)" ;;
esac
case "$GREEN_ROW45" in
  *15*) pass_msg "role-split 'green' row carries its priced \$ (15)" ;;
  *) fail_msg "role-split 'green' row missing priced \$15 (row: $GREEN_ROW45)" ;;
esac
rm -rf "$TMP45"

# --- Scenario 45b: role-split absent / single-only without split-role records ---
# A fixture whose priced records carry NO `role` field must bucket entirely as
# 'single' — no 'red' or 'green' rows in the role-split table. Legacy/fixture
# compat (absent role → single), mirroring the model:"" → unpriced convention.
inc_scenario "Scenario 45b: no red/green rows when records carry no role"

TMP45B="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP45B/" 2>/dev/null
printf '%s\n' '[
  {"number":146,"title":"feat: no-role record issue","additions":300,"deletions":100,"body":"Closes #246","mergedAt":"2026-05-13T12:00:00Z","labels":[]}
]' > "$TMP45B/prs.json"
printf '%s\n' '{"number":146,"additions":300,"deletions":100,"comments":[]}' > "$TMP45B/pr-146.json"
printf '%s\n' '{"number":246,"labels":[],"comments":[]}' > "$TMP45B/issue-246.json"
# No `role` field at all.
printf '%s\n' '{"schema_version":1,"issue":"246","stage":"execute","session_id":"s46","model":"claude-opus-4-8","agent_kind":"headless","record_key":"K246","tokens":{"input":0,"output":1000000,"cache_read":0,"cache_creation":0,"total":1000000},"duration_ms":1000}' > "$TMP45B/capture.jsonl"

TOK45B="$(bash "$HELPER" --fixture "$TMP45B" --tokenomics 2>/dev/null)"
ROLE_BLOCK45B="$(printf '%s\n' "$TOK45B" | awk 'BEGIN{IGNORECASE=1} /ROLE/{f=1} f')"
if grep -qE '^red[[:space:]]*\|' <<<"$ROLE_BLOCK45B"; then
  fail_msg "role-split table rendered a 'red' row for a no-role record (block: $ROLE_BLOCK45B)"
else
  pass_msg "no 'red' row when records carry no role (absent role → single)"
fi
if grep -qE '^green[[:space:]]*\|' <<<"$ROLE_BLOCK45B"; then
  fail_msg "role-split table rendered a 'green' row for a no-role record (block: $ROLE_BLOCK45B)"
else
  pass_msg "no 'green' row when records carry no role (absent role → single)"
fi
rm -rf "$TMP45B"

# --- Scenario 45c: role-split table renders the `review` role (#1299) ---
# The orchestrator's closing code review is attributed as stage=pr-eval with
# role=review. emit_role_split_table sums tcost over ALL roles but prints only
# the roles in its awk `order` list, so an unlisted `review` role is counted in
# the denominator and never rendered — the printed percentages silently stop
# summing to 100 and the review cost disappears from the report.
#   REVIEW (opus,   output 1,000,000) -> $25.00
#   SINGLE (sonnet, output 1,000,000) -> $15.00
inc_scenario "Scenario 45c: --tokenomics renders a 'review' role row (#1299)"

TMP45C="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP45C/" 2>/dev/null
printf '%s\n' '[
  {"number":147,"title":"feat: review-role cost split issue","additions":300,"deletions":100,"body":"Closes #247","mergedAt":"2026-05-13T12:00:00Z","labels":[]}
]' > "$TMP45C/prs.json"
printf '%s\n' '{"number":147,"additions":300,"deletions":100,"comments":[]}' > "$TMP45C/pr-147.json"
printf '%s\n' '{"number":247,"labels":[],"comments":[]}' > "$TMP45C/issue-247.json"
{
  echo '{"schema_version":1,"issue":"247","stage":"pr-eval","session_id":"s45v","model":"claude-opus-4-8","role":"review","agent_kind":"inline","record_key":"K247V","tokens":{"input":0,"output":1000000,"cache_read":0,"cache_creation":0,"total":1000000},"duration_ms":1000}'
  echo '{"schema_version":1,"issue":"247","stage":"execute","session_id":"s45s","model":"claude-sonnet-4-6","role":"single","agent_kind":"inline","record_key":"K247S","tokens":{"input":0,"output":1000000,"cache_read":0,"cache_creation":0,"total":1000000},"duration_ms":2000}'
} > "$TMP45C/capture.jsonl"

TOK45C="$(bash "$HELPER" --fixture "$TMP45C" --tokenomics 2>/dev/null)"
ROLE_BLOCK45C="$(printf '%s\n' "$TOK45C" | awk 'BEGIN{IGNORECASE=1} /ROLE/{f=1} f')"
REVIEW_ROW45C="$(printf '%s\n' "$ROLE_BLOCK45C" | grep -E '^review[[:space:]]*\|' | head -1)"
SINGLE_ROW45C="$(printf '%s\n' "$ROLE_BLOCK45C" | grep -E '^single[[:space:]]*\|' | head -1)"

if [ -n "$REVIEW_ROW45C" ]; then
  pass_msg "role-split table has a 'review' row"
else
  fail_msg "role-split table missing 'review' row (block: $ROLE_BLOCK45C)"
fi
case "$REVIEW_ROW45C" in
  *25*) pass_msg "role-split 'review' row carries its priced \$ (25)" ;;
  *) fail_msg "role-split 'review' row missing priced \$25 (row: $REVIEW_ROW45C)" ;;
esac

# CONTROL: the pre-existing roles keep rendering (the widening adds a row, it
# does not reorder or drop the ones already in the `order` list).
if [ -n "$SINGLE_ROW45C" ]; then
  pass_msg "role-split table still renders its 'single' row"
else
  fail_msg "role-split table lost its 'single' row (block: $ROLE_BLOCK45C)"
fi
rm -rf "$TMP45C"

# --- Scenario 46: --emit-day-json survives a large capture (no ARG_MAX breach, #1099) ---
# When the capture log grows large, CAPTURE_JSON and CAPTURE_ALL may exceed the
# kernel's ARG_MAX (~2MB on Linux). The old code passed them as argv to python3;
# this test generates a fixture large enough to trip that limit and asserts that
# --emit-day-json exits 0 and emits at least one JSON line. The fix (stdin / temp
# files) must make this scenario green.
inc_scenario "Scenario 46: --emit-day-json survives large capture (no ARG_MAX breach #1099)"

TMP46="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP46/" 2>/dev/null
printf '%s\n' '[{"number":146,"title":"feat: argmax test","additions":300,"deletions":100,"body":"Closes #246","mergedAt":"2026-05-13T12:00:00Z","labels":[]}]' > "$TMP46/prs.json"
printf '%s\n' '{"number":146,"additions":300,"deletions":100,"comments":[]}' > "$TMP46/pr-146.json"
printf '%s\n' '{"number":246,"labels":[],"comments":[]}' > "$TMP46/issue-246.json"

# Generate a capture.jsonl with enough records to push CAPTURE_JSON over 2 MB
# (Linux ARG_MAX is typically 2,097,152 bytes). Each record is ~270 bytes; 8000
# records = ~2.2 MB, reliably exceeding ARG_MAX on the test host.
awk 'BEGIN {
  for (i = 1; i <= 8000; i++)
    printf "{\"schema_version\":1,\"issue\":\"246\",\"stage\":\"execute\",\"session_id\":\"s46-%d\",\"model\":\"claude-opus-4-8\",\"agent_kind\":\"headless\",\"record_key\":\"K246-%d\",\"ts_start\":\"2026-05-%02dT10:00:00Z\",\"tokens\":{\"input\":1000,\"output\":500,\"cache_creation\":0,\"cache_read\":200,\"total\":1700},\"duration_ms\":1000,\"usage_complete\":true}\n", i, i, (i % 28) + 1
}' > "$TMP46/capture.jsonl"

DAY46="$(bash "$HELPER" --fixture "$TMP46" --emit-day-json 2>/dev/null)"
RC46=$?
if [ "$RC46" -eq 0 ]; then
  pass_msg "--emit-day-json exits 0 with large capture (no ARG_MAX breach)"
else
  fail_msg "--emit-day-json failed (rc=$RC46) — likely Argument list too long (#1099)"
fi

# Must emit at least one JSON line with a 'date' field (records span many days).
LINES46="$(printf '%s\n' "$DAY46" | grep -c '"date"' 2>/dev/null; true)"
if [ "${LINES46:-0}" -ge 1 ]; then
  pass_msg "--emit-day-json emits at least 1 day record with large capture ($LINES46 days)"
else
  fail_msg "--emit-day-json emitted 0 day records — snapshot would write 0 days (#1099)"
fi
rm -rf "$TMP46"

# --- Scenario 47: regression-guard — capture validation is bulk, not per-line (#1125) ---
# Root cause of the Scenario-46 exit-124-under-load flake: load_capture_array()
# validated the capture JSONL by spawning ONE `jq` process per line (a
# `while IFS= read -r line; do ... jq ... done` loop). For a >ARG_MAX fixture
# (~8000 records) that is ~52s single-process and, under sibling-worktree CPU
# contention, blew past the outer `timeout 300 bash "$t"` budget. The fix
# replaces the per-line spawn with a SINGLE bulk `jq` pass (~0.026s for the
# same input — ~2000x faster), which removes the slow leg at its source.
#
# This guard asserts the STRUCTURAL/bounded behavior (per the issue's explicit
# guidance: NOT a wall-clock-on-load threshold):
#   (a) load_capture_array() does NOT run jq once-per-line in a read loop
#       (the slow leg is gone);
#   (b) a >ARG_MAX capture with one torn (non-object) line, validated under a
#       generous internal `timeout`, exits 0 (NOT 124) — i.e. the bounded
#       scenario completes well inside the timeout;
#   (c) the torn line is still DROPPED (WARN emitted) and the valid records
#       still emit >=1 day record (malformed-line tolerance preserved);
#   (d) an empty / all-invalid capture still yields the `[]`-equivalent
#       (exits 0, 0 day rows).
# The fixture is built with a FAST vectorized generator (single awk stream),
# NOT an 8000-iteration bash `for` loop, so this guard does not itself
# reintroduce a slow leg.
inc_scenario "Scenario 47: capture validation is bulk (single jq pass), not per-line (#1125)"

# (a) Structural assertion: the load_capture_array() function body must NOT
#     spawn jq inside a per-line `while read` loop. We isolate the function
#     body (from `load_capture_array() {` to the next top-level `}`) and assert
#     that it does NOT contain a `while ... read ... line` construct AND that it
#     references jq with the bulk slurp/raw-input form (`jq -R` and/or `jq -cs`
#     / `jq -s`) — the bulk validation shape the fix introduces.
LCA_BODY="$(awk '/^load_capture_array\(\) \{/{f=1} f{print} f&&/^\}/{exit}' "$HELPER")"
if [ -z "$LCA_BODY" ]; then
  fail_msg "could not isolate load_capture_array() body from $HELPER (function shape changed?)"
fi
# The per-line jq spawn lives inside a `while ... read ... line` loop reading
# from `< <(load_capture)`. The bulk fix has no such per-line read loop over
# load_capture.
if grep -Eq 'while[[:space:]].*read[[:space:]].*line' <<<"$LCA_BODY"; then
  fail_msg "load_capture_array() still uses a per-line 'while read line' loop — the load-amplified slow leg is present (#1125)"
else
  pass_msg "load_capture_array() has no per-line 'while read line' validation loop (slow leg removed)"
fi
# The bulk validation must use jq's raw-input mode (`jq -R`) to fromjson each
# line in a single process, sliced into an array (`jq -cs`/`-s`). Require the
# raw-input form to be present (the structural shape the fix introduces).
if grep -Eq 'jq[[:space:]]+-R|jq[[:space:]]+-[a-zA-Z]*R' <<<"$LCA_BODY"; then
  pass_msg "load_capture_array() validates with a bulk 'jq -R' raw-input pass"
else
  fail_msg "load_capture_array() does not use a bulk 'jq -R' raw-input validation pass (#1125)"
fi

# (b)+(c) Behavioral guard: >ARG_MAX capture with one torn line, under an
#         internal timeout. Build the fixture with a fast vectorized awk
#         generator (NOT a bash for-loop). Each record is ~270 bytes; emit
#         enough to exceed getconf ARG_MAX so the ARG_MAX axis stays covered.
TMP47="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP47/" 2>/dev/null
printf '%s\n' '[{"number":146,"title":"feat: argmax bulk-validate test","additions":300,"deletions":100,"body":"Closes #246","mergedAt":"2026-05-13T12:00:00Z","labels":[]}]' > "$TMP47/prs.json"
printf '%s\n' '{"number":146,"additions":300,"deletions":100,"comments":[]}' > "$TMP47/pr-146.json"
printf '%s\n' '{"number":246,"labels":[],"comments":[]}' > "$TMP47/issue-246.json"

ARG_MAX47="$(getconf ARG_MAX 2>/dev/null || echo 2097152)"
# Vectorized generator: a single awk process emits N valid object lines, then we
# append ONE torn (non-object) line. N chosen so the file comfortably exceeds
# ARG_MAX (~270 bytes/record → ceil(ARG_MAX/200)+2000 records is generous).
N47=$(( (ARG_MAX47 / 200) + 2000 ))
awk -v n="$N47" 'BEGIN{
  for (i = 1; i <= n; i++) {
    d = (i % 28) + 1
    day = sprintf("2026-05-%02d", d)
    printf("{\"schema_version\":1,\"issue\":\"246\",\"stage\":\"execute\",\"session_id\":\"s47-%d\",\"model\":\"claude-opus-4-8\",\"agent_kind\":\"headless\",\"record_key\":\"K247-%d\",\"ts_start\":\"%sT10:00:00Z\",\"tokens\":{\"input\":1000,\"output\":500,\"cache_creation\":0,\"cache_read\":200,\"total\":1700},\"duration_ms\":1000,\"usage_complete\":true}\n", i, i, day)
  }
}' > "$TMP47/capture.jsonl"
# Interleave exactly ONE torn / non-object line (a bare scalar, not a JSON object).
printf 'this-is-a-torn-non-object-line\n' >> "$TMP47/capture.jsonl"

FIXTURE_BYTES47="$(wc -c < "$TMP47/capture.jsonl" | tr -d ' ')"
if [ "${FIXTURE_BYTES47:-0}" -gt "$ARG_MAX47" ]; then
  pass_msg "Scenario 47 fixture exceeds getconf ARG_MAX ($FIXTURE_BYTES47 > $ARG_MAX47) — ARG_MAX axis covered"
else
  fail_msg "Scenario 47 fixture ($FIXTURE_BYTES47 bytes) did not exceed getconf ARG_MAX ($ARG_MAX47) — regenerate"
fi

# Run --emit-day-json under a GENEROUS internal timeout. The bulk-jq fix
# completes this in well under a second; the per-line jq loop takes ~50s+ for
# this many records, so a 30s bound makes a slow-leg regression fail FAST and
# attributable to THIS scenario (rc 124) instead of being absorbed silently into
# the whole-file `timeout 300` budget under load. We capture BOTH stdout (day
# JSON) and stderr (the dropped-line WARN).
DAY47_ERR="$(mktemp)"
DAY47="$(timeout 30 bash "$HELPER" --fixture "$TMP47" --emit-day-json 2>"$DAY47_ERR")"
RC47=$?
if [ "$RC47" -eq 124 ]; then
  fail_msg "Scenario 47 --emit-day-json hit the internal 30s timeout (rc=124) — the load-amplified slow leg is present (#1125)"
elif [ "$RC47" -eq 0 ]; then
  pass_msg "Scenario 47 --emit-day-json exits 0 within the internal timeout (no slow leg)"
else
  fail_msg "Scenario 47 --emit-day-json exited rc=$RC47 (expected 0)"
fi

# (c) torn line still dropped (WARN emitted) and >=1 day record still emitted.
if grep -q 'skipped 1 malformed capture line' "$DAY47_ERR"; then
  pass_msg "Scenario 47 still drops the single torn line with the WARN (malformed-line tolerance preserved)"
else
  fail_msg "Scenario 47 did not emit the 'skipped 1 malformed capture line' WARN (got: $(head -1 "$DAY47_ERR"))"
fi
LINES47="$(printf '%s\n' "$DAY47" | grep -c '"date"' 2>/dev/null; true)"
if [ "${LINES47:-0}" -ge 1 ]; then
  pass_msg "Scenario 47 emits >=1 day record despite the torn line ($LINES47 days)"
else
  fail_msg "Scenario 47 emitted 0 day records — valid records were lost (#1125)"
fi
rm -f "$DAY47_ERR"
rm -rf "$TMP47"

# (d) empty / all-invalid capture → []-equivalent: exits 0, 0 day rows.
TMP47B="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP47B/" 2>/dev/null
printf '%s\n' '[{"number":146,"title":"feat: all-invalid capture","additions":300,"deletions":100,"body":"Closes #246","mergedAt":"2026-05-13T12:00:00Z","labels":[]}]' > "$TMP47B/prs.json"
printf '%s\n' '{"number":146,"additions":300,"deletions":100,"comments":[]}' > "$TMP47B/pr-146.json"
printf '%s\n' '{"number":246,"labels":[],"comments":[]}' > "$TMP47B/issue-246.json"
# All-invalid capture: only non-object / torn lines, no valid records.
printf '%s\n%s\n%s\n' 'not-json-at-all' '[1,2,3]' '"a-bare-string"' > "$TMP47B/capture.jsonl"

DAY47B="$(timeout 30 bash "$HELPER" --fixture "$TMP47B" --emit-day-json 2>/dev/null)"
RC47B=$?
if [ "$RC47B" -eq 0 ]; then
  pass_msg "Scenario 47 all-invalid capture still exits 0 ([]-equivalent)"
else
  fail_msg "Scenario 47 all-invalid capture exited rc=$RC47B (expected 0)"
fi
LINES47B="$(printf '%s\n' "$DAY47B" | grep -c '"date"' 2>/dev/null; true)"
if [ "${LINES47B:-0}" -eq 0 ]; then
  pass_msg "Scenario 47 all-invalid capture emits 0 day records ([]-equivalent)"
else
  fail_msg "Scenario 47 all-invalid capture emitted $LINES47B day records (expected 0)"
fi
rm -rf "$TMP47B"

# --- Scenario 48: Claude 5 model pricing + loud fallback (#1416) ---
# https://platform.claude.com/docs/en/about-claude/pricing (retrieved 2026-09-26).
# Adds baked defaults for CLAUDE_OPUS_5 (5/25/6.25/0.50), CLAUDE_SONNET_5
# (2/10/2.50/0.20), CLAUDE_FABLE_5_1 (10/50/12.50/0.25 — cache read is a
# non-standard 0.025x base input, NOT the usual 0.1x), and pins the
# CLAUDE_OPUS_4_8 correction (was 15/75/18.75/1.50, the retired Opus 4.1
# rates; is now 5/25/6.25/0.50). Unknown models still fall back to the Opus
# 4.8 default, but the fallback must now WARN on stderr (once per distinct
# unknown model per invocation) and be counted in a new fallback_priced_count
# field on --emit-pricing-json.

# (a) Sonnet 5 and Opus 5 price at their OWN rates — same token counts, Sonnet
# strictly cheaper. Golden: Sonnet (2/10/2.50/0.20) = 2+10+2.5+0.2 = $14.70;
# Opus (5/25/6.25/0.50) = 5+25+6.25+0.5 = $36.75.
inc_scenario "Scenario 48a: Sonnet 5 and Opus 5 price at their own rates (Sonnet < Opus)"

TMP48A="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP48A/" 2>/dev/null
printf '%s\n' '[{"number":148,"title":"feat: sonnet5 record","additions":300,"deletions":100,"body":"Closes #248","mergedAt":"2026-09-26T12:00:00Z","labels":[]}]' > "$TMP48A/prs.json"
printf '%s\n' '{"number":148,"additions":300,"deletions":100,"comments":[]}' > "$TMP48A/pr-148.json"
printf '%s\n' '{"number":248,"labels":[],"comments":[]}' > "$TMP48A/issue-248.json"
printf '%s\n' '{"schema_version":1,"issue":"248","stage":"execute","session_id":"s48a","model":"claude-sonnet-5","agent_kind":"headless","record_key":"K248A","tokens":{"input":1000000,"output":1000000,"cache_read":1000000,"cache_creation":1000000,"total":4000000},"duration_ms":1000}' > "$TMP48A/capture.jsonl"

COST_SONNET5="$(env -u PIPELINE_PRICE_CLAUDE_SONNET_5_INPUT -u PIPELINE_PRICE_CLAUDE_SONNET_5_OUTPUT \
                    -u PIPELINE_PRICE_CLAUDE_SONNET_5_CACHE_CREATION -u PIPELINE_PRICE_CLAUDE_SONNET_5_CACHE_READ \
                bash "$HELPER" --fixture "$TMP48A" --emit-pricing-json 2>/dev/null | jq -r '.priced_cost_usd' 2>/dev/null)"
if [ "$COST_SONNET5" = "14.70" ]; then
  pass_msg "Sonnet 5 priced_cost_usd == 14.70 (own baked rates)"
else
  fail_msg "Sonnet 5 priced_cost_usd should be 14.70, got $COST_SONNET5"
fi
rm -rf "$TMP48A"

TMP48A2="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP48A2/" 2>/dev/null
printf '%s\n' '[{"number":149,"title":"feat: opus5 record","additions":300,"deletions":100,"body":"Closes #249","mergedAt":"2026-09-26T12:00:00Z","labels":[]}]' > "$TMP48A2/prs.json"
printf '%s\n' '{"number":149,"additions":300,"deletions":100,"comments":[]}' > "$TMP48A2/pr-149.json"
printf '%s\n' '{"number":249,"labels":[],"comments":[]}' > "$TMP48A2/issue-249.json"
printf '%s\n' '{"schema_version":1,"issue":"249","stage":"execute","session_id":"s48a2","model":"claude-opus-5","agent_kind":"headless","record_key":"K248A2","tokens":{"input":1000000,"output":1000000,"cache_read":1000000,"cache_creation":1000000,"total":4000000},"duration_ms":1000}' > "$TMP48A2/capture.jsonl"

COST_OPUS5="$(env -u PIPELINE_PRICE_CLAUDE_OPUS_5_INPUT -u PIPELINE_PRICE_CLAUDE_OPUS_5_OUTPUT \
                  -u PIPELINE_PRICE_CLAUDE_OPUS_5_CACHE_CREATION -u PIPELINE_PRICE_CLAUDE_OPUS_5_CACHE_READ \
              bash "$HELPER" --fixture "$TMP48A2" --emit-pricing-json 2>/dev/null | jq -r '.priced_cost_usd' 2>/dev/null)"
if [ "$COST_OPUS5" = "36.75" ]; then
  pass_msg "Opus 5 priced_cost_usd == 36.75 (own baked rates)"
else
  fail_msg "Opus 5 priced_cost_usd should be 36.75, got $COST_OPUS5"
fi
rm -rf "$TMP48A2"

if awk -v s="$COST_SONNET5" -v o="$COST_OPUS5" 'BEGIN{exit !(s<o)}'; then
  pass_msg "Sonnet 5 ($COST_SONNET5) strictly cheaper than Opus 5 ($COST_OPUS5) at identical token counts"
else
  fail_msg "Sonnet 5 should be strictly cheaper than Opus 5, got sonnet=$COST_SONNET5 opus=$COST_OPUS5"
fi

# (b) Fable 5.1 cache reads price at the non-standard 0.25/MTok multiplier
# (0.025x base input, not the usual 0.1x). Golden: 1M cache_read * 0.25 = $0.25.
inc_scenario "Scenario 48b: Fable 5.1 cache reads price at 0.25/MTok (non-standard multiplier)"

TMP48B="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP48B/" 2>/dev/null
printf '%s\n' '[{"number":150,"title":"feat: fable5.1 cache-read record","additions":300,"deletions":100,"body":"Closes #250","mergedAt":"2026-09-26T12:00:00Z","labels":[]}]' > "$TMP48B/prs.json"
printf '%s\n' '{"number":150,"additions":300,"deletions":100,"comments":[]}' > "$TMP48B/pr-150.json"
printf '%s\n' '{"number":250,"labels":[],"comments":[]}' > "$TMP48B/issue-250.json"
printf '%s\n' '{"schema_version":1,"issue":"250","stage":"execute","session_id":"s48b","model":"claude-fable-5-1","agent_kind":"headless","record_key":"K248B","tokens":{"input":0,"output":0,"cache_read":1000000,"cache_creation":0,"total":1000000},"duration_ms":1000}' > "$TMP48B/capture.jsonl"

COST_FABLE51="$(env -u PIPELINE_PRICE_CLAUDE_FABLE_5_1_INPUT -u PIPELINE_PRICE_CLAUDE_FABLE_5_1_OUTPUT \
                    -u PIPELINE_PRICE_CLAUDE_FABLE_5_1_CACHE_CREATION -u PIPELINE_PRICE_CLAUDE_FABLE_5_1_CACHE_READ \
                bash "$HELPER" --fixture "$TMP48B" --emit-pricing-json 2>/dev/null | jq -r '.priced_cost_usd' 2>/dev/null)"
if [ "$COST_FABLE51" = "0.25" ]; then
  pass_msg "Fable 5.1 cache_read prices at 0.25 (non-standard 0.025x base-input multiplier)"
else
  fail_msg "Fable 5.1 cache_read cost should be 0.25, got $COST_FABLE51"
fi
rm -rf "$TMP48B"

# (c) Unknown model warns ONCE on stderr per distinct model per invocation, and
# --emit-pricing-json counts fallback-priced ROWS (not distinct models).
inc_scenario "Scenario 48c: unknown model WARNs once on stderr + counts fallback_priced_count per row"

TMP48C="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP48C/" 2>/dev/null
printf '%s\n' '[{"number":151,"title":"feat: unknown model rows","additions":300,"deletions":100,"body":"Closes #251","mergedAt":"2026-09-26T12:00:00Z","labels":[]}]' > "$TMP48C/prs.json"
printf '%s\n' '{"number":151,"additions":300,"deletions":100,"comments":[]}' > "$TMP48C/pr-151.json"
printf '%s\n' '{"number":251,"labels":[],"comments":[]}' > "$TMP48C/issue-251.json"
{
  echo '{"schema_version":1,"issue":"251","stage":"execute","session_id":"s48c1","model":"claude-x-9","agent_kind":"headless","record_key":"K248C1","tokens":{"input":1000000,"output":0,"cache_read":0,"cache_creation":0,"total":1000000},"duration_ms":1000}'
  echo '{"schema_version":1,"issue":"251","stage":"execute","session_id":"s48c2","model":"claude-x-9","agent_kind":"headless","record_key":"K248C2","tokens":{"input":1000000,"output":0,"cache_read":0,"cache_creation":0,"total":1000000},"duration_ms":1000}'
} > "$TMP48C/capture.jsonl"

TMP48C_ERR="$(mktemp)"
PRICING48C="$(bash "$HELPER" --fixture "$TMP48C" --emit-pricing-json 2>"$TMP48C_ERR")"
WARN_COUNT48C="$(grep -c 'WARN: no price for model claude-x-9 — using Opus-4.8 rates' "$TMP48C_ERR" 2>/dev/null; true)"
if [ "${WARN_COUNT48C:-0}" -eq 1 ]; then
  pass_msg "unknown model claude-x-9 WARNs exactly once on stderr (2 rows, 1 WARN)"
else
  fail_msg "expected exactly 1 WARN line for claude-x-9, got ${WARN_COUNT48C:-0} (stderr: $(cat "$TMP48C_ERR"))"
fi
FALLBACK48C="$(printf '%s' "$PRICING48C" | jq -r '.fallback_priced_count' 2>/dev/null)"
if [ "$FALLBACK48C" = "2" ]; then
  pass_msg "fallback_priced_count == 2 (both claude-x-9 rows fallback-priced)"
else
  fail_msg "fallback_priced_count should be 2 (one per fallback-priced row), got $FALLBACK48C"
fi

# --tokenomics is the REAL operator path (/pipeline:tokenomics Step 2) and it
# runs FIVE separate pricing loops, four of them inside a `$(...)` command
# substitution. An in-memory-array-only dedup set silently resets at each of
# those subshell boundaries, so "once per distinct unknown model per
# invocation" held only for --emit-pricing-json (a single subshell) and emitted
# 5 WARNs here. Pin the operator path too, and pin that a SECOND distinct
# unknown model still gets its own WARN (dedup must not over-collapse).
TMP48C_ERR2="$(mktemp)"
bash "$HELPER" --fixture "$TMP48C" --tokenomics >/dev/null 2>"$TMP48C_ERR2"
WARN_TOK48C="$(grep -c 'WARN: no price for model claude-x-9 — using Opus-4.8 rates' "$TMP48C_ERR2" 2>/dev/null; true)"
if [ "${WARN_TOK48C:-0}" -eq 1 ]; then
  pass_msg "--tokenomics WARNs exactly once for claude-x-9 (dedup survives \$(...) subshells)"
else
  fail_msg "--tokenomics should WARN exactly once for claude-x-9, got ${WARN_TOK48C:-0} (per-loop subshell dedup reset?)"
fi
rm -f "$TMP48C_ERR2"

# Negative control for the dedup: TWO distinct unknown models → TWO WARN lines,
# one each. Differs from the positive case in exactly one property (distinct
# model strings vs. the same model twice).
TMP48C2="$(mktemp -d)"
cp "$TMP48C"/*.json "$TMP48C2/" 2>/dev/null
{
  echo '{"schema_version":1,"issue":"251","stage":"execute","session_id":"s48c1","model":"claude-x-9","agent_kind":"headless","record_key":"K248C1","tokens":{"input":1000000,"output":0,"cache_read":0,"cache_creation":0,"total":1000000},"duration_ms":1000}'
  echo '{"schema_version":1,"issue":"251","stage":"plan","session_id":"s48c2","model":"claude-z-7","agent_kind":"headless","record_key":"K248C2","tokens":{"input":1000000,"output":0,"cache_read":0,"cache_creation":0,"total":1000000},"duration_ms":1000}'
} > "$TMP48C2/capture.jsonl"
TMP48C_ERR3="$(mktemp)"
bash "$HELPER" --fixture "$TMP48C2" --tokenomics >/dev/null 2>"$TMP48C_ERR3"
WARN_X48C="$(grep -c 'no price for model claude-x-9' "$TMP48C_ERR3" 2>/dev/null; true)"
WARN_Z48C="$(grep -c 'no price for model claude-z-7' "$TMP48C_ERR3" 2>/dev/null; true)"
if [ "${WARN_X48C:-0}" -eq 1 ] && [ "${WARN_Z48C:-0}" -eq 1 ]; then
  pass_msg "two distinct unknown models WARN once EACH (dedup is per-model, not global)"
else
  fail_msg "expected 1 WARN per distinct unknown model, got claude-x-9=${WARN_X48C:-0} claude-z-7=${WARN_Z48C:-0}"
fi
rm -f "$TMP48C_ERR3"
rm -rf "$TMP48C2"

rm -f "$TMP48C_ERR"
rm -rf "$TMP48C"

# (d) Regression pin: claude-opus-4-8 prices at 5/25/6.25/0.50 (must not
# silently revert to the retired Opus 4.1 rates 15/75/18.75/1.50).
inc_scenario "Scenario 48d: claude-opus-4-8 regression pin (5/25/6.25/0.50)"

TMP48D="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP48D/" 2>/dev/null
printf '%s\n' '[{"number":152,"title":"feat: opus4.8 regression pin","additions":300,"deletions":100,"body":"Closes #252","mergedAt":"2026-09-26T12:00:00Z","labels":[]}]' > "$TMP48D/prs.json"
printf '%s\n' '{"number":152,"additions":300,"deletions":100,"comments":[]}' > "$TMP48D/pr-152.json"
printf '%s\n' '{"number":252,"labels":[],"comments":[]}' > "$TMP48D/issue-252.json"
printf '%s\n' '{"schema_version":1,"issue":"252","stage":"execute","session_id":"s48d","model":"claude-opus-4-8","agent_kind":"headless","record_key":"K248D","tokens":{"input":1000000,"output":1000000,"cache_read":1000000,"cache_creation":1000000,"total":4000000},"duration_ms":1000}' > "$TMP48D/capture.jsonl"

COST48D="$(env -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_INPUT -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_OUTPUT \
               -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_CACHE_CREATION -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_CACHE_READ \
           bash "$HELPER" --fixture "$TMP48D" --emit-pricing-json 2>/dev/null | jq -r '.priced_cost_usd' 2>/dev/null)"
if [ "$COST48D" = "36.75" ]; then
  pass_msg "claude-opus-4-8 prices at 5/25/6.25/0.50 == 36.75 (regression pin)"
else
  fail_msg "claude-opus-4-8 should price at 36.75 (5+25+6.25+0.50), got $COST48D (retired-rate regression?)"
fi
rm -rf "$TMP48D"

# (e) An explicit PIPELINE_PRICE_* override for an otherwise-unknown model wins
# over the fallback, and must NOT count as fallback-priced or WARN.
inc_scenario "Scenario 48e: explicit PIPELINE_PRICE_* override wins — no WARN, fallback_priced_count == 0"

TMP48E="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP48E/" 2>/dev/null
printf '%s\n' '[{"number":153,"title":"feat: override wins","additions":300,"deletions":100,"body":"Closes #253","mergedAt":"2026-09-26T12:00:00Z","labels":[]}]' > "$TMP48E/prs.json"
printf '%s\n' '{"number":153,"additions":300,"deletions":100,"comments":[]}' > "$TMP48E/pr-153.json"
printf '%s\n' '{"number":253,"labels":[],"comments":[]}' > "$TMP48E/issue-253.json"
printf '%s\n' '{"schema_version":1,"issue":"253","stage":"execute","session_id":"s48e","model":"claude-y-2","agent_kind":"headless","record_key":"K248E","tokens":{"input":1000000,"output":1000000,"cache_read":1000000,"cache_creation":1000000,"total":4000000},"duration_ms":1000}' > "$TMP48E/capture.jsonl"

TMP48E_ERR="$(mktemp)"
PRICING48E="$(PIPELINE_PRICE_CLAUDE_Y_2_INPUT=1 PIPELINE_PRICE_CLAUDE_Y_2_OUTPUT=2 \
              PIPELINE_PRICE_CLAUDE_Y_2_CACHE_CREATION=3 PIPELINE_PRICE_CLAUDE_Y_2_CACHE_READ=4 \
              bash "$HELPER" --fixture "$TMP48E" --emit-pricing-json 2>"$TMP48E_ERR")"
COST48E="$(printf '%s' "$PRICING48E" | jq -r '.priced_cost_usd' 2>/dev/null)"
if [ "$COST48E" = "10.00" ]; then
  pass_msg "explicit override priced claude-y-2 at 1+2+3+4 == 10.00 (override wins)"
else
  fail_msg "explicit override should price claude-y-2 at 10.00, got $COST48E"
fi
FALLBACK48E="$(printf '%s' "$PRICING48E" | jq -r '.fallback_priced_count' 2>/dev/null)"
if [ "$FALLBACK48E" = "0" ]; then
  pass_msg "fallback_priced_count == 0 (explicit override does not count as fallback)"
else
  fail_msg "fallback_priced_count should be 0 (explicit override), got $FALLBACK48E"
fi
if grep -q 'WARN: no price for model claude-y-2' "$TMP48E_ERR" 2>/dev/null; then
  fail_msg "explicit override for claude-y-2 wrongly emitted a WARN (got: $(cat "$TMP48E_ERR"))"
else
  pass_msg "explicit override for claude-y-2 emitted no WARN"
fi
rm -f "$TMP48E_ERR"
rm -rf "$TMP48E"

# ---------------------------------------------------------------------------
# Scenario 49 (#1470): claude-opus-5-5 / claude-sonnet-5-5 price at their OWN
# rates (pricing page retrieved 2026-10-08): Opus 5.5 4/20/5/0.20 = $29.20 and
# Sonnet 5.5 2/10/2.50/0.10 = $14.60 per 1M in each bucket -> $43.80; neither
# hits the unknown-model fallback (fallback_priced_count 0, no WARN).
# ---------------------------------------------------------------------------
inc_scenario "Scenario 49: 5.5 model ids price at their own rates (#1470)"

TMP49="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP49/" 2>/dev/null
printf '%s\n' '[{"number":149,"title":"feat: 5.5 records","additions":300,"deletions":100,"body":"Closes #249","mergedAt":"2026-10-01T12:00:00Z","labels":[]}]' > "$TMP49/prs.json"
printf '%s\n' '{"number":149,"additions":300,"deletions":100,"comments":[]}' > "$TMP49/pr-149.json"
printf '%s\n' '{"number":249,"labels":[],"comments":[]}' > "$TMP49/issue-249.json"
{
  printf '%s\n' '{"schema_version":2,"issue":"249","stage":"execute","session_id":"s49","model":"claude-opus-5-5","agent_kind":"headless","record_key":"K249A","tokens":{"input":1000000,"output":1000000,"cache_read":1000000,"cache_creation":1000000,"total":4000000},"duration_ms":1000}'
  printf '%s\n' '{"schema_version":2,"issue":"249","stage":"plan","session_id":"s49","model":"claude-sonnet-5-5","agent_kind":"headless","record_key":"K249B","tokens":{"input":1000000,"output":1000000,"cache_read":1000000,"cache_creation":1000000,"total":4000000},"duration_ms":1000}'
} > "$TMP49/capture.jsonl"
TMP49_ERR="$(mktemp)"
PRICING49="$(env -u PIPELINE_PRICE_CLAUDE_OPUS_5_5_INPUT -u PIPELINE_PRICE_CLAUDE_OPUS_5_5_OUTPUT \
                 -u PIPELINE_PRICE_CLAUDE_OPUS_5_5_CACHE_CREATION -u PIPELINE_PRICE_CLAUDE_OPUS_5_5_CACHE_READ \
                 -u PIPELINE_PRICE_CLAUDE_SONNET_5_5_INPUT -u PIPELINE_PRICE_CLAUDE_SONNET_5_5_OUTPUT \
                 -u PIPELINE_PRICE_CLAUDE_SONNET_5_5_CACHE_CREATION -u PIPELINE_PRICE_CLAUDE_SONNET_5_5_CACHE_READ \
             bash "$HELPER" --fixture "$TMP49" --emit-pricing-json 2>"$TMP49_ERR")"
COST49="$(printf '%s' "$PRICING49" | jq -r '.priced_cost_usd' 2>/dev/null)"
if [ "$COST49" = "43.80" ]; then
  pass_msg "opus-5-5 + sonnet-5-5 priced at 29.20 + 14.60 == 43.80"
else
  fail_msg "opus-5-5 + sonnet-5-5 should price at 43.80, got $COST49"
fi
FALLBACK49="$(printf '%s' "$PRICING49" | jq -r '.fallback_priced_count' 2>/dev/null)"
if [ "$FALLBACK49" = "0" ]; then
  pass_msg "fallback_priced_count == 0 for 5.5 model ids"
else
  fail_msg "fallback_priced_count should be 0 for 5.5 model ids, got $FALLBACK49"
fi
if grep -q 'WARN: no price for model' "$TMP49_ERR" 2>/dev/null; then
  fail_msg "5.5 model ids wrongly emitted an unknown-model WARN (got: $(cat "$TMP49_ERR"))"
else
  pass_msg "5.5 model ids emitted no unknown-model WARN"
fi
rm -f "$TMP49_ERR"
rm -rf "$TMP49"

# ---------------------------------------------------------------------------
# Scenario 50 (#1470): output under-measurement disclosure. 3 priced rows, 2
# with output_complete:false, 1 with no field (absent == complete) ->
# --emit-pricing-json carries output_complete_rows 1 / output_incomplete_rows
# 2 with stdout pure JSON and the NOTE on stderr; --tokenomics text prints the
# NOTE exactly once; a fixture with zero false rows prints no NOTE.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 50: output_complete=false rows flagged as under-measured (#1470)"

NOTE50='NOTE: output tokens under-measured on 2 rows (Claude Code ≥2.1.291 subagent transcripts)'
TMP50="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP50/" 2>/dev/null
printf '%s\n' '[{"number":150,"title":"feat: oc records","additions":300,"deletions":100,"body":"Closes #250","mergedAt":"2026-10-01T12:00:00Z","labels":[]}]' > "$TMP50/prs.json"
printf '%s\n' '{"number":150,"additions":300,"deletions":100,"comments":[]}' > "$TMP50/pr-150.json"
printf '%s\n' '{"number":250,"labels":[],"comments":[]}' > "$TMP50/issue-250.json"
{
  printf '%s\n' '{"schema_version":2,"issue":"250","stage":"execute","session_id":"s50","model":"claude-opus-5-5","agent_kind":"inline","record_key":"K250A","output_complete":false,"tokens":{"input":10,"output":10,"cache_read":10,"cache_creation":10,"total":40},"duration_ms":1000}'
  printf '%s\n' '{"schema_version":2,"issue":"250","stage":"plan","session_id":"s50","model":"claude-opus-5-5","agent_kind":"inline","record_key":"K250B","output_complete":false,"tokens":{"input":10,"output":10,"cache_read":10,"cache_creation":10,"total":40},"duration_ms":1000}'
  printf '%s\n' '{"schema_version":2,"issue":"250","stage":"classify","session_id":"s50","model":"claude-opus-5-5","agent_kind":"headless","record_key":"K250C","tokens":{"input":10,"output":10,"cache_read":10,"cache_creation":10,"total":40},"duration_ms":1000}'
} > "$TMP50/capture.jsonl"
TMP50_ERR="$(mktemp)"
PRICING50="$(bash "$HELPER" --fixture "$TMP50" --emit-pricing-json 2>"$TMP50_ERR")"
OC50="$(printf '%s' "$PRICING50" | jq -r '"\(.output_complete_rows) \(.output_incomplete_rows)"' 2>/dev/null)"
if [ "$OC50" = "1 2" ]; then
  pass_msg "--emit-pricing-json output_complete_rows 1 / output_incomplete_rows 2 (absent == complete)"
else
  fail_msg "--emit-pricing-json should carry output_complete_rows 1 / output_incomplete_rows 2, got [$OC50] from $PRICING50"
fi
if [ "$(grep -cF "$NOTE50" "$TMP50_ERR")" = "1" ]; then
  pass_msg "--emit-pricing-json prints the under-measured NOTE once on stderr"
else
  fail_msg "--emit-pricing-json should print the NOTE once on stderr (got: $(cat "$TMP50_ERR"))"
fi
TXT50="$(bash "$HELPER" --fixture "$TMP50" --tokenomics 2>/dev/null)"
if [ "$(printf '%s\n' "$TXT50" | grep -cF "$NOTE50")" = "1" ]; then
  pass_msg "--tokenomics text prints the under-measured NOTE exactly once"
else
  fail_msg "--tokenomics text should print the NOTE exactly once"
fi
sed -i 's/"output_complete":false,//' "$TMP50/capture.jsonl"
TXT50B="$(bash "$HELPER" --fixture "$TMP50" --tokenomics 2>&1)"
if grep -q 'NOTE: output tokens under-measured' <<<"$TXT50B"; then
  fail_msg "zero output_complete=false rows must print no NOTE"
else
  pass_msg "zero output_complete=false rows print no NOTE"
fi
rm -f "$TMP50_ERR"
rm -rf "$TMP50"

# ---------------------------------------------------------------------------
# Scenario 51 (#1617): --emit-priced-records-json machine mode. JSON Lines, one
# compact object per RECONCILED record (record_key dedup, agent_id pair ->
# max tokens.total, usage_complete!=false, --since/--until window), projected
# to exactly 7 non-identifying keys, priced through the report's own table.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 51: --emit-priced-records-json projects reconciled priced records (#1617)"

TMP51="$(mktemp -d)"
printf '%s\n' '[]' > "$TMP51/prs.json"
{
  # record_key duplicate (K51A twice; last write wins — the 10000-total row)
  printf '%s\n' '{"schema_version":2,"issue":"251","stage":"plan","session_id":"s51","agent_id":"a51","model":"claude-opus-4-8","agent_kind":"subagent","record_key":"K51A","description":"D51","tokens":{"input":10,"output":20,"cache_creation":30,"cache_read":40,"total":100},"duration_ms":111,"ts_start":"2026-10-02T10:00:00Z"}'
  printf '%s\n' '{"schema_version":2,"issue":"251","stage":"plan","session_id":"s51","agent_id":"a51","model":"claude-opus-4-8","agent_kind":"subagent","record_key":"K51A","description":"D51","tokens":{"input":1000,"output":2000,"cache_creation":3000,"cache_read":4000,"total":10000},"duration_ms":1500,"ts_start":"2026-10-02T10:00:00Z"}'
  # agent_id forward/retro pair (different record_key; keep max tokens.total = 900)
  printf '%s\n' '{"schema_version":2,"issue":"251","stage":"execute","session_id":"s51f","agent_id":"b51","model":"claude-sonnet-4-6","agent_kind":"subagent","record_key":"K51F","tokens":{"input":100,"output":100,"cache_creation":100,"cache_read":200,"total":500},"duration_ms":700,"ts_start":"2026-10-03T10:00:00Z"}'
  printf '%s\n' '{"schema_version":2,"issue":"251","stage":"execute","session_id":"s51r","agent_id":"b51","model":"claude-sonnet-4-6","agent_kind":"subagent","record_key":"K51R","tokens":{"input":100,"output":200,"cache_creation":200,"cache_read":400,"total":900},"duration_ms":800,"ts_start":"2026-10-03T10:00:05Z"}'
  # model "" row -> cost_usd null
  printf '%s\n' '{"schema_version":2,"issue":"251","stage":"classify","session_id":"s51m","model":"","agent_kind":"main","record_key":"K51M","tokens":{"input":5,"output":5,"cache_creation":0,"cache_read":0,"total":10},"duration_ms":50,"ts_start":"2026-10-04T10:00:00Z"}'
  # usage_complete:false lower-bound -> absent
  printf '%s\n' '{"schema_version":2,"issue":"251","stage":"review","session_id":"s51l","agent_id":"c51","model":"claude-opus-4-8","agent_kind":"subagent","record_key":"K51L","usage_complete":false,"tokens":{"input":1,"output":1,"cache_creation":1,"cache_read":1,"total":4},"duration_ms":9,"ts_start":"2026-10-05T10:00:00Z"}'
  # outside --since -> absent
  printf '%s\n' '{"schema_version":2,"issue":"251","stage":"review","session_id":"s51o","agent_id":"d51","model":"claude-opus-4-8","agent_kind":"subagent","record_key":"K51O","tokens":{"input":1,"output":1,"cache_creation":1,"cache_read":1,"total":4},"duration_ms":9,"ts_start":"2026-09-15T10:00:00Z"}'
} > "$TMP51/capture.jsonl"
OUT51="$(env -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_INPUT -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_OUTPUT \
             -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_CACHE_CREATION -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_CACHE_READ \
             -u PIPELINE_PRICE_CLAUDE_SONNET_4_6_INPUT -u PIPELINE_PRICE_CLAUDE_SONNET_4_6_OUTPUT \
             -u PIPELINE_PRICE_CLAUDE_SONNET_4_6_CACHE_CREATION -u PIPELINE_PRICE_CLAUDE_SONNET_4_6_CACHE_READ \
         bash "$HELPER" --fixture "$TMP51" --since 2026-10-01 --until 2026-10-07 --emit-priced-records-json 2>/dev/null)"
RC51=$?
if [ "$RC51" -eq 0 ]; then
  pass_msg "--emit-priced-records-json exits 0"
else
  fail_msg "--emit-priced-records-json exited rc=$RC51 (out: $OUT51)"
fi
# (a) JSON Lines — every non-empty line parses as one object
N51="$(printf '%s\n' "$OUT51" | grep -c .)"
OBJ51="$(printf '%s\n' "$OUT51" | jq -c 'select(type=="object")' 2>/dev/null | grep -c .)"
if [ "$N51" = "3" ] && [ "$OBJ51" = "3" ]; then
  pass_msg "(a) JSON Lines: 3 objects, one per reconciled record"
else
  fail_msg "(a) expected 3 JSON-Lines objects, got lines=$N51 objects=$OBJ51 (out: $OUT51)"
fi
# (b) exact key set
KEYS51="$(printf '%s\n' "$OUT51" | jq -r 'keys | join(",")' 2>/dev/null | sort -u)"
if [ "$KEYS51" = "agent_kind,cost_usd,duration_ms,model,stage,tokens,ts_start" ]; then
  pass_msg "(b) key set is exactly {stage, model, agent_kind, tokens, duration_ms, ts_start, cost_usd}"
else
  fail_msg "(b) key set mismatch: [$KEYS51]"
fi
# (c) the duplicate and the pair each collapse to one row; the pair keeps max total
PLAN51="$(printf '%s\n' "$OUT51" | jq -r 'select(.stage=="plan") | .tokens.total' 2>/dev/null)"
EXEC51="$(printf '%s\n' "$OUT51" | jq -r 'select(.stage=="execute") | .tokens.total' 2>/dev/null)"
if [ "$PLAN51" = "10000" ] && [ "$EXEC51" = "900" ]; then
  pass_msg "(c) record_key duplicate -> one row (last write); agent_id pair -> one row (max tokens.total 900)"
else
  fail_msg "(c) expected plan=10000 execute=900, got plan=[$PLAN51] execute=[$EXEC51]"
fi
# (d) lower-bound and out-of-window rows absent
if printf '%s\n' "$OUT51" | jq -e 'select(.stage=="review")' >/dev/null 2>&1; then
  fail_msg "(d) usage_complete:false / out-of-window rows must be absent"
else
  pass_msg "(d) usage_complete:false and out-of-window rows are absent"
fi
# (e) claude-opus-4-8 cost = 1000*5 + 2000*25 + 3000*6.25 + 4000*0.50 per 1e6 = 0.07575
COST51="$(printf '%s\n' "$OUT51" | jq -r 'select(.stage=="plan") | .cost_usd' 2>/dev/null)"
if awk -v c="$COST51" 'BEGIN { exit !(c != "" && (c - 0.07575) < 1e-9 && (0.07575 - c) < 1e-9) }'; then
  pass_msg "(e) claude-opus-4-8 row cost_usd == sum(bucket/1e6 x baked rate) == 0.07575"
else
  fail_msg "(e) claude-opus-4-8 cost_usd should be 0.07575, got [$COST51]"
fi
# (f) model "" row -> cost_usd null
NULL51="$(printf '%s\n' "$OUT51" | jq -r 'select(.stage=="classify") | (.cost_usd == null)' 2>/dev/null)"
if [ "$NULL51" = "true" ]; then
  pass_msg "(f) model \"\" row carries cost_usd: null"
else
  fail_msg "(f) model \"\" row should carry cost_usd null, got [$NULL51]"
fi
# (g) --help names the flag
if _gq="$(bash "$HELPER" --help 2>&1)" && grep -q -- '--emit-priced-records-json' <<<"$_gq"; then
  pass_msg "(g) --help mentions --emit-priced-records-json"
else
  fail_msg "(g) --help must mention --emit-priced-records-json"
fi
rm -rf "$TMP51"
# --- Scenario 52: a trailing value-taking flag fails closed (#1620) ---
# `--since` given last made `shift 2` a no-op, so the argv loop spun forever.
inc_scenario "Scenario 52: trailing --since / --until with no value exits 1 (no hang)"
ERR52="$(mktemp)"
for flag in --since --until; do
  timeout 20 bash "$HELPER" "$flag" >/dev/null 2>"$ERR52" </dev/null
  RC52=$?
  if [ "$RC52" -eq 1 ]; then
    pass_msg "trailing $flag -> exit 1"
  else
    fail_msg "trailing $flag should exit 1, got rc=$RC52 (124 = hung)"
  fi
  if grep -qF 'Usage: cost-latency-report.sh' "$ERR52"; then
    pass_msg "trailing $flag prints the usage line on stderr"
  else
    fail_msg "trailing $flag should print the usage line on stderr (got: $(head -1 "$ERR52"))"
  fi
done
rm -f "$ERR52"

# --- Scenario 53: --by-session per-session cost breakdown (#1637) ---
# Three sessions: a chatty NON-pipeline orchestrator session (no skill → other),
# a fullsend session (orchestrator + an inline subagent row), and a small one.
# BY SESSION ranks by $ desc (never tokens.total); size = input+output+
# cache_creation; session ids truncate to 8 chars; --top-n caps the list with a
# "(+K more sessions)" tail. --by-session works with or without --tokenomics and
# only APPENDS the BY SESSION block (the rest of the output is byte-identical).
inc_scenario "Scenario 53: --by-session per-session cost breakdown (#1637)"

TMP53="$(mktemp -d)"
cp "$FIXTURE_DIR"/*.json "$TMP53/" 2>/dev/null
# Opus 4.8 default input rate 5/1M: chatty 10M → $50; fullsend orch 2M ($10) +
# inline execute 4M ($20) → $30; small inline plan 0.1M → $0.50.
{
  echo '{"schema_version":2,"record_key":"K53C1","issue":"","stage":"orchestrator","session_id":"chatty-session-1","agent_id":"","agent_kind":"main","model":"claude-opus-4-8","tokens":{"input":4000000,"output":0,"cache_read":0,"cache_creation":0,"total":4000000},"duration_ms":null,"ts_start":"2026-05-11T10:00:00Z"}'
  echo '{"schema_version":2,"record_key":"K53C2","issue":"","stage":"orchestrator","session_id":"chatty-session-1","agent_id":"","agent_kind":"main","model":"claude-opus-4-8","tokens":{"input":6000000,"output":0,"cache_read":0,"cache_creation":0,"total":6000000},"duration_ms":null,"ts_start":"2026-05-11T11:00:00Z"}'
  echo '{"schema_version":2,"record_key":"K53F1","issue":"","stage":"orchestrator","session_id":"fullsend-sess-2","agent_id":"","agent_kind":"main","model":"claude-opus-4-8","skill":"pipeline:fullsend","tokens":{"input":2000000,"output":0,"cache_read":0,"cache_creation":0,"total":2000000},"duration_ms":null,"ts_start":"2026-05-11T10:00:00Z"}'
  echo '{"schema_version":2,"record_key":"K53F2","issue":"202","stage":"execute","session_id":"fullsend-sess-2","agent_id":"a53f","agent_kind":"inline","model":"claude-opus-4-8","tokens":{"input":4000000,"output":0,"cache_read":0,"cache_creation":0,"total":4000000},"duration_ms":60000,"ts_start":"2026-05-11T10:05:00Z","ts_end":"2026-05-11T10:06:00Z"}'
  echo '{"schema_version":2,"record_key":"K53S1","issue":"202","stage":"plan","session_id":"small-sess-3","agent_id":"a53s","agent_kind":"inline","model":"claude-opus-4-8","tokens":{"input":100000,"output":0,"cache_read":0,"cache_creation":0,"total":100000},"duration_ms":30000,"ts_start":"2026-05-11T10:07:00Z","ts_end":"2026-05-11T10:07:30Z"}'
} > "$TMP53/capture.jsonl"

run53() {
  env -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_INPUT \
      -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_OUTPUT \
      -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_CACHE_CREATION \
      -u PIPELINE_PRICE_CLAUDE_OPUS_4_8_CACHE_READ \
    bash "$HELPER" "$@" 2>/dev/null
}
# by_session_block — the BY SESSION header line through the end of its rows.
by_session_block() { awk '/^BY SESSION/{f=1} f && /^$/{exit} f'; }
# strip_by_session — drop the BY SESSION block AND the blank separator line
# emitted before it, so a --by-session run compares byte-for-byte to the run
# without the flag.
strip_by_session() {
  awk '
    held && /^BY SESSION/ { held=0; skip=1; next }
    held { print ""; held=0 }
    skip && /^$/ { skip=0 }
    skip { next }
    /^$/ { held=1; next }
    { print }
    END { if (held) print "" }'
}

OUT53="$(run53 --fixture "$TMP53" --by-session)"
BS53="$(printf '%s\n' "$OUT53" | by_session_block)"
if [ -n "$BS53" ]; then
  pass_msg "--by-session (no --tokenomics) prints a BY SESSION table"
else
  fail_msg "--by-session should print a BY SESSION table (got: $OUT53)"
fi
ORDER53="$(printf '%s\n' "$BS53" | awk -F'|' 'NR>2 && /\|/ {gsub(/ /,"",$1); printf "%s ", $1}')"
if [ "$ORDER53" = "chatty-s fullsend small-se " ]; then
  pass_msg "BY SESSION ranked by \$ desc with 8-char ids (chatty, fullsend, small)"
else
  fail_msg "BY SESSION order should be 'chatty-s fullsend small-se', got '$ORDER53' (block: $BS53)"
fi
CHATTY53="$(printf '%s\n' "$BS53" | grep -E '^chatty-s[[:space:]]*\|')"
CHATTY53_BUCKET="$(printf '%s' "$CHATTY53" | awk -F'|' '{gsub(/ /,"",$3); print $3}')"
CHATTY53_USD="$(printf '%s' "$CHATTY53" | awk -F'|' '{gsub(/ /,"",$7); print $7}')"
if [ "$CHATTY53_BUCKET" = "other" ] && [ "$CHATTY53_USD" = "50.00" ]; then
  pass_msg "chatty non-pipeline session: bucket other, \$50.00 (its two deltas summed)"
else
  fail_msg "chatty session should be bucket=other \$=50.00, got bucket=$CHATTY53_BUCKET \$=$CHATTY53_USD ($CHATTY53)"
fi
FULL53="$(printf '%s\n' "$BS53" | grep -E '^fullsend[[:space:]]*\|')"
FULL53_F="$(printf '%s' "$FULL53" | awk -F'|' '{for(i=2;i<=7;i++) gsub(/ /,"",$i); print $2"/"$3"/"$4"/"$5"/"$7}')"
if [ "$FULL53_F" = "2/fullsend/2000000/4000000/30.00" ]; then
  pass_msg "fullsend session: N=2, bucket fullsend, orch size 2M, sub size 4M, \$30.00"
else
  fail_msg "fullsend session should be 2/fullsend/2000000/4000000/30.00, got $FULL53_F ($FULL53)"
fi
SMALL53_BUCKET="$(printf '%s\n' "$BS53" | grep -E '^small-se[[:space:]]*\|' | awk -F'|' '{gsub(/ /,"",$3); print $3}')"
if [ "$SMALL53_BUCKET" = "-" ]; then
  pass_msg "session with no orchestrator rows renders bucket '-'"
else
  fail_msg "small session (no orchestrator rows) bucket should be '-', got '$SMALL53_BUCKET'"
fi

# --top-n caps the list and reports the remainder.
TOPN53="$(run53 --fixture "$TMP53" --by-session --top-n 2 | by_session_block)"
if grep -qF '(+1 more sessions)' <<<"$TOPN53" \
   && ! grep -qE '^small-se' <<<"$TOPN53"; then
  pass_msg "--top-n 2 caps BY SESSION and prints '(+1 more sessions)'"
else
  fail_msg "--top-n 2 should cap BY SESSION with '(+1 more sessions)' (got: $TOPN53)"
fi

# With --tokenomics the block sits right after STAGE COST.
TOKBS53="$(run53 --fixture "$TMP53" --tokenomics --by-session)"
AFTER53="$(printf '%s\n' "$TOKBS53" | awk '/^STAGE COST/{f=1; next} f && /^$/{getline; print; exit}')"
case "$AFTER53" in
  "BY SESSION"*) pass_msg "--tokenomics --by-session: BY SESSION follows STAGE COST" ;;
  *) fail_msg "--tokenomics --by-session: BY SESSION should follow STAGE COST (next header: $AFTER53)" ;;
esac

# --by-session only APPENDS: stripping the block yields the flagless output
# byte-for-byte, for default and --tokenomics, on both fixtures.
for fx in "$TMP53" "$REPO_ROOT/tests/fixtures/tokenomics-report"; do
  for mode in "" "--tokenomics"; do
    A53="$(run53 --fixture "$fx" $mode)"
    B53="$(run53 --fixture "$fx" $mode --by-session | strip_by_session)"
    if [ "$A53" = "$B53" ]; then
      pass_msg "--by-session only appends BY SESSION ($(basename "$fx") ${mode:-default})"
    else
      fail_msg "--by-session changed output beyond the BY SESSION block ($(basename "$fx") ${mode:-default}): $(diff <(printf '%s\n' "$A53") <(printf '%s\n' "$B53") | head -5)"
    fi
    if grep -q '^BY SESSION' <<<"$A53"; then
      fail_msg "BY SESSION rendered WITHOUT --by-session ($(basename "$fx") ${mode:-default})"
    else
      pass_msg "no BY SESSION block without the flag ($(basename "$fx") ${mode:-default})"
    fi
  done
done

# --help documents the flag; --per-day forwards it to each day's run.
if _gq="$(bash "$HELPER" --help 2>&1)" && grep -q -- '--by-session' <<<"$_gq"; then
  pass_msg "--help documents --by-session"
else
  fail_msg "--help missing --by-session"
fi
PD53="$(run53 --fixture "$TMP53" --per-day --since 2026-05-11 --until 2026-05-11 --by-session)"
if grep -q '^=== DAY 2026-05-11' <<<"$PD53" && grep -q '^BY SESSION' <<<"$PD53"; then
  pass_msg "--per-day --by-session forwards the flag to the day run"
else
  fail_msg "--per-day --by-session should render BY SESSION inside the day block"
fi
rm -rf "$TMP53"

echo ""
echo "== RESULTS =="
echo "Passed: $PASS"
echo "Failed: $FAIL"
[ "$FAIL" -eq 0 ]
