#!/bin/bash
set -uo pipefail

# Regression guard: scripts/run-test-suite.sh must keep the host
# pipeline.config's PIPELINE_* (and any caller-exported PIPELINE_*) out of the
# tests it spawns — CI exports none, so a local run must match. Runner knobs
# (e.g. PIPELINE_TEST_VERBOSE) survive; a caller-set PIPELINE_BASE_BRANCH still wins over
# the config when resolving the --changed-only base.
#
# Cases:
#   1. --changed-only, no --base, nothing exported: base resolves origin/main
#      from the FIXTURE config (RESULT=pass) and the stub sees no config var.
#   2. fixture config base `nosuch`, caller PIPELINE_BASE_BRANCH=main: caller
#      wins (RESULT=pass, no `base origin/nosuch unresolved`); the stub sees
#      neither caller nor config vars, but PIPELINE_TEST_VERBOSE survives.
#   3. default mode with caller PIPELINE_LABELS_EXCLUDED: stub sees UNSET.
#
# The fixture lives under `mktemp -d` in /tmp — NEVER under the repo tree, or
# _resolve-config.sh's tier-3 walk-up reaches the live pipeline.config. Checks
# grep CAPTURED files (never `<pipe> | grep -q`).

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RUNNER="$ROOT/scripts/run-test-suite.sh"

PASS=0
FAIL=0
TESTS=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc()      { TESTS=$((TESTS + 1)); }

[ -f "$RUNNER" ] || { echo "FAIL: scripts/run-test-suite.sh not found under $ROOT" >&2; exit 1; }

WORK="$(mktemp -d /tmp/rts-config-hermetic.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

R="$WORK/repo"
MARKER="$WORK/marker.txt"
gitc() { git -C "$R" -c user.name=t -c user.email=t@t "$@"; }

write_config() {
  cat > "$R/pipeline.config" <<EOF
set -a
PIPELINE_BASE_BRANCH=$1
PIPELINE_REPO=x/y
PIPELINE_LABELS_EXCLUDED="x|y"
PIPELINE_PRICE_FAKE_INPUT=1
set +a
EOF
}

build_fixture() {
  git -c init.defaultBranch=main init -q "$R" || return 1
  git -C "$R" symbolic-ref HEAD refs/heads/main || return 1
  mkdir -p "$R/tests" || return 1
  write_config main
  printf '#!/bin/bash\nexit 0\n' > "$R/tests/test-base.sh"
  gitc add -A || return 1
  gitc commit -qm base || return 1
  git clone -q --bare "$R" "$WORK/origin.git" || return 1
  git -C "$R" remote add origin "$WORK/origin.git" || return 1
  git -C "$R" fetch -q origin || return 1
  git -C "$R" rev-parse --verify -q origin/main >/dev/null || return 1
  # Untracked => touched => selected by --changed-only.
  cat > "$R/tests/test-marker.sh" <<EOF
#!/bin/bash
{
  echo "LE=\${PIPELINE_LABELS_EXCLUDED:-UNSET}"
  echo "PRICE=\${PIPELINE_PRICE_FAKE_INPUT:-UNSET}"
  echo "BASE=\${PIPELINE_BASE_BRANCH:-UNSET}"
  echo "VERBOSE=\${PIPELINE_TEST_VERBOSE:-UNSET}"
} > "$MARKER"
exit 0
EOF
  chmod +x "$R/tests/test-marker.sh"
}

build_fixture || { echo "FAIL: could not build the fixture repo under $WORK" >&2; exit 1; }

WHY=""
has()   { grep -Fqx -- "$1" "$2" 2>/dev/null || WHY="$WHY missing:[$1 in ${2##*/}];"; }
lacks() { if grep -Fq -- "$1" "$2" 2>/dev/null; then WHY="$WHY present:[$1 in ${2##*/}];"; fi; }
verdict() { inc; if [ -z "$WHY" ]; then pass_msg "$1"; else fail_msg "$1 —$WHY"; fi; WHY=""; }

echo "Case 1: --changed-only resolves base from the fixture config without leaking it"
rm -f "$MARKER"
( cd "$R" && env -u PIPELINE_BASE_BRANCH -u PIPELINE_REPO -u PIPELINE_LABELS_EXCLUDED \
    -u PIPELINE_PRICE_FAKE_INPUT -u PIPELINE_PROJECT_ROOT -u PIPELINE_TEST_VERBOSE \
    PIPELINE_TEST_LEAK_GUARD_REPO="" PIPELINE_TEST_PARALLELISM=1 \
    bash "$RUNNER" --changed-only "$R/tests" ) > "$WORK/out1" 2> "$WORK/err1"
has "CHANGED-ONLY: touched=1 selected=1/2 scanners=0 RESULT=pass" "$WORK/out1"
lacks "unresolved" "$WORK/err1"
has "LE=UNSET" "$MARKER"
has "PRICE=UNSET" "$MARKER"
has "BASE=UNSET" "$MARKER"
verdict "config base resolved; no config PIPELINE_* reached the stub"

echo "Case 2: caller PIPELINE_BASE_BRANCH wins over config; PIPELINE_TEST_VERBOSE survives"
write_config nosuch
rm -f "$MARKER"
( cd "$R" && env -u PIPELINE_REPO -u PIPELINE_PRICE_FAKE_INPUT -u PIPELINE_PROJECT_ROOT \
    PIPELINE_BASE_BRANCH=main PIPELINE_LABELS_EXCLUDED=caller PIPELINE_TEST_VERBOSE=1 \
    PIPELINE_TEST_LEAK_GUARD_REPO="" PIPELINE_TEST_PARALLELISM=1 \
    bash "$RUNNER" --changed-only "$R/tests" ) > "$WORK/out2" 2> "$WORK/err2"
lacks "CHANGED-ONLY: base origin/nosuch unresolved" "$WORK/err2"
lacks "unresolved" "$WORK/err2"
if grep -Eq '^CHANGED-ONLY: touched=[0-9]+ selected=[0-9]+/[0-9]+ scanners=[0-9]+ RESULT=pass$' "$WORK/out2"; then :; else
  WHY="$WHY missing:[RESULT=pass summary in out2];"; fi
has "LE=UNSET" "$MARKER"
has "PRICE=UNSET" "$MARKER"
has "BASE=UNSET" "$MARKER"
has "VERBOSE=1" "$MARKER"
verdict "caller base used; caller/config PIPELINE_* scrubbed; PIPELINE_TEST_VERBOSE kept"
write_config main

echo "Case 3: default mode scrubs a caller-exported PIPELINE_*"
rm -f "$MARKER"
( cd "$R" && env -u PIPELINE_BASE_BRANCH -u PIPELINE_REPO -u PIPELINE_PROJECT_ROOT \
    PIPELINE_LABELS_EXCLUDED=caller \
    PIPELINE_TEST_LEAK_GUARD_REPO="" PIPELINE_TEST_PARALLELISM=1 \
    bash "$RUNNER" "$R/tests" ) > "$WORK/out3" 2>&1
has "LE=UNSET" "$MARKER"
verdict "default mode: caller PIPELINE_LABELS_EXCLUDED did not reach the stub"

echo ""
echo "Results: $PASS passed, $FAIL failed, $TESTS total"
[ "$FAIL" -eq 0 ] || exit 1
exit 0
