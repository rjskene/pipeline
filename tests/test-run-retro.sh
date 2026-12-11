#!/bin/bash
set -uo pipefail
# Fixture PRs target `evolve`, run-retro's default when PIPELINE_BASE_BRANCH is
# unset; a caller export (e.g. a sourced pipeline.config) must not skew them.
unset PIPELINE_BASE_BRANCH
#
# Tests for scripts/run-retro.sh — the per-cycle evolve-loop retro
# (issue #1272, tracker #1271, spec §4/§7).
#
# Fixture-driven: every scenario runs `--fixture <dir>` so no live `gh`, `git`
# or `cost-latency-report.sh` call is made. See tests/fixtures/run-retro/README.md
# for the substrate contract and the numbers pinned below.
#
# BEHAVIOUR TESTS ONLY. Nothing here greps SKILL.md / CLAUDE.md prose (spec §6).
# The `prose-pinning tests` metric asserted in Scenario 8 is a COUNT PRODUCED BY
# THE SCRIPT UNDER TEST, not an assertion about prose content.
#
# Machine-readable seams the asserts depend on:
#   --dump-baseline  -> `BASELINE <row>/<label> = <value>[ <unit>]` (one per line)
#   --dump-computed  -> `COMPUTED <row>/<label> = <value>[ <unit>]` (one per line)
# Unit-less values carry NO trailing space. `<value>` is either a number or an
# `n/a (<reason>)` string.
#

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
HELPER="$REPO_ROOT/scripts/run-retro.sh"
FIXTURE_DIR="$REPO_ROOT/tests/fixtures/run-retro"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

inc_scenario() { echo ""; echo "-- $1 --"; }

# The NEWEST cycle has no successor `Cycle N+1 (<date>` header, so its window's
# upper bound is a clock. Every cycle-1 scenario injects it instead of reading
# the wall clock, so the pinned counts can never drift with the calendar. The
# env seam is used for the behaviour runs (Scenario 11 asserts the `--now` flag
# is byte-equivalent to it); cycle 0's window is bounded by the `Cycle 1` header
# and needs no clock at all.
CYCLE1_NOW="2026-09-19T00:00:00Z"

TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

# mkfix <name> [tracker=<file>|none] [toolog=<file>|none] [rm=<basename>]...
# Copies the fixture dir to a temp dir and swaps variant files over the
# canonical names the script reads. Echoes the temp dir path.
mkfix() {
  local name="$1"; shift
  local dir="$TMP_ROOT/$name" v
  rm -rf "$dir"
  cp -r "$FIXTURE_DIR" "$dir"
  while [ $# -gt 0 ]; do
    case "$1" in
      tracker=none) rm -f "$dir/tracker.md" ;;
      tracker=*)    v="${1#tracker=}"; cp "$FIXTURE_DIR/$v" "$dir/tracker.md" ;;
      toolog=none)  rm -f "$dir/tool-use.log" ;;
      toolog=*)     v="${1#toolog=}"; cp "$FIXTURE_DIR/$v" "$dir/tool-use.log" ;;
      denylog=none) rm -f "$dir/hook-denials.jsonl" ;;
      denylog=*)    v="${1#denylog=}"; cp "$FIXTURE_DIR/$v" "$dir/hook-denials.jsonl" ;;
      rm=*)         rm -f "$dir/${1#rm=}" ;;
    esac
    shift
  done
  printf '%s' "$dir"
}

# has_line <text> <exact line>   — whole-line, fixed-string
has_line() { printf '%s\n' "$1" | grep -qxF -- "$2"; }
# has_re <text> <ERE>
has_re() { printf '%s\n' "$1" | grep -qE -- "$2"; }
# has_sub <text> <fixed substring>
has_sub() { printf '%s\n' "$1" | grep -qF -- "$2"; }
# value_of <dump text> <key>  — echoes the RHS of `COMPUTED <key> = `
value_of() { printf '%s\n' "$1" | sed -n "s|^COMPUTED $2 = ||p" | head -1; }

expect_line() { # <label> <text> <exact line>
  if has_line "$2" "$3"; then pass_msg "$1"; else fail_msg "$1 (missing line: $3)"; fi
}
expect_re() { # <label> <text> <ERE>
  if has_re "$2" "$3"; then pass_msg "$1"; else fail_msg "$1 (no line matching: $3)"; fi
}
expect_sub() { # <label> <text> <substring>
  if has_sub "$2" "$3"; then pass_msg "$1"; else fail_msg "$1 (missing: $3)"; fi
}
refute_sub() { # <label> <text> <substring>
  if has_sub "$2" "$3"; then fail_msg "$1 (unexpectedly present: $3)"; else pass_msg "$1"; fi
}

# ---------------------------------------------------------------------------
# Scenario 1: scaffolding
# ---------------------------------------------------------------------------
inc_scenario "Scenario 1: scaffolding"

if [ -f "$HELPER" ]; then
  pass_msg "script file exists at scripts/run-retro.sh"
else
  fail_msg "script file missing at scripts/run-retro.sh"
fi

if [ -x "$HELPER" ]; then
  pass_msg "script is executable"
else
  fail_msg "script is not executable"
fi

if [ -f "$HELPER" ] && head -1 "$HELPER" | grep -q '^#!/bin/bash'; then
  pass_msg "script has #!/bin/bash shebang"
else
  fail_msg "script missing #!/bin/bash shebang"
fi

# ---------------------------------------------------------------------------
# Scenario 2: --help banner names the stable CLI surface
# ---------------------------------------------------------------------------
inc_scenario "Scenario 2: --help banner"

HELP_OUT="$(bash "$HELPER" --help 2>&1)"
HELP_RC=$?
if [ "$HELP_RC" -eq 0 ]; then
  pass_msg "--help exits 0"
else
  fail_msg "--help exited $HELP_RC (expected 0)"
fi

if printf '%s' "$HELP_OUT" | grep -qi 'usage'; then
  pass_msg "--help prints a usage banner"
else
  fail_msg "--help printed no usage banner (got: $(printf '%s' "$HELP_OUT" | head -1))"
fi

for flag in --cycle --post --tracker --since --write --fixture --now --rows-moved --index; do
  if printf '%s' "$HELP_OUT" | grep -qF -- "$flag"; then
    pass_msg "--help banner names $flag"
  else
    fail_msg "--help banner does not name $flag"
  fi
done

# ---------------------------------------------------------------------------
# Scenario 3: non-vacuity control FIRST, then arg validation, then output bound
#
# The three exit-non-zero asserts below are NOT red at the RED commit: `bash
# <missing file>` exits 127, which already satisfies "exits non-zero". They are
# paired with the exits-0 control that runs FIRST — a stub that non-zero-exits
# on everything fails that control. Do not drop the pairing.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 3: arg validation + output bound"

bash "$HELPER" --cycle 1 --fixture "$FIXTURE_DIR" >/dev/null 2>&1
RC=$?
if [ "$RC" -eq 0 ]; then
  pass_msg "non-vacuity control: --cycle 1 --fixture DIR exits 0"
else
  fail_msg "non-vacuity control: --cycle 1 --fixture DIR exited $RC (expected 0)"
fi

bash "$HELPER" --bogus >/dev/null 2>&1
if [ $? -ne 0 ]; then
  pass_msg "--bogus exits non-zero"
else
  fail_msg "--bogus exited 0 (expected non-zero)"
fi

bash "$HELPER" >/dev/null 2>&1
if [ $? -ne 0 ]; then
  pass_msg "bare invocation (missing --cycle) exits non-zero"
else
  fail_msg "bare invocation exited 0 (expected non-zero)"
fi

bash "$HELPER" --cycle abc --fixture "$FIXTURE_DIR" >/dev/null 2>&1
if [ $? -ne 0 ]; then
  pass_msg "--cycle abc exits non-zero"
else
  fail_msg "--cycle abc exited 0 (expected non-zero)"
fi

# `wc -l` over the PIPE (not over a quoted var) so empty output counts 0 lines —
# the `-ge 1` half is the non-vacuity guard; `-le 60` alone passes on no output.
LINES=$(bash "$HELPER" --cycle 0 --fixture "$FIXTURE_DIR" 2>/dev/null | wc -l)
if [ "$LINES" -ge 1 ] && [ "$LINES" -le 60 ]; then
  pass_msg "stdout is bounded to 1..60 lines (got $LINES)"
