#!/bin/bash
set -uo pipefail

# Guard for issue #1763 — scripts/run-test-suite.sh stops cleanly.
#
# Each spawned test runs under a nested `timeout 300`, which owns its process
# group, so a caller's `timeout N bash scripts/run-test-suite.sh` used to kill
# only the runner: the tests lived on as orphans. Contracts pinned here:
#   B1  an outer `timeout 3` returns 124 promptly and leaves no test process.
#   B2  the runner's own budget (PIPELINE_TEST_BUDGET_SECS) does the same, says
#       `STOPPED after`, and prints no `CHUNK=` summary (no verdict).
#   B3  a test that ignores TERM is killed too (KILL escalation).
#   B4  negative control: a run inside its budget is unaffected.
#   B5  the budget defaults to 570s for --chunk / --changed-only, off otherwise.
#
# Runner output goes to a FILE, never `$(...)`: a command substitution returns
# only once every orphan has released the pipe, which hides the defect. The stub
# PIDs are checked as soon as the runner returns. `env -u` where the knob must be
# unset: under a budgeted suite run this file inherits PIPELINE_TEST_BUDGET_SECS=0.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RUNNER="$ROOT/scripts/run-test-suite.sh"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

WORK="$(mktemp -d)"
OUT="$WORK/out"
export PIPELINE_TEST_LEAK_GUARD_REPO=""
export PIDS="$WORK/pids"          # stub + nested-child PIDs, one per line

alive() { # <pid> — a zombie waiting for its reaper counts as dead
  local st; st="$(ps -o stat= -p "$1" 2>/dev/null)"
  case "$st" in ""|Z*) return 1 ;; *) return 0 ;; esac
}
kill_stubs() {
  local p
  [ -f "$PIDS" ] || return 0
  while IFS= read -r p; do alive "$p" && kill -KILL "$p" 2>/dev/null; done < "$PIDS"
  return 0
}
trap 'kill_stubs; rm -rf "$WORK"' EXIT

mkdir -p "$WORK/slow" "$WORK/stubborn" "$WORK/fast" "$WORK/bin"

cat > "$WORK/slow/test-slow.sh" <<'STUB'
#!/bin/bash
echo $$ >> "$PIDS"
timeout 60 bash -c 'echo $$ >> "$PIDS"; exec sleep 40'
STUB
# Ignores TERM and keeps spawning children, so only a KILL of the whole tree ends it.
cat > "$WORK/stubborn/test-stubborn.sh" <<'STUB'
#!/bin/bash
trap '' TERM
echo $$ >> "$PIDS"
for _ in $(seq 40); do timeout 60 sleep 1; done
STUB
printf '#!/bin/bash\nexit 0\n' > "$WORK/fast/test-one.sh"
cp "$WORK/fast/test-one.sh" "$WORK/fast/test-two.sh"

# run <cmd...> — sets RC, ELAPSED and LIVE (stub PIDs alive at return).
run() {
  local p t0=$SECONDS
  : > "$PIDS"
  "$@" > "$OUT" 2>&1
  RC=$?
  LIVE=""
  while IFS= read -r p; do alive "$p" && LIVE="$LIVE $p"; done < "$PIDS"
  ELAPSED=$((SECONDS - t0))
  STARTED="$(wc -l < "$PIDS" | tr -d '[:space:]')"
  kill_stubs
}
stopped_clean() { # <label>
  if [ "$RC" -eq 124 ] && [ "$ELAPSED" -lt 15 ] && [ "$STARTED" -ge 1 ] && [ -z "$LIVE" ]; then
    pass_msg "$1: rc 124 in ${ELAPSED}s, no test process left"
  else
    fail_msg "$1: rc=$RC (want 124) elapsed=${ELAPSED}s (want <15) started=$STARTED live=[${LIVE# }]"
  fi
}

run env -u PIPELINE_TEST_BUDGET_SECS timeout 3 bash "$RUNNER" "$WORK/slow"
stopped_clean "B1 outer timeout"

run env PIPELINE_TEST_BUDGET_SECS=3 bash "$RUNNER" --chunk 1/1 "$WORK/slow"
stopped_clean "B2 own budget"
if grep -qF 'STOPPED after' "$OUT" && ! grep -q '^CHUNK=' "$OUT"; then
  pass_msg "B2 a budget stop says 'STOPPED after' and prints no CHUNK= verdict"
else
  fail_msg "B2 stop message/summary wrong: $(tr '\n' ' ' < "$OUT")"
fi

run env PIPELINE_TEST_BUDGET_SECS=3 bash "$RUNNER" --chunk 1/1 "$WORK/stubborn"
stopped_clean "B3 TERM-ignoring test"

run env PIPELINE_TEST_BUDGET_SECS=60 bash "$RUNNER" --chunk 1/1 "$WORK/fast"
if [ "$RC" -eq 0 ] && grep -qxF 'CHUNK=1/1 FILES=2 RESULT=pass' "$OUT" && ! grep -qF 'STOPPED' "$OUT"; then
  pass_msg "B4 a run inside its budget passes with its summary"
else
  fail_msg "B4 rc=$RC: $(tr '\n' ' ' < "$OUT")"
fi

REAL_TIMEOUT="$(command -v timeout)"
export TIMEOUT_LOG="$WORK/timeout.log"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "$TIMEOUT_LOG"\nexec "%s" "$@"\n' "$REAL_TIMEOUT" > "$WORK/bin/timeout"
chmod +x "$WORK/bin/timeout"
: > "$TIMEOUT_LOG"
run env -u PIPELINE_TEST_BUDGET_SECS PATH="$WORK/bin:$PATH" bash "$RUNNER" --chunk 1/1 "$WORK/fast"
if [ "$RC" -eq 0 ] && grep -qF -- '--foreground -k 15 570 ' "$TIMEOUT_LOG"; then
  pass_msg "B5 --chunk defaults to a 570s budget"
else
  fail_msg "B5 --chunk rc=$RC, no 570s budget call: $(tr '\n' ' ' < "$TIMEOUT_LOG")"
fi
: > "$TIMEOUT_LOG"
run env -u PIPELINE_TEST_BUDGET_SECS PATH="$WORK/bin:$PATH" bash "$RUNNER" "$WORK/fast"
if [ "$RC" -eq 0 ] && [ -s "$TIMEOUT_LOG" ] && ! grep -qF -- '--foreground' "$TIMEOUT_LOG"; then
  pass_msg "B5 default mode is unbudgeted"
else
  fail_msg "B5 default mode rc=$RC: $(tr '\n' ' ' < "$TIMEOUT_LOG")"
fi

echo ""
echo "  PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ] || exit 1
