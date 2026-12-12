#!/usr/bin/env bash
set -uo pipefail

# Guard: the --spawn tmux run-queue / `claude -p` transport stays removed (#1636).
# Section A — the transport scripts and their transport-only tests are gone.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT" || exit 1

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

echo "Section A: transport scripts + transport-only tests deleted"
for s in spawn-claude run-queue queue-status; do
  if [ -e "scripts/$s.sh" ]; then
    fail_msg "scripts/$s.sh still present"
  else
    pass_msg "scripts/$s.sh absent"
  fi
  left=$(find tests -maxdepth 1 -name "test-$s*.sh" | sort)
  if [ -n "$left" ]; then
    fail_msg "transport-only tests remain: $(echo "$left" | tr '\n' ' ')"
  else
    pass_msg "no tests/test-$s*.sh remain"
  fi
done

echo "FAIL=$FAIL PASS=$PASS"
[ "$FAIL" -eq 0 ] || exit 1