else
  fail_msg "stdout line count out of the 1..60 bound (got $LINES)"
fi

# Baseline report reused by several scenarios below.
REPORT0="$(bash "$HELPER" --cycle 0 --fixture "$FIXTURE_DIR" 2>/dev/null)"

# ---------------------------------------------------------------------------
# Scenario 4: `## Cycle issues` parse
# ---------------------------------------------------------------------------
inc_scenario "Scenario 4: cycle-issues parse"

expect_line "cycle 0 issue list is exactly 1272 1273 1274" \
  "$REPORT0" "cycle-issues: 1272 1273 1274"

FIX2="$(mkfix two-cycle tracker=tracker-2cycle.md)"
REPORT1="$(bash "$HELPER" --cycle 1 --fixture "$FIX2" 2>/dev/null)"
expect_line "cycle 1 issue list is exactly 1281 1282 (2-cycle tracker)" \
  "$REPORT1" "cycle-issues: 1281 1282"

REPORT0B="$(bash "$HELPER" --cycle 0 --fixture "$FIX2" 2>/dev/null)"
expect_line "cycle 0 list stops at the next 'Cycle ' paragraph (2-cycle tracker)" \
  "$REPORT0B" "cycle-issues: 1272 1273 1274"

REPORT9="$(bash "$HELPER" --cycle 9 --fixture "$FIXTURE_DIR" 2>/dev/null)"
if has_re "$REPORT9" '^cycle-issues:'; then
  if has_re "$REPORT9" '^cycle-issues:.*[0-9]{4}'; then
    fail_msg "cycle 9 (absent) should list no issues"
  else
    pass_msg "cycle 9 (absent) lists no issues"
  fi
else
  fail_msg "cycle 9 emitted no cycle-issues: line at all"
fi

# ---------------------------------------------------------------------------
# Scenario 5: baseline-cell decomposition (--dump-baseline)
#
# The two hardest compound cells of the live #1271 table plus the three other
# multi-atom rows. These pins are what prove the decomposition grammar
# (parenthetical unwrap -> atom split -> numeric-token + unit parse) works;
# whole-cell numeric parsing renders n/a for 13 of the 14 rows.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 5: baseline decomposition"

DUMP_B="$(bash "$HELPER" --cycle 0 --fixture "$FIXTURE_DIR" --dump-baseline 2>/dev/null)"

while IFS= read -r want; do
  [ -z "$want" ] && continue
  expect_line "decomposed: ${want#BASELINE }" "$DUMP_B" "$want"
done <<'BASELINES'
BASELINE median path b pr/loc = 320
BASELINE median path b pr/tokens = 23000000
BASELINE median path b pr/min = 44
BASELINE median path b pr/usd = 55 $
BASELINE median path b pr/tokens/loc = 67000
BASELINE harness mass/skills = 18
BASELINE harness mass/words = 55000
BASELINE harness mass/scripts = 84
BASELINE harness mass/scripts loc = 20000
BASELINE harness mass/hooks = 14
BASELINE harness mass/hooks loc = 5000
BASELINE harness mass/tests = 405
BASELINE harness mass/tests loc = 69000
BASELINE prose-pinning tests/grep skill.md = 165
BASELINE prose-pinning tests/grep claude.md = 38
BASELINE issue-number archaeology in skill bodies/refs = 351
BASELINE issue-number archaeology in skill bodies/distinct = 130
BASELINE doc/behaviour contradictions/value = 4
BASELINES

# ---------------------------------------------------------------------------
# Scenario 6: tracker degradation never fails the run
# ---------------------------------------------------------------------------
inc_scenario "Scenario 6: tracker degradation"

FIX_NOTRACK="$(mkfix no-tracker tracker=none)"
OUT_NOTRACK="$(bash "$HELPER" --cycle 0 --fixture "$FIX_NOTRACK" --dump-baseline 2>/dev/null)"
RC=$?
if [ "$RC" -eq 0 ]; then
  pass_msg "absent tracker.md still exits 0"
else
  fail_msg "absent tracker.md exited $RC (expected 0)"
fi
expect_sub "absent tracker.md renders the unreadable reason" \
  "$OUT_NOTRACK" "n/a (tracker body unreadable)"

FIX_GARBLED="$(mkfix garbled tracker=tracker-garbled.md)"
OUT_GARBLED="$(bash "$HELPER" --cycle 0 --fixture "$FIX_GARBLED" --dump-baseline 2>/dev/null)"
RC=$?
if [ "$RC" -eq 0 ]; then
  pass_msg "garbled tracker (no baseline section) still exits 0"
else
  fail_msg "garbled tracker exited $RC (expected 0)"
fi
expect_sub "garbled tracker renders the unreadable reason" \
  "$OUT_GARBLED" "n/a (tracker body unreadable)"

FIX_NONNUM="$(mkfix non-numeric tracker=tracker-nonnumeric.md)"
OUT_NONNUM="$(bash "$HELPER" --cycle 0 --fixture "$FIX_NONNUM" --dump-baseline 2>/dev/null)"
expect_sub "a cell with zero numeric atoms renders the non-numeric reason" \
  "$OUT_NONNUM" "n/a (non-numeric baseline)"
# ...and the OTHER rows still decompose (the non-numeric path is per-row, not global).
expect_line "non-numeric row does not poison the rest of the table" \
  "$OUT_NONNUM" "BASELINE harness mass/skills = 18"

# ---------------------------------------------------------------------------
# Scenario 7: cost / latency rows scoped to the cycle's issues
#
# rows.json holds #1272 + #1273 (in cycle 0) and #9999 (out of cycle), chosen so
# leaking #9999 into the median shifts EVERY metric. See the fixture README.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 7: cost/latency rows scoped to cycle issues"

DUMP_C="$(bash "$HELPER" --cycle 0 --fixture "$FIXTURE_DIR" --dump-computed 2>/dev/null)"

expect_re "median loc over in-cycle issues only = 300" \
  "$DUMP_C" '^COMPUTED median path b pr/loc = 300(\.0)?$'
expect_re "median tokens over in-cycle issues only = 22000000" \
  "$DUMP_C" '^COMPUTED median path b pr/tokens = 22000000(\.0)?$'
expect_re "median tokens/LOC over in-cycle issues only = 70000" \
  "$DUMP_C" '^COMPUTED median path b pr/tokens/loc = 70000(\.0)?$'
expect_re "median wall-clock over in-cycle issues only = 45 min" \
  "$DUMP_C" '^COMPUTED median path b pr/min = 45(\.0)?$'

# Negative controls: the out-of-cycle row must not be in the median.
refute_sub "out-of-cycle issue does not shift the loc median" \
  "$DUMP_C" "COMPUTED median path b pr/loc = 400"
refute_sub "out-of-cycle issue does not shift the tokens/LOC median" \
  "$DUMP_C" "COMPUTED median path b pr/tokens/loc = 80000"

expect_line "no per-issue \$ in the rows JSON renders a named reason" \
  "$DUMP_C" "COMPUTED median path b pr/usd = n/a (no per-issue cost in rows JSON)"

# Cycle-0 issue #1274 has no row in rows.json.
WINDOW_LINE="$(printf '%s\n' "$REPORT0" | grep -F 'n/a (outside PR window)' | head -1)"
if [ -n "$WINDOW_LINE" ]; then
  if printf '%s' "$WINDOW_LINE" | grep -q '1274'; then
    pass_msg "cycle issue with no rows.json row renders n/a (outside PR window) and names #1274"
  else
    fail_msg "n/a (outside PR window) line does not name the missing issue #1274 (got: $WINDOW_LINE)"
  fi
else
  fail_msg "no 'n/a (outside PR window)' line for cycle issue #1274"
fi

FIX_NOROWS="$(mkfix no-rows rm=rows.json)"
OUT_NOROWS="$(bash "$HELPER" --cycle 0 --fixture "$FIX_NOROWS" --dump-computed 2>/dev/null)"
RC=$?
if [ "$RC" -eq 0 ]; then
  pass_msg "absent rows.json still exits 0"
else
  fail_msg "absent rows.json exited $RC (expected 0)"
fi
expect_sub "absent rows.json renders the no-substrate reason" \
  "$OUT_NOROWS" "n/a (no rows substrate)"

