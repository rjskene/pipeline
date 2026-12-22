#!/usr/bin/env bash
set -uo pipefail
#
# #1445 — scripts/pr-eval-preflight.sh unit test (gh stubbed).
#
# The preflight runs the FOUR mechanical checks the Opus evaluator used to
# repeat inside its own turn budget, before any eval token is spent:
#
#   1. body-contract  — the PR body carries `## Pre-existing failures` (#1329).
#                       Absent + a clean test plan  -> auto-fix (the ONLY write).
#                       Absent + failures described  -> fatal `body-contract`.
#   2. ci             — the settled statusCheckRollup, using the SAME jq program
#                       as scripts/auto-merge-gate.sh (group_by(.name) |
#                       all(last.conclusion == "SUCCESS")). Definite failure ->
#                       fatal `ci-red`; unsettled -> advisory `ci-pending`;
#                       EMPTY rollup -> advisory `no-ci` (NOT `none` — "no CI"
#                       is not "CI green", and an advisory is what keeps the
#                       evaluator's local-test fallback armed on a no-CI repo).
#   3. base/mergeable — baseRefName must equal the resolved base (next-branch
#                       aware, #1131/#1148) -> else fatal `base`. A non-MERGEABLE
#                       PR is ADVISORY (`mergeable`), never fatal: preflight
#                       never pushes, so a block would strand the PR with no
#                       eval AND no rebase.
#   4. guards         — check-cross-cutting-guards.sh + check-branch-cruft.sh,
#                       run from the FEATURE WORKTREE (cruft diffs
#                       origin/<base>..HEAD relative to cwd, so from the
#                       orchestrator checkout the arm would be vacuous).
#
# Contract pinned here: arm order IS the precedence order, stdout is EXACTLY
# one line `PREFLIGHT=ok|block REASON=<token> PR=<n> FIXED=<csv|none>`, and the
# exit status is 0 in every case (the CALLER decides what a block means).
#
# FIXTURE SHAPE: the real script is copied into $TMP/scripts/ alongside STUB
# sibling guards, so the guard arm's exit-code contract is exercised against
# the real script without running the repo's slow aggregator. The `gh` stub
# APPENDS every invocation to a call log, so the body write is OBSERVED (the
# #506 "never claim a write that did not land" doctrine) rather than assumed.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
REAL="$REPO_ROOT/scripts/pr-eval-preflight.sh"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc_scenario() { echo ""; echo "-- $1 --"; }

summary_and_exit() {
  echo ""
  echo "=============================="
  echo "  PASS: $PASS   FAIL: $FAIL"
  echo "=============================="
  [ "$FAIL" -eq 0 ] || exit 1
  exit 0
}

if [ ! -f "$REAL" ]; then
  inc_scenario "Scenario: the preflight script exists"
  fail_msg "scripts/pr-eval-preflight.sh does not exist"
  summary_and_exit
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin" "$TMP/scripts" "$TMP/wt"
cp "$REAL" "$TMP/scripts/pr-eval-preflight.sh"
# The no---pr cascade's stage 2 sources the shared round resolver (#1713).
cp "$REPO_ROOT/scripts/_fullsend-resolve-pr.sh" "$TMP/scripts/"
chmod +x "$TMP/scripts/pr-eval-preflight.sh"
PF="$TMP/scripts/pr-eval-preflight.sh"

# Stub siblings. Exit codes are env-driven so the guard arm can be reddened
# without running the repo's real (slow) aggregator.
cat > "$TMP/scripts/check-cross-cutting-guards.sh" <<'STUB'
#!/bin/bash
echo "cross-cutting stub (rc=${STUB_GUARD_RC:-0}) cwd=$PWD"
exit "${STUB_GUARD_RC:-0}"
STUB
cat > "$TMP/scripts/check-branch-cruft.sh" <<'STUB'
#!/bin/bash
echo "cruft stub (rc=${STUB_CRUFT_RC:-0}) cwd=$PWD"
exit "${STUB_CRUFT_RC:-0}"
STUB
chmod +x "$TMP/scripts/check-cross-cutting-guards.sh" "$TMP/scripts/check-branch-cruft.sh"

