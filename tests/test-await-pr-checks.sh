#!/bin/bash
set -uo pipefail
#
# tests/test-await-pr-checks.sh — scripts/await-pr-checks.sh (#1709): a bounded
# poll until the PR head has >=1 registered check, run BEFORE any
# `gh pr checks --watch` (a watch started before registration exits at once with
# `no checks reported` and the wait is lost).
#
# Substrate: a PATH-stubbed `gh` that logs every call and answers each
# `pr checks` read from a per-call sequence file ($GH_SEQ, one line consumed per
# read): `[]`, `none` (stderr `no checks reported`, rc 1) or a JSON array; an
# exhausted sequence answers $GH_DEFAULT (default `[{"name":"t"}]`). The stub
# ignores --jq, like the merge-loop stub, so the helper must count locally.
# A PATH-stubbed `sleep` logs its argument and returns at once.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HELPER="$ROOT/scripts/await-pr-checks.sh"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo ""; echo "-- $1 --"; }

TMP="$(mktemp -d -t await-pr-checks-1709.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin"
cat > "$TMP/bin/gh" <<'STUB'
#!/bin/bash
echo "gh $*" >> "$GH_LOG"
case "$1 $2" in
  "pr checks")
    r=""
    if [ -s "$GH_SEQ" ]; then
      r=$(head -1 "$GH_SEQ"); tail -n +2 "$GH_SEQ" > "$GH_SEQ.t"; mv "$GH_SEQ.t" "$GH_SEQ"
    fi
    d='[{"name":"t"}]'; [ -n "$r" ] || r="${GH_DEFAULT:-$d}"
    if [ "$r" = none ]; then
      echo "no checks reported on the 'feature/x' branch" >&2; exit 1
    fi
    echo "$r" ;;
esac
exit 0
STUB
cat > "$TMP/bin/sleep" <<'STUB'
#!/bin/bash
echo "sleep $*" >> "$SLEEP_LOG"
exit 0
STUB
chmod +x "$TMP/bin/gh" "$TMP/bin/sleep"

export GH_LOG="$TMP/gh.log" SLEEP_LOG="$TMP/sleep.log" GH_SEQ="$TMP/seq" PATH="$TMP/bin:$PATH"
export PIPELINE_REPO=o/r PIPELINE_BASE_BRANCH=staging PIPELINE_CI_REGISTER_POLL_SECS=0
unset PIPELINE_CI_REGISTER_WAIT_SECS GH_DEFAULT 2>/dev/null || true

# run <args...> — OUT/ERR/RC set; logs and the sequence reset by the caller.
run() {
  : > "$GH_LOG"; : > "$SLEEP_LOG"
  OUT="$(cd "$TMP" && bash "$HELPER" "$@" 2>"$TMP/err")"; RC=$?
  ERR="$(cat "$TMP/err")"
}
reads() { grep -c '^gh pr checks' "$GH_LOG" | tr -d ' '; }

if [ ! -f "$HELPER" ]; then
  fail_msg "scripts/await-pr-checks.sh missing"
  echo ""; echo "  PASS: $PASS   FAIL: $FAIL"; exit 1
fi

# ---------------------------------------------------------------------------
scenario "(a) registered on the first read: exit 0, reads=1, no sleep"
: > "$GH_SEQ"
run 42
[ "$RC" -eq 0 ] && pass_msg "(a) rc 0" || fail_msg "(a) rc=$RC err=$ERR"
[ "$OUT" = "CHECKS=registered count=1 reads=1" ] && pass_msg "(a) CHECKS=registered count=1 reads=1" || fail_msg "(a) stdout: $OUT"
[ -s "$SLEEP_LOG" ] && fail_msg "(a) slept: $(cat "$SLEEP_LOG")" || pass_msg "(a) no sleep"
grep -q '^gh pr checks 42 --repo o/r --json name' "$GH_LOG" && pass_msg "(a) reads gh pr checks 42 --repo o/r --json name" || fail_msg "(a) read shape: $(cat "$GH_LOG")"

# ---------------------------------------------------------------------------
scenario "(b) empty twice, then registered: exit 0, reads=3"
printf '%s\n' '[]' '[]' '[{"name":"a"},{"name":"b"}]' > "$GH_SEQ"
run 42
[ "$RC" -eq 0 ] && pass_msg "(b) rc 0" || fail_msg "(b) rc=$RC err=$ERR"
[ "$OUT" = "CHECKS=registered count=2 reads=3" ] && pass_msg "(b) CHECKS=registered count=2 reads=3" || fail_msg "(b) stdout: $OUT"
[ "$(reads)" = 3 ] && pass_msg "(b) three reads" || fail_msg "(b) reads=$(reads)"
[ "$(grep -c . "$SLEEP_LOG" | tr -d ' ')" = 2 ] && pass_msg "(b) two sleeps between reads" || fail_msg "(b) sleeps: $(cat "$SLEEP_LOG")"
grep -qx 'sleep 0' "$SLEEP_LOG" && pass_msg "(b) sleeps PIPELINE_CI_REGISTER_POLL_SECS" || fail_msg "(b) sleep arg: $(cat "$SLEEP_LOG")"

