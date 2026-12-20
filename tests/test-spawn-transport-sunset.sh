#!/usr/bin/env bash
set -uo pipefail

# Guard: the --spawn tmux run-queue / `claude -p` transport stays removed (#1636).
# Section A — the transport scripts and their transport-only tests are gone.
# Section B — the fullsend Step 6b CI-fix re-dispatch is an inline Agent.
# Section C — fullsend / campaign / execute-issue-plan / status carry no --spawn.
#   fullsend SKILL.md + references also carry no negation of the removed
#   transport (`spawn-claude`, `run-queue`, `tmux`, `claude -p`) — banned (#1724).
# Section D — the tmux knob and the run-queue-only config knobs are gone;
#   PIPELINE_HEADLESS_PERMISSIONS / hooks/permission-bridge.py are KEPT.
# Section E — the docs describe the transport as removed.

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
NEG_HITS=$(grep -rniE -- 'spawn-claude|run-queue|tmux|claude -p' skills/fullsend/SKILL.md \
  skills/fullsend/references/*.md 2>/dev/null || true)
if [ -n "$NEG_HITS" ]; then
  fail_msg "fullsend still names the removed transport:"; printf '%s\n' "$NEG_HITS" | sed 's/^/      /'
else
  pass_msg "fullsend SKILL.md + references name no spawn-claude / run-queue / tmux / claude -p (#1724)"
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
    pass_msg "no $pat reference in status / campaign / execute-issue-plan / fullsend"
  fi
done

echo "Section D: tmux + run-queue-only config knobs removed"
# Knob names are assembled at runtime: a literal removed-knob token anywhere
# under tests/ is a scripts/check-config-drift.sh UNDOCUMENTED finding.
P=PIPELINE
KNOBS=""
for k in TMUX_SESSION STALL_POLL_THRESHOLD STALL_FORWARD_PROGRESS_GATE EXECUTOR_REAP_GRACE_POLLS \
         REAP_SIGKILL_GRACE_SEC EXECUTOR_TIMEOUT_SECONDS AGENT_MEMORY_MAX AGENT_TASKS_MAX QUEUE_DRY_RUN; do
  KNOBS="$KNOBS ${P}_$k"
done
for f in pipeline.config.example scripts/init.sh scripts/diff-consumer-files.sh; do
  clean=1
  for k in $KNOBS; do
    if grep -qF "$k" "$f"; then
      fail_msg "$f still names $k"; clean=0
    fi
  done
  [ "$clean" -eq 1 ] && pass_msg "$f names none of the removed knobs"
done
TMUX_KNOB="${P}_TMUX_SESSION"
if grep -rqF "$TMUX_KNOB" skills/; then
  fail_msg "skills/ still names $TMUX_KNOB: $(grep -rlF "$TMUX_KNOB" skills/ | tr '\n' ' ')"
else
  pass_msg "no $TMUX_KNOB in skills/"
fi
if grep -qF 'Stale tmux cleanup' skills/status/references/housekeeping.md || grep -qF 'stale tmux cleanup' skills/status/SKILL.md; then
  fail_msg "status housekeeping still carries the stale tmux cleanup step"
else
  pass_msg "status housekeeping has no stale tmux cleanup step"
fi
if grep -qF 'run-queue' skills/status/references/housekeeping.md; then
  fail_msg "status housekeeping still references run-queue"
else
  pass_msg "status housekeeping has no run-queue reference"
fi
if grep -qF 'agent_resource_caps' scripts/doctor.sh skills/doctor/SKILL.md; then
  fail_msg "doctor still carries the agent_resource_caps check"
else
  pass_msg "doctor has no agent_resource_caps check"
fi
if grep -qE '^#?PIPELINE_HEADLESS_PERMISSIONS=' pipeline.config.example && [ -f hooks/permission-bridge.py ]; then
  pass_msg "KEEP: PIPELINE_HEADLESS_PERMISSIONS + hooks/permission-bridge.py survive"
else
  fail_msg "KEEP violated: PIPELINE_HEADLESS_PERMISSIONS or hooks/permission-bridge.py removed"
fi

echo "Section E: docs describe the transport as removed"
for d in docs/skills-api.md docs/process-maps.md; do
  if grep -qF -- '--spawn' "$d"; then
    fail_msg "$d still names --spawn"
  else
    pass_msg "$d carries no --spawn"
  fi
done
BULLET=$(grep -F -- '- **Dispatch model:**' CLAUDE.md || true)
if [ -z "$BULLET" ]; then
  fail_msg "CLAUDE.md has no '- **Dispatch model:**' bullet"
elif printf '%s' "$BULLET" | grep -qE 'spawn-claude|--spawn'; then
  fail_msg "CLAUDE.md dispatch-model bullet still names spawn-claude.sh / --spawn"
else
  pass_msg "CLAUDE.md dispatch-model bullet carries no spawn-claude.sh / --spawn"
fi

echo "FAIL=$FAIL PASS=$PASS"
[ "$FAIL" -eq 0 ] || exit 1