# ---------------------------------------------------------------------------
# Scenario 8: harness-mass rows + baseline/computed join coverage
#
# These are measured off the working tree, which always exists, so they are
# never n/a. The join-coverage assert is the one that fails if the Scenario 5
# decomposition regresses to whole-cell parsing (key spellings stop agreeing).
# ---------------------------------------------------------------------------
inc_scenario "Scenario 8: harness-mass rows + join coverage"

MASS_KEYS=(
  "harness mass/skills"
  "harness mass/words"
  "harness mass/scripts"
  "harness mass/scripts loc"
  "harness mass/hooks"
  "harness mass/hooks loc"
  "harness mass/tests"
  "harness mass/tests loc"
  "prose-pinning tests/grep skill.md"
  "prose-pinning tests/grep claude.md"
  "issue-number archaeology in skill bodies/refs"
  "issue-number archaeology in skill bodies/distinct"
)

# Non-vacuity guard, asserted FIRST: at RED both sides are empty and the
# subset check below would hold trivially (∅ ⊆ ∅). Do not drop this pairing.
FOUND=0
for k in "${MASS_KEYS[@]}"; do
  v="$(value_of "$DUMP_C" "$k")"
  case "$v" in
    ''|*[!0-9]*) ;;
    *) FOUND=$((FOUND + 1)) ;;
  esac
done
if [ "$FOUND" -ge 8 ]; then
  pass_msg "non-vacuity guard: at least 8 harness-mass keys computed as bare integers (got $FOUND)"
else
  fail_msg "non-vacuity guard: only $FOUND harness-mass keys computed as bare integers (need >= 8)"
fi

for k in "${MASS_KEYS[@]}"; do
  v="$(value_of "$DUMP_C" "$k")"
  case "$v" in
    ''|*[!0-9]*) fail_msg "COMPUTED $k is not a bare integer (got: '${v:-<missing>}')" ;;
    *)           pass_msg "COMPUTED $k is a bare integer ($v)" ;;
  esac
done

for k in "${MASS_KEYS[@]}"; do
  if printf '%s\n' "$DUMP_B" | grep -qF "BASELINE $k = "; then
    pass_msg "join coverage: computed key '$k' exists on the baseline side"
  else
    fail_msg "join coverage: computed key '$k' has NO baseline counterpart (key spellings diverged)"
  fi
done

# ---------------------------------------------------------------------------
# Scenario 9: friction denial row is FIELD-SCOPED, never a whole-line grep
#
# hooks/log-tool-use.sh writes `ts \t phase \t tool \t session=<id> \t summary`
# and logs INVOCATIONS only — there is no decision field, so no denial record
# can exist today. A whole-line `grep -c BLOCKED` counts the retro's own
# investigation (the summary field carries the agent's Bash command verbatim).
#
# hooks/_deny_log.py (#1352) closes that gap with .claude/logs/hook-denials.jsonl
# — when present it is the PRIMARY source; tool-use.log stays the fallback.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 9: friction denial row (field-scoped)"

NO_DECISION="n/a (no hook-denials.jsonl — PIPELINE_LOGS_ENABLED=false or pre-#1352; tool-use.log has no decision field)"

FIX_NODENY="$(mkfix no-denylog denylog=none)"
DUMP_NODENY="$(bash "$HELPER" --cycle 0 --fixture "$FIX_NODENY" --dump-computed 2>/dev/null)"
expect_line "clean tool-use.log renders the renamed no-decision-field reason (not 0)" \
  "$DUMP_NODENY" "COMPUTED friction/denials = $NO_DECISION"

FIX_SUMBLK="$(mkfix summary-blocked toolog=tool-use-summary-blocked.log denylog=none)"
DUMP_SUMBLK="$(bash "$HELPER" --cycle 0 --fixture "$FIX_SUMBLK" --dump-computed 2>/dev/null)"
expect_line "BLOCKED in the field-5 SUMMARY still renders n/a (self-inflation guard)" \
  "$DUMP_SUMBLK" "COMPUTED friction/denials = $NO_DECISION"

FIX_DENIED="$(mkfix denied toolog=tool-use-denied.log denylog=none)"
DUMP_DENIED="$(bash "$HELPER" --cycle 0 --fixture "$FIX_DENIED" --dump-computed 2>/dev/null)"
expect_line "deny log absent: legacy tool-use.log 'denied' count still renders (backward-compat, 2 in the fixture)" \
  "$DUMP_DENIED" "COMPUTED friction/denials = 2"

DUMP_DENIED_SINCE="$(bash "$HELPER" --cycle 0 --fixture "$FIX_DENIED" --since 2026-09-03 --dump-computed 2>/dev/null)"
expect_line "--since excludes denial records older than the window (2 -> 1)" \
  "$DUMP_DENIED_SINCE" "COMPUTED friction/denials = 1"

# hook-denials.jsonl present (default fixture) is now the PRIMARY source: 4 of
# the 5 fixture records fall inside cycle 0's window (>= 2026-09-05), one
# (2026-09-04) is excluded as before the tracker's `Cycle 0 (` date.
expect_line "hook-denials.jsonl present: in-window count with per-hook breakdown (count desc, then name)" \
  "$DUMP_C" "COMPUTED friction/denials = 4 (hook-denials.jsonl; block_deletions=2 enforce-ci-wait=1 restrict_paths=1)"

DUMP_DENYLOG_SINCE="$(bash "$HELPER" --cycle 0 --fixture "$FIXTURE_DIR" --since 2026-09-07 --dump-computed 2>/dev/null)"
expect_line "--since further narrows the deny-log count (4 -> 2)" \
  "$DUMP_DENYLOG_SINCE" "COMPUTED friction/denials = 2 (hook-denials.jsonl; enforce-ci-wait=1 restrict_paths=1)"

FIX_DENYLOG_ONLY="$(mkfix denylog-only toolog=none denylog=hook-denials.jsonl)"
DUMP_DENYLOG_ONLY="$(bash "$HELPER" --cycle 0 --fixture "$FIX_DENYLOG_ONLY" --dump-computed 2>/dev/null)"
expect_line "hook-denials.jsonl is used even when tool-use.log is absent" \
  "$DUMP_DENYLOG_ONLY" "COMPUTED friction/denials = 4 (hook-denials.jsonl; block_deletions=2 enforce-ci-wait=1 restrict_paths=1)"

DUMP_DENYLOG_ZERO="$(bash "$HELPER" --cycle 0 --fixture "$FIXTURE_DIR" --since 2026-09-08 --dump-computed 2>/dev/null)"
expect_line "zero in-window deny records render 0, not n/a" \
  "$DUMP_DENYLOG_ZERO" "COMPUTED friction/denials = 0 (hook-denials.jsonl; none in window)"

# ---------------------------------------------------------------------------
# Scenario 10: HARNESS-FRICTION harvest, compactions, hotfix/manual-merge/human
# ---------------------------------------------------------------------------
inc_scenario "Scenario 10: friction harvest + operator-escape counts"

FRICTION_A="HARNESS-FRICTION: doctor.sh documented a single excluded label | PIPELINE_LABELS_EXCLUDED is pipe-separated"
FRICTION_B="HARNESS-FRICTION: the SessionStart refresh hook claimed staging | the evolve clone runs the evolve branch"

expect_line "HARNESS-FRICTION lines are counted (2 across the cycle's issues)" \
  "$DUMP_C" "COMPUTED friction/harness-friction-lines = 2"
# #1300: STDOUT carries a POINTER, not the verbatim lines. The numeric summary
# leads the report, so the friction echo may not push it past the 1..60 bound;
# the verbatim record moves to the `--write` FILE, which is asserted below —
# the lines are proven to SURVIVE, not to vanish.
refute_sub "HARNESS-FRICTION line A is NOT echoed verbatim on stdout" "$REPORT0" "$FRICTION_A"
refute_sub "HARNESS-FRICTION line B is NOT echoed verbatim on stdout" "$REPORT0" "$FRICTION_B"
expect_re "stdout carries the friction pointer with the count and the named window" \
  "$REPORT0" '^friction: 2 lines — see cycle 0 issue comments$'

WRITE_FRICTION0="$TMP_ROOT/retros/cycle-00-friction.md"
rm -f "$WRITE_FRICTION0"
bash "$HELPER" --cycle 0 --fixture "$FIXTURE_DIR" --write "$WRITE_FRICTION0" >/dev/null 2>&1
FILE_REPORT0="$(cat "$WRITE_FRICTION0" 2>/dev/null)"
expect_sub "--write file keeps HARNESS-FRICTION line A verbatim" "$FILE_REPORT0" "$FRICTION_A"
expect_sub "--write file keeps HARNESS-FRICTION line B verbatim" "$FILE_REPORT0" "$FRICTION_B"

