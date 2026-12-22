#!/bin/bash
# Tests for dev/hooks/session-guard.py (docs/dev-structure.md, rules G1-G9 and the
# SessionStart notice). Every fixture runs the real hook on a synthetic event in a
# throwaway repository. Also fails when the guard's registration, the --admin deny
# rule or the hook file is removed (rule R11).
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="$REPO_ROOT/dev/hooks/session-guard.py"
SETTINGS="$REPO_ROOT/.claude/settings.json"
unset CLAUDE_CODE_HOST_WORKTREE CLAUDE_CODE_SESSION_ID CLAUDE_CODE_HOST_SESSION_ID CLAUDE_EFFORT CLAUDE_PROJECT_DIR

PASS=0; FAIL=0
check() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1 (rc=${RC:-} out=${OUT:-})"; FAIL=$((FAIL+1)); fi; }

# --- registration (R11) -------------------------------------------------------
registered() { jq -e --arg e "$1" '[.hooks[$e][]? | select(.matcher == "*") | .hooks[].command] | any(endswith("/dev/hooks/session-guard.py"))' "$2" >/dev/null; }
check "the hook file exists" '[ -f "$HOOK" ]'
for ev in PreToolUse SubagentStop SessionStart; do
  check "registered on $ev for every tool" 'registered "$ev" "$SETTINGS"'
done
check "gh pr merge --admin is a deny rule" 'jq -e ".permissions.deny | index(\"Bash(gh pr merge *--admin*)\")" "$SETTINGS" >/dev/null'

T="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$T"' EXIT
jq 'del(.hooks.PreToolUse[] | select(.hooks[].command | endswith("session-guard.py")))' "$SETTINGS" > "$T/stripped.json"
check "the registration check notices a removal" '! registered PreToolUse "$T/stripped.json"'

# --- fixture ------------------------------------------------------------------
# The repository sits outside the temp folder the guard lets sessions write to.
export TMPDIR="$T/tmp"; mkdir -p "$TMPDIR"
MAIN="$T/main"; OWN="$MAIN/.claude/worktrees/own"; SIB="$MAIN/.claude/worktrees/sibling"
STATE="$MAIN/.claude/scratch/dev"; LOG="$MAIN/.claude/logs/hook-denials.jsonl"
git init -q -b staging "$MAIN"
printf '/.claude/scratch/\n/.claude/logs/\n/.claude/worktrees/\n/pipeline.config\n/.claude/settings.local.json\n' > "$MAIN/.gitignore"
git -C "$MAIN" add .gitignore
git -C "$MAIN" -c user.email=t@e.com -c user.name=T commit -q -m init
git -C "$MAIN" remote add origin https://example.com/this.git
git -C "$MAIN" worktree add -q -b own "$OWN"; git -C "$MAIN" worktree add -q -b sibling "$SIB"
git -C "$OWN" worktree add -q -b slice "$OWN/.claude/worktrees/slice"
git init -q -b main "$T/elsewhere"; git -C "$T/elsewhere" remote add origin https://example.com/other.git
mkdir -p "$STATE"

transcript() { # NAME TEXT
  { echo '{"type":"queue-operation"}'
    jq -cn '{type:"user", isMeta:true, message:{role:"user", content:"ROLE: lab"}}'
    jq -cn --arg t "$2" '{type:"user", message:{role:"user", content:$t}}'; } > "$T/$1.jsonl"
}
transcript lead "hello"
transcript none "please look at this"
transcript build $'Background: x\n\nTask:\nROLE: build\nGOAL: x\nDONE: y'
transcript plan $'ROLE: plan\nGOAL: x'
transcript trunk $'ROLE: trunk\nGOAL: x'
transcript pinned $'ROLE: build\nMODEL: claude-fable-5-2\nEFFORT: high'
echo '{"session_id":"lead"}' > "$STATE/lead.json"
hold() { jq -n --arg s "$1" --arg r "${2:-campaign}" '{session_id:$s, role:$r}' > "$STATE/lease.json"; }

