#!/usr/bin/env bash
set -uo pipefail

# Guard: the --spawn tmux run-queue / `claude -p` transport stays removed (#1636).
# Section A — the transport scripts and their transport-only tests are gone.
# Section B — the fullsend Step 6b CI-fix re-dispatch is an inline Agent.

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

echo "Section B: CI-fix re-dispatch is an inline Agent"
FULLSEND="skills/fullsend/SKILL.md"
CIFIX="skills/execute-issue-plan/references/ci-fix-mode.md"
ROW=$(grep -E '^[[:space:]]*\| `red-retry` \|' "$FULLSEND" || true)
if [ -z "$ROW" ]; then
  fail_msg "$FULLSEND has no Step 6b red-retry row"
else
  case "$ROW" in *'Agent('*) pass_msg "red-retry row dispatches an Agent(" ;; *) fail_msg "red-retry row carries no Agent( dispatch" ;; esac
  case "$ROW" in *'PIPELINE_CI_FIX_CONTEXT='*) pass_msg "red-retry row carries the PIPELINE_CI_FIX_CONTEXT= prompt token" ;; *) fail_msg "red-retry row lacks PIPELINE_CI_FIX_CONTEXT=" ;; esac
  case "$ROW" in *'run-queue.sh'*) fail_msg "red-retry row still fires run-queue.sh" ;; *) pass_msg "red-retry row no longer fires run-queue.sh" ;; esac
fi
if grep -qF 'PIPELINE_CI_FIX_CONTEXT=' "$CIFIX"; then
  pass_msg "$CIFIX names the PIPELINE_CI_FIX_CONTEXT= prompt token"
else
  fail_msg "$CIFIX does not name the PIPELINE_CI_FIX_CONTEXT= prompt token"
fi

echo "FAIL=$FAIL PASS=$PASS"
[ "$FAIL" -eq 0 ] || exit 1