DUMP_SINCE="$(bash "$HELPER" --cycle 0 --fixture "$FIXTURE_DIR" --since 2026-09-03 --dump-computed 2>/dev/null)"
expect_line "--since excludes HARNESS-FRICTION comments older than the window (2 -> 1)" \
  "$DUMP_SINCE" "COMPUTED friction/harness-friction-lines = 1"

# friction/compactions never had a code path that could set it — a permanent
# `n/a (no transcript substrate)` literal — so #1396 deletes the row entirely.
refute_sub "friction/compactions row is REMOVED, not renders n/a (#1396)" \
  "$DUMP_C" "friction/compactions"
refute_sub "the human-readable report no longer prints a compactions line (#1396)" \
  "$REPORT0" "friction: compactions"

# The hotfix / manual-merge / human rows are CYCLE-SCOPED (#1281). Cycle 0's
# window is [2026-09-05, 2026-09-12): BOTH bounds come from the tracker's own
# `Cycle N (<date>` headers, so the 2-cycle tracker — the one that HAS a `Cycle 1`
# header — is what makes these assertions clock-independent rather than a bomb
# that goes off on 2026-09-12.
#
# Out-of-scope controls a repo-wide count picks up (fixtures README):
#   PR #1990    right base, merged 2026-08-01 — before every cycle window
#   PR #1991    inside the cycle-1 time range but merged into `main`
#   issue #1299 labelled `human`, in no `## Cycle …` block
DUMP_C0="$(bash "$HELPER" --cycle 0 --fixture "$FIX2" --dump-computed 2>/dev/null)"

expect_line "cycle 0 window holds no hotfix PR (#1990 pre-window, #1991 wrong base)" \
  "$DUMP_C0" "COMPUTED friction/hotfix = 0"
expect_line "manual-merge counted on the base branch inside the window only (#2002, not #1991)" \
  "$DUMP_C0" "COMPUTED friction/manual-merge = 1"
expect_line "human-label counted over the cycle's own issues only (#1274, not #1299)" \
  "$DUMP_C0" "COMPUTED friction/human = 1"
expect_line "cycle 0 names the comment window its friction harvest read" \
  "$DUMP_C0" "COMPUTED friction/harness-friction-window = cycle 0 issue comments"

# ---------------------------------------------------------------------------
# Scenario 11: escapes — all three sources
#
# Run at cycle 1 against the 2-cycle tracker so a PREVIOUS cycle exists:
#   hotfix     -> PR #2103, head ref feature/hotfix-1283
#   revert     -> PR #2104, conventional-commit `revert:` type
#   later-fix  -> PR #2101 (cycle 1) touches scripts/run-retro.sh, which PR #2001
#                 (cycle 0) also changed. NEGATIVE CONTROL: PR #2102 (cycle 1)
#                 touches only docs/retros/cycle-01.md — disjoint, so the count
#                 must be exactly 1, not 2.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 11: escapes + cycle-scoped friction (clock pinned)"

# Cycle 1 is the newest cycle, so its window is [2026-09-12, $CYCLE1_NOW).
# `escapes/revert` and `escapes/later-fix` are CONTROLS here: only the
# current-cycle PR set is windowed, never the previous-cycle set the later-fix
# file overlap is computed against — window both and `escapes/later-fix` is
# pinned at 0 forever.
DUMP_C1="$(PIPELINE_RETRO_NOW="$CYCLE1_NOW" bash "$HELPER" --cycle 1 --fixture "$FIX2" --dump-computed 2>/dev/null)"

expect_line "escapes: hotfix PRs counted by head ref" "$DUMP_C1" "COMPUTED escapes/hotfix = 1"
expect_line "escapes: revert PRs counted by conventional-commit type" "$DUMP_C1" "COMPUTED escapes/revert = 1"
expect_line "escapes: later fix PR touching a previous-cycle file counted (disjoint PR excluded)" \
  "$DUMP_C1" "COMPUTED escapes/later-fix = 1"

expect_line "cycle 1 friction/hotfix counts the in-window base-branch hotfix only (#2103)" \
  "$DUMP_C1" "COMPUTED friction/hotfix = 1"
expect_line "cycle 1 has no human-labelled issue (#1299 is in no cycle block)" \
  "$DUMP_C1" "COMPUTED friction/human = 0"
expect_line "cycle 1 has no in-window manual-merge PR (#1991 merged into main)" \
  "$DUMP_C1" "COMPUTED friction/manual-merge = 0"

# The `--now` FLAG is a behaviour seam, not just a banner string: pin it as
# byte-equivalent to the env form every scenario above injects.
DUMP_C1_FLAG="$(bash "$HELPER" --cycle 1 --now "$CYCLE1_NOW" --fixture "$FIX2" --dump-computed 2>/dev/null)"
if [ -z "$DUMP_C1_FLAG" ]; then
  fail_msg "--now $CYCLE1_NOW produced no output (the flag is not accepted)"
elif [ "$DUMP_C1_FLAG" = "$DUMP_C1" ]; then
  pass_msg "--now DATE is byte-equivalent to PIPELINE_RETRO_NOW=DATE"
else
  fail_msg "--now DATE did not reproduce PIPELINE_RETRO_NOW=DATE"
fi

# ---------------------------------------------------------------------------
# Scenario 11b: no resolvable cycle window degrades to a NAMED reason
#
# `--cycle 5` against the 2-cycle tracker: no `Cycle 5` header and no cycle-5
# issues, so neither the header nor the createdAt fallback yields a lower bound.
# The contract is a named reason — never a silent fall back to the repo-wide
# count, which is the mis-scoping this issue exists to remove.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 11b: no cycle window degradation"

DUMP_C5="$(bash "$HELPER" --cycle 5 --fixture "$FIX2" --dump-computed 2>/dev/null)"
expect_line "friction/hotfix renders a named reason when no cycle window resolves" \
  "$DUMP_C5" "COMPUTED friction/hotfix = n/a (no cycle window)"
expect_line "escapes/hotfix renders a named reason when no cycle window resolves" \
  "$DUMP_C5" "COMPUTED escapes/hotfix = n/a (no cycle window)"

# ---------------------------------------------------------------------------
# Scenario 11c: NO `Cycle N` header yet (Step 1 runs before Step 3 appends it,
# #1396), but the PREVIOUS cycle's tracker comment (`## Cycle 0`, with a
# `- retro:` line) exists. The window must date from THAT comment's own
# `createdAt` through `$RETRO_NOW`, not degrade to "no cycle window" — the
# same PR universe Scenario 11 already pins (#2101/#2102/#2103/#2104), so the
# expected numbers are identical.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 11c: cycle window dates from the prior cycle's comment when no header exists"

FIX_NOHDR="$(mkfix cycle1-noheader tracker=tracker-cycle1-noheader.md)"
DUMP_NOHDR="$(PIPELINE_RETRO_NOW="$CYCLE1_NOW" bash "$HELPER" --cycle 1 --fixture "$FIX_NOHDR" --dump-computed 2>/dev/null)"

expect_line "escapes/hotfix renders numeric, not n/a, with no Cycle 1 header" \
  "$DUMP_NOHDR" "COMPUTED escapes/hotfix = 1"
expect_line "escapes/revert renders numeric, not n/a, with no Cycle 1 header" \
  "$DUMP_NOHDR" "COMPUTED escapes/revert = 1"
expect_line "friction/hotfix renders numeric, not n/a, with no Cycle 1 header (#2103 in window)" \
  "$DUMP_NOHDR" "COMPUTED friction/hotfix = 1"
expect_line "friction/manual-merge renders numeric, not n/a, with no Cycle 1 header" \
  "$DUMP_NOHDR" "COMPUTED friction/manual-merge = 0"

# ---------------------------------------------------------------------------
# Scenario 11d: two cycles dated the SAME calendar day but distinct
# timestamps must not share a window / double-count a PR (backlog #80;
# cycles 13/14, 15/16). `tracker-sameday.md` carries `Cycle 20
# (2026-09-12T06:00:00Z…)` and `Cycle 21 (2026-09-12T18:00:00Z…)`; one hotfix
# PR merges in each half of the day.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 11d: same-day cycles are timestamp-granular, not date-granular"

