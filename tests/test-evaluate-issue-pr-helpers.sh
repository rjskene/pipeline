#!/bin/bash
set -uo pipefail
#
# tests/test-evaluate-issue-pr-helpers.sh — the scripts/evaluate-issue-pr-*.sh
# helpers that carry evaluate-issue-pr's multi-command shell behind one call.
#
#   H0  every helper answers --help with rc 0
#   C*  checks helper: a green preflight line (bare `PREFLIGHT=ok ...` or the
#       fullsend `PREFLIGHT issue=#N PREFLIGHT=ok ...` shape) skips the suite;
#       every other line (or CI checks disabled) runs tests locally, scoped to
#       touched tests/test*.sh files; fixtures are never run, and a touched
#       non-shell test hands off to the full PIPELINE_TEST_CMD
#       (PIPELINE_TEST_SLICES runs only non-shell touched tests via the template);
#       ci-pending never runs the full suite, PR CI does (#1763)
#   D*  diff helper: PR_NUM=<n> then the diff; no PR -> STOP line, rc 1
#   R*  rebase-check helper: REBASE=skip only on MERGEABLE + CLEAN|UNSTABLE
#       with no file changed on both sides since the merge-base
#
# `gh` is a PATH stub; fixtures live under one mktemp -d.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo ""; echo "-- $1 --"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/proj/tests"

# gh stub: `pr diff <n> --name-only` prints $STUB_NAMES; `pr diff <n>` prints
# a canned diff; `pr list` prints $STUB_PR; `pr view` prints $STUB_VIEW.
cat > "$TMP/bin/gh" <<'STUB'
#!/bin/bash
case "$1 $2" in
  "pr diff")
    case " $* " in
      *" --name-only "*) [ -n "${STUB_NAMES:-}" ] && printf '%s\n' "$STUB_NAMES"; exit 0 ;;
      *) echo "diff --git a/x b/x STUB-DIFF"; exit 0 ;;
    esac ;;
  "pr list") printf '%s\n' "${STUB_PR:-}"; exit 0 ;;
  "pr view") printf '%s\n' "${STUB_VIEW:-}"; exit 0 ;;
esac
echo "gh stub: unrecognized call: $*" >&2
exit 2
STUB
chmod +x "$TMP/bin/gh"

printf '%s\n' '#!/bin/bash' 'echo TOUCHED-RAN' > "$TMP/proj/tests/test-touched.sh"

HELPERS="fetch-plan checks diff rebase-check interdiff"

scenario "H0: --help"
for h in $HELPERS; do
  f="$ROOT/scripts/evaluate-issue-pr-$h.sh"
  if [ -f "$f" ] && bash "$f" --help >/dev/null 2>&1; then
    pass_msg "evaluate-issue-pr-$h.sh --help rc 0"
  else
    fail_msg "evaluate-issue-pr-$h.sh missing or --help rc != 0"
  fi
done

# run_checks <preflight-line> [env...] — runs the checks helper from the
# fixture project; stdout+stderr land in $TMP/out, the helper's rc in $TMP/rc.
run_checks() {
  local line="$1"; shift
  local rc=0
  ( cd "$TMP/proj" && env PATH="$TMP/bin:$PATH" PIPELINE_REPO=fake/repo PIPELINE_BASE_BRANCH=main \
      PIPELINE_TEST_CMD='echo SUITE-RAN' "$@" \
      bash "$ROOT/scripts/evaluate-issue-pr-checks.sh" 123 --preflight "$line" ) > "$TMP/out" 2>&1 || rc=$?
  echo "$rc" > "$TMP/rc"
}
out_has() { grep -qF -- "$1" "$TMP/out"; }

scenario "C1: green preflight line skips the local suite"
run_checks 'PREFLIGHT=ok REASON=none' STUB_NAMES='tests/test-touched.sh'
if out_has 'CI: green rollup' && ! out_has 'TOUCHED-RAN' && ! out_has 'SUITE-RAN'; then
  pass_msg "REASON=none -> green-rollup skip line, no test run"
else
  fail_msg "REASON=none did not skip: $(tr '\n' ' ' < "$TMP/out")"
fi
if out_has 'typecheck: skipped (PIPELINE_TYPECHECK_CMD unset)'; then
  pass_msg "typecheck skipped when PIPELINE_TYPECHECK_CMD unset"
else
  fail_msg "typecheck skip line missing"
fi

