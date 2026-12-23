#!/bin/bash
# test-next-guards — the hooks that keep a run going, next-run-guard.py and
# next-no-ask.py, in a scratch project; the denial records of the four hand-written
# hooks; what no hand-written file of the plugin may contain (WP7 cases 5, 6, 7, 10); and
# that the texts pass on the model and effort of a dispatch, which no hook checks (#1810).
#
# The hooks run from a temp copy of the plugin whose path has a space. Its next-step.sh
# and next-check.sh are stubs. The scan at the end reads the plugin itself.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'rm -rf "$T"' EXIT
PLUG="$T/plugin copy"; cp -a "$NEXT" "$PLUG"
printf '#!/bin/bash\nprintf "%%s\\n" "$*"\n' > "$PLUG/scripts/next-step.sh"
next_repo "$T" || { echo "FAIL: no scratch project"; exit 1; }
P="$T/project"; STATE="$P/.claude/scratch/pipeline-next"; mkdir -p "$STATE"
WT="$P/.claude/worktrees/wt-7-a"
git -C "$P" worktree add -q "$WT" -b feature/a origin/staging 2>/dev/null

# --- helpers ----------------------------------------------------------------------------
# hook NAME EVENT [VAR=value...]: run a hook as the harness does; sets OUT, ERR and RC.
# FROM is the session's folder, $P by default.
hook() {
  local name="$1" event="$2"; shift 2
  OUT="$(cd "${FROM:-$P}" && env -i PATH="$PATH" HOME="$T" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null \
    CLAUDE_PROJECT_DIR="${FROM:-$P}" "$@" python3 "$PLUG/hooks/$name.py" <<<"$event" 2>"$T/err")"; RC=$?
  ERR="$(cat "$T/err")"
}
allows() { [ "$RC" -eq 0 ] && [ -z "$OUT$ERR" ]; }
denies() { [ "$RC" -eq 2 ] && [ -z "$OUT" ] && [[ "$ERR" == *"$1"* ]]; }

# run_file SESSION STATUS [UPDATED]: the state file, with fields only next-step.sh knows.
run_file() {
  jq -n --arg s "$1" --arg st "$2" --arg u "${3:-2026-01-01T00:00:00Z}" \
    '{v:1, session:$s, status:$st, updated:$u, slate:[7,8], campaign:false, waves:[["7"],["8"]], note:"é"}' \
    > "$STATE/run-$1.json"
  rm -f "$STATE/guard-$1.json"
}
status() { jq -r .status "$STATE/run-$1.json"; }
AGENT='{"id":"a1","type":"subagent","status":"running","description":"x","agent_type":"pipeline-next:executor"}'
SHELL_TASK='{"id":"b1","type":"shell","status":"running","description":"x"}'
# stop SESSION [TASKS]: a Stop event; TASKS is the array, `none` leaves the key out.
stop() {
  local tasks="${2:-[]}"
  [ "$tasks" != none ] || tasks=null
  hook next-run-guard "$(jq -cn --arg s "$1" --arg d "$P" --argjson t "$tasks" \
    '{hook_event_name:"Stop", session_id:$s, cwd:$d, stop_hook_active:false}
     + (if $t == null then {} else {background_tasks:$t} end)')"
}
# stops N SESSION: true when N stops in a row are blocked.
stops() { local i; for ((i=0; i<$1; i++)); do stop "$2"; [ "$RC" -eq 2 ] || return 1; done; }

# --- the stop guard ---------------------------------------------------------------------
run_file s1 paused; stop s1
next_check WP7-5b "with the state paused the stop guard allows the stop" 'allows && [ "$(status s1)" = paused ]'
for st in halted stalled done; do
  run_file s1 "$st"; stop s1; next_check - "with the state $st the stop guard allows the stop" allows
done
stop unknown;  next_check - "a session with no run file may stop" allows
run_file s1 running; stop s2
next_check - "a run in another session of the project does not bind this one" allows

stop s1
next_check WP7-6a "a running state and no agent: exit 2 with the whole command" \
  'denies "run not finished, call next-step.sh" && [[ "$ERR" == *600000* ]] \
   && [ "$(eval "${ERR#*do what it prints: }")" = "--session s1 --idle" ]'
