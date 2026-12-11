#!/bin/bash
# test-lite-plugin-fresh — the committed plugins/lite/ tree is fresh against its
# canonical sources (#1628): `build-lite-plugin.sh --check` on the live repo
# exits 0. CI also runs the same check in the always-on `guard` job, because the
# `tests` job short-circuits on docs-only diffs (how the contract doc drifts).
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CI_YML="$REPO_ROOT/.github/workflows/ci.yml"
PASS=0; FAIL=0
assert() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1"; FAIL=$((FAIL+1)); fi; }

OUT=$(bash "$REPO_ROOT/scripts/build-lite-plugin.sh" --check 2>&1; echo "rc=$?") || true
printf '%s\n' "$OUT" | grep -E '^(STALE|MISSING-SOURCE):' || true
assert "build-lite-plugin.sh --check exits 0 on the live repo" \
  "printf '%s' \"\$OUT\" | grep -qx 'rc=0'"

guard_block="$(awk '/^  guard:/{f=1} f&&/^  [a-zA-Z_]+:/&&!/^  guard:/{exit} f{print}' "$CI_YML")"
assert "ci.yml guard job runs build-lite-plugin.sh --check" \
  "printf '%s\n' \"\$guard_block\" | grep -qF 'bash scripts/build-lite-plugin.sh --check'"

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