# ---------------------------------------------------------------------------
# gh stub. Every invocation is appended to $STUB_GH_CALLS. Routing is by argv
# pattern, mirroring tests/test-auto-merge-gate-next-branch.sh.
#
#   pr view <n> --json body                   -> contents of $STUB_BODY_FILE
#   pr edit <n> --body-file <f>               -> copies <f> over $STUB_BODY_FILE
#                                                (simulating the landed write);
#                                                exits 1 when STUB_EDIT_FAIL=1
#   pr view <n> --json statusCheckRollup      -> $STUB_ROLLUP (exit 1 when
#                                                STUB_ROLLUP_FAIL=1)
#   pr view <n> --json baseRefName,mergeable  -> {$STUB_BASE,$STUB_MERGEABLE}
#   pr view <n> --json headRefName            -> $STUB_HEAD
#   issue view <n> --json labels              -> $STUB_LABELS (exit 1 when
#                                                STUB_LABELS_FAIL=1)
#   issue view <n> --json closedBy...         -> the script's REAL --jq over
#                                                $STUB_CLOSING_JSON when set,
#                                                else $STUB_CLOSING_PR verbatim
#   pr list --head feature/<slug> ...         -> $STUB_PR_HEAD_<slug> when set,
#                                                else $STUB_PR_LIST
#   pr list ...                               -> $STUB_PR_LIST
# ---------------------------------------------------------------------------
cat > "$TMP/bin/gh" <<'SHIM'
#!/bin/bash
ALL="$*"
printf '%s\n' "$ALL" >> "${STUB_GH_CALLS:-/dev/null}"
case "$ALL" in
  *"pr edit"*)
    [ "${STUB_EDIT_FAIL:-0}" = "1" ] && exit 1
    _f=""
    _prev=""
    for _a in "$@"; do
      [ "$_prev" = "--body-file" ] && _f="$_a"
      _prev="$_a"
    done
    if [ -n "$_f" ] && [ -f "$_f" ] && [ -n "${STUB_BODY_FILE:-}" ]; then
      cat "$_f" > "$STUB_BODY_FILE"
    fi
    exit 0
    ;;
  *"pr view"*"--json body"*)
    # STUB_BODY_READ_FAIL simulates the `gh` blip class (rate limit, 5xx,
    # network): NONZERO exit with EMPTY stdout. Indistinguishable from an empty
    # body unless the caller checks the exit status — which is the whole point
    # of case 2b.
    [ "${STUB_BODY_READ_FAIL:-0}" = "1" ] && exit 1
    [ -n "${STUB_BODY_FILE:-}" ] && [ -f "$STUB_BODY_FILE" ] && cat "$STUB_BODY_FILE"
    exit 0
    ;;
  *"pr view"*"statusCheckRollup"*)
    [ "${STUB_ROLLUP_FAIL:-0}" = "1" ] && exit 1
    # No `${VAR:-{...}}` default here: a brace inside a parameter-expansion
    # default terminates the expansion early and leaks a stray `}`, which makes
    # the payload invalid JSON — and then every CI case "passes" vacuously as
    # ci-red. reset_env always sets STUB_ROLLUP explicitly.
    printf '%s\n' "${STUB_ROLLUP-}"
    exit 0
    ;;
  *"pr view"*"baseRefName"*)
    printf '{"baseRefName":"%s","mergeable":"%s"}\n' \
      "${STUB_BASE:-staging}" "${STUB_MERGEABLE:-MERGEABLE}"
    exit 0
    ;;
  *"pr view"*"headRefName"*)
    printf '%s\n' "${STUB_HEAD:-}"
    exit 0
    ;;
  *"issue view"*"--json labels"*)
    [ "${STUB_LABELS_FAIL:-0}" = "1" ] && exit 1
    printf '%s\n' "${STUB_LABELS:-[]}"
    exit 0
    ;;
  *"issue view"*"closedByPullRequestsReferences"*)
    if [ -n "${STUB_CLOSING_JSON:-}" ]; then
      jqx=${ALL#* --jq }
      printf '%s' "$STUB_CLOSING_JSON" | jq -r "$jqx"
    else
      printf '%s\n' "${STUB_CLOSING_PR:-}"
    fi
    exit 0
    ;;
  *"pr list"*" --head feature/"*)
    slug=${ALL#* --head feature/}; slug=${slug%% *}
    v="STUB_PR_HEAD_$slug"
    printf '%s\n' "${!v:-${STUB_PR_LIST:-}}"
    exit 0
    ;;
  *"pr list"*)
    printf '%s\n' "${STUB_PR_LIST:-}"
    exit 0
    ;;
  *)
    echo "[gh stub] unhandled: $ALL" >&2
    exit 1
    ;;
esac
SHIM
chmod +x "$TMP/bin/gh"

export PATH="$TMP/bin:$PATH"
export PIPELINE_REPO="test/repo"
export PIPELINE_BASE_BRANCH="staging"
export PIPELINE_NEXT_BRANCH="next"
export PIPELINE_NEXT_LABEL="next"
export STUB_GH_CALLS="$TMP/gh-calls.log"
export STUB_BODY_FILE="$TMP/pr-body.md"

# Clean body: a `## Test plan` whose every line is a pass claim.
BODY_CLEAN_TESTPLAN='Closes #1445

## Summary
- did the thing

## Test plan
- [x] `PIPELINE_TEST_CMD` — all tests pass
- [x] Feature works end to end
'

OUT=""
ERR=""
RC=0

# run_pf <args...> — run the preflight with a fresh call log, capturing
# stdout / stderr / rc separately so a stderr diagnostic can never be mistaken
# for the single contractual stdout line.
run_pf() {
  : > "$STUB_GH_CALLS"
  OUT="$(bash "$PF" "$@" 2>"$TMP/err.txt")"
  RC=$?
  ERR="$(cat "$TMP/err.txt")"
}

# reset_env — restore every stub knob to its all-green default.
reset_env() {
  printf '%s' "$BODY_CLEAN_TESTPLAN" > "$STUB_BODY_FILE"
  export STUB_ROLLUP='{"statusCheckRollup":[{"name":"ci","conclusion":"SUCCESS"}]}'
  export STUB_ROLLUP_FAIL=0
  export STUB_EDIT_FAIL=0
  export STUB_BODY_READ_FAIL=0
  export STUB_BASE="staging"
  export STUB_MERGEABLE="MERGEABLE"
  export STUB_LABELS='[]'
  export STUB_LABELS_FAIL=0
  export PIPELINE_MERGEABILITY_POLL_SECS=0
  export STUB_GUARD_RC=0
  export STUB_CRUFT_RC=0
  export PIPELINE_CI_CHECK_ENABLED="true"
}

SHAPE_RE='^PREFLIGHT=(ok|block) REASON=[a-z-]+ PR=[0-9]+ FIXED=([a-z,-]+|none)$'

# expect_line <label> <expected-exact-stdout-line>
expect_line() {
  local label="$1" want="$2"
  if [ "$OUT" = "$want" ]; then
    pass_msg "$label -> $OUT"
  else
    fail_msg "$label: expected [$want], got [$OUT] (rc=$RC, stderr: ${ERR:-<none>})"
  fi
}

# expect_shape <label> — every invocation must emit EXACTLY one stdout line in
# the pinned shape and exit 0. Called after every case: the output contract is
# not a single test, it is an invariant.
expect_shape() {
  local label="$1" n
  n="$(printf '%s\n' "$OUT" | grep -c .)"
  if [ "$n" = "1" ] && [[ "$OUT" =~ $SHAPE_RE ]] && [ "$RC" = "0" ]; then
    pass_msg "$label: exactly one stdout line in the pinned shape, rc=0"
  else
    fail_msg "$label: lines=$n rc=$RC out=[$OUT] (shape/exit contract violated)"
  fi
}

# ===========================================================================
# ARM 1 — body-contract
# ===========================================================================