# fire SESSION TOOL INPUT [EXTRA] — session ids are the transcript names; the
# event carries that role's row unless EXTRA says otherwise. HW= sets the
# worktree variable, CWD= the shell's folder.
fire() {
  local model=claude-opus-5-6 effort=high
  case "$1" in lead) model=claude-sonnet-5-6 effort=medium ;; trunk) effort=medium ;; plan|pinned) model=claude-fable-5-2 ;; esac
  OUT="$(jq -cn --arg s "$1" --arg t "$2" --argjson i "$3" --argjson x "${4:-{\}}" --arg p "$T/$1.jsonl" \
      --arg c "${CWD:-$MAIN}" --arg m "$model" --arg e "$effort" \
      '{session_id:$s, transcript_path:$p, cwd:$c, hook_event_name:"PreToolUse", tool_name:$t, tool_input:$i, model:$m, effort:{level:$e}} + $x' \
    | env ${HW:+CLAUDE_CODE_HOST_WORKTREE="$HW"} CLAUDE_PROJECT_DIR="$MAIN" PIPELINE_LOGS_ENABLED=true python3 "$HOOK" 2>&1)"
  RC=$?
}
denied() { check "$1" "[ \$RC -eq 2 ] && [[ \"\$OUT\" == 'BLOCKED ($2): '* ]] && [ \"\$(wc -l <<<\"\$OUT\")\" = 1 ]"; }
allowed() { check "$1" '[ $RC -eq 0 ] && [ -z "$OUT" ]'; }
write() { fire "$1" "${3:-Write}" "$(jq -cn --arg p "$2" '{file_path:$p}')"; }
bash_() { fire "$1" Bash "$(jq -cn --arg c "$2" '{command:$c}')"; }

BRIEF=$'ROLE: build\nGOAL: x\nOWNS: docs/\nDONE: y'
start() { # SESSION PROMPT JQ-EDIT
  fire "$1" mcp__ccd_session__start_session "$(jq -cn --arg p "$2" '{prompt:$p, use_worktree:true, model:"claude-opus-5-6", effort:"high"}' | jq -c "${3:-.}")"
}

# --- no marker: inert -----------------------------------------------------------
write lead "$MAIN/docs/x.md"; allowed "no marker: write into the main checkout"
bash_ build "git push origin staging"; allowed "no marker: push to staging"
start build "nothing"; allowed "no marker: unbriefed start"
fire build Read '{}' '{"effort":{"level":"low"}}'; allowed "no marker: wrong effort"
fire build Agent '{"prompt":"x"}'; allowed "no marker: untyped subagent"
fire lead "" '{}' '{"hook_event_name":"SessionStart"}'; allowed "no marker: no notice"
check "no marker: nothing logged" '[ ! -e "$LOG" ]'
touch "$STATE/guard.on"

# --- fail open --------------------------------------------------------------------
for junk in '' 'not json' '[]' '"x"' '{"tool_name":7,"tool_input":"x"}' '{"tool_name":"Write","tool_input":{"file_path":3}}' '{"tool_name":"Bash"}'; do
  OUT="$(printf '%s' "$junk" | CLAUDE_PROJECT_DIR="$MAIN" python3 "$HOOK" 2>&1)"; RC=$?
  allowed "malformed event exits 0: ${junk:-empty}"
done

# --- G1 ----------------------------------------------------------------------------
write lead "$MAIN/docs/x.md"; denied "G1: write into the main checkout" G1
write trunk "$MAIN/README.md" Edit; denied "G1: also for a trunk session" G1
fire lead NotebookEdit "$(jq -cn --arg p "$MAIN/x.ipynb" '{notebook_path:$p}')"; denied "G1: notebook edit" G1
write lead "docs/x.md"; denied "G1: relative path" G1
write lead "$MAIN/.claude/settings.local.json"; denied "G1: settings.local.json although ignored" G1
write lead "$STATE/lease.json"; denied "G1: dev state although ignored" G1
write lead "$MAIN/.claude/scratch/note.md"; allowed "G1: an ignored file"
write lead "$SIB/docs/x.md"; allowed "G1: a file in a linked worktree"
write lead "$T/elsewhere/x.md"; allowed "G1: another repository"

# --- G2 ----------------------------------------------------------------------------
HW="$OWN" CWD="$OWN"
write build "$OWN/docs/x.md"; allowed "G2: own worktree"
write build "$OWN/.claude/worktrees/slice/x.md"; allowed "G2: a slice worktree under the session's own"
write build "$OWN/.claude/settings.json"; allowed "G2: settings in the own worktree"
write build "$SIB/docs/x.md"; denied "G2: a sibling session's worktree" G2
write build "$MAIN/docs/x.md"; denied "G2: the main checkout" G2
write build "$MAIN/.claude/scratch/x.md"; denied "G2: the main checkout's ignored files" G2
write build "$MAIN/.claude/worktrees/own-two/x.md"; denied "G2: a sibling whose name starts like ours" G2
write build "/srv/elsewhere/x.md"; denied "G2: outside the repository" G2
write build "$TMPDIR/x.md"; allowed "G2: the temp folder"
ln -s "$MAIN" "$OWN/link"; write build "$OWN/link/docs/x.md"; denied "G2: a symlink out of the worktree" G2; rm "$OWN/link"