FROM="$WT" stop s1
next_check - "the same for a session opened in a worktree" 'denies "run not finished"'
run_file s1 running; WANT="$(jq -S 'del(.status)' "$STATE/run-s1.json")"
next_check WP7-6b "five unchanged stops are blocked" 'stops 5 s1 && [ "$(status s1)" = running ]'
stop s1
next_check WP7-6c "the next one writes stalled, keeps every other field, and is allowed" \
  '[ $RC -eq 0 ] && [ "$(status s1)" = stalled ] && [ "$(jq -S "del(.status)" "$STATE/run-s1.json")" = "$WANT" ] \
   && [[ "$(jq -r .systemMessage <<<"$OUT")" == *"/pipeline-next:run --resume"* ]]'
run_file s1 running; stops 4 s1
jq '.updated = "2026-01-01T00:09:00Z"' "$STATE/run-s1.json" > "$T/new" && mv "$T/new" "$STATE/run-s1.json"
next_check WP7-6d "a new updated value starts the count again" 'stops 5 s1 && stop s1 && [ "$(status s1)" = stalled ]'

run_file s1 running; stop s1 "[$SHELL_TASK,$AGENT]"
next_check - "an agent that is still out allows the stop, and it is not counted" 'allows && [ ! -e "$STATE/guard-s1.json" ]'
stop s1 "[$SHELL_TASK]"
next_check - "a background shell command is no agent" 'denies "run not finished"'
stop s1 none
next_check - "without background_tasks and without out in the run file: blocked, and --idle is not claimed" \
  'denies "--session s1" && [[ "$ERR" != *--idle* ]]'
jq '.out = [{"issue":7,"role":"executor"}]' "$STATE/run-s1.json" > "$T/new" && mv "$T/new" "$STATE/run-s1.json"
stop s1 none; next_check - "without background_tasks, a dispatch the run file has out allows the stop" allows
stop s1;      next_check - "with background_tasks the run file's out is not read" 'denies "--idle"'

# A guard that fails lets the session stop and says so.
says() { [ "$RC" -eq 0 ] && [ -z "$OUT" ] && [[ "$ERR" == "$1: "* ]]; }
echo '{"status": "runn' > "$STATE/run-s3.json"; stop s3
next_check - "a broken run file allows the stop, with a message" 'says next-run-guard'
run_file s3 running; mkdir "$STATE/guard-s3.json"; stop s3
next_check - "a count that cannot be kept allows the stop, with a message" 'says next-run-guard'
for event in '' 'not json' '[]'; do
  hook next-run-guard "$event"; next_check - "an event it cannot read is allowed: ${event:-no input}" 'says next-run-guard'
done
run_file s4 running; stops 5 s4
exec 9> "$STATE/run-s4.lock"; flock 9
stop s4
next_check - "while next-step.sh holds the run's lock its file is not written, the stop is allowed and the owner is told" \
  '[ $RC -eq 0 ] && [ "$(status s4)" = running ] && [[ "$(jq -r .systemMessage <<<"$OUT")" == *"still at work"*"--resume"* ]]'
run_file s4 running; stop s4 "[$SHELL_TASK]"
next_check - "a call that goes on in the background holds the lock: the stop is allowed, and it is not counted" 'allows && [ ! -e "$STATE/guard-s4.json" ]'
stop s4; next_check - "... but not when nothing runs in the background that would wake the session" 'denies "run not finished"'
exec 9>&-
stop s4 "[$SHELL_TASK]"; next_check - "... nor once the call has ended, and the message points at what it printed" 'denies "ended in the background"'