inc_scenario "Case 1: section present -> ok REASON=none FIXED=none"
reset_env
printf '%s\n\n## Pre-existing failures\nPRE-EXISTING: none\n' "$BODY_CLEAN_TESTPLAN" > "$STUB_BODY_FILE"
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "section present" "PREFLIGHT=ok REASON=none PR=200 FIXED=none"
expect_shape "case 1"
if grep -q 'pr edit' "$STUB_GH_CALLS"; then
  fail_msg "case 1: preflight edited the body even though the section was present"
else
  pass_msg "case 1: no body write when the section is already present"
fi

inc_scenario "Case 2: section absent + clean test plan -> auto-fix, write OBSERVED"
reset_env
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "auto-fix" "PREFLIGHT=ok REASON=none PR=200 FIXED=body-contract"
expect_shape "case 2"
if grep -q 'pr edit' "$STUB_GH_CALLS" && grep -q -- '--body-file' "$STUB_GH_CALLS"; then
  pass_msg "case 2: the call log records a 'pr edit ... --body-file' invocation"
else
  fail_msg "case 2: no 'pr edit ... --body-file' in the call log: $(cat "$STUB_GH_CALLS")"
fi
if grep -qE '^##[[:space:]]+Pre-existing failures[[:space:]]*$' "$STUB_BODY_FILE" \
   && grep -qE '^PRE-EXISTING:[[:space:]]*none[[:space:]]*$' "$STUB_BODY_FILE"; then
  pass_msg "case 2: the written body carries the section AND 'PRE-EXISTING: none'"
else
  fail_msg "case 2: written body missing the appended section: $(cat "$STUB_BODY_FILE")"
fi
if grep -q 'did the thing' "$STUB_BODY_FILE"; then
  pass_msg "case 2: the pre-existing body content survived the append"
else
  fail_msg "case 2: the append CLOBBERED the original body"
fi

inc_scenario "Case 2a: an **Assumptions:** list under Summary is not a failure claim (#1722)"
# The bullet carries the failure vocabulary the test-plan scan looks for; that
# scan must not read it, with or without the pre-existing-failures section.
BODY_ASSUMPTIONS='Closes #1445

## Summary
- did the thing

**Assumptions:**
- left the pre-existing failing parser test alone

## Test plan
- [x] `PIPELINE_TEST_CMD` — all tests pass
'
reset_env
printf '%s\n## Pre-existing failures\nPRE-EXISTING: none\n' "$BODY_ASSUMPTIONS" > "$STUB_BODY_FILE"
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "assumptions + section" "PREFLIGHT=ok REASON=none PR=200 FIXED=none"
expect_shape "case 2a with section"
printf '%s' "$BODY_ASSUMPTIONS" > "$STUB_BODY_FILE"
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "assumptions, section absent" "PREFLIGHT=ok REASON=none PR=200 FIXED=body-contract"
expect_shape "case 2a without section"

inc_scenario "Case 2b: an UNREADABLE body never gets written -> block, body intact"
#
# The read is `gh pr view … --json body`; a `gh` blip returns rc!=0 with EMPTY
# stdout, which is byte-identical to "the body is empty". If the arm ignores
# the exit status, the "append" becomes a FULL OVERWRITE of a live PR
# description — irreversible (GitHub keeps no body history) and it destroys the
# `Closes #<N>` line that closedByPullRequestsReferences (and this script's own
# stage-1 PR cascade) depends on. Fail CLOSED like the ci arm: no write at all.
reset_env
printf 'Closes #1445\n\n## Summary\n- real content worth keeping\n' > "$STUB_BODY_FILE"
BODY_BEFORE="$(cat "$STUB_BODY_FILE")"
export STUB_BODY_READ_FAIL=1
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "unreadable body" "PREFLIGHT=block REASON=body-contract PR=200 FIXED=none"
expect_shape "case 2b"
if grep -q 'pr edit' "$STUB_GH_CALLS"; then
  fail_msg "case 2b: the arm WROTE the body after a failed read (clobber)"
else
  pass_msg "case 2b: no 'pr edit' after a failed read"
fi
if [ "$(cat "$STUB_BODY_FILE")" = "$BODY_BEFORE" ]; then
  pass_msg "case 2b: the stored body is byte-identical to before the run"
else
  fail_msg "case 2b: the stored body CHANGED: [$(cat "$STUB_BODY_FILE")]"
fi
export STUB_BODY_READ_FAIL=0

inc_scenario "Case 2c: an EMPTY body is unproven, not appendable -> block"
# rc=0 with an empty body: still nothing to append TO, and an empty PR body is
# itself a #1329 violation (no Summary, no Test plan). A write here would be a
# full-body replacement dressed up as an append.
reset_env
: > "$STUB_BODY_FILE"
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "empty body" "PREFLIGHT=block REASON=body-contract PR=200 FIXED=none"
expect_shape "case 2c"
if grep -q 'pr edit' "$STUB_GH_CALLS"; then
  fail_msg "case 2c: the arm wrote a body over an empty read"
else
  pass_msg "case 2c: no 'pr edit' on an empty body"
fi

inc_scenario "Case 3: section absent + un-negated PRE-EXISTING line -> block"
reset_env
printf '%s\n\nPRE-EXISTING: tests/foo.sh (untouched; base CI green)\n' "$BODY_CLEAN_TESTPLAN" > "$STUB_BODY_FILE"
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "un-negated PRE-EXISTING claim" "PREFLIGHT=block REASON=body-contract PR=200 FIXED=none"
expect_shape "case 3"
if grep -q 'pr edit' "$STUB_GH_CALLS"; then
  fail_msg "case 3: preflight auto-fixed a body that CLAIMS pre-existing failures"
else
  pass_msg "case 3: no auto-fix on a body claiming failures"
fi

inc_scenario "Case 4: section absent + test plan claiming PRE-EXISTING failures -> block"
reset_env
cat > "$STUB_BODY_FILE" <<'BODY'
Closes #1445

## Summary
- did the thing

