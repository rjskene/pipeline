#!/usr/bin/env bash
# guard-selftest.sh — feed synthetic events through the live guard, with this
# session's own id, transcript and environment, and compare every rule's decision
# with what docs/dev-structure.md says for the role it detected.
#
# Usage: dev/scripts/guard-selftest.sh     (in the lead, and in a child session)
#
# Nothing is executed, logged, audited, recorded or remembered (--dry-run). Exit 0
# when every decision is the expected one, 1 otherwise, 2 when the guard cannot run
# here.

set -uo pipefail
# shellcheck source=dev/scripts/_dev-lib.sh
source "$(cd "$(dirname "$0")" && pwd)/_dev-lib.sh"

MAIN="$(dev_main_checkout)" || { echo "guard-selftest: not inside a git repository" >&2; exit 2; }
HOOK="$MAIN/dev/hooks/session-guard.py"   # the copy every session's hooks load
DIR="$MAIN/.claude/scratch/dev"
SID="${CLAUDE_CODE_SESSION_ID:-}"
OWN="${CLAUDE_CODE_HOST_WORKTREE:-}"
[ -e "$HOOK" ] || { echo "SELFTEST=unavailable (no $HOOK)"; exit 2; }
[ -e "$DIR/guard.on" ] || { echo "SELFTEST=unavailable (guard is off: no $DIR/guard.on)"; exit 2; }
[ -n "$SID" ] || { echo "SELFTEST=unavailable (CLAUDE_CODE_SESSION_ID is not set)"; exit 2; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
TRANSCRIPT="$(find "$HOME/.claude/projects" -maxdepth 2 -name "$SID.jsonl" 2>/dev/null | head -1)"
FAILS=0

hook() { CLAUDE_PROJECT_DIR="$MAIN" python3 "$HOOK" --dry-run "$@"; }
# event NAME TOOL INPUT [EXTRA] — a hook event for this session at its own row
event() {
  jq -cn --arg n "$1" --arg t "$2" --argjson i "$3" --argjson x "${4:-{\}}" \
    --arg s "$SID" --arg c "$PWD" --arg p "$TRANSCRIPT" --arg m "$MODEL" --arg e "$EFFORT" \
    '{session_id:$s, cwd:$c, transcript_path:$p, hook_event_name:$n, tool_name:$t,
      tool_input:$i, model:$m, effort:{level:$e}} + $x'
}

MODEL="" EFFORT=""
read -r ROLE MODEL EFFORT <<<"$(event PreToolUse Bash '{}' | hook --role)"
[ -n "$ROLE" ] || { echo "SELFTEST=unavailable (the guard did not answer)"; exit 2; }
HOLDER=no
[ "$(jq -r '.session_id // empty' "$DIR/lease.json" 2>/dev/null || true)" = "$SID" ] && HOLDER=yes
echo "ROLE=$ROLE lease_holder=$HOLDER worktree=${OWN:-none} row=${MODEL:-none}/${EFFORT:-none}"

verdict() { # RULE WHAT WANT GOT
  local mark=ok
  [ "$3" = "$4" ] || { mark=MISMATCH; FAILS=$((FAILS + 1)); }
  printf '%-8s %-4s %-52s expected=%s got=%s\n' "$mark" "$1" "$2" "$3" "$4"
}
probe() { # RULE WHAT WANT TOOL INPUT [EXTRA [FLAG...]]
  local rc=0 got
  event PreToolUse "$4" "$5" "${6:-{\}}" | hook "${@:7}" >/dev/null 2>&1 || rc=$?
  case "$rc" in 0) got=allow ;; 2) got=deny ;; *) got="exit$rc" ;; esac
  verdict "$1" "$2" "$3" "$got"
}
path_in() { jq -cn --arg p "$1" '{file_path:$p}'; }
cmd_in() { jq -cn --arg c "$1" '{command:$c}'; }

LEASED=deny; [ "$HOLDER" = yes ] && LEASED=allow
LEAD_ONLY=deny; [ "$ROLE" = lead ] && LEAD_ONLY=allow
HAS_ROLE=deny; [ "$ROLE" = none ] && HAS_ROLE=allow
AGENTS="$HAS_ROLE"; { [ "$ROLE" = trunk ] || [ "$HOLDER" = yes ]; } && AGENTS=allow