# --- questions and permission prompts ---------------------------------------------------
ask_event() { # SESSION [AGENT TYPE]
  jq -cn --arg s "$1" --arg a "${2:-}" '{hook_event_name:"PreToolUse", tool_name:"AskUserQuestion", session_id:$s,
    tool_input:{questions:[{question:"red or blue?"}]}} + (if $a == "" then {} else {agent_id:"a1", agent_type:$a} end)'
}
prompt_event() { ask_event "$@" | jq -c '.hook_event_name = "PermissionRequest" | .tool_name = "Bash" | .tool_input = {command:"touch x"}'; }
refused() { [ "$RC" -eq 0 ] && jq -e '.hookSpecificOutput | .hookEventName == "PermissionRequest" and .decision.behavior == "deny"
  and (.decision.message | test("pipeline-next") and test("skip this step"))' <<<"$OUT" >/dev/null; }
run_file s1 running
hook next-no-ask "$(ask_event s1)"
next_check WP7-7a "AskUserQuestion is denied while the state is running, and told what to do instead" 'denies "conservative reading"'
hook next-no-ask "$(ask_event s1 pipeline-next:executor)"
next_check WP7-7b "the same for a stage agent of the run" 'denies "conservative reading"'
hook next-no-ask "$(ask_event s2)";  next_check WP7-7c "AskUserQuestion is allowed when there is no run state" allows
hook next-no-ask "$(prompt_event s1)"
next_check - "a permission request is denied while a run is running" 'refused'
hook next-no-ask "$(prompt_event s1 pipeline-next:executor)"
next_check - "a stage agent's permission prompt gets the same answer" 'refused'
hook next-no-ask "$(prompt_event s1)" PIPELINE_PERMISSION_BRIDGE_DIR="$T/queue"
next_check - "with a permission bridge set up the prompt is left to it" allows
hook next-no-ask "$(prompt_event s2)"; next_check - "without a run a permission prompt is left alone" allows
hook next-no-ask "$(ask_event s1 | jq -c '.tool_name = "Bash"')"
next_check - "another tool passes" allows
run_file s1 paused
hook next-no-ask "$(ask_event s1)";    next_check WP7-7d "AskUserQuestion is allowed while the run is paused" allows
hook next-no-ask "$(prompt_event s1)"; next_check - "a paused run leaves permission prompts alone" allows
echo '[]' > "$STATE/run-s1.json"
hook next-no-ask "$(ask_event s1)";    next_check - "a broken run file leaves the question to the owner, with a message" 'says next-no-ask'

# --- the agent type of a dispatch -------------------------------------------------------
type_of() { python3 "$NEXT/hooks/next-run-guard.py" --agent-type "$1" 2>/dev/null; }
line() { echo "PN-DISPATCH v=1 role=$1 issue=7 attempt=1 task=implement worktree=$P/.claude/worktrees/wt 7 a branch=feature/a base=staging model=opus effort=high reason=default"; }
# dispatch PROMPT [TYPE]: an Agent call in a session with no run.
dispatch() {
  hook next-run-guard "$(jq -cn --arg p "$1" --arg t "${2:-}" '{hook_event_name:"PreToolUse", tool_name:"Agent", session_id:"s9",
    tool_input:({description:"x", prompt:$p} + (if $t == "" then {} else {subagent_type:$t} end))}')"
}
BODY=$'\nDo the work. role=repro'
dispatch "$(line executor)$BODY" general-purpose; OTHER="$RC $ERR"
dispatch "$(line executor)$BODY" "$(type_of executor)"; SAME="$RC$OUT$ERR"
dispatch "Look at issue 7." general-purpose; NOLINE="$RC$OUT$ERR"
next_check - "a dispatch line sent to another agent type is denied" \
  '[[ "$OTHER" == "2 BLOCKED: "*"pipeline-next:executor"* ]] && [ "$SAME" = 0 ] && [ "$NOLINE" = 0 ]'
dispatch "$(line executor)$BODY" pipeline-next:pr-eval
next_check - "also when the other type is a stage agent's" 'denies pipeline-next:executor'
dispatch "$(line executor)$BODY"; next_check - "and when the call names no type" 'denies pipeline-next:executor'
dispatch "DISPATCH agent=$(type_of executor) $(line executor)" "$(type_of executor)"
next_check - "a prompt that keeps next-step.sh's DISPATCH agent= in front is denied" 'denies "starts at PN-DISPATCH"'
BAD=""
for pair in acceptance:acceptance executor:executor executor_retry:executor pr_eval:pr-eval repro:repro; do
  want="pipeline-next:${pair#*:}"; dispatch "$(line "${pair%:*}")" "$want"
  { allows && [ "$(type_of "${pair%:*}")" = "$want" ]; } || BAD+=" $pair"
done
next_check - "--agent-type prints the type of each role, and the guard passes that type" '[ -z "$BAD" ]'
dispatch "$(line author)" pipeline-next:executor
next_check - "a dispatch line with an unknown role is denied" 'denies "role=author"'
dispatch "PN-DISPATCH v=1 issue=7" pipeline-next:executor
next_check - "a dispatch line with no role is denied" 'denies "no known role"'
next_check - "--agent-type exits 1 for an unknown role and prints no type" 'OUT="$(type_of author)"; [ $? -eq 1 ] && [ -z "$OUT" ]'