## Test plan
- [x] suite run — 2 pre-existing failures on this branch (tests/foo.sh)
BODY
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "test plan claims pre-existing failures" "PREFLIGHT=block REASON=body-contract PR=200 FIXED=none"
expect_shape "case 4"

inc_scenario "Case 4a: 'known failure' is the second recognised standing-failure phrasing"
reset_env
cat > "$STUB_BODY_FILE" <<'BODY'
Closes #1445

## Test plan
- [x] suite run — one known failure in tests/bar.sh, untouched by this PR
BODY
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "known failure claim" "PREFLIGHT=block REASON=body-contract PR=200 FIXED=none"
expect_shape "case 4a"

inc_scenario "Case 4b: 'no pre-existing failures' prose is NEGATED, not a claim"
reset_env
cat > "$STUB_BODY_FILE" <<'BODY'
Closes #1445

## Test plan
- [x] suite run — no pre-existing failures
BODY
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "negated failure prose" "PREFLIGHT=ok REASON=none PR=200 FIXED=body-contract"
expect_shape "case 4b"

inc_scenario "Case 4c: ORDINARY TDD PROSE is not a standing-failure claim"
#
# This arm sits BEFORE any evaluator dispatch, so a false positive does not
# degrade — it WEDGES the wave (no eval, no label change, nothing to retry).
# Every phrasing below is the tdd-implementer discipline or a #1218 negative
# control described verbatim, i.e. the normal content of this repo's own PR
# bodies. A bare `fail` keyword scan blocks all of them; the arm must require a
# STANDING-failure qualifier (pre-existing / known failure) before it fires.
TDD_LINES=(
  '- [x] RED: new test fails before the fix, green after'
  '- [x] watched the test fail for the right reason, then pass'
  '- [x] negative control: the guard FAILS on the unfixed script'
  '- [x] mutation-tested: the assertion fails when the feature is removed'
  '- [x] added tests/test-fallback-on-failure.sh'
)
for _tdd in "${TDD_LINES[@]}"; do
  reset_env
  printf 'Closes #1445\n\n## Test plan\n%s\n' "$_tdd" > "$STUB_BODY_FILE"
  run_pf 1445 --pr 200 --worktree "$TMP/wt"
  if [ "$OUT" = "PREFLIGHT=ok REASON=none PR=200 FIXED=body-contract" ]; then
    pass_msg "case 4c: TDD prose auto-fixed, not blocked -> [$_tdd]"
  else
    fail_msg "case 4c: TDD prose WEDGED the wave -> [$_tdd] gave [$OUT]"
  fi
  expect_shape "case 4c"
done

inc_scenario "Case 5: gh pr edit fails -> block, FIXED=none (never claim a write)"
reset_env
export STUB_EDIT_FAIL=1
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "failed body write" "PREFLIGHT=block REASON=body-contract PR=200 FIXED=none"
expect_shape "case 5"
export STUB_EDIT_FAIL=0

inc_scenario "Case 6: second run after the fix is idempotent (FIXED=none)"
reset_env
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "first run fixes" "PREFLIGHT=ok REASON=none PR=200 FIXED=body-contract"
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "second run is a no-op" "PREFLIGHT=ok REASON=none PR=200 FIXED=none"
expect_shape "case 6"

inc_scenario "Case 7: 12KB body non-vacuity control (no-pipe scan, #1381)"
#
# `printf '%s' "$BODY" | grep -q …` exits on first match and SIGPIPEs the
# producer; under `pipefail` the predicate then flips OPEN on a large body
# (measured 18/20 misses on 12KB). The scan must therefore be a here-string or
# a `case` glob. This case proves the predicate still SEES a claim buried in a
# 12KB body — a silently fail-open scan would report `ok` here.
reset_env
{
  printf 'Closes #1445\n\n## Summary\n'
  i=0
  while [ "$i" -lt 400 ]; do
    printf -- '- filler line %03d %s\n' "$i" "0123456789012345678901234567890"
    i=$((i + 1))
  done
  printf '\nPRE-EXISTING: tests/deep.sh (untouched; base CI green)\n'
} > "$STUB_BODY_FILE"
BODY_BYTES="$(wc -c < "$STUB_BODY_FILE")"
if [ "$BODY_BYTES" -ge 12000 ]; then
  pass_msg "case 7: the control body is $BODY_BYTES bytes (>= 12000)"
else
  fail_msg "case 7: control body only $BODY_BYTES bytes — the non-vacuity control is too small"
fi
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "12KB body claim is SEEN" "PREFLIGHT=block REASON=body-contract PR=200 FIXED=none"
expect_shape "case 7"

# From here on every body already carries the section, so arm 1 is a no-op and
# the arm under test owns the verdict.
BODY_OK="$BODY_CLEAN_TESTPLAN
## Pre-existing failures
PRE-EXISTING: none
"
reset_with_section() { reset_env; printf '%s' "$BODY_OK" > "$STUB_BODY_FILE"; }

# ===========================================================================
# ARM 2 — ci
# ===========================================================================

inc_scenario "Case 8: a FAILURE latest run -> block REASON=ci-red"
reset_with_section
export STUB_ROLLUP='{"statusCheckRollup":[{"name":"ci","conclusion":"FAILURE"}]}'
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "red rollup" "PREFLIGHT=block REASON=ci-red PR=200 FIXED=none"
expect_shape "case 8"

inc_scenario "Case 9: re-run PR (latest-per-name SUCCESS) -> ok REASON=none"
# This is the discriminating case between the gate's predicate
# (group_by(.name) | all(last.conclusion == "SUCCESS")) and the eval skill's
# old `all(.conclusion == "SUCCESS")` form, which mis-reads a re-run PR as red.
reset_with_section
export STUB_ROLLUP='{"statusCheckRollup":[{"name":"ci","conclusion":"FAILURE"},{"name":"ci","conclusion":"SUCCESS"}]}'
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "re-run, latest green" "PREFLIGHT=ok REASON=none PR=200 FIXED=none"
expect_shape "case 9"

