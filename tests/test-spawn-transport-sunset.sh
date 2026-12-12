#!/usr/bin/env bash
set -uo pipefail

# Guard: the --spawn tmux run-queue / `claude -p` transport stays removed (#1636).
# Section A — the transport scripts and their transport-only tests are gone.
# Section B — the fullsend Step 6b CI-fix re-dispatch is an inline Agent.
# Section C — fullsend / campaign / execute-issue-plan / status carry no --spawn.
#   The kept negations (`No spawn-claude.sh`, `no run-queue`, `no tmux`) in
#   dispatch-routing.md are pinned elsewhere and deliberately NOT banned here.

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

echo "Section C: no --spawn flag in the skills"
SPAWN_HITS=$(grep -rnF -- '--spawn' skills/fullsend/SKILL.md skills/fullsend/references/ \
  skills/campaign/SKILL.md skills/execute-issue-plan/ skills/status/SKILL.md 2>/dev/null || true)
if [ -n "$SPAWN_HITS" ]; then
  fail_msg "--spawn still named in skills:"; printf '%s\n' "$SPAWN_HITS" | sed 's/^/      /'
else
  pass_msg "no --spawn token in fullsend / campaign / execute-issue-plan / status"
fi
ARGV='[issue_numbers...] [--manual-merge] [--campaign] [--debug-first]'
if grep -qF "Argv: \`$ARGV\` —" skills/fullsend/SKILL.md; then
  pass_msg "fullsend Argv line is exactly $ARGV"
else
  fail_msg "fullsend Argv line is not exactly $ARGV"
fi
if grep -qE "^description: .*Usage: /pipeline:fullsend \[issue_numbers\.\.\.\] \[--manual-merge\] \[--campaign\] \[--debug-first\]\$" skills/fullsend/SKILL.md; then
  pass_msg "fullsend frontmatter usage string matches the Argv line"
else
  fail_msg "fullsend frontmatter usage string does not end with $ARGV"
fi
if grep -qF '### Triage on agent-stalled wakes' skills/fullsend/SKILL.md; then
  fail_msg "fullsend still carries ### Triage on agent-stalled wakes"
else
  pass_msg "no ### Triage on agent-stalled wakes"
fi
if grep -rqF 'stall-triage' skills/fullsend/; then
  fail_msg "fullsend still names the stall-triage headless site"
else
  pass_msg "no stall-triage headless site"
fi
for pat in 'spawn-claude' 'run-queue' 'queue-status'; do
  hits=$(grep -rnF "$pat" skills/status/SKILL.md skills/status/references/anti-patterns.md skills/campaign/ skills/execute-issue-plan/ skills/fullsend/SKILL.md \
    skills/fullsend/references/auto-merge-gate.md skills/fullsend/references/pr-eval-preflight.md \
    skills/fullsend/references/post-dispatch-verification.md 2>/dev/null || true)
  if [ -n "$hits" ]; then
    fail_msg "$pat still referenced:"; printf '%s\n' "$hits" | sed 's/^/      /'
  else
    pass_msg "no $pat reference outside the kept dispatch-routing negations"
  fi
done

echo "FAIL=$FAIL PASS=$PASS"
[ "$FAIL" -eq 0 ] || exit 1