# --- G3 ----------------------------------------------------------------------------
bash_ build "git commit -m x"; allowed "G3: commit in the own worktree"
bash_ build "git push -u origin HEAD"; allowed "G3: push the own branch"
bash_ build "git push origin own:refs/heads/feature/main"; allowed "G3: a branch whose name ends in main"
bash_ build "git worktree add .claude/worktrees/s2"; allowed "G3: a slice worktree from the own worktree"
bash_ build "cd '$MAIN' && git commit -m x"; denied "G3: commit after cd into the main checkout" G3
bash_ build "git -C $MAIN checkout main"; denied "G3: git -C the main checkout" G3
bash_ build "git push origin HEAD:staging"; denied "G3: push to staging" G3
bash_ build "git push -f origin +refs/heads/x:refs/heads/main"; denied "G3: force-push to main" G3
bash_ build "bash -c 'git push origin staging'"; denied "G3: inside bash -c" G3
bash_ build "cd $T/elsewhere && git push origin main"; allowed "G3: another repository's main"
bash_ build "echo 'git push origin staging'"; allowed "G3: the words in a quoted string"
unset HW CWD
bash_ lead "git status && git log -1 && git fetch origin && git stash list"; allowed "G3: reading git in the main checkout"
for c in "git commit -m x" "git merge x" "git pull" "git reset --hard" "git stash" "git worktree remove x" "git branch -D x" "git -c a=b restore x"; do
  bash_ lead "$c"; denied "G3: $c in the main checkout" G3
done
bash_ lead "git commit -m 'it's broken"; denied "G3: an unparseable command falls back to the text" G3
bash_ lead "D=$MAIN; git -C \"\$D\" commit -m x"; denied "G3: the main checkout through a variable set in the command" G3
bash_ lead 'D=$(mktemp -d) && git clone -q url "$D" && git -C "$D" checkout -q abc'; allowed "G3: a clone in a folder the text does not name"
bash_ lead 'cd "$NOWHERE" && git push origin staging'; denied "G3: a push to staging from an unknown folder" G3
hold trunk
bash_ trunk "git merge --ff-only origin/staging && git push origin staging"; allowed "G3: the lease holder"
bash_ lead "git pull"; denied "G3: the lead while another session holds the lease" G3

# --- G4, G5 ------------------------------------------------------------------------
fire trunk Skill '{"skill":"pipeline:fullsend"}'; allowed "G4: the lease holder runs a campaign"
fire trunk Agent '{"subagent_type":"pipeline:stage-executor","prompt":"x"}'; allowed "G4: the lease holder dispatches a stage"
bash_ trunk "gh pr merge 5 --merge"; allowed "G5: the lease holder merges"
rm "$STATE/lease.json"
fire trunk Skill '{"skill":"pipeline:fullsend"}'; denied "G4: a trunk session without the lease" G4
fire lead Skill '{"skill":"pipeline:hotfix"}'; denied "G4: the lead runs a hotfix" G4
fire build Agent '{"subagent_type":"pipeline:tdd-implementer","prompt":"x"}'; denied "G4: a pipeline agent without the lease" G4
fire lead Skill '{"skill":"pipeline:create-issues"}'; denied "G4: the lead authors issues" G4
fire none Skill '{"skill":"pipeline:create-issues"}'; allowed "G4: another session authors issues"
fire lead Skill '{"skill":"pipeline:status"}'; allowed "G4: a read-only skill"
bash_ build "gh pr merge 5 --merge"; denied "G5: an author merges its own PR" G5
bash_ lead "gh -R a/b pr merge 5"; denied "G5: the lead merges raw" G5
bash_ lead "gh api -X PUT repos/a/b/pulls/5/merge"; denied "G5: merge through the API" G5
bash_ lead "dev/scripts/merge-pr.sh 5 --merge"; allowed "G5: the merge script"
bash_ lead "gh pr view 5 --json mergeable"; allowed "G5: reading a PR"