inc_scenario "Case 9b: genuinely red (a second check FAILED) -> block ci-red"
# Negative control for case 9: the two inputs differ in exactly one property —
# whether the FAILURE is the LATEST run of its own check name.
reset_with_section
export STUB_ROLLUP='{"statusCheckRollup":[{"name":"ci","conclusion":"SUCCESS"},{"name":"lint","conclusion":"FAILURE"}]}'
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "distinct failing check" "PREFLIGHT=block REASON=ci-red PR=200 FIXED=none"
expect_shape "case 9b"

inc_scenario "Case 10: unsettled rollup (conclusion null) -> ok REASON=ci-pending"
reset_with_section
export STUB_ROLLUP='{"statusCheckRollup":[{"name":"ci","conclusion":null}]}'
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "pending rollup" "PREFLIGHT=ok REASON=ci-pending PR=200 FIXED=none"
expect_shape "case 10"

inc_scenario "Case 11: EMPTY rollup -> ok REASON=no-ci (NOT 'none')"
# "No CI" is not "CI green". Reporting `none` here would make the evaluator's
# ROLLUP_GREEN true and skip ALL local testing on a no-CI consumer repo.
reset_with_section
export STUB_ROLLUP='{"statusCheckRollup":[]}'
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "empty rollup" "PREFLIGHT=ok REASON=no-ci PR=200 FIXED=none"
expect_shape "case 11"

inc_scenario "Case 11b: a FAILED COMMIT STATUS is ci-red, not ci-pending"
#
# statusCheckRollup is heterogeneous: CheckRun entries carry .name/.conclusion,
# StatusContext entries (Buildkite, CircleCI, Jenkins, Travis — i.e. commit
# statuses) carry .context/.state. A classifier that reads only .conclusion
# sees `null` for a definitely-FAILED commit status and calls the rollup
# unsettled, so an Opus eval is dispatched on a red head — which is precisely
# the spend the preflight exists to prevent. auto-merge-gate.sh's predicate
# already treats this as non-green, so classifying it as pending also diverges
# from the gate.
reset_with_section
export STUB_ROLLUP='{"statusCheckRollup":[{"__typename":"StatusContext","context":"buildkite/build","state":"FAILURE"}]}'
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "failed commit status" "PREFLIGHT=block REASON=ci-red PR=200 FIXED=none"
expect_shape "case 11b"

inc_scenario "Case 11c: a green COMMIT STATUS is not reported as a definite failure"
# Negative control for 11b: the classifier must key off the BAD state values,
# not merely off "this entry has no .conclusion".
reset_with_section
export STUB_ROLLUP='{"statusCheckRollup":[{"__typename":"StatusContext","context":"buildkite/build","state":"SUCCESS"}]}'
run_pf 1445 --pr 200 --worktree "$TMP/wt"
if [ "$OUT" = "PREFLIGHT=block REASON=ci-red PR=200 FIXED=none" ]; then
  fail_msg "case 11c: a SUCCESS commit status was classified as a definite failure: [$OUT]"
else
  pass_msg "case 11c: a SUCCESS commit status is not ci-red -> $OUT"
fi
expect_shape "case 11c"

inc_scenario "Case 12: unreadable rollup -> block REASON=ci-red (fail CLOSED)"
reset_with_section
export STUB_ROLLUP_FAIL=1
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "gh rollup read failed" "PREFLIGHT=block REASON=ci-red PR=200 FIXED=none"
expect_shape "case 12"
if grep -qi 'warn' <<<"$ERR"; then
  pass_msg "case 12: the fail-closed path emits a stderr WARN"
else
  fail_msg "case 12: no stderr WARN on the unreadable rollup: ${ERR:-<none>}"
fi
export STUB_ROLLUP_FAIL=0

inc_scenario "Case 13: PIPELINE_CI_CHECK_ENABLED=\"\" -> ok REASON=ci-disabled, arm SKIPPED"
reset_with_section
export PIPELINE_CI_CHECK_ENABLED=""
export STUB_ROLLUP='{"statusCheckRollup":[{"name":"ci","conclusion":"FAILURE"}]}'
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "ci gating disabled" "PREFLIGHT=ok REASON=ci-disabled PR=200 FIXED=none"
expect_shape "case 13"
if grep -q 'statusCheckRollup' "$STUB_GH_CALLS"; then
  fail_msg "case 13: the CI arm still queried the rollup with gating disabled"
else
  pass_msg "case 13: no rollup query when PIPELINE_CI_CHECK_ENABLED is disabled"
fi
export PIPELINE_CI_CHECK_ENABLED="true"

# ===========================================================================
# ARM 3 — base / mergeable
# ===========================================================================

inc_scenario "Case 14: baseRefName is an unrelated branch -> block REASON=base"
reset_with_section
export STUB_BASE="main"
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "base mismatch" "PREFLIGHT=block REASON=base PR=200 FIXED=none"
expect_shape "case 14"

inc_scenario "Case 15: next-branch awareness (#1131/#1148)"
reset_with_section
export STUB_BASE="next"
export STUB_LABELS='["next"]'
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "base=next + next label" "PREFLIGHT=ok REASON=none PR=200 FIXED=none"
expect_shape "case 15 (labelled)"
reset_with_section
export STUB_BASE="next"
export STUB_LABELS='[]'
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "base=next, NOT next-routed" "PREFLIGHT=block REASON=base PR=200 FIXED=none"
expect_shape "case 15 (unlabelled)"
reset_with_section
export STUB_BASE="next"
export STUB_LABELS='["next-major-release"]'
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "base=next + legacy alias" "PREFLIGHT=ok REASON=none PR=200 FIXED=none"
expect_shape "case 15 (legacy alias)"
for label in next next-major-release; do
  reset_with_section
  export STUB_LABELS="[\"$label\"]"
  run_pf 1445 --pr 200 --worktree "$TMP/wt"
  expect_line "base=staging + label $label" "PREFLIGHT=block REASON=base PR=200 FIXED=none"
  expect_shape "case 15 (label $label, base branch)"