# --- the denial records -----------------------------------------------------------------
LOG="$P/.claude/logs/hook-denials.jsonl"
agent_event() { # EVENT ID: an executor of issue 7, with the dispatch line in its transcript
  mkdir -p "$T/session/subagents"
  jq -cn --arg p "PN-DISPATCH v=1 role=executor issue=7 attempt=1 task=implement worktree=$WT branch=feature/a base=staging model=opus effort=high reason=default" \
    '{type:"user", message:{role:"user", content:$p}}' > "$T/session/subagents/agent-$2.jsonl"
  jq -cn --arg e "$1" --arg i "$2" --arg t "$T/session" '{hook_event_name:$e, session_id:"s1", agent_id:$i, agent_type:"pipeline-next:executor",
    transcript_path:($t + ".jsonl"), agent_transcript_path:($t + "/subagents/agent-" + $i + ".jsonl"), tool_name:"Bash", tool_input:{command:"gh pr merge 5"}}'
}
echo "a test failed" > "$T/check.log"
printf '#!/bin/bash\necho "{}" > %q\necho "CHECK=red issue=#7 head=abc log=%s"\nexit 1\n' "$STATE/check-7.json" "$T/check.log" > "$PLUG/scripts/next-check.sh"
run_file s1 running
deny_all() { # [VAR=value]: each hook once; CODES is their exit codes
  CODES=""; N=$((${N:-1}+1))   # a new agent each time, for its tries are counted
  hook next-run-guard '{"hook_event_name":"Stop","session_id":"s1","background_tasks":[]}' "$@"; CODES+=$RC
  hook next-no-ask "$(ask_event s1)" "$@"; CODES+=$RC
  hook next-agent-guard "$(agent_event PreToolUse a1)" "$@"; CODES+=$RC
  hook next-on-agent-stop "$(agent_event SubagentStop "a$N")" "$@"; CODES+=$RC
}
deny_all PIPELINE_LOGS_ENABLED=true
next_check - "each of the four new hooks writes a denial record" \
  '[ "$CODES" = 2222 ] && [ "$(jq -r "select(.session == \"s1\" and (.reason // \"\") != \"\") | .hook" "$LOG" | sort | xargs)" = "next-agent-guard next-no-ask next-on-agent-stop next-run-guard" ]'
hook next-no-ask "$(prompt_event s1)" PIPELINE_LOGS_ENABLED=true; LAST="$(tail -n 1 "$LOG")"
next_check - "a refused permission prompt is recorded with its tool and command" \
  '[ "$(jq -r "[.hook,.tool,.command] | join(\"|\")" <<<"$LAST")" = "next-no-ask|Bash|touch x" ]'
rm -f "$LOG"; deny_all
next_check - "with logs off they deny all the same and write nothing" '[ "$CODES" = 2222 ] && [ ! -e "$LOG" ]'
rm "$PLUG/hooks/_deny_log.py"; deny_all
next_check - "without the log module they deny all the same" '[ "$CODES" = 2222 ]'

# --- the text of the plugin -------------------------------------------------------------
# hand_written PLUGIN: every file the build ledger does not list, documents included.
hand_written() {
  (cd "$1" && find . -type f ! -path ./.assembled ! -path '*/__pycache__/*' | sed 's#^\./##' | grep -vxFf .assembled | sort)
}
# hits PLUGIN PATTERN EXCEPTED: `file:line:text` in the hand-written files but one.
hits() {
  hand_written "$1" | grep -vxF "$3" | while IFS= read -r f; do (cd "$1" && grep -nHE -e "$2" "$f"); done
}
FLAGS='--(add|remove)-label'
# The other ways to change an issue's labels: the REST path and the GraphQL calls.
API='gh api.*/labels|Labels(To|From)Labelable'
forbidden() {
  hits "$1" 'manual-merge' scripts/next-intake.sh
  hits "$1" "$FLAGS" hooks/next-agent-guard.py   # it spells them to deny them
  hits "$1" "$API" -
}
FOUND="$(forbidden "$NEXT")"; [ -z "$FOUND" ] || printf '%s\n' "$FOUND"
next_check WP7-10a "no hand-written file but next-intake.sh contains manual-merge, and none changes a label itself" \
  '[ -z "$FOUND" ] && [ "$(hand_written "$NEXT" | grep -cxF -e hooks/next-run-guard.py -e hooks/hooks.json)" -eq 2 ]'