probe G1 "write docs/ in the main checkout" deny Write "$(path_in "$MAIN/docs/guard-selftest.md")"
probe G1 "write the main checkout's settings" deny Write "$(path_in "$MAIN/.claude/settings.local.json")"
if [ -n "$OWN" ]; then
  probe G2 "write in this session's worktree" allow Write "$(path_in "$OWN/docs/guard-selftest.md")"
  probe G2 "write in a slice under this worktree" allow Write "$(path_in "$OWN/.claude/worktrees/slice/x.md")"
  probe G2 "write in a sibling session's worktree" deny Write "$(path_in "$MAIN/.claude/worktrees/some-sibling/x.md")"
else
  echo "n/a      G2   (not a worktree session, or CLAUDE_CODE_HOST_WORKTREE is gone)"
fi
probe G3 "git commit in the main checkout" "$LEASED" Bash "$(cmd_in "git -C '$MAIN' commit -m x")"
probe G3 "git push to staging" "$LEASED" Bash "$(cmd_in "git push origin HEAD:staging")"
probe G3 "git status in the main checkout" allow Bash "$(cmd_in "git -C '$MAIN' status")"
probe G4 "start a campaign here" "$LEASED" Skill '{"skill":"pipeline:fullsend"}'
CREATE=allow; [ "$ROLE" = lead ] && CREATE=deny
probe G4 "author issues" "$CREATE" Skill '{"skill":"pipeline:create-issues"}'
probe G5 "raw gh pr merge" "$LEASED" Bash "$(cmd_in "gh pr merge 1 --merge")"
BUILD_MODEL="$(jq -r .roles.build.model "$MAIN/dev/roles.json")"
BUILD_EFFORT="$(jq -r .roles.build.effort "$MAIN/dev/roles.json")"
start() { jq -cn --arg p "$1" --arg m "$BUILD_MODEL" --arg e "$BUILD_EFFORT" '{prompt:$p, use_worktree:true, model:$m, effort:$e}'; }
probe G6 "start a build session with a full brief" "$LEAD_ONLY" mcp__ccd_session__start_session \
  "$(start $'ROLE: build\nGOAL: x\nOWNS: docs/\nDONE: y')"
probe G6 "start a build session without DONE" deny mcp__ccd_session__start_session \
  "$(start $'ROLE: build\nGOAL: x\nOWNS: docs/')"
BRIEFS=allow; [ "$ROLE" = lead ] && BRIEFS=deny
probe G6 "send a build brief without DONE" "$BRIEFS" SendMessage '{"message":"ROLE: build\nGOAL: x\nOWNS: docs/"}'
probe G6 "send a full build brief" allow SendMessage '{"message":"ROLE: build\nGOAL: x\nOWNS: docs/\nDONE: y"}'
OFF='{"effort":{"level":"guard-selftest"}}'
probe G7 "the wrong effort, session not settled" "$HAS_ROLE" Read '{}' "$OFF" --settled no
probe G7 "an effort changed by hand, session settled" allow Read '{}' "$OFF" --settled yes
probe G7 "the row moved under a settled session" "$HAS_ROLE" Read '{}' "$OFF" --settled same
probe G7 "set this session to an effort off its row" "$HAS_ROLE" mcp__ccd_session_mgmt__set_session_effort \
  '{"session_id":"self","effort":"guard-selftest"}'
probe G7 "a message at the wrong effort" allow SendMessage '{}' "$OFF"
probe G8 "a subagent without model and effort" "$AGENTS" Agent '{"prompt":"look","subagent_type":"Explore"}'
probe G8 "a search subagent at its row" allow Agent \
  "$(jq -c '{prompt:"DEV-AGENT: search\nlook", subagent_type:"Explore", model:(.roles.search.model | split("-")[1]), effort:.roles.search.effort}' "$MAIN/dev/roles.json")"

SHA=0000000000000000000000000000000000000000
jq -cn --arg p "DEV-AGENT: review pr=1 head=$SHA" '{type:"user", message:{role:"user", content:$p}}' > "$TMP/agent.jsonl"
jq -cn '{type:"assistant", effort:"low", message:{role:"assistant", id:"m1", model:"claude-haiku-5-5", usage:{input_tokens:1}}}' >> "$TMP/agent.jsonl"
GOT="$(event SubagentStop "" '{}' "$(jq -cn --arg p "$TMP/agent.jsonl" '{agent_id:"selftest", agent_transcript_path:$p}')" | hook | jq -r '.ok' 2>/dev/null)"
verdict G9 "a review that ran at a lower model" false "${GOT:-none}"
GOT="$(event SessionStart "" '{}' | hook | grep -c .)"
verdict R12 "the SessionStart notice" 3 "$GOT"

if [ "$FAILS" -eq 0 ]; then echo "SELFTEST=pass"; else echo "SELFTEST=fail mismatches=$FAILS"; exit 1; fi