done
reset_with_section
export STUB_LABELS_FAIL=1
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "base=staging, labels unreadable" "PREFLIGHT=block REASON=base PR=200 FIXED=none"
expect_shape "case 15 (labels unreadable)"
reads="$(grep -c 'issue view.*--json labels' "$STUB_GH_CALLS")"
if [ "$reads" = 3 ]; then pass_msg "case 15: three tries before it blocks"; else fail_msg "case 15: $reads label reads, expected 3"; fi

inc_scenario "Case 16: mergeable != MERGEABLE -> ok REASON=mergeable (ADVISORY)"
reset_with_section
export STUB_MERGEABLE="CONFLICTING"
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "non-mergeable PR" "PREFLIGHT=ok REASON=mergeable PR=200 FIXED=none"
expect_shape "case 16"

inc_scenario "Case 16b: REASON carries ONE advisory — ci-pending HIDES mergeable"
# This is why the evaluator's Step 8 must keep reading mergeability itself
# instead of keying off `REASON=mergeable`: whenever `ci-pending` wins the
# ordering, the `mergeable` advisory is lost and the rebase would never fire.
reset_with_section
export STUB_ROLLUP='{"statusCheckRollup":[{"name":"ci","conclusion":null}]}'
export STUB_MERGEABLE="CONFLICTING"
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "pending hides mergeable" "PREFLIGHT=ok REASON=ci-pending PR=200 FIXED=none"
expect_shape "case 16b"

# ===========================================================================
# ARM 4 — guards
# ===========================================================================

inc_scenario "Case 17: check-cross-cutting-guards.sh exits 1 -> block REASON=guards"
reset_with_section
export STUB_GUARD_RC=1
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "aggregator red" "PREFLIGHT=block REASON=guards PR=200 FIXED=none"
expect_shape "case 17"
export STUB_GUARD_RC=0

inc_scenario "Case 18: check-branch-cruft.sh exits 1 -> block REASON=guards"
reset_with_section
export STUB_CRUFT_RC=1
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "cruft guard red" "PREFLIGHT=block REASON=guards PR=200 FIXED=none"
expect_shape "case 18"
export STUB_CRUFT_RC=0

inc_scenario "Case 18b: the guards run with cwd set to the WORKTREE"
# check-branch-cruft.sh diffs origin/<base>..HEAD relative to the CALLER's cwd
# (scripts/check-branch-cruft.sh L26-38). Run from the orchestrator checkout it
# would see zero paths and the arm would be vacuous, so --worktree is
# load-bearing, not cosmetic. The stubs echo their own $PWD.
reset_with_section
run_pf 1445 --pr 200 --worktree "$TMP/wt"
if grep -qF "cwd=$TMP/wt" <<<"$ERR"; then
  pass_msg "case 18b: both guards ran with cwd=$TMP/wt"
else
  fail_msg "case 18b: guards did not run from the worktree; stderr: ${ERR:-<none>}"
fi

inc_scenario "Case 19: unresolvable worktree -> guards INERT, verdict unaffected"
reset_with_section
export STUB_GUARD_RC=1
export STUB_CRUFT_RC=1
# cwd is a non-repo temp dir, so the `git worktree list` fallback resolves
# nothing and --worktree is deliberately omitted.
: > "$STUB_GH_CALLS"
OUT="$(cd "$TMP" && bash "$PF" 1445 --pr 200 2>"$TMP/err.txt")"
RC=$?
ERR="$(cat "$TMP/err.txt")"
expect_line "no worktree -> arm skipped" "PREFLIGHT=ok REASON=none PR=200 FIXED=none"
expect_shape "case 19"
if grep -q 'INERT' <<<"$ERR"; then
  pass_msg "case 19: the skipped arm announces itself INERT on stderr"
else
  fail_msg "case 19: the guards arm was skipped SILENTLY (no INERT line): ${ERR:-<none>}"
fi
export STUB_GUARD_RC=0
export STUB_CRUFT_RC=0

# ===========================================================================
# Precedence + resolution
# ===========================================================================

inc_scenario "Case 20: precedence — body-contract outranks a simultaneous ci-red"
reset_env
printf 'Closes #1445\n\n## Test plan\n- [x] suite run — 2 pre-existing failures here\n' > "$STUB_BODY_FILE"
export STUB_ROLLUP='{"statusCheckRollup":[{"name":"ci","conclusion":"FAILURE"}]}'
export STUB_GUARD_RC=1
run_pf 1445 --pr 200 --worktree "$TMP/wt"
expect_line "arm order is the precedence contract" "PREFLIGHT=block REASON=body-contract PR=200 FIXED=none"
expect_shape "case 20"
export STUB_GUARD_RC=0

inc_scenario "Case 20b: a value-less --pr / --worktree still emits one line and exits"
#
# `shift 2` with only one argv word left FAILS (and there is no `set -e`), so
# the `while` re-matches the same flag forever: no stdout line, no exit, the
# caller's foreground Bash call hangs to its timeout. fullsend Step 7 renders
# `--worktree <worktree-abs-path>` as the LAST argv pair, so an unresolved
# placeholder is exactly one token away from stranding the wave. `timeout 10`
# below is the detector: a hang reports rc=124 and an empty OUT.
for _flag in --pr --worktree; do
  reset_with_section
  : > "$STUB_GH_CALLS"
  OUT="$(timeout 10 bash "$PF" 1445 "$_flag" 2>"$TMP/err.txt")"
  RC=$?
  ERR="$(cat "$TMP/err.txt")"
  if [ "$RC" = "124" ]; then
    fail_msg "case 20b: '$_flag' with no value HUNG (rc=124, timeout) — the one-line/exit-0 contract is violated"
  else
    pass_msg "case 20b: '$_flag' with no value terminated (rc=$RC)"
  fi
  expect_shape "case 20b ($_flag)"
done

inc_scenario "Case 21: no resolvable PR -> block REASON=no-pr PR=0"
reset_with_section
export STUB_CLOSING_PR=""
export STUB_PR_LIST=""
: > "$STUB_GH_CALLS"
OUT="$(cd "$TMP" && bash "$PF" 1445 2>"$TMP/err.txt")"
RC=$?
ERR="$(cat "$TMP/err.txt")"
expect_line "unresolvable PR" "PREFLIGHT=block REASON=no-pr PR=0 FIXED=none"
expect_shape "case 21"