# --- G6 ----------------------------------------------------------------------------
start lead "$BRIEF"; allowed "G6: a full build brief from the lead"
start build "$BRIEF"; denied "G6: a start by a build session" G6
start none "$BRIEF"; denied "G6: a start by an unpinned session" G6
start lead "do something"; denied "G6: no ROLE" G6
start lead "${BRIEF/build/lead}"; denied "G6: a role no brief may name" G6
start lead $'ROLE: build\nGOAL: x\nOWNS: docs/'; denied "G6: no DONE" G6
check "G6: the reason names the missing line" '[[ "$OUT" == *"missing DONE:"* ]]'
start lead $'ROLE: build\nGOAL: x\nDONE: y'; denied "G6: build without OWNS" G6
start lead "$BRIEF" 'del(.use_worktree)'; denied "G6: a writer without its own worktree" G6
start lead "$BRIEF" 'del(.model, .effort)'; denied "G6: no model and effort" G6
check "G6: the reason names the row" '[[ "$OUT" == *"model=claude-opus-5-6 effort=high"* ]]'
start lead "$BRIEF" '.effort = "medium"'; denied "G6: the wrong effort" G6
start lead "$BRIEF"$'\nMODEL: claude-fable-5-2' '.model = "claude-fable-5-2"'; allowed "G6: a plan's MODEL line wins over the row"
TRUNK=$'ROLE: trunk\nGOAL: x\nDONE: y\nLEASE: campaign'
start lead "$TRUNK" 'del(.use_worktree) | .effort = "medium"'; allowed "G6: a trunk brief while the lease is free"
hold trunk
start lead "$TRUNK" 'del(.use_worktree) | .effort = "medium"'; denied "G6: a second trunk session" G6
rm "$STATE/lease.json"
fire lead mcp__ccd_session__start_session '{"initiation":"offer","title":"x"}'; allowed "G6: a title-only offer (no brief yet)"
message() { fire "$1" "$2" "$(jq -cn --arg m "$3" '{to:"build", message:$m}')"; }
for tool in SendMessage mcp__ccd_session_mgmt__send_message; do
  message lead $tool "$BRIEF"; allowed "G6: $tool: a full build brief from the lead"
  message lead $tool $'ROLE: lab\nGOAL: x\nDONE: y'; allowed "G6: $tool: a lab brief needs no OWNS"
  message lead $tool $'ROLE: build\nOWNS: docs/\nDONE: y'; denied "G6: $tool: a brief without GOAL" G6
  check "G6: $tool: the reason names the missing line and the template" '[[ "$OUT" == *"missing GOAL:"*docs/dev-structure.md* ]]'
  message lead $tool $'\n  ROLE: build\nGOAL: x\nOWNS: docs/'; denied "G6: $tool: a brief without DONE, after leading whitespace" G6
  message lead $tool $'ROLE: build\nGOAL: x\nDONE: y'; denied "G6: $tool: a build brief without OWNS" G6
  message lead $tool $'ROLE: plan\nGOAL: x\nDONE: y'; denied "G6: $tool: a plan brief without OWNS" G6
  message lead $tool "${BRIEF/build/lead}"; denied "G6: $tool: a role no brief may name" G6
  message lead $tool $'Your brief lacked a line.\nROLE: build'; allowed "G6: $tool: a message that does not start with ROLE:"
  message build $tool $'ROLE: build\nGOAL: x'; allowed "G6: $tool: an incomplete brief from a build session"
  message none $tool $'ROLE: build\nGOAL: x'; allowed "G6: $tool: an incomplete brief from an unpinned session"
  fire lead $tool '{"to":"build"}'; allowed "G6: $tool: no message"
  fire lead $tool '{"to":"build","message":{"type":"x"}}'; allowed "G6: $tool: a message that is not text"
done
hold trunk
message lead SendMessage "$TRUNK"; allowed "G6: a trunk brief by message while the lease is held"
rm "$STATE/lease.json"