FIX_SAMEDAY="$(mkfix sameday tracker=tracker-sameday.md)"
# Neither PR body carries a `Closes #` — the window (base + mergedAt) arm of
# cycle_prs() is the ONLY arm that can match, isolating the timestamp compare.
cat > "$FIX_SAMEDAY/prs.json" <<'JSON'
[
  {"number": 3101, "title": "fix(evolve): sameday early", "headRefName": "feature/hotfix-a", "baseRefName": "evolve", "body": "No linked issue.", "mergedAt": "2026-09-12T10:00:00Z", "labels": [], "files": ["a.txt"]},
  {"number": 3102, "title": "fix(evolve): sameday late", "headRefName": "feature/hotfix-b", "baseRefName": "evolve", "body": "No linked issue.", "mergedAt": "2026-09-12T19:00:00Z", "labels": [], "files": ["b.txt"]}
]
JSON

DUMP_SD20="$(bash "$HELPER" --cycle 20 --fixture "$FIX_SAMEDAY" --dump-computed 2>/dev/null)"
expect_line "cycle 20 (06:00-18:00 window) counts only its own early hotfix PR" \
  "$DUMP_SD20" "COMPUTED friction/hotfix = 1"

DUMP_SD21="$(PIPELINE_RETRO_NOW="2026-09-19T00:00:00Z" bash "$HELPER" --cycle 21 --fixture "$FIX_SAMEDAY" --dump-computed 2>/dev/null)"
expect_line "cycle 21 (18:00-now window) counts only its own late hotfix PR, not cycle 20's" \
  "$DUMP_SD21" "COMPUTED friction/hotfix = 1"

# ---------------------------------------------------------------------------
# Scenario 12: gate yield, weak-model pass, usage snapshot
# ---------------------------------------------------------------------------
inc_scenario "Scenario 12: gate yield, weak-model, usage snapshot"

expect_re "gate yield renders Flagged/evals as k/n (1 of 3 PR evals)" \
  "$REPORT0" 'Flagged/evals[^0-9]*1/3'
expect_re "gate yield renders Revise/plans as k/n (1 of 4 plan evals)" \
  "$REPORT0" 'Revise/plans[^0-9]*1/4'

WEAK_LINE="$(printf '%s\n' "$REPORT0" | grep -F 'weak-model' | head -1)"
if [ -n "$WEAK_LINE" ]; then
  if printf '%s' "$WEAK_LINE" | grep -qF 'n/a (no calibration slate; spec §8 cycle-1 deliverable)'; then
    pass_msg "weak-model pass row renders the named cycle-1 reason"
  else
    fail_msg "weak-model row present but reason wrong (got: $WEAK_LINE)"
  fi
else
  fail_msg "no weak-model pass row in the report"
fi

expect_re "usage snapshot reads five_hour from the LAST usage-gate record" "$REPORT0" 'five_hour[=: ]+41'
expect_re "usage snapshot reads seven_day from the LAST usage-gate record"  "$REPORT0" 'seven_day[=: ]+63'
expect_re "usage snapshot reads threshold from the LAST usage-gate record"  "$REPORT0" 'threshold[=: ]+80'
refute_sub "usage snapshot does not use the FIRST (stale) record" "$REPORT0" "five_hour=12"

FIX_NOUSAGE="$(mkfix no-usage rm=usage-gate.jsonl)"
REPORT_NOUSAGE="$(bash "$HELPER" --cycle 0 --fixture "$FIX_NOUSAGE" 2>/dev/null)"
expect_sub "absent usage-gate log renders a named reason" \
  "$REPORT_NOUSAGE" "n/a (no usage-gate log)"

# ---------------------------------------------------------------------------
# Scenario 13: deltas are an INNER JOIN on decomposed sub-metric keys
# ---------------------------------------------------------------------------
inc_scenario "Scenario 13: deltas"

expect_re "delta emitted for median path b pr/loc (320 baseline -> 300 computed)" \
  "$REPORT0" '^delta median path b pr/loc\b.*-20'

BKEYS_FILE="$TMP_ROOT/bkeys"
CKEYS_FILE="$TMP_ROOT/ckeys"
printf '%s\n' "$DUMP_B" | sed -n 's|^BASELINE \(.*\) = .*|\1|p' | LC_ALL=C sort -u > "$BKEYS_FILE"
# Only NUMERIC computed values can join — an `n/a (...)` computed value has no delta.
printf '%s\n' "$DUMP_C" | sed -n 's|^COMPUTED \(.*\) = [0-9][0-9.]*\( .*\)\{0,1\}$|\1|p' | LC_ALL=C sort -u > "$CKEYS_FILE"
JOINED=$(LC_ALL=C comm -12 "$BKEYS_FILE" "$CKEYS_FILE" | wc -l)
DELTAS=$(printf '%s\n' "$REPORT0" | grep -c '^delta ')

# Non-vacuity half FIRST: at RED both key sets are empty and the equality below
# holds trivially (0 == 0). Do not drop this pairing.
if [ "$DELTAS" -gt 0 ]; then
  pass_msg "non-vacuity guard: at least one delta line is emitted (got $DELTAS)"
else
  fail_msg "non-vacuity guard: no delta lines emitted"
fi
if [ "$DELTAS" -eq "$JOINED" ]; then
  pass_msg "one delta per joined key (deltas=$DELTAS, |BASELINE ∩ COMPUTED|=$JOINED)"
else
  fail_msg "delta count $DELTAS != joined key count $JOINED (decomposition/join divergence)"
fi

FIX_MISSROW="$(mkfix missing-row tracker=tracker-missing-row.md)"
REPORT_MISSROW="$(bash "$HELPER" --cycle 0 --fixture "$FIX_MISSROW" 2>/dev/null)"
expect_sub "computed key with no baseline row renders a named reason" \
  "$REPORT_MISSROW" "n/a (baseline row not found: harness mass/skills)"

# Baseline-only rows are informational passthroughs: no delta, no n/a noise.
PASSTHRU_LINE="$(printf '%s\n' "$REPORT0" | grep -F 'stage cost share' | head -1)"
if [ -n "$PASSTHRU_LINE" ]; then
  pass_msg "baseline-only row 'stage cost share' is carried as a passthrough"
  if printf '%s' "$PASSTHRU_LINE" | grep -qF 'n/a'; then
    fail_msg "passthrough row 'stage cost share' emits n/a noise (got: $PASSTHRU_LINE)"
  else
    pass_msg "passthrough row 'stage cost share' emits no n/a noise"
  fi
  if has_re "$REPORT0" '^delta stage cost share'; then
    fail_msg "passthrough row 'stage cost share' emitted a delta (it has no computed side)"
  else
    pass_msg "passthrough row 'stage cost share' emits no delta"
  fi
else
  fail_msg "baseline-only row 'stage cost share' is missing from the report"
fi

expect_sub "cycle 0 has no previous cycle and says so" "$REPORT0" "n/a (no previous cycle)"

expect_re "cycle 1 deltas against docs/retros/cycle-00.md" \
  "$REPORT1" '^prev-delta harness mass/skills\b'
refute_sub "cycle 1 does not claim there is no previous cycle" \
  "$REPORT1" "n/a (no previous cycle)"

# ---------------------------------------------------------------------------
# Scenario 14: pending verdicts (cycle N-1 issues measured by 'retro (next cycle)')
# ---------------------------------------------------------------------------
inc_scenario "Scenario 14: pending verdicts"

PENDING="$(printf '%s\n' "$REPORT1" | grep -F 'pending-verdicts:')"
if [ -n "$PENDING" ]; then
  pass_msg "cycle 1 emits a pending-verdicts: line"
  # Non-vacuity FIRST: an empty RHS satisfies the exclusion below trivially.
  if printf '%s' "$PENDING" | grep -qE 'pending-verdicts:[[:space:]]*[0-9]'; then
    pass_msg "non-vacuity guard: the pending-verdicts: line names at least one issue"
  else
    fail_msg "non-vacuity guard: the pending-verdicts: line names no issue (got: $PENDING)"
  fi
  if printf '%s' "$PENDING" | grep -q '1274'; then
    pass_msg "pending verdicts name #1274 (retro (next cycle), still unresolved)"
  else
    fail_msg "pending verdicts missing #1274 (got: $PENDING)"
  fi
  # The tracker's `## Cycle 0` comment records `#1273 no-effect`, so #1273 is
  # already resolved and must not be re-asked for. (The old "#1272 is excluded"
  # half was deleted as vacuous: verdict_candidates never proposes it — its body
  # says `Measured by: immediate` — so that assertion could not fail.)
  if printf '%s' "$PENDING" | grep -q '1273'; then
    fail_msg "pending verdicts wrongly include #1273 — the previous cycle comment already records it as no-effect (got: $PENDING)"
  else
    pass_msg "pending verdicts exclude #1273 (resolved by the previous cycle comment)"
  fi