scenario "C2: negative control — ci-pending runs the touched test"
run_checks 'PREFLIGHT=ok REASON=ci-pending' STUB_NAMES='tests/test-touched.sh'
if ! out_has 'CI: green rollup' && out_has 'TOUCHED-RAN' && ! out_has 'SUITE-RAN'; then
  pass_msg "REASON=ci-pending -> touched test ran, suite not"
else
  fail_msg "REASON=ci-pending fallback wrong: $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C3: CI checks disabled falls back even on a green line"
run_checks 'PREFLIGHT=ok REASON=mergeable' STUB_NAMES='tests/test-touched.sh' PIPELINE_CI_CHECK_ENABLED=false
if ! out_has 'CI: green rollup' && out_has 'TOUCHED-RAN'; then
  pass_msg "PIPELINE_CI_CHECK_ENABLED=false -> local touched-test run"
else
  fail_msg "CI-disabled fallback wrong: $(tr '\n' ' ' < "$TMP/out")"
fi

for c in 'C1b|none' 'C1c|mergeable'; do
  id=${c%%|*}; reason=${c##*|}
  scenario "$id: fullsend-prefixed REASON=$reason line skips the local suite"
  run_checks "PREFLIGHT issue=#12 PREFLIGHT=ok REASON=$reason PR=123 FIXED=none" STUB_NAMES='tests/test-touched.sh'
  if out_has 'CI: green rollup' && ! out_has 'TOUCHED-RAN' && ! out_has 'SUITE-RAN'; then
    pass_msg "prefixed REASON=$reason -> green-rollup skip line, no test run"
  else
    fail_msg "prefixed REASON=$reason did not skip: $(tr '\n' ' ' < "$TMP/out")"
  fi
done

for c in 'C2b|ok REASON=ci-pending' 'C2c|block REASON=none'; do
  id=${c%%|*}; rest=${c#*|}
  scenario "$id: negative control — prefixed PREFLIGHT=$rest falls through"
  run_checks "PREFLIGHT issue=#12 PREFLIGHT=$rest PR=123 FIXED=none" STUB_NAMES='tests/test-touched.sh'
  if ! out_has 'CI: green rollup' && out_has 'TOUCHED-RAN'; then
    pass_msg "prefixed PREFLIGHT=$rest -> touched test ran"
  else
    fail_msg "prefixed PREFLIGHT=$rest fallback wrong: $(tr '\n' ' ' < "$TMP/out")"
  fi
done

scenario "C4: no touched tests -> full PIPELINE_TEST_CMD"
run_checks 'PREFLIGHT=ok REASON=no-ci' STUB_NAMES='scripts/x.sh'
if out_has 'SUITE-RAN' && ! out_has 'TOUCHED-RAN'; then
  pass_msg "no touched tests -> PIPELINE_TEST_CMD ran"
else
  fail_msg "no-touched fallback wrong: $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C5: typecheck runs when PIPELINE_TYPECHECK_CMD is set"
run_checks 'PREFLIGHT=ok REASON=none' PIPELINE_TYPECHECK_CMD='echo TYPECHECK-RAN'
if out_has 'TYPECHECK-RAN'; then pass_msg "typecheck command ran"; else fail_msg "typecheck command did not run"; fi

scenario "C6: the checks helper never reads the rollup"
# Capture, then here-string: a SIGPIPE in a grep -v pipe would pass this check (#1657).
checks_body="$(grep -vE '^[[:space:]]*#' "$ROOT/scripts/evaluate-issue-pr-checks.sh" 2>/dev/null || true)"
if grep -qF 'statusCheckRollup' <<<"$checks_body"; then
  fail_msg "checks helper queries statusCheckRollup (the CI-wait hook would wedge)"
else
  pass_msg "checks helper issues no statusCheckRollup query"
fi

# ---------------------------------------------------------------------------
# Git fixture: a bare origin, a work clone on a feature branch that edits
# a.txt, and a second clone that advances the base.
G() { git -c user.email=t@example.com -c user.name=t "$@"; }
git init -q --bare "$TMP/origin.git"
G clone -q "$TMP/origin.git" "$TMP/work" 2>/dev/null
G -C "$TMP/work" checkout -q -b main
printf 'a\n' > "$TMP/work/a.txt"; printf 'b\n' > "$TMP/work/b.txt"; printf 'c\n' > "$TMP/work/c.txt"
G -C "$TMP/work" add a.txt b.txt c.txt
G -C "$TMP/work" commit -q -m base
G -C "$TMP/work" push -q origin main 2>/dev/null
G -C "$TMP/work" checkout -q -b feature/x
printf 'a2\n' > "$TMP/work/a.txt"
G -C "$TMP/work" commit -q -am feature
G clone -q -b main "$TMP/origin.git" "$TMP/other" 2>/dev/null
advance_base() { # <file>
  printf 'changed\n' >> "$TMP/other/$1"
  G -C "$TMP/other" commit -q -am "base edits $1"
  G -C "$TMP/other" push -q origin main 2>/dev/null
}

run_in_work() { # <script> [args...] — env via the caller's exports
  local script="$1"; shift
  ( cd "$TMP/work" && env PATH="$TMP/bin:$PATH" PIPELINE_REPO=fake/repo PIPELINE_BASE_BRANCH=main \
      bash "$ROOT/scripts/evaluate-issue-pr-$script.sh" "$@" ) > "$TMP/out" 2>&1
}

scenario "D1: diff helper prints PR_NUM then the diff"
D_RC=0; STUB_PR=77 run_in_work diff || D_RC=$?
if [ "$D_RC" -eq 0 ] && [ "$(head -1 "$TMP/out")" = "PR_NUM=77" ] && out_has 'STUB-DIFF'; then
  pass_msg "PR_NUM=77 + diff"
else
  fail_msg "diff helper output wrong (rc=$D_RC): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "D2: no open PR -> STOP line, rc 1"
D_RC=0; STUB_PR='' run_in_work diff || D_RC=$?
if [ "$D_RC" -eq 1 ] && out_has 'No open PR found for branch feature/x.' && ! out_has 'STUB-DIFF'; then
  pass_msg "no PR -> 'No open PR found for branch feature/x.' rc 1"
else
  fail_msg "no-PR path wrong (rc=$D_RC): $(tr '\n' ' ' < "$TMP/out")"
fi

CLEAN_VIEW='{"mergeable":"MERGEABLE","mergeStateStatus":"CLEAN"}'

scenario "R1: MERGEABLE/CLEAN, base advanced on an unrelated file -> skip"
advance_base c.txt
STUB_VIEW="$CLEAN_VIEW" run_in_work rebase-check 123
if out_has 'REBASE=skip' && out_has 'OVERLAP=none'; then
  pass_msg "advanced base alone is not a reason to rebase"
else
  fail_msg "expected REBASE=skip OVERLAP=none: $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "R2: negative control — CONFLICTING -> needed"
STUB_VIEW='{"mergeable":"CONFLICTING","mergeStateStatus":"DIRTY"}' run_in_work rebase-check 123
if out_has 'REBASE=needed' && out_has 'MERGEABLE=CONFLICTING'; then
  pass_msg "CONFLICTING -> REBASE=needed"
else
  fail_msg "expected REBASE=needed on CONFLICTING: $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "R3: negative control — MERGEABLE/CLEAN + a file changed on both sides -> needed"
advance_base a.txt
STUB_VIEW="$CLEAN_VIEW" run_in_work rebase-check 123
if out_has 'REBASE=needed' && out_has 'OVERLAP=a.txt'; then
  pass_msg "base overlap on a.txt -> REBASE=needed"
else
  fail_msg "expected REBASE=needed OVERLAP=a.txt: $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "R4: the rebase-check helper reads mergeability, never the rollup"
RB="$ROOT/scripts/evaluate-issue-pr-rebase-check.sh"
if [ -f "$RB" ] && grep -qF -- '--json mergeable,mergeStateStatus' "$RB" && ! grep -qF 'statusCheckRollup' "$RB"; then
  pass_msg "rebase-check queries mergeable,mergeStateStatus only"
else
  fail_msg "rebase-check helper missing the mergeability query or reads the rollup"
fi

scenario "C7: a config-sourced PIPELINE_* never reaches a touched test"
# The helper sources pipeline.config (tier-3 walk-up: dir with config + .git)
# for its own reads; the touched tests it runs must still see no PIPELINE_*,
# matching CI. The trailing empty PIPELINE_BASE_BRANCH= overrides run_checks'
# `main` so _resolve-config.sh does not early-return.
mkdir -p "$TMP/proj/.git"
cat > "$TMP/proj/pipeline.config" <<'CFG'
set -a
PIPELINE_BASE_BRANCH=main
PIPELINE_LABELS_EXCLUDED="x|y"
set +a
CFG
printf '%s\n' '#!/bin/bash' 'echo "LE=${PIPELINE_LABELS_EXCLUDED:-UNSET}"' > "$TMP/proj/tests/test-leak.sh"
run_checks 'PREFLIGHT=fail REASON=ci-red' STUB_NAMES='tests/test-leak.sh' PIPELINE_BASE_BRANCH=
if out_has 'LE=UNSET' && ! out_has 'LE=x|y'; then
  pass_msg "touched test saw no config PIPELINE_LABELS_EXCLUDED"
else
  fail_msg "config PIPELINE_* leaked into the touched test: $(tr '\n' ' ' < "$TMP/out")"
fi

# Touched non-test files must never be run as bash (#1663). Their content is
# `exit 1`, so running one yields a FAILED: line and rc 1.
mkdir -p "$TMP/proj/tests/fixtures/run-retro"
printf '%s\n' 'exit 1' > "$TMP/proj/tests/fixtures/run-retro/README.md"
printf '%s\n' 'exit 1' > "$TMP/proj/tests/fixtures/run-retro/issues.json"
printf '%s\n' 'exit 1' > "$TMP/proj/tests/fixtures/run-retro/prs.json"
printf '%s\n' 'import os' 'echo PY-RAN-AS-BASH' 'exit 1' > "$TMP/proj/tests/test_thing.py"
rc_is() { [ "$(cat "$TMP/rc" 2>/dev/null)" = "$1" ]; }

scenario "C8: fixtures-only diff -> full PIPELINE_TEST_CMD, no fixture run as bash"
run_checks 'PREFLIGHT=ok REASON=no-ci' \
  STUB_NAMES=$'tests/fixtures/run-retro/README.md\ntests/fixtures/run-retro/issues.json'
if rc_is 0 && out_has 'SUITE-RAN' && ! out_has 'FAILED:'; then
  pass_msg "fixtures-only -> suite ran, rc 0, no FAILED:"
else
  fail_msg "fixtures-only wrong (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C9: shell test + fixture -> only the shell test runs"
run_checks 'PREFLIGHT=ok REASON=no-ci' \
  STUB_NAMES=$'tests/test-touched.sh\ntests/fixtures/run-retro/prs.json'
if rc_is 0 && out_has 'TOUCHED-RAN' && ! out_has 'SUITE-RAN' && ! out_has 'FAILED:'; then
  pass_msg "mixed shell + fixture -> touched test ran, fixture skipped, rc 0"
else
  fail_msg "mixed shell + fixture wrong (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C10: a touched non-shell test -> full PIPELINE_TEST_CMD, never bash"
run_checks 'PREFLIGHT=ok REASON=no-ci' \
  STUB_NAMES=$'tests/test_thing.py\ntests/test-touched.sh'
if rc_is 0 && out_has 'SUITE-RAN' && ! out_has 'FAILED: tests/test_thing.py' \
   && ! out_has 'PY-RAN-AS-BASH'; then
  pass_msg "non-shell test -> suite ran, .py never run as bash"
else
  fail_msg "non-shell test wrong (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

# PIPELINE_TEST_SLICES (#1700): an all-non-shell touched-test diff runs the
# templated slice instead of the full suite; {files} is the shell-quoted list.
SLICE_T='echo SLICE-RAN {files}'

scenario "C11: PIPELINE_TEST_SLICES + non-shell touched test -> slice, not the suite"
run_checks 'PREFLIGHT=ok REASON=no-ci' STUB_NAMES='tests/test_thing.py' PIPELINE_TEST_SLICES="$SLICE_T"
if rc_is 0 && out_has 'SLICE-RAN tests/test_thing.py' && ! out_has 'SUITE-RAN' \
   && ! out_has 'PY-RAN-AS-BASH'; then
  pass_msg "slice template ran with the touched test, suite skipped"
else
  fail_msg "slice not run (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C12: knob unset -> full PIPELINE_TEST_CMD (default unchanged)"
run_checks 'PREFLIGHT=ok REASON=no-ci' STUB_NAMES='tests/test_thing.py'
if out_has 'SUITE-RAN' && ! out_has 'SLICE-RAN'; then
  pass_msg "unset knob -> full suite"
else
  fail_msg "unset knob wrong (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C13: mixed shell + non-shell touched tests -> full suite even with the knob"
run_checks 'PREFLIGHT=ok REASON=no-ci' \
  STUB_NAMES=$'tests/test_thing.py\ntests/test-touched.sh' PIPELINE_TEST_SLICES="$SLICE_T"
if out_has 'SUITE-RAN' && ! out_has 'SLICE-RAN'; then
  pass_msg "mixed diff -> full suite"
else
  fail_msg "mixed diff wrong (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C14: PR-controlled \$(...) in a test name never shell-expands"
printf '%s\n' 'exit 1' > "$TMP/proj/tests/"'test_$(echo INJECTED).py'
run_checks 'PREFLIGHT=ok REASON=no-ci' STUB_NAMES='tests/test_$(echo INJECTED).py' \
  PIPELINE_TEST_SLICES="$SLICE_T"
if out_has 'SLICE-RAN tests/test_$(echo INJECTED).py' && ! out_has 'test_INJECTED.py'; then
  pass_msg "\$(...) name passed literally"
else
  fail_msg "\$(...) name expanded or slice not run (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C15: touched non-shell test deleted -> full suite"
run_checks 'PREFLIGHT=ok REASON=no-ci' STUB_NAMES='tests/test_gone.py' PIPELINE_TEST_SLICES="$SLICE_T"
if out_has 'SUITE-RAN' && ! out_has 'SLICE-RAN'; then
  pass_msg "no existing slice file -> full suite"
else
  fail_msg "deleted-file diff wrong (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C16: PR-controlled & in a test name never splits the slice command"
printf '%s\n' 'exit 1' > "$TMP/proj/tests/"'test_a&b.py'
run_checks 'PREFLIGHT=ok REASON=no-ci' STUB_NAMES='tests/test_a&b.py' PIPELINE_TEST_SLICES="$SLICE_T"
if rc_is 0 && out_has 'SLICE-RAN tests/test_a&b.py' && ! out_has 'command not found'; then
  pass_msg "& name passed literally (quoted patsub replacement)"
else
  fail_msg "& name split the command (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

# ci-pending (#1763): PR CI is already running the suite and Step 5 watches it to
# a verdict, so only touched shell tests or the slice run locally.
pending() { run_checks 'PREFLIGHT=ok REASON=ci-pending' "$@"; }

scenario "C17: ci-pending + no touched test -> full suite left to PR CI"
pending STUB_NAMES='scripts/x.sh'
if rc_is 0 && out_has 'CI: pending' && ! out_has 'SUITE-RAN'; then
  pass_msg "ci-pending, no touched test -> 'CI: pending' line, suite not run"
else
  fail_msg "ci-pending no-touched wrong (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C18: ci-pending + touched non-shell test, no slices knob -> left to PR CI"
pending STUB_NAMES='tests/test_thing.py'
if rc_is 0 && out_has 'CI: pending' && ! out_has 'SUITE-RAN' && ! out_has 'PY-RAN-AS-BASH'; then
  pass_msg "ci-pending, .py touched -> suite not run, .py never run as bash"
else
  fail_msg "ci-pending non-shell wrong (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C19: ci-pending + mixed touched tests -> only the shell test runs"
pending STUB_NAMES=$'tests/test_thing.py\ntests/test-touched.sh'
if rc_is 0 && out_has 'TOUCHED-RAN' && ! out_has 'SUITE-RAN' && ! out_has 'PY-RAN-AS-BASH'; then
  pass_msg "ci-pending, mixed -> touched shell test ran, suite not"
else
  fail_msg "ci-pending mixed wrong (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C20: ci-pending + PIPELINE_TEST_SLICES -> the slice still runs"
pending STUB_NAMES='tests/test_thing.py' PIPELINE_TEST_SLICES="$SLICE_T"
if rc_is 0 && out_has 'SLICE-RAN tests/test_thing.py' && ! out_has 'SUITE-RAN'; then
  pass_msg "ci-pending, slices knob -> slice ran, suite not"
else
  fail_msg "ci-pending slice wrong (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C21: negative control — ci-pending with CI checks disabled runs the suite"
pending STUB_NAMES='scripts/x.sh' PIPELINE_CI_CHECK_ENABLED=false
if out_has 'SUITE-RAN' && ! out_has 'CI: pending'; then
  pass_msg "CI checks disabled -> nobody watches CI, full suite ran"
else
  fail_msg "ci-pending + CI disabled wrong (rc=$(cat "$TMP/rc")): $(tr '\n' ' ' < "$TMP/out")"
fi

scenario "C22: local runs end inside the 600s Bash cap"
if grep -qF 'timeout 600' <<<"$checks_body"; then
  fail_msg "checks helper still uses 'timeout 600' ($(grep -cF 'timeout 600' <<<"$checks_body") matches)"
else
  pass_msg "no 'timeout 600' left in the checks helper"
fi

echo ""
echo "=============================="
echo "  PASS: $PASS   FAIL: $FAIL"
echo "=============================="
[ "$FAIL" -eq 0 ]