# --- G7 ----------------------------------------------------------------------------
LOW='{"effort":{"level":"low"}}'
fire build Read '{}'; allowed "G7: a session at its row"
fire build Read '{}' "$LOW"; denied "G7: the wrong effort" G7
fire build Read '{}' '{"model":"claude-sonnet-5-5"}'; denied "G7: the wrong model" G7
fire build Read '{}' '{"model":"claude-opus-5-5"}'; denied "G7: an older version of the row's model" G7
fire build Read '{}' '{"model":"claude-opus-5-6[1m]"}'; allowed "G7: a context-window suffix is the same model"
fire build SendMessage '{"to":"lead"}' "$LOW"; allowed "G7: a message to the lead"
fire build ToolSearch '{"query":"select:SendMessage"}' "$LOW"; allowed "G7: loading the message tool"
fire build ToolSearch '{"query":"select:WebSearch"}' "$LOW"; denied "G7: loading another tool" G7
fire build Read '{}' '{"effort":{"level":"low"},"agent_id":"a1"}'; allowed "G7: a subagent's own call"
fire lead Read '{}' "$LOW"; denied "G7: the lead against its own row" G7
fire none Read '{}' "$LOW"; allowed "G7: a session with no role"
fire plan Read '{}'; allowed "G7: a plan session at its row"
fire pinned Read '{}'; allowed "G7: a brief's MODEL and EFFORT lines"
transcript later "$BRIEF"
jq -cn --arg t "$BRIEF"$'\nMODEL: claude-opus-5-6\nEFFORT: xhigh' '{type:"user", message:{role:"user", content:$t}}' >> "$T/later.jsonl"
fire later Read '{}'; allowed "G7: a later brief's MODEL and EFFORT lines do not move the row"
fire later Read '{}' '{"effort":{"level":"xhigh"}}'; denied "G7: the level a later brief names" G7
jq -c '. + {type:"assistant"}' <<<'{"message":{"model":"claude-haiku-5-5"}}' >> "$T/plan.jsonl"
fire plan Read '{}' '{"model":null}'; denied "G7: the transcript's model when the event has none" G7
echo '{"session":"build","model":"claude-opus-5-6","effort":"low"}' > "$STATE/overrides.jsonl"
fire build Read '{}' "$LOW"; allowed "G7: a recorded exception"
fire build Read '{}'; denied "G7: the table's row once an exception replaced it" G7
rm "$STATE/overrides.jsonl"

# --- G8 ----------------------------------------------------------------------------
agent() { fire "$1" Agent "$(jq -cn --arg p "$2" --arg m "${3:-}" --arg e "${4:-}" '{prompt:$p, subagent_type:"general-purpose"} + (if $m != "" then {model:$m} else {} end) + (if $e != "" then {effort:$e} else {} end)' | jq -c "${5:-.}")"; }
SHA=0123456789012345678901234567890123456789
agent build $'DEV-AGENT: search\nlook' haiku low; allowed "G8: search at its row"
agent build $'DEV-AGENT: slice\nbuild' opus high; allowed "G8: a slice at its session's row"
agent plan $'DEV-AGENT: slice\nbuild' opus high; denied "G8: a slice at another row than its session's" G8
agent lead "DEV-AGENT: review pr=5 head=$SHA" fable high; allowed "G8: a review at its row"
agent lead "DEV-AGENT: review pr=5 head=$SHA" opus high; denied "G8: a review at a lower model" G8
agent lead "DEV-AGENT: review the PR" fable high; denied "G8: a review that names no PR and head" G8
agent build $'DEV-AGENT: search\nlook'; denied "G8: no model and effort" G8
check "G8: the reason names the right values" '[[ "$OUT" == *"model=haiku effort=low"* ]]'
agent build "look" haiku low; denied "G8: no DEV-AGENT line" G8
check "G8: the reason names every subagent row" '[[ "$OUT" == *"DEV-AGENT: review"*"DEV-AGENT: slice"*"DEV-AGENT: deep"*"DEV-AGENT: search"* ]]'
agent build $'DEV-AGENT: deep\nbuild' opus xhigh; allowed "G8: a deep subagent at its row"
agent build $'DEV-AGENT: deep\nbuild' opus high; denied "G8: a deep subagent at another effort" G8
agent build $'DEV-AGENT: slice\nbuild' opus high '.isolation = "worktree"'; denied "G8: an isolated slice lands outside the worktree" G8
fire build Agent '{"subagent_type":"web-fetch","prompt":"x"}'; allowed "G8: the built-in fetch agent"
agent none "look"; allowed "G8: a session with no role"
agent trunk "look"; allowed "G8: a trunk session"