else
  fail_msg "cycle 1 emitted no pending-verdicts: line"
fi

# ---------------------------------------------------------------------------
# Scenario 15: --post mode (mass + friction only, plus verdict candidates)
# ---------------------------------------------------------------------------
inc_scenario "Scenario 15: --post mode"

FIX_POST="$(mkfix post)"
TREE_BEFORE="$(find "$FIX_POST" -type f | LC_ALL=C sort | xargs md5sum | md5sum)"
POST_OUT="$(bash "$HELPER" --cycle 0 --post --fixture "$FIX_POST" 2>/dev/null)"
POST_RC=$?
TREE_AFTER="$(find "$FIX_POST" -type f | LC_ALL=C sort | xargs md5sum | md5sum)"

if [ "$POST_RC" -eq 0 ]; then
  pass_msg "--post exits 0"
else
  fail_msg "--post exited $POST_RC (expected 0)"
fi

# Must-CONTAIN guards run FIRST — the must-NOT-contain asserts below pass
# vacuously on empty output. Do not drop this pairing.
expect_sub "--post contains the harness-mass rows" "$POST_OUT" "harness mass"
expect_sub "--post contains the friction rows" "$POST_OUT" "friction"
refute_sub "--post omits the cost/latency rows" "$POST_OUT" "median path b pr"
if has_re "$POST_OUT" '^delta '; then
  fail_msg "--post emitted delta lines (deltas are a full-report row)"
else
  pass_msg "--post omits the delta rows"
fi

CAND="$(printf '%s\n' "$POST_OUT" | grep -F 'verdict-candidates:')"
if [ -n "$CAND" ]; then
  pass_msg "--post emits a verdict-candidates: line"
  if printf '%s' "$CAND" | grep -q '1273' && printf '%s' "$CAND" | grep -q '1274'; then
    pass_msg "verdict candidates name this cycle's retro-next-cycle issues (#1273, #1274)"
  else
    fail_msg "verdict candidates missing #1273/#1274 (got: $CAND)"
  fi
  if printf '%s' "$CAND" | grep -q '1272'; then
    fail_msg "verdict candidates wrongly include #1272 (Measured by: immediate)"
  else
    pass_msg "verdict candidates exclude #1272 (Measured by: immediate)"
  fi
else
  fail_msg "--post emitted no verdict-candidates: line"
fi

POST_LINES=$(bash "$HELPER" --cycle 0 --post --fixture "$FIX_POST" 2>/dev/null | wc -l)
if [ "$POST_LINES" -ge 1 ] && [ "$POST_LINES" -le 60 ]; then
  pass_msg "--post stdout is bounded to 1..60 lines (got $POST_LINES)"
else
  fail_msg "--post stdout line count out of the 1..60 bound (got $POST_LINES)"
fi

if [ "$TREE_BEFORE" = "$TREE_AFTER" ]; then
  pass_msg "--post writes nothing to the filesystem (fixture tree byte-identical)"
else
  fail_msg "--post modified the fixture tree"
fi

# ---------------------------------------------------------------------------
# Scenario 16: --write mode
# ---------------------------------------------------------------------------
inc_scenario "Scenario 16: --write mode"

WRITE_TARGET="$TMP_ROOT/retros/cycle-01.md"
rm -rf "$TMP_ROOT/retros"
WRITE_STDOUT="$(bash "$HELPER" --cycle 1 --fixture "$FIX2" --write "$WRITE_TARGET" 2>/dev/null)"
WRITE_RC=$?
WRITE_STDOUT_LINES=$(bash "$HELPER" --cycle 1 --fixture "$FIX2" --write "$WRITE_TARGET" 2>/dev/null | wc -l)

if [ "$WRITE_RC" -eq 0 ]; then
  pass_msg "--write exits 0"
else
  fail_msg "--write exited $WRITE_RC (expected 0)"
fi

if [ -s "$WRITE_TARGET" ]; then
  pass_msg "--write creates a non-empty file (parent dirs created)"
  FILE_LINES=$(wc -l < "$WRITE_TARGET")
  if [ "$WRITE_STDOUT_LINES" -ge 1 ] && [ "$WRITE_STDOUT_LINES" -le 60 ]; then
    pass_msg "--write keeps stdout bounded to 1..60 lines (got $WRITE_STDOUT_LINES)"
  else
    fail_msg "--write stdout line count out of the 1..60 bound (got $WRITE_STDOUT_LINES)"
  fi
  if [ "$FILE_LINES" -ge "$WRITE_STDOUT_LINES" ]; then
    pass_msg "--write file carries the full (untruncated) report (file=$FILE_LINES >= stdout=$WRITE_STDOUT_LINES)"
  else
    fail_msg "--write file ($FILE_LINES lines) is shorter than stdout ($WRITE_STDOUT_LINES lines)"
  fi
else
  fail_msg "--write did not create $WRITE_TARGET"
fi

# Without --write, nothing lands under docs/retros/.
BEFORE_RETROS="$(ls "$REPO_ROOT"/docs/retros/cycle-*.md 2>/dev/null | wc -l)"
bash "$HELPER" --cycle 1 --fixture "$FIX2" >/dev/null 2>&1
AFTER_RETROS="$(ls "$REPO_ROOT"/docs/retros/cycle-*.md 2>/dev/null | wc -l)"
if [ "$BEFORE_RETROS" -eq "$AFTER_RETROS" ]; then
  pass_msg "a run without --write creates no docs/retros/cycle-*.md"
else
  fail_msg "a run without --write created a file under docs/retros/"
fi

# ---------------------------------------------------------------------------
# Scenario 17a: the HARNESS-FRICTION comment window is per-mode and NAMED
#
# At cycle N>0 the full report reads the tracker's `## Cycle N-1` comment — the
# window the operator actually reads at step 1 — because the cycle-N tracker
# comment does not exist yet (step 7 writes it). `--post` runs before that, so it
# keeps reading the current cycle's ISSUE comments. The fixture's #1271 comment
# carries three HARNESS-FRICTION: lines and the cycle-1 issues carry none, so the
# two windows are distinguishable by count as well as by name.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 17a: HARNESS-FRICTION comment window"

TRACKER_FRICTION_1="HARNESS-FRICTION: the evolve skill fence promised awk field references | the harness rewrote them with the invocation args"
TRACKER_FRICTION_2="HARNESS-FRICTION: run-retro friction rows claimed cycle scope | the counts were repo-wide"
TRACKER_FRICTION_3="HARNESS-FRICTION: the pending-verdicts line claimed unresolved | the cycle comment already recorded the verdict"

REPORT1W="$(PIPELINE_RETRO_NOW="$CYCLE1_NOW" bash "$HELPER" --cycle 1 --fixture "$FIX2" 2>/dev/null)"

expect_line "cycle 1 counts the 3 HARNESS-FRICTION lines of the tracker's ## Cycle 0 comment" \
  "$DUMP_C1" "COMPUTED friction/harness-friction-lines = 3"
expect_line "cycle 1 names the tracker comment as the window it harvested" \
  "$DUMP_C1" "COMPUTED friction/harness-friction-window = tracker cycle 0 comment"
# #1300: same contract as Scenario 10 — stdout gets the pointer, the `--write`
# FILE keeps the verbatim record. The pointer names the tracker window, so the
# per-mode window distinction stays visible on stdout.
refute_sub "tracker friction line 1 is NOT echoed verbatim on cycle 1 stdout" "$REPORT1W" "$TRACKER_FRICTION_1"
refute_sub "tracker friction line 2 is NOT echoed verbatim on cycle 1 stdout" "$REPORT1W" "$TRACKER_FRICTION_2"
refute_sub "tracker friction line 3 is NOT echoed verbatim on cycle 1 stdout" "$REPORT1W" "$TRACKER_FRICTION_3"
expect_re "cycle 1 stdout carries the friction pointer naming the tracker window" \
  "$REPORT1W" '^friction: 3 lines — see tracker cycle 0 comment$'