C="$T/control"; mkdir -p "$C"/{scripts,hooks,docs,skills/x}
echo scripts/copy.sh > "$C/.assembled"
echo 'the manual-merge label' | tee "$C/scripts/copy.sh" "$C/scripts/next-intake.sh" "$C/docs/lifecycle.md" > "$C/hooks/next-agent-guard.py"
echo 'gh issue edit 1 --add-label x' | tee -a "$C/scripts/copy.sh" "$C/scripts/next-intake.sh" "$C/hooks/next-agent-guard.py" > "$C/skills/x/SKILL.md"
echo 'gh api -X DELETE repos/a/b/issues/1/labels/x' > "$C/scripts/bad.sh"
echo 'bash transition-issue.sh 1 --to ready --from block-failed' > "$C/scripts/good.sh"
next_check WP7-10b "control: the scan sees one of each and passes over a copy and the two excepted uses" \
  '[ "$(forbidden "$C" | cut -d: -f1,2 | sort | xargs)" = "docs/lifecycle.md:1 hooks/next-agent-guard.py:1 scripts/bad.sh:1 scripts/next-intake.sh:2 skills/x/SKILL.md:1" ]'

# calls_step FILE: the skill has the call, and says foreground and the timeout's value.
calls_step() {
  local text; text="$(tr -s '\n ' ' ' < "$1")"
  [[ "$text" == *'${CLAUDE_PLUGIN_ROOT}/scripts/next-step.sh" --session "${CLAUDE_SESSION_ID}"'* ]] \
    && grep -qiE 'timeout[^.]{0,40}600000' <<<"$text" && grep -qi foreground <<<"$text"
}
CALL='bash "${CLAUDE_PLUGIN_ROOT}/scripts/next-step.sh" --session "${CLAUDE_SESSION_ID}"'
printf 'Run it in the foreground, with the Bash tool'"'"'s timeout\nset to 600000:\n\n    %s\n' "$CALL" > "$T/good.md"
printf 'Run it in the foreground:\n\n    %s\n' "$CALL" > "$T/bad.md"
next_check - "control: a skill text without the timeout is told from one with it" 'calls_step "$T/good.md" && ! calls_step "$T/bad.md"'
next_check - "the run skill calls next-step.sh with the 600000 timeout" 'calls_step "$NEXT/skills/run/SKILL.md"'

# passes_on FILE: under DISPATCH the skill gives the Agent call's `model` the value of
# `model=`, and its `effort` that of `effort=`.
passes_on() {
  local item name line
  item="$(awk '/^- \*\*`/ { on = /`DISPATCH / } on' "$1")"
  grep -q 'Agent call' <<<"$item" || return 1
  for name in model effort; do
    line="$(grep -F "\`$name\`" <<<"$item")"
    [[ "$line" == *"\`$name=\`"* ]] || return 1
  done
}
# searches_as_told FILE: the executor dispatches its searches with both values of its line.
searches_as_told() {
  local line text
  line="$(grep -i 'search.*dispatch an agent with' "$1")"
  for text in '`search_model`' '`search_effort`' 'first line'; do [[ "$line" == *"$text"* ]] || return 1; done
}
# without TEXT FILE: a copy of FILE without that text, in $T/cut.md; it fails if there is none.
without() { grep -qF -e "$1" "$2" && python3 -c 'import sys; print(open(sys.argv[2]).read().replace(sys.argv[1], ""))' "$1" "$2" > "$T/cut.md"; }
RUN_MD="$NEXT/skills/run/SKILL.md" EXEC_MD="$NEXT/agents/executor.md"
next_check - "the run skill passes model= and effort= of a dispatch line to the Agent call" 'passes_on "$RUN_MD"'
BAD=""; for text in '`model`' '`effort`' '`model=`' '`effort=`' '  - `model` and `effort`: the values of `model=` and `effort=`'; do
  without "$text" "$RUN_MD" && ! passes_on "$T/cut.md" || BAD+=" [$text]"
done
next_check - "control: not when one of the names or values is gone, or the line" '[ -z "$BAD" ] || { echo "   $BAD"; false; }'
next_check - "the executor dispatches a search with search_model and search_effort of its line" 'searches_as_told "$EXEC_MD"'
BAD=""; for text in '`search_model`' '`search_effort`' ' with `search_model` and `search_effort` from the first line'; do
  without "$text" "$EXEC_MD" && ! searches_as_told "$T/cut.md" || BAD+=" [$text]"
done
next_check - "control: not when either is gone, or both" '[ -z "$BAD" ] || { echo "   $BAD"; false; }'

next_done
