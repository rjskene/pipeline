#!/bin/bash
set -uo pipefail
#
# tests/test-evaluate-issue-pr-subject.sh — scripts/evaluate-issue-pr-subject.sh,
# the tight subject-test check behind evaluate-issue-pr's PRE-EXISTING list check.
#
# A test is a SUBJECT of a touched path when a non-comment line names the full
# path, the basename, an `<ancestor>/*` glob, or an `<ancestor>/` directory of
# >=2 components. A bare top-level `<dir>/` never matches; `#` comment lines
# are ignored. Prints `SUBJECT=yes MATCH=<path>:<needle>` rc 0 or `SUBJECT=no`
# rc 1; usage rc 2; --help rc 0.
#
# Fixtures are synthetic test files under one mktemp -d.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HELPER="$ROOT/scripts/evaluate-issue-pr-subject.sh"
PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# fixture <name> <line>... — write a synthetic test file, print its path.
fixture() {
  local f="$TMP/$1"; shift
  { echo '#!/bin/bash'; printf '%s\n' "$@"; } > "$f"
  printf '%s' "$f"
}

# expect <label> <want-rc> <want-token> <test-file> <touched>...
expect() {
  local label="$1" want_rc="$2" want_tok="$3"; shift 3
  local out rc
  out="$(bash "$HELPER" "$@" 2>&1)"; rc=$?
  if [ "$rc" = "$want_rc" ] && case "$out" in *"$want_tok"*) true ;; *) false ;; esac; then
    pass_msg "$label (rc=$rc, $out)"
  else
    fail_msg "$label (want rc=$want_rc '$want_tok'; got rc=$rc '$out')"
  fi
}

echo "-- (a) full path --"
F=$(fixture a.sh 'bash "$ROOT/scripts/foo.sh" --x')
expect "(a) full path scripts/foo.sh => yes" 0 "SUBJECT=yes" "$F" scripts/foo.sh

echo "-- (b) basename --"
F=$(fixture b.sh 'run foo.sh twice')
expect "(b) basename foo.sh => yes" 0 "SUBJECT=yes" "$F" scripts/foo.sh

echo "-- (c) glob --"
F=$(fixture c1.sh 'for s in "$ROOT"/scripts/*; do :; done')
expect "(c) scripts/* glob for scripts/foo.sh => yes" 0 "SUBJECT=yes" "$F" scripts/foo.sh
F=$(fixture c2.sh 'for h in hooks/*.py; do :; done')
expect "(c) hooks/*.py glob for hooks/x.py => yes" 0 "SUBJECT=yes" "$F" hooks/x.py

echo "-- (d) bare top-level dir overlap (negative control for (a)) --"
F=$(fixture d.sh 'bash "$ROOT/scripts/other.sh" --x')
expect "(d) only scripts/other.sh for scripts/foo.sh => no" 1 "SUBJECT=no" "$F" scripts/foo.sh

echo "-- (e) basename only in a comment (negative control for (b)) --"
F=$(fixture e.sh '  # run foo.sh twice' 'echo unrelated')
expect "(e) basename in # comment => no" 1 "SUBJECT=no" "$F" scripts/foo.sh

echo "-- (f) nested >=2-component dir --"
F=$(fixture f.sh 'grep -r x "$ROOT/skills/evaluate-issue-pr/"')
expect "(f) skills/evaluate-issue-pr/ for skills/evaluate-issue-pr/SKILL.md => yes" 0 "SUBJECT=yes" "$F" skills/evaluate-issue-pr/SKILL.md

echo "-- (f') top-level dir only (negative control for (f)) --"
F=$(fixture f2.sh 'grep -r x "$ROOT/skills/"')
expect "(f') skills/ for skills/evaluate-issue-pr/SKILL.md => no" 1 "SUBJECT=no" "$F" skills/evaluate-issue-pr/SKILL.md

echo "-- multiple touched paths --"
F=$(fixture m.sh 'bash "$ROOT/scripts/bar.sh"')
expect "second touched path matches => yes" 0 "MATCH=scripts/bar.sh:" "$F" scripts/foo.sh scripts/bar.sh

echo "-- (g) usage --"
out="$(bash "$HELPER" --help 2>&1)"; rc=$?
if [ "$rc" = 0 ] && [ -n "$out" ]; then pass_msg "(g) --help rc 0"; else fail_msg "(g) --help rc=$rc"; fi
bash "$HELPER" >/dev/null 2>&1; rc=$?
if [ "$rc" = 2 ]; then pass_msg "(g) no args rc 2"; else fail_msg "(g) no args rc=$rc (want 2)"; fi
F=$(fixture u.sh 'x')
bash "$HELPER" "$F" >/dev/null 2>&1; rc=$?
if [ "$rc" = 2 ]; then pass_msg "(g) no touched path rc 2"; else fail_msg "(g) no touched path rc=$rc (want 2)"; fi

echo ""
echo "  PASS: $PASS   FAIL: $FAIL"
[ "$FAIL" -eq 0 ] || exit 1
