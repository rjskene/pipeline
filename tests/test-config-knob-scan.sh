#!/usr/bin/env bash
# test-config-knob-scan.sh — unit test for scripts/_config-knob-scan.sh, the
# sourceable PIPELINE_* knob-scan helper shared by scripts/check-config-drift.sh
# and the doctor stale-knob check / `--fix config` prune arm.
#
# ckscan_stale_keys <host> <example> <plugin_root> prints `<lineno> <KEY>` for
# every UNCOMMENTED host key that is neither declared in the example (commented
# or not) nor read under <root>/{scripts,hooks,skills,agents,plugins}. A scanned
# reference token ending in `_` is a concat-prefix reader. The drift-lint
# allowlist (tests/config-drift-allowlist.txt) is NOT a reader signal and is
# never consulted.
#
# Fixture key names are assembled at runtime (P=PIPELINE): a literal token under
# tests/ would be a scripts/check-config-drift.sh UNDOCUMENTED finding.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$REPO_ROOT/scripts/_config-knob-scan.sh"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

if [ ! -f "$HELPER" ]; then
  echo "  FAIL: helper not found: $HELPER"
  echo "  test-config-knob-scan: PASS=0 FAIL=1"
  exit 1
fi
# shellcheck disable=SC1090
source "$HELPER"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

P=PIPELINE
ROOT="$WORK/plugin"
mkdir -p "$ROOT/scripts" "$ROOT/tests"

# Reader tree: one literal reader + one concat-prefix (`_`-ending) reader.
cat > "$ROOT/scripts/reader.sh" <<RDR
echo "\${${P}_READ_ME:-x}"
name="${P}_DYN_\${suffix}"
RDR

# Drift-lint allowlist with a prefix and an exact entry — must be ignored.
cat > "$ROOT/tests/config-drift-allowlist.txt" <<AL
# fixture allowlist
${P}_ALLOWPFX_
${P}_ALLOWEXACT
AL

cat > "$WORK/example" <<EX
${P}_REPO="owner/repo"
# ${P}_DOC_ONLY=1
EX

cat > "$WORK/host" <<HOST
set -a
${P}_REPO="me/repo"
${P}_ZETA="old"
# ${P}_COMMENTED_STALE=1
${P}_DOC_ONLY=2
${P}_READ_ME=y
${P}_DYN_FOO=z
${P}_ALLOWPFX_FOO=q
${P}_ALLOWEXACT=r
set +a
HOST

OUT="$(ckscan_stale_keys "$WORK/host" "$WORK/example" "$ROOT")"

expect_hit() {
  local line="$1" key="$2" why="$3"
  if printf '%s\n' "$OUT" | grep -qx "$line $key"; then
    pass_msg "$why: '$line $key' printed"
  else
    fail_msg "$why: expected '$line $key' in output; got: $(printf '%s' "$OUT" | tr '\n' '|')"
  fi
}
expect_miss() {
  local key="$1" why="$2"
  if printf '%s\n' "$OUT" | grep -qE " $key\$"; then
    fail_msg "$why: $key was printed but must not be"
  else
    pass_msg "$why: $key not printed"
  fi
}

echo "ckscan_stale_keys"
expect_hit 3 "${P}_ZETA" "undeclared, unread key"
expect_miss "${P}_DOC_ONLY" "declared commented-only in the example"
expect_miss "${P}_REPO" "declared live in the example"
expect_miss "${P}_READ_ME" "literal reader under scripts/"
expect_miss "${P}_DYN_FOO" "covered by a scanned _-ending reader token"
expect_hit 8 "${P}_ALLOWPFX_FOO" "allowlist PREFIX entry is not a reader"
expect_hit 9 "${P}_ALLOWEXACT" "allowlist EXACT entry is not a reader"
expect_miss "${P}_COMMENTED_STALE" "commented host line"
n="$(printf '%s\n' "$OUT" | sed '/^$/d' | wc -l | tr -d ' ')"
[ "$n" -eq 3 ] && pass_msg "exactly 3 stale hits" || fail_msg "expected 3 stale hits, got $n"

echo "ckscan_stale_keys — missing host / example is a silent no-op"
OUT2="$(ckscan_stale_keys "$WORK/nope" "$WORK/example" "$ROOT"; echo "rc=$?")"
[ "$OUT2" = "rc=0" ] && pass_msg "missing host -> no output, rc 0" || fail_msg "missing host -> got '$OUT2'"

echo "ckscan_declared / ckscan_referenced"
DECL="$(ckscan_declared "$WORK/example")"
if [ "$DECL" = "$(printf '%s\n%s' "${P}_DOC_ONLY" "${P}_REPO")" ]; then
  pass_msg "ckscan_declared lists live + commented example keys, sorted"
else
  fail_msg "ckscan_declared got: $(printf '%s' "$DECL" | tr '\n' '|')"
fi
mkdir -p "$ROOT/scripts/retros"
printf 'echo "$%s_IN_RETRO"\n' "$P" > "$ROOT/scripts/retros/r.sh"
REF="$(ckscan_referenced --exclude-dir=retros "$ROOT/scripts")"
if printf '%s\n' "$REF" | grep -qx "${P}_READ_ME" \
   && printf '%s\n' "$REF" | grep -qx "${P}_DYN_" \
   && ! printf '%s\n' "$REF" | grep -qx "${P}_IN_RETRO"; then
  pass_msg "ckscan_referenced scans tokens and honors grep excludes"
else
  fail_msg "ckscan_referenced got: $(printf '%s' "$REF" | tr '\n' '|')"
fi

echo "check-config-drift.sh (helper consumer) still clean on the live tree"
DRIFT_OUT="$(bash "$REPO_ROOT/scripts/check-config-drift.sh" 2>&1)"; DRIFT_RC=$?
if [ "$DRIFT_RC" -eq 0 ] && [ "$DRIFT_OUT" = "check-config-drift: ok" ]; then
  pass_msg "check-config-drift.sh live tree -> ok"
else
  fail_msg "check-config-drift.sh rc=$DRIFT_RC out=$DRIFT_OUT"
fi
if grep -qF '_config-knob-scan.sh' "$REPO_ROOT/scripts/check-config-drift.sh"; then
  pass_msg "check-config-drift.sh sources the shared helper"
else
  fail_msg "check-config-drift.sh does not source _config-knob-scan.sh"
fi

echo ""
echo "================================"
echo "  test-config-knob-scan: PASS=$PASS FAIL=$FAIL"
echo "================================"
[ "$FAIL" -eq 0 ] || exit 1