inc_scenario "Case 22: unset PIPELINE_REPO -> block REASON=config, still ONE line"
# `: "${PIPELINE_REPO:?…}"` would exit 1 with ZERO stdout lines. The
# orchestrator parses a LINE and has no handling for "no output at all", so the
# #801 subshell seam (config sourced in one bash step, script run in another)
# must surface as a verdict, not as silence.
reset_with_section
: > "$STUB_GH_CALLS"
# PIPELINE_PROJECT_ROOT must be unset too: pipeline.config auto-EXPORTS it
# (`set -a`), so an operator shell that sourced the config — or the evaluator's
# own Phase-2 touched-test loop, which runs `bash <test>` directly rather than
# through scripts/run-test-suite.sh (which scrubs the var) — leaks the real repo
# root in. The script's #801 recovery then finds the live pipeline.config, and
# this case measures `block REASON=base` instead of `block REASON=config`.
OUT="$(cd "$TMP" && env -u PIPELINE_REPO -u PIPELINE_BASE_BRANCH -u PIPELINE_PROJECT_ROOT \
         timeout 10 bash "$PF" 1445 --pr 200 2>"$TMP/err.txt")"
RC=$?
ERR="$(cat "$TMP/err.txt")"
expect_line "unset PIPELINE_REPO" "PREFLIGHT=block REASON=config PR=0 FIXED=none"
expect_shape "case 22"

inc_scenario "Case 23: a pipeline.config-only CI opt-out is HONOURED, not inverted"
#
# #801 seam again, from the other side: the operator's documented no-CI opt-out
# is `PIPELINE_CI_CHECK_ENABLED=""` in pipeline.config, which is NOT exported
# into this script's subshell. If the knob is read BEFORE the config recovery,
# a red rollup becomes `block ci-red` — the opt-out silently inverted into a
# hard block that strands the PR at `pr-open` with no eval.
reset_with_section
mkdir -p "$TMP/cfgroot"
cat > "$TMP/cfgroot/pipeline.config" <<'CFG'
PIPELINE_REPO="test/repo"
PIPELINE_BASE_BRANCH="staging"
PIPELINE_CI_CHECK_ENABLED=""
CFG
export STUB_ROLLUP='{"statusCheckRollup":[{"name":"ci","conclusion":"FAILURE"}]}'
: > "$STUB_GH_CALLS"
OUT="$(env -u PIPELINE_REPO -u PIPELINE_BASE_BRANCH -u PIPELINE_CI_CHECK_ENABLED \
         PIPELINE_PROJECT_ROOT="$TMP/cfgroot" \
         timeout 10 bash "$PF" 1445 --pr 200 --worktree "$TMP/wt" 2>"$TMP/err.txt")"
RC=$?
ERR="$(cat "$TMP/err.txt")"
expect_line "config-only CI opt-out" "PREFLIGHT=ok REASON=ci-disabled PR=200 FIXED=none"
expect_shape "case 23"


inc_scenario "Case 24: an explicit empty / non-numeric --pr is fatal no-pr, NO cascade (#1713)"
# fullsend-preflight.sh used to pass `--pr ""` when its resolver refused an
# ambiguous multi-round issue; the cascade then picked the closing PR. A GIVEN
# --pr is the caller's answer: invalid => no-pr, never a fallback lookup.
for _v in "" abc; do
  reset_with_section
  export STUB_CLOSING_PR=999
  run_pf 1445 --pr "$_v" --worktree "$TMP/wt"
  expect_line "--pr '$_v'" "PREFLIGHT=block REASON=no-pr PR=0 FIXED=none"
  expect_shape "case 24 (--pr '$_v')"
  if grep -q 'closedByPullRequestsReferences' "$STUB_GH_CALLS"; then
    fail_msg "case 24: --pr '$_v' fell back to the cascade: $(cat "$STUB_GH_CALLS")"
  else
    pass_msg "case 24: --pr '$_v' made no closing-PR cascade call"
  fi
done
export STUB_CLOSING_PR=""


# ---------------------------------------------------------------------------
# Cases 25a-c: the no---pr cascade refuses ambiguity instead of taking the
# first match (#1713). 25b/25c use REAL registered worktrees ($PROJ, round `a`
# added first and newest mtime) so `git worktree list` and the resolver's
# mtime glob both see them; run with cwd + PIPELINE_PROJECT_ROOT = $PROJ.
# ---------------------------------------------------------------------------
PROJ="$TMP/proj"
git init -q -b staging "$PROJ"
git -C "$PROJ" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git -C "$PROJ" worktree add -q -b feature/a .claude/worktrees/wt-1445-a
git -C "$PROJ" worktree add -q -b feature/b .claude/worktrees/wt-1445-b
touch -d "2026-02-01 00:00" "$PROJ/.claude/worktrees/wt-1445-a"
touch -d "2026-01-01 00:00" "$PROJ/.claude/worktrees/wt-1445-b"

# run_pf_proj <env...> — no --pr / --worktree, from $PROJ.
run_pf_proj() {
  : > "$STUB_GH_CALLS"
  OUT="$(cd "$PROJ" && env PIPELINE_PROJECT_ROOT="$PROJ" STUB_CLOSING_PR="" STUB_PR_LIST="" "$@" \
           bash "$PF" 1445 2>"$TMP/err.txt")"
  RC=$?
  ERR="$(cat "$TMP/err.txt")"
}

inc_scenario "Case 25a: two closing PRs -> block no-pr, no later stage"
reset_with_section
run_pf_proj STUB_CLOSING_JSON='{"closedByPullRequestsReferences":[{"number":201},{"number":202}]}'
expect_line "two closing PRs" "PREFLIGHT=block REASON=no-pr PR=0 FIXED=none"
expect_shape "case 25a"
if grep -q '201' <<<"$ERR" && grep -q '202' <<<"$ERR"; then
  pass_msg "case 25a: stderr names both closing PRs"