# ---------------------------------------------------------------------------
scenario "(c) 'no checks reported' (rc 1) counts as zero, not an error"
printf '%s\n' none none '[{"name":"t"}]' > "$GH_SEQ"
run 42
[ "$RC" -eq 0 ] && pass_msg "(c) rc 0" || fail_msg "(c) rc=$RC err=$ERR"
[ "$OUT" = "CHECKS=registered count=1 reads=3" ] && pass_msg "(c) CHECKS=registered count=1 reads=3" || fail_msg "(c) stdout: $OUT"

# ---------------------------------------------------------------------------
scenario "(d) never registers: cap 0 => exit 3, CHECKS=none"
: > "$GH_SEQ"
GH_DEFAULT='[]' run 42 --max-secs 0
[ "$RC" -eq 3 ] && pass_msg "(d) --max-secs 0: rc 3" || fail_msg "(d) --max-secs 0: rc=$RC out=$OUT err=$ERR"
case "$OUT" in CHECKS=none*) pass_msg "(d) --max-secs 0: CHECKS=none" ;; *) fail_msg "(d) --max-secs 0: stdout: $OUT" ;; esac
GH_DEFAULT=none PIPELINE_CI_REGISTER_WAIT_SECS=0 run 42
[ "$RC" -eq 3 ] && pass_msg "(d) PIPELINE_CI_REGISTER_WAIT_SECS=0: rc 3" || fail_msg "(d) WAIT_SECS=0: rc=$RC out=$OUT err=$ERR"
case "$OUT" in CHECKS=none*) pass_msg "(d) WAIT_SECS=0: CHECKS=none" ;; *) fail_msg "(d) WAIT_SECS=0: stdout: $OUT" ;; esac
GH_DEFAULT='[]' PIPELINE_CI_REGISTER_WAIT_SECS=500 run 42 --max-secs 0
[ "$RC" -eq 3 ] && pass_msg "(d) --max-secs wins over PIPELINE_CI_REGISTER_WAIT_SECS" || fail_msg "(d) --max-secs precedence: rc=$RC out=$OUT"
GH_DEFAULT='garbage' run 42 --max-secs 0
[ "$RC" -eq 3 ] && pass_msg "(d) non-JSON output counts as zero" || fail_msg "(d) non-JSON: rc=$RC out=$OUT err=$ERR"

# ---------------------------------------------------------------------------
scenario "(e) usage: no PR arg => exit 2; --help => exit 0"
run
[ "$RC" -eq 2 ] && pass_msg "(e) no PR arg: rc 2" || fail_msg "(e) no PR arg: rc=$RC"
printf '%s\n' "$ERR" | grep -q '^Usage: await-pr-checks.sh' && pass_msg "(e) usage on stderr" || fail_msg "(e) no usage: $ERR"
[ -s "$GH_LOG" ] && fail_msg "(e) gh called without a PR" || pass_msg "(e) no gh call"
run 42 --max-secs nope
[ "$RC" -eq 2 ] && pass_msg "(e) non-numeric --max-secs: rc 2" || fail_msg "(e) bad --max-secs: rc=$RC"
run --help
[ "$RC" -eq 0 ] && printf '%s\n' "$OUT" | grep -q '^Usage: await-pr-checks.sh' && pass_msg "(e) --help: usage, rc 0" || fail_msg "(e) --help: rc=$RC out=$OUT"

# ---------------------------------------------------------------------------
scenario "(f) never --watch, never statusCheckRollup (keeps enforce-ci-wait.py un-armed)"
printf '%s\n' '[]' none '[{"name":"t"}]' > "$GH_SEQ"
run 42
grep -q -- '--watch' "$GH_LOG" && fail_msg "(f) a --watch call: $(cat "$GH_LOG")" || pass_msg "(f) no --watch call"
grep -q 'statusCheckRollup' "$GH_LOG" && fail_msg "(f) a statusCheckRollup read" || pass_msg "(f) no statusCheckRollup read"
grep -qE -- '--watch|statusCheckRollup' "$HELPER" && fail_msg "(f) helper source names --watch/statusCheckRollup" || pass_msg "(f) helper source names neither"

echo ""
echo "  PASS: $PASS   FAIL: $FAIL"
[ "$FAIL" -eq 0 ]