# --- G9 ----------------------------------------------------------------------------
AUDIT="$STATE/agent-audit.jsonl"
stop() { # PROMPT MODEL EFFORT
  { jq -cn --arg p "$1" '{type:"user", message:{role:"user", content:$p}}'
    jq -cn --arg m "$2" --arg e "$3" '{type:"assistant", effort:$e, message:{role:"assistant", id:"m", model:$m, usage:{output_tokens:1}}}'; } > "$T/agent.jsonl"
  fire lead "" '{}' "$(jq -cn --arg p "$T/agent.jsonl" '{hook_event_name:"SubagentStop", agent_id:"a1", agent_transcript_path:$p}')"
}
last() { tail -1 "$AUDIT" | jq -r "$1"; }
stop "DEV-AGENT: review pr=5 head=$SHA" claude-fable-5-2 high; allowed "G9: never blocks"
check "G9: a review at its row passes, with its PR and head" '[ "$(last "\"\(.ok) \(.kind) \(.pr) \(.head)\"")" = "true review 5 $SHA" ]'
stop "DEV-AGENT: review pr=5 head=$SHA" claude-opus-5-5 high
check "G9: a review at another model fails" '[ "$(last "\"\(.ok) \(.model)\"")" = "false claude-opus-5-5" ]'
stop "DEV-AGENT: review pr=5 head=$SHA" claude-fable-5-2 low
check "G9: a review at another effort fails" '[ "$(last .ok)" = false ]'
stop $'DEV-AGENT: deep\nbuild' claude-opus-5-6 xhigh
check "G9: a deep subagent at its row passes" '[ "$(last "\"\(.ok) \(.kind)\"")" = "true deep" ]'
stop $'DEV-AGENT: deep\nbuild' claude-opus-5-6 high
check "G9: a deep subagent at another effort fails" '[ "$(last "\"\(.ok) \(.kind) \(.effort)\"")" = "false deep high" ]'
N="$(wc -l < "$AUDIT")"; stop "look" claude-haiku-5-5 low
check "G9: an untyped subagent leaves no record" '[ "$(wc -l < "$AUDIT")" = "$N" ]'

# --- SessionStart, log, selftest ----------------------------------------------------
fire lead "" '{}' '{"hook_event_name":"SessionStart"}'
check "notice: three lines for the main checkout" '[ $RC -eq 0 ] && [ "$(wc -l <<<"$OUT")" = 3 ] && [[ "$OUT" == "Agent topology: "*read-only*claim-lead* ]]'
HW="$OWN"; fire build "" '{}' '{"hook_event_name":"SessionStart"}'; unset HW
check "notice: three lines for a worktree" '[ $RC -eq 0 ] && [ "$(wc -l <<<"$OUT")" = 3 ] && [[ "$OUT" == "Agent topology: "*subsession*docs/dev-structure.md* ]]'

N="$(wc -l < "$LOG")"; write lead "$MAIN/docs/x.md"
check "each denial appends one record" '[ "$(wc -l < "$LOG")" = $((N+1)) ] && [ "$(tail -1 "$LOG" | jq -r "\"\(.hook) \(.tool) \(.session)\"")" = "session-guard Write lead" ]'

mkdir -p "$MAIN/dev" "$T/home/.claude/projects/p"
cp -r "$REPO_ROOT/dev/hooks" "$REPO_ROOT/dev/scripts" "$REPO_ROOT/dev/roles.json" "$MAIN/dev/"; cp -r "$REPO_ROOT/hooks" "$MAIN/"
cp "$T"/{lead,build,none}.jsonl "$T/home/.claude/projects/p/"
selftest() { OUT="$(cd "$MAIN" && HOME="$T/home" CLAUDE_CODE_SESSION_ID="$1" bash "$MAIN/dev/scripts/guard-selftest.sh" 2>&1)"; RC=$?; }
N="$(wc -l < "$LOG")"; A="$(wc -l < "$AUDIT")"
for who in lead none; do
  selftest "$who"; check "selftest passes as $who" '[ $RC -eq 0 ] && [[ "$OUT" == "ROLE=$who "* ]]'
done
export CLAUDE_CODE_HOST_WORKTREE="$OWN"
selftest build; check "selftest passes as a build child" '[ $RC -eq 0 ] && [[ "$OUT" == "ROLE=build "*"G2 "* ]]'
unset CLAUDE_CODE_HOST_WORKTREE
check "selftest logs and audits nothing" '[ "$(wc -l < "$LOG")" = "$N" ] && [ "$(wc -l < "$AUDIT")" = "$A" ]'
rm "$STATE/guard.on"; selftest lead
check "selftest says so when the guard is off" '[ $RC -eq 2 ] && [[ "$OUT" == *"guard is off"* ]]'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