WRITE_FRICTION1="$TMP_ROOT/retros/cycle-01-friction.md"
rm -f "$WRITE_FRICTION1"
PIPELINE_RETRO_NOW="$CYCLE1_NOW" bash "$HELPER" --cycle 1 --fixture "$FIX2" --write "$WRITE_FRICTION1" >/dev/null 2>&1
FILE_REPORT1="$(cat "$WRITE_FRICTION1" 2>/dev/null)"
expect_sub "--write file keeps tracker friction line 1 verbatim" "$FILE_REPORT1" "$TRACKER_FRICTION_1"
expect_sub "--write file keeps tracker friction line 2 verbatim" "$FILE_REPORT1" "$TRACKER_FRICTION_2"
expect_sub "--write file keeps tracker friction line 3 verbatim" "$FILE_REPORT1" "$TRACKER_FRICTION_3"

DUMP_POST1="$(PIPELINE_RETRO_NOW="$CYCLE1_NOW" bash "$HELPER" --cycle 1 --post --fixture "$FIX2" --dump-computed 2>/dev/null)"
expect_line "--post at cycle 1 reads the CURRENT cycle's issue comments instead" \
  "$DUMP_POST1" "COMPUTED friction/harness-friction-window = cycle 1 issue comments"

# ---------------------------------------------------------------------------
# Scenario 17b: --help documents the clock seam and both comment windows
# ---------------------------------------------------------------------------
inc_scenario "Scenario 17b: --help clock + comment windows"

expect_sub "--help banner names the --now clock seam" "$HELP_OUT" "--now"
expect_sub "--help banner carries a Comment windows: stanza" "$HELP_OUT" "Comment windows:"

# ---------------------------------------------------------------------------
# Scenario 18a: the numeric summary precedes the verbatim friction echo (#1300)
#
# Asserted over the `--write` FILE, never stdout: the file is unbounded, so no
# 1..60 truncation can mask an ordering regression. The operator reads the
# counts first; the verbatim lines are the appendix.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 18a: summary rows precede the HARNESS-FRICTION echo"

WRITE_ORDER="$TMP_ROOT/retros/cycle-01-order.md"
rm -f "$WRITE_ORDER"
PIPELINE_RETRO_NOW="$CYCLE1_NOW" bash "$HELPER" --cycle 1 --fixture "$FIX2" --write "$WRITE_ORDER" >/dev/null 2>&1

# line_no <file> <fixed substring> — first matching line number, "" when absent.
line_no() { grep -nF -- "$2" "$1" 2>/dev/null | head -1 | cut -d: -f1; }

FRICTION_LN="$(line_no "$WRITE_ORDER" 'HARNESS-FRICTION:')"
for key in 'cycle-issues:' 'pending-verdicts:' 'verdict-candidates:' 'friction: harness-friction-lines'; do
  KEY_LN="$(line_no "$WRITE_ORDER" "$key")"
  if [ -n "$FRICTION_LN" ] && [ -n "$KEY_LN" ] && [ "$KEY_LN" -lt "$FRICTION_LN" ]; then
    pass_msg "summary row '$key' (L$KEY_LN) precedes the first HARNESS-FRICTION echo (L$FRICTION_LN)"
  else
    fail_msg "summary row '$key' does not precede the friction echo (row=${KEY_LN:-absent} friction=${FRICTION_LN:-absent})"
  fi
done

if grep -qF 'verdict-candidates:' "$WRITE_ORDER" 2>/dev/null; then
  pass_msg "verdict-candidates: is rendered in the full report, not only under --post"
else
  fail_msg "verdict-candidates: is missing from the full report (still --post-only)"
fi

# ---------------------------------------------------------------------------
# Scenario 18b: the evolve `status` contract lands inside its own head bound
#
# `skills/evolve/SKILL.md` pipes the retro through a grep and the operator reads
# the head of it. This LIFTS the pattern from the skill and asserts BOTH
# alternatives match inside `head -12` of the cycle-1 stdout — a machine
# contract between two artifacts, not prose pinning.
# ---------------------------------------------------------------------------
inc_scenario 'Scenario 18b: evolve status grep matches inside head -12'

EVOLVE_SKILL="$REPO_ROOT/skills/evolve/SKILL.md"
RAW_STATUS_GREP="$(grep -F 'run-retro.sh' "$EVOLVE_SKILL" 2>/dev/null | grep -o "grep -E '[^']*'" | head -1)"
STATUS_PATTERN="${RAW_STATUS_GREP#grep -E \'}"
STATUS_PATTERN="${STATUS_PATTERN%\'}"

if [ "$STATUS_PATTERN" = '^(cycle-issues|pending-verdicts):' ]; then
  pass_msg "evolve status lifts the pattern ^(cycle-issues|pending-verdicts):"
else
  fail_msg "evolve status pattern drifted (got: ${STATUS_PATTERN:-<none>})"
fi

STATUS_HEAD="$(printf '%s\n' "$REPORT1W" | head -12)"
expect_re "evolve status: cycle-issues: matches inside head -12" "$STATUS_HEAD" '^cycle-issues:'
expect_re "evolve status: pending-verdicts: matches inside head -12" "$STATUS_HEAD" '^pending-verdicts:'

# ---------------------------------------------------------------------------
# #1398 — two early-exit modes the evolve wrapper's per-cycle LOOP-YIELD line
# needs. Both are ADDITIVE; nothing above this line is modified.
# ---------------------------------------------------------------------------

# write_cycle01 <fixture-dir> — the cycle-1 retro both scenarios below join
# against the fixture's own cycle-00.md. The join is engineered so exactly ONE
# row counts as moved:
#   harness mass/skills      10  -> 10             paired, UNCHANGED  -> no
#   harness mass/scripts     80  -> 84             paired, MOVED      -> YES
#   median path b pr/loc    310  -> n/a (no rows)  paired, n/a side   -> no
#   friction/denials          -  -> 12             UNPAIRED           -> no
write_cycle01() { # <fixture-dir>
  cat > "$1/cycle-01.md" <<'CYC01'
# Cycle 01 retro

cycle-issues: 1281 1282

COMPUTED harness mass/skills = 10
COMPUTED harness mass/scripts = 84
COMPUTED median path b pr/loc = n/a (no rows)
COMPUTED friction/denials = 12

## Diagnose

One row moved.
CYC01
}

# ---------------------------------------------------------------------------
# Scenario 19: --rows-moved N
#
# "How many scorecard rows moved this cycle" without paying for a full retro:
# an INNER JOIN over COMPUTED keys with the `n/a` sides excluded, so a row that
# merely started or stopped being measurable is not reported as movement. The
# mode is read-only and costs zero network calls.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 19: --rows-moved"

IDX="$(mkfix idx)"
write_cycle01 "$IDX"

# Captured BEFORE any run so the no-write assert covers every run below. `%y`
# is nanosecond-granular, so a same-second rewrite cannot hide.
RM_MTIME_BEFORE="$(stat -c %y "$IDX/README.md" 2>/dev/null)"
RM_SUM_BEFORE="$(cksum < "$IDX/README.md")"

ROWS1="$(bash "$HELPER" --rows-moved 1 --fixture "$IDX" 2>/dev/null)"
ROWS1_RC=$?
if [ "$ROWS1_RC" -eq 0 ]; then
  pass_msg "--rows-moved 1 exits 0"
else
  fail_msg "--rows-moved 1 exited $ROWS1_RC (expected 0)"
fi
if [ "$ROWS1" = "rows-moved: 1" ]; then
  pass_msg "--rows-moved 1 prints exactly 'rows-moved: 1' (unchanged, n/a and unpaired keys all excluded)"
else
  fail_msg "--rows-moved 1 printed '${ROWS1:-<empty>}' (expected exactly 'rows-moved: 1')"
fi

ROWS0="$(bash "$HELPER" --rows-moved 0 --fixture "$IDX" 2>/dev/null)"
ROWS0_RC=$?
if [ "$ROWS0_RC" -eq 0 ]; then
  pass_msg "--rows-moved 0 exits 0"
else
  fail_msg "--rows-moved 0 exited $ROWS0_RC (expected 0)"
fi
if [ "$ROWS0" = "rows-moved: n/a (no previous cycle)" ]; then
  pass_msg "--rows-moved 0 prints exactly 'rows-moved: n/a (no previous cycle)'"