else
  fail_msg "case 25a: stderr does not name 201 and 202: ${ERR:-<none>}"
fi
if grep -q 'pr list' "$STUB_GH_CALLS"; then
  fail_msg "case 25a: fell through to stage 2/3 after the refusal: $(cat "$STUB_GH_CALLS")"
else
  pass_msg "case 25a: no pr list call after the refusal"
fi

inc_scenario "Case 25b: two rounds with distinct open PRs -> block no-pr, no in:body fallback"
reset_with_section
run_pf_proj STUB_PR_HEAD_a=300 STUB_PR_HEAD_b=301
expect_line "two open round PRs" "PREFLIGHT=block REASON=no-pr PR=0 FIXED=none"
expect_shape "case 25b"
if grep -q 'in:body' "$STUB_GH_CALLS"; then
  fail_msg "case 25b: fell through to the in:body search after the refusal: $(cat "$STUB_GH_CALLS")"
else
  pass_msg "case 25b: no in:body search after the refusal"
fi

inc_scenario "Case 25c: only the OLDER round has an open PR -> resolved, guards run in that round"
reset_with_section
run_pf_proj STUB_PR_HEAD_b=300
expect_line "open PR on round b" "PREFLIGHT=ok REASON=none PR=300 FIXED=none"
expect_shape "case 25c"
if grep -qF "cwd=$PROJ/.claude/worktrees/wt-1445-b" <<<"$ERR"; then
  pass_msg "case 25c: guards ran in the resolved round's worktree (wt-1445-b)"
else
  fail_msg "case 25c: guards did not run in wt-1445-b; stderr: ${ERR:-<none>}"
fi

# ---------------------------------------------------------------------------
# Cases 26a-b (#1770): called from INSIDE a linked worktree with no project
# root, the cascade still sees every registered round (`git worktree list`).
# Control: wt-14450-x shares the `wt-1445` string prefix and is never a round.
# ---------------------------------------------------------------------------
git -C "$PROJ" worktree add -q -b feature/x .claude/worktrees/wt-14450-x

# run_pf_wt <env...> — no --pr / --worktree, PIPELINE_PROJECT_ROOT unset, cwd =
# round b's worktree.
run_pf_wt() {
  : > "$STUB_GH_CALLS"
  OUT="$(cd "$PROJ/.claude/worktrees/wt-1445-b" && env -u PIPELINE_PROJECT_ROOT STUB_CLOSING_PR="" STUB_PR_LIST="" "$@" \
           bash "$PF" 1445 2>"$TMP/err.txt")"
  RC=$?
  ERR="$(cat "$TMP/err.txt")"
}

inc_scenario "Case 26a: from inside a round's worktree -> its open PR is resolved"
reset_with_section
run_pf_wt STUB_PR_HEAD_b=300 STUB_PR_HEAD_x=302
expect_line "open PR on round b, cwd = round b" "PREFLIGHT=ok REASON=none PR=300 FIXED=none"
expect_shape "case 26a"
if grep -q 'in:body' "$STUB_GH_CALLS"; then
  fail_msg "case 26a: fell through to the in:body search: $(cat "$STUB_GH_CALLS")"
else
  pass_msg "case 26a: no in:body search"
fi
if grep -qF "cwd=$PROJ/.claude/worktrees/wt-1445-b" <<<"$ERR"; then
  pass_msg "case 26a: guards ran in wt-1445-b"
else
  fail_msg "case 26a: guards did not run in wt-1445-b; stderr: ${ERR:-<none>}"
fi

inc_scenario "Case 26b: from inside a worktree, two open round PRs -> block no-pr"
reset_with_section
run_pf_wt STUB_PR_HEAD_a=300 STUB_PR_HEAD_b=301
expect_line "two open round PRs, cwd = round b" "PREFLIGHT=block REASON=no-pr PR=0 FIXED=none"
expect_shape "case 26b"
if grep -q '#300' <<<"$ERR" && grep -q '#301' <<<"$ERR"; then
  pass_msg "case 26b: stderr names both candidates"
else
  fail_msg "case 26b: stderr does not name #300 and #301: ${ERR:-<none>}"
fi
if grep -q 'in:body' "$STUB_GH_CALLS"; then
  fail_msg "case 26b: fell through to the in:body search after the refusal: $(cat "$STUB_GH_CALLS")"
else
  pass_msg "case 26b: no in:body search after the refusal"
fi

# ---------------------------------------------------------------------------
# Cases 26c-d (#1770): the closing-PR stage resolves the PR without a round, so
# the guard cwd is settled by the PR's head branch, never by the first match.
# ---------------------------------------------------------------------------

inc_scenario "Case 26c: several rounds -> guards run in the one on the PR's head branch"
reset_with_section
run_pf_proj STUB_CLOSING_PR=300 STUB_HEAD=feature/b
expect_line "closing PR on round b" "PREFLIGHT=ok REASON=none PR=300 FIXED=none"
expect_shape "case 26c"
if grep -qF "cwd=$PROJ/.claude/worktrees/wt-1445-b" <<<"$ERR" && ! grep -q 'wt-1445-a' <<<"$ERR"; then
  pass_msg "case 26c: guards ran in wt-1445-b only"
else
  fail_msg "case 26c: guards did not run in wt-1445-b only; stderr: ${ERR:-<none>}"
fi

inc_scenario "Case 26d: no round is on the PR's head branch -> block guards, no guard runs"
reset_with_section
run_pf_proj STUB_CLOSING_PR=300 STUB_HEAD=feature/gone
expect_line "closing PR on no round" "PREFLIGHT=block REASON=guards PR=300 FIXED=none"
expect_shape "case 26d"
if grep -q 'refusing to pick' <<<"$ERR" && ! grep -q 'cwd=' <<<"$ERR"; then
  pass_msg "case 26d: refusal on stderr, no guard ran"
else
  fail_msg "case 26d: expected a refusal and no guard run; stderr: ${ERR:-<none>}"
fi

summary_and_exit