else
  fail_msg "--rows-moved 0 printed '${ROWS0:-<empty>}' (expected 'rows-moved: n/a (no previous cycle)')"
fi

ROWS9="$(bash "$HELPER" --rows-moved 9 --fixture "$IDX" 2>/dev/null)"
ROWS9_RC=$?
if [ "$ROWS9_RC" -eq 0 ]; then
  pass_msg "--rows-moved 9 (absent substrate) exits 0 — missing input never aborts"
else
  fail_msg "--rows-moved 9 exited $ROWS9_RC (expected 0: missing substrate degrades, never aborts)"
fi
expect_re "--rows-moved 9 degrades to a NAMED reason" "$ROWS9" '^rows-moved: n/a \('

bash "$HELPER" --rows-moved abc --fixture "$IDX" >/dev/null 2>&1
if [ $? -ne 0 ]; then
  pass_msg "--rows-moved abc exits non-zero (non-zero is reserved for invalid args)"
else
  fail_msg "--rows-moved abc exited 0 (expected non-zero)"
fi

RM_MTIME_AFTER="$(stat -c %y "$IDX/README.md" 2>/dev/null)"
RM_SUM_AFTER="$(cksum < "$IDX/README.md")"
if [ "$RM_SUM_BEFORE" = "$RM_SUM_AFTER" ] && [ "$RM_MTIME_BEFORE" = "$RM_MTIME_AFTER" ]; then
  pass_msg "--rows-moved writes nothing (README.md content and mtime unchanged)"
else
  fail_msg "--rows-moved touched README.md (sum $RM_SUM_BEFORE -> $RM_SUM_AFTER, mtime $RM_MTIME_BEFORE -> $RM_MTIME_AFTER)"
fi

# ---------------------------------------------------------------------------
# Scenario 20: --index
#
# SUBSTRATE NOTE: `tests/fixtures/run-retro/README.md` is the fixture-CONTRACT
# document (`## Canonical names the script reads`, `## Variant files`, `##
# Numbers the test pins`). It carries NEITHER a `^## Index` heading NOR the
# `_(none yet)_` placeholder, so using it here would make every "gone after"
# assert pass vacuously. The scenario OVERWRITES the mkfix copy's README.md
# with a synthetic file reproducing `docs/retros/README.md`'s shape, and
# assert (a) proves the placeholder is there to be removed.
# ---------------------------------------------------------------------------
inc_scenario "Scenario 20: --index"

IDX="$(mkfix idx)"
write_cycle01 "$IDX"
cat > "$IDX/README.md" <<'SUBSTRATE'
## Calibration substrate

Calibration artifacts live in `docs/retros/calib/`; an artifact whose first line is `CALIB-ABORT reason=...` renders as a degraded row.

## Index

No cycles have been posted yet (issue #1272 is the cycle-0 tooling deliverable).

- _(none yet)_
SUBSTRATE

# (a) non-vacuity control — BEFORE the run.
if grep -qF -- '_(none yet)_' "$IDX/README.md" && \
   grep -qF -- 'No cycles have been posted yet' "$IDX/README.md"; then
  pass_msg "non-vacuity control: the placeholder is PRESENT before --index runs"
else
  fail_msg "non-vacuity control: the substrate carries no placeholder, so the 'gone after' asserts would be vacuous"
fi

# (b) the run itself.
IDX_OUT="$(bash "$HELPER" --index --fixture "$IDX" 2>/dev/null)"
IDX_RC=$?
if [ "$IDX_RC" -eq 0 ]; then
  pass_msg "--index exits 0"
else
  fail_msg "--index exited $IDX_RC (expected 0)"
fi

IDX_AFTER="$(cat "$IDX/README.md" 2>/dev/null)"
refute_sub "--index retires the '_(none yet)_' placeholder" "$IDX_AFTER" '_(none yet)_'
refute_sub "--index retires the 'no cycles posted' sentence" "$IDX_AFTER" 'No cycles have been posted yet'

if grep -qiE '^\|.*cycle.*\|.*date.*\|.*issues.*\|.*verdicts.*\|.*tokens.*\|' "$IDX/README.md"; then
  pass_msg "--index writes a header row naming cycle/date/issues/verdicts/tokens in order"
else
  fail_msg "--index wrote no cycle/date/issues/verdicts/tokens header row"
fi

ROW00="$(grep -E '^\|[[:space:]]*00[[:space:]]*\|' "$IDX/README.md" 2>/dev/null | head -1)"
if [ -n "$ROW00" ]; then
  pass_msg "--index writes a row for cycle 00"
else
  fail_msg "--index wrote no row for cycle 00"
fi
expect_sub "the cycle-00 row carries its tracker date" "$ROW00" "2026-09-05"
expect_sub "the cycle-00 row carries its parsed issue list" "$ROW00" "#1272 #1273 #1274"
expect_sub "the cycle-00 row carries confirmed/no-effect/regressed counts" "$ROW00" "1/1/1"
# cycle-00.md carries no `cost: loop-own` line, so its tokens cell — the LAST
# cell of the row — is the em-dash placeholder, not a fabricated number.
if printf '%s\n' "$ROW00" | grep -qE '\|[[:space:]]*—[[:space:]]*\|[[:space:]]*$'; then
  pass_msg "the cycle-00 tokens cell is the em-dash placeholder (no cost: loop-own line in that file)"
else
  fail_msg "the cycle-00 tokens cell is not the em-dash placeholder (row: ${ROW00:-<absent>})"
fi

if grep -qE '^\|[[:space:]]*01[[:space:]]*\|' "$IDX/README.md"; then
  pass_msg "--index writes a row for cycle 01"
else
  fail_msg "--index wrote no row for cycle 01"
fi

# (c) everything above `## Index` survives verbatim.
expect_sub "the pre-existing '## Calibration substrate' heading survives" "$IDX_AFTER" '## Calibration substrate'
expect_sub "the calib directory pointer survives verbatim" "$IDX_AFTER" 'docs/retros/calib/'
expect_sub "the CALIB-ABORT contract text survives verbatim" "$IDX_AFTER" 'CALIB-ABORT'
CALIB_LN="$(grep -nF -- 'docs/retros/calib/' "$IDX/README.md" 2>/dev/null | head -1 | cut -d: -f1)"
INDEX_LN="$(grep -nE '^## Index' "$IDX/README.md" 2>/dev/null | head -1 | cut -d: -f1)"
if [ -n "$CALIB_LN" ] && [ -n "$INDEX_LN" ] && [ "$CALIB_LN" -lt "$INDEX_LN" ]; then
  pass_msg "the calib section still sits ABOVE ## Index (L$CALIB_LN < L$INDEX_LN)"
else
  fail_msg "the calib section no longer precedes ## Index (calib=${CALIB_LN:-absent} index=${INDEX_LN:-absent})"
fi

# (d) idempotency — full-section replacement, never append.
IDX_SNAPSHOT="$TMP_ROOT/index-run1.md"
cp "$IDX/README.md" "$IDX_SNAPSHOT"
bash "$HELPER" --index --fixture "$IDX" >/dev/null 2>&1
if cmp -s "$IDX_SNAPSHOT" "$IDX/README.md"; then
  pass_msg "a second --index run is byte-identical (full-section replacement, not append)"
else
  fail_msg "a second --index run changed the file (not idempotent)"
fi
INDEX_HEADINGS="$(grep -cE '^## Index' "$IDX/README.md" 2>/dev/null)" || true
if [ "${INDEX_HEADINGS:-0}" -eq 1 ]; then
  pass_msg "exactly one ## Index heading after two runs"
else
  fail_msg "found ${INDEX_HEADINGS:-0} '## Index' headings after two runs (expected 1)"
fi
DATA_ROWS="$(grep -cE '^\|[[:space:]]*[0-9][0-9][[:space:]]*\|' "$IDX/README.md" 2>/dev/null)" || true
if [ "${DATA_ROWS:-0}" -eq 2 ]; then
  pass_msg "exactly two data rows after two runs (cycle 00 + cycle 01)"
else
  fail_msg "found ${DATA_ROWS:-0} data rows after two runs (expected 2)"
fi

echo ""
echo "== RESULTS =="
echo "Passed: $PASS"
echo "Failed: $FAIL"
[ "$FAIL" -eq 0 ]
