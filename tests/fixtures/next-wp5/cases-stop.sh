# cases-stop.sh — next-on-agent-stop.py (WP5 cases 1 to 3). Sourced by
# tests/test-next-check.sh. The events and transcripts are cut to the fields the hook reads.
echo "== next-on-agent-stop.py"

DISPATCHES() { cat "$STATE/dispatches.jsonl" 2>/dev/null; }
# st_line [key=value...]: a dispatch line for issue 7, with some fields replaced.
st_line() {
  local kv line="v=1 role=executor issue=7 attempt=1 task=implement worktree=$W branch=feature/x base=staging model=opus effort=high reason=default search_model=haiku search_effort=low"
  for kv in "$@"; do line="$(python3 -c 'import re,sys; k=sys.argv[1].split("=",1)[0]; print(re.sub(r"(^| )%s=.*?(?= [a-z_]+=|$)" % k, lambda m: m.group(1)+sys.argv[1], sys.argv[2]))' "$kv" "$line")"; done
  echo "PN-DISPATCH $line"
}
# st_transcript <agent> <first line> [model...]: the agent's transcript.
st_transcript() {
  local agent="$1" first="$2" m; shift 2
  { jq -cn --arg c "$first"$'\nThe brief.\nPN-DISPATCH v=1 role=pr-eval issue=99' '{type:"user", isSidechain:true, message:{role:"user", content:$c}}'
    echo '{"type":"attachment"}'
    for m in "$@"; do jq -cn --arg m "$m" '{type:"assistant", effort:"high", message:{role:"assistant", model:$m, content:[{type:"text", text:"ok"}]}}'; done
  } > "$D/$agent.jsonl"
}
# st_queued <agent>: put before the prompt what the harness writes there when messages were
# queued in the session that called the agent (seen in Claude Code 2.1.353 and 2.1.354).
st_queued() {
  { jq -cn '{type:"attachment", attachment:{type:"queued_command", isMeta:true, prompt:"PN-DISPATCH v=1 role=pr-eval issue=98"}}'
    jq -cn '{type:"user", isMeta:true, message:{role:"user", content:"PN-DISPATCH v=1 role=pr-eval issue=98"}}'
    cat "$D/$1.jsonl"; } > "$D/queued" && mv "$D/queued" "$D/$1.jsonl"
}
# st_event <agent> [type] [effort]: a SubagentStop input.
st_event() {
  jq -cn --arg a "$1" --arg t "pipeline-next:${2:-executor}" --arg e "${3-high}" --arg p "$D/$1.jsonl" --arg cwd "$T" \
    '{hook_event_name:"SubagentStop", session_id:"s1", agent_id:$a, agent_type:$t, cwd:$cwd, agent_transcript_path:$p, stop_hook_active:false}
     + (if $e == "" then {} else {effort:{level:$e}} end)'
}
# st_hook <event> [VAR=value...]: run the hook as registered; sets OUT, ERR and RC.
st_hook() {
  local event="$1"; shift
  : > "$D/ran"
  OUT="$(cd "$T" && env -i PATH="$D/bin:$PATH" HOME="$HOME" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null STUB_LOCK="$D/lock" \
    CLAUDE_PLUGIN_ROOT="${ST_PLUG:-$PLUG}" CLAUDE_PROJECT_DIR="$P" "$@" bash -c "$STOP_CMD" <<<"$event" 2>"$D/err")"; RC=$?
  ERR="$(cat "$D/err")"
}
# st_shown <text>: the one message the user sees holds <text>.
st_shown() { jq -er .systemMessage <<<"$OUT" 2>/dev/null | grep -F -- "$1" >/dev/null; }

STOP_JQ='.hooks.SubagentStop[] | select(.hooks[].command | test("next-on-agent-stop"))'
STOP_CMD="$(jq -r "$STOP_JQ | .hooks[0].command" "$NEXT/hooks/hooks.json")"
next_check - "the hook is registered for this plugin's agents only, with an hour to run" \
  '[ "$(jq -r "$STOP_JQ | \"\(.matcher) \(.hooks[0].timeout)\"" "$NEXT/hooks/hooks.json")" = "^pipeline-next: 3600" ]'

ck_project stop
st_loops() { jq -r '"\(.session) \(.agent_id) \(.issue) \(.tries)"' "$STATE/green-loops.jsonl" 2>/dev/null | paste -sd,; }
st_transcript a1 "$(st_line)" claude-opus-5-6
st_hook "$(st_event a1)"
next_check - "a green check: the executor may stop, and nothing is said" '[ $RC -eq 0 ] && [ -z "$OUT$ERR" ] && [ "$(ck_ran)" -eq 2 ] && [ "$(ck_receipt .check)" = green ]'
next_check - "and its loop took one check" '[ "$(st_loops)" = "s1 a1 7 1" ]'

# --- 1 and 2: the loop
{ echo 'for i in $(seq 1 3000); do echo "line $i of a long failure"; done'; echo 'echo THE-LAST-LINE; exit 1'; } > "$W/tests/b.sh"
ck_commit "test: red"
st_transcript a2 "$(st_line)" claude-opus-5-6
st_hook "$(st_event a2)"
next_check WP5-1a "a red check: exit 2 with the failure tail on stderr" \
  '[ $RC -eq 2 ] && [[ "$ERR" == *"(try 1 of 3)"*THE-LAST-LINE* ]] && [[ "$ERR" == *"acceptance-red"* ]]'
next_check WP5-1b "under 12,000 characters, and it says to restore a changed locked file" \
  '[ "${#ERR}" -lt 12000 ] && [ "${#ERR}" -gt 5000 ] && [[ "$ERR" == *"locked file was changed, restore it"* ]]'
st_hook "$(st_event a2)"; RC2=$RC
next_check WP5-2a "the second red check of that agent: exit 2 again" '[ $RC2 -eq 2 ] && [[ "$ERR" == *"(try 2 of 3)"* ]]'
next_check - "a red check also goes out as a JSON block with the same text, so that no word in the log can release the agent" \
  '[ "$(jq -r .decision <<<"$OUT")" = block ] && [ "$(jq -r .reason <<<"$OUT")" = "$ERR" ]'
st_transcript a3 "$(st_line role=EXECUTOR_RETRY attempt=2)" claude-opus-5-6
st_hook "$(st_event a3)"
next_check WP5-2b "another agent on the same issue has its own count, and EXECUTOR_RETRY is checked too" '[ $RC -eq 2 ] && [[ "$ERR" == *"(try 1 of 3)"* ]]'
st_hook "$(st_event a2)"
next_check WP5-2c "at the cap: exit 0, and a red receipt with the try count" \
  '[ $RC -eq 0 ] && [ "$(ck_receipt "\"\(.check) \(.tries) \(.agent_id) \(.head)\"")" = "red 3 a2 $(ck_head)" ] && st_shown "after 3 of 3 tries"'
st_hook "$(st_event a2)"
next_check - "past the cap: still exit 0" '[ $RC -eq 0 ] && [ "$(ck_receipt .tries)" = 4 ]'
st_transcript a8 "$(st_line)" claude-opus-5-6; st_queued a8; rm -f "$STATE/check-7.json"
st_hook "$(st_event a8)"
next_check WP5-1c "queued messages before the prompt: a red check still sends the executor back" \
  '[ $RC -eq 2 ] && [[ "$ERR" == *"The check of issue #7 is red (try 1 of 3)"* ]] && [ "$(ck_receipt .check)" = red ]'
next_check - "and it has its record" \
  '[ "$(DISPATCHES | jq -r "select(.agent_id == \"a8\") | \"\(.role) \(.issue) \(.actual_model) \(.match)\"")" = "executor 7 claude-opus-5-6 true" ]'
st_transcript a4 "$(st_line task=ci-fix)" claude-opus-5-6
printf '%s\n' "PIPELINE_TEST_CMD='bash \"$D/run.sh\"'" 'PIPELINE_NEXT_CHECK_RETRY_MAX="1" # once' > "$D/one"; ck_config "$(cat "$D/one")"
st_hook "$(st_event a4)"
next_check - "a ci-fix is checked too, and the cap comes from the project's config" '[ $RC -eq 0 ] && [ "$(ck_receipt "\"\(.check) \(.tries)\"")" = "red 1" ]'
st_transcript a5 "$(st_line)" claude-opus-5-6
st_hook "$(st_event a5)" PIPELINE_NEXT_CHECK_RETRY_MAX=2
next_check - "a cap in the environment wins over the file" '[ $RC -eq 2 ] && [[ "$ERR" == *"(try 1 of 2)"* ]]'
echo 'exit 0' > "$W/tests/b.sh"; ck_commit "fix: green"; st_hook "$(st_event a5)"
next_check - "a red agent that repaired it: exit 0, a green receipt" '[ $RC -eq 0 ] && [ "$(ck_receipt .check)" = green ]'
next_check - "its loop took two checks, only loops that ended green have a line, and its count starts again" \
  '[ "$(st_loops)" = "s1 a1 7 1,s1 a5 7 2" ] && [ ! -e "$STATE/agent-a5.json" ]'
rm "$STATE/green-loops.jsonl"; mkdir "$STATE/green-loops.jsonl"; st_hook "$(st_event a5)"
next_check - "a loop that cannot be written down changes nothing" \
  '[ $RC -eq 0 ] && [ -z "$OUT$ERR" ] && [ ! -e "$STATE/agent-a5.json" ] && [ "$(ck_receipt .check)" = green ]'
rmdir "$STATE/green-loops.jsonl"; echo '{broken' > "$STATE/agent-a5.json"; st_hook "$(st_event a5)"
next_check - "nor does a count that is broken" '[ $RC -eq 0 ] && [ -z "$OUT$ERR" ] && [ -z "$(st_loops)" ] && [ ! -e "$STATE/agent-a5.json" ]'
echo mismatch > "$D/lock/verify"; st_transcript a6 "$(st_line)" claude-opus-5-6; st_hook "$(st_event a6)" PIPELINE_NEXT_CHECK_RETRY_MAX=3
next_check - "a lock mismatch: exit 2, naming the files and how to restore them" '[ $RC -eq 2 ] && [[ "$ERR" == *"tests/a one.sh"*"tests/b.sh"*"git checkout"* ]]'
for _ in 2 3; do st_hook "$(st_event a6)" PIPELINE_NEXT_CHECK_RETRY_MAX=3; done
next_check - "a file that stays changed uses up the tries: at the cap exit 0, and the receipt says why" \
  '[ $RC -eq 0 ] && st_shown "after 3 of 3 tries" && [ "$(ck_receipt "\"\(.check) \(.reason) \(.tries)\"")" = "red lock-mismatch 3" ]'
for tok in recheck error; do
  echo "$tok" > "$D/lock/verify"; st_transcript "a7$tok" "$(st_line)" claude-opus-5-6; st_hook "$(st_event "a7$tok")"
  next_check - "the lock says $tok: the agent may stop, the user is told, the receipt is not green" '[ $RC -eq 0 ] && st_shown "could not run" && [ "$(ck_receipt .check)" = error ]'
done
rm "$D/lock/verify"

# --- 3: the dispatch record
next_check - "an agent that was sent back twice has one line" '[ "$(DISPATCHES | jq -c "select(.agent_id == \"a2\")" | wc -l)" -eq 1 ]'
ck_project record
st_transcript e1 "$(st_line task=ci-fix attempt=2 reason=keyword-fallback)" claude-opus-5-6; st_hook "$(st_event e1)"
next_check WP5-3a "an executor stop: one line in dispatches.jsonl with every field of the record" \
  '[ $RC -eq 0 ] && [ "$(DISPATCHES | jq -c "del(.ts)")" = "{\"v\":1,\"session\":\"s1\",\"agent_id\":\"e1\",\"role\":\"executor\",\"issue\":7,\"attempt\":2,\"task\":\"ci-fix\",\"reason\":\"keyword-fallback\",\"requested_model\":\"opus\",\"requested_effort\":\"high\",\"actual_model\":\"claude-opus-5-6\",\"actual_effort\":\"high\",\"match\":true}" ] && DISPATCHES | jq -e ".ts | test(\"^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z\$\")" >/dev/null'
for role in acceptance pr-eval repro; do
  st_transcript "r-$role" "$(st_line role="$role")" claude-opus-5-6; st_hook "$(st_event "r-$role" "$role")"
  next_check WP5-3b "a $role stop: a line in dispatches.jsonl, and no check runs" \
    '[ $RC -eq 0 ] && [ -z "$OUT$ERR" ] && [ "$(DISPATCHES | tail -n 1 | jq -r "\"\(.agent_id) \(.role)\"")" = "r-$role $role" ] && [ "$(ck_ran)" -eq 0 ]'
done
st_transcript r0 "PN-DISPATCH v=1 role=repro issue=0 attempt=1 task=repro model=opus effort=high reason=default" claude-opus-5-6; st_hook "$(st_event r0 repro)"
next_check WP5-3g "a repro stop with issue=0 and no worktree: a line in dispatches.jsonl, and nothing is said" \
  '[ $RC -eq 0 ] && [ -z "$OUT$ERR" ] && [ "$(DISPATCHES | tail -n 1 | jq -c "[.agent_id,.role,.issue]")" = "[\"r0\",\"repro\",0]" ]'
# st_match <requested model> <effort> <event effort> [model...]: actual model, effort, match.
st_match() {
  N=$((${N:-0} + 1)); local m="$1" e="$2" h="$3"; shift 3
  st_transcript "m$N" "$(st_line "model=$m" "effort=$e")" "$@"; st_hook "$(st_event "m$N" acceptance "$h")"
  GOT="$(DISPATCHES | tail -n 1 | jq -r '"\(.agent_id) \(.actual_model) \(.actual_effort) \(.match|type) \(.match)"')"
}
st_match opus high high claude-sonnet-5-5
next_check WP5-3c "another model ran: match is false in dispatches.jsonl" '[ "$GOT" = "m$N claude-sonnet-5-5 high boolean false" ]'
st_match opus high medium claude-opus-5-5
next_check WP5-3d "another effort ran: match is false" '[ "$GOT" = "m$N claude-opus-5-5 medium boolean false" ]'
st_match opus high high
next_check WP5-3e "a transcript with no model: match is unknown" '[ "$GOT" = "m$N  high string unknown" ]'
st_match opus high "" claude-opus-5-5
next_check WP5-3f "an event with no effort: match is unknown" '[ "$GOT" = "m$N claude-opus-5-5  string unknown" ]'
st_match fable high high claude-fable-5-2 '<synthetic>'
next_check - "a synthetic entry is not a model" '[ "$GOT" = "m$N claude-fable-5-2 high boolean true" ]'
st_match claude-opus-5-5 high high claude-opus-5-5-20261101
next_check - "a full id matches itself with a date" '[[ "$GOT" == *" true" ]]'
st_match claude-opus-5-5 high high claude-opus-5-6
next_check - "and not another version" '[[ "$GOT" == *" false" ]]'
st_transcript i1 "$(st_line)"; st_hook "$(st_event i1 acceptance | jq -c '.model="claude-opus-5-5"')"
next_check - "with no model in the transcript, the event's model counts" '[ "$(DISPATCHES | tail -n 1 | jq -r "\"\(.actual_model) \(.match)\"")" = "claude-opus-5-5 true" ]'
st_transcript i2 "$(st_line)" claude-opus-5-6
jq -c 'if .type == "user" then .message.content = [{type:"text", text:.message.content}] else . end' "$D/i2.jsonl" > "$D/x" && mv "$D/x" "$D/i2.jsonl"
st_hook "$(st_event i2 acceptance)"
next_check - "a prompt given as text blocks is read too" '[ "$(DISPATCHES | tail -n 1 | jq -r .agent_id)" = i2 ]'
# Many at once, after a line that a killed writer cut short.
printf '{"v":1,"ag' >> "$STATE/dispatches.jsonl"; BEFORE="$(wc -l < "$STATE/dispatches.jsonl")"
for i in $(seq 1 20); do st_transcript "p$i" "$(st_line)" claude-opus-5-6; done
for i in $(seq 1 20); do (st_hook "$(st_event "p$i" acceptance)") & done; wait
next_check - "twenty agents that finish at once: twenty whole lines" \
  '[ "$(tail -n +$((BEFORE + 2)) "$STATE/dispatches.jsonl" | jq -r .agent_id | sort | uniq -c | awk "\$1 == 1" | wc -l)" -eq 20 ]'

# Another writer holds the file's lock until $D/release is there.
python3 -c 'import fcntl, os, sys, time
f = open(sys.argv[1], "a"); fcntl.flock(f, fcntl.LOCK_EX); open(sys.argv[2] + "/held", "w")
while not os.path.exists(sys.argv[2] + "/release"): time.sleep(0.05)' "$STATE/dispatches.jsonl" "$D" &
while [ ! -e "$D/held" ]; do sleep 0.1; done
BEFORE="$(DISPATCHES | wc -l)"; st_transcript q1 "$(st_line)" claude-opus-5-6
(st_hook "$(st_event q1 acceptance)") & sleep 2; DURING="$(DISPATCHES | wc -l)"; touch "$D/release"; wait
next_check - "a hook waits for another that is writing" '[ "$DURING" -eq "$BEFORE" ] && [ "$(DISPATCHES | wc -l)" -eq $((BEFORE + 1)) ]'

# --- events that cannot be used. None may exit 1, hold the agent or leave a green receipt.
ck_project odd
LINES() { DISPATCHES | wc -l; }
st_refused() { # <what> <text the user sees>
  SEEN="$2"
  next_check - "$1: exit 0, the user is told, and no command runs" '[ $RC -eq 0 ] && st_shown "$SEEN" && [ -n "$ERR" ] && [ "$(ck_ran)" -eq 0 ] && [ ! -e "$STATE/check-7.json" ]'
}
N=0
for bad in "Do the task." "PN-DISPATCH role=executor issue=7 worktree=$W" "PN-DISPATCH v=2 role=executor issue=7 worktree=$W" \
  "$(st_line 'issue=7;id')" "$(st_line issue=0)" "$(st_line issue=)" "$(st_line) issue=8"; do
  N=$((N + 1)); st_transcript "b$N" "$bad" claude-opus-5-6; st_hook "$(st_event "b$N")"
  st_refused "no valid dispatch line ($N)" "no valid PN-DISPATCH line"
done
next_check - "and none of them is recorded" '[ "$(LINES)" -eq 0 ]'
st_hook "$(st_event no-such-transcript)"; st_refused "a transcript that is not there" "no valid PN-DISPATCH line"
mkdir -p "$P/.claude/worktrees/plain" "$D/elsewhere"; ln -s "$D/elsewhere" "$P/.claude/worktrees/link"; git -C "$P" worktree add -q "$D/outside" -b feature/out
for bad in "$P" "$P/.claude/worktrees" "$P/.claude/worktrees/plain" "$P/.claude/worktrees/link" "$W/tests" "$D/outside" \
  "$P/.claude/worktrees/../../../outside" .claude/worktrees/wt-7-x "$P/.claude/worktrees/wt-7-gone" ""; do
  N=$((N + 1)); st_transcript "b$N" "$(st_line "worktree=$bad")" claude-opus-5-6; st_hook "$(st_event "b$N")"
  st_refused "the worktree ${bad/#$D/...}" "is not a worktree under"
done
st_transcript c1 "$(st_line)" claude-opus-5-6
st_hook "$(st_event c1 | jq -c 'del(.agent_id)')"; st_refused "an event with no agent_id" "no agent_id"
st_hook 'not json'; st_refused "an event that is not JSON" "could not be read"
st_hook "$(st_event c1 | jq -c '.agent_type = "Explore"')"
next_check - "an agent of another plugin: silent" '[ $RC -eq 0 ] && [ -z "$OUT$ERR" ] && [ "$(ck_ran)" -eq 0 ]'
# A plugin whose check script is broken, and a scratch folder that cannot be made.
ST_PLUG="$T/broken-plugin"; mkdir -p "$ST_PLUG"; cp -a "$PLUG/hooks" "$PLUG/scripts" "$ST_PLUG/"; echo 'exit 1' > "$ST_PLUG/scripts/next-check.sh"
st_hook "$(st_event c1)"; st_refused "a check script that prints nothing" "gave no result"
rm "$ST_PLUG/hooks/subagent_log_utils.py"; st_hook "$(st_event c1)"; st_refused "a missing module" "unexpected error"
ST_PLUG=""
mkdir -p "$STATE"; echo '{broken' > "$STATE/agent-c2.json"; echo 'exit 1' > "$W/tests/b.sh"; ck_commit "test: red"
st_transcript c2 "$(st_line)" claude-opus-5-6; st_hook "$(st_event c2)"
next_check - "a try count that cannot be read: exit 0, the user is told, the receipt is red" '[ $RC -eq 0 ] && st_shown "unexpected error" && [ "$(ck_receipt .check)" = red ]'
rm -rf "$STATE"; echo x > "$STATE"; st_transcript c3 "$(st_line)" claude-opus-5-6; st_hook "$(st_event c3)"
next_check - "a scratch folder that cannot be made: exit 0 and the user is told" '[ $RC -eq 0 ] && st_shown "record was not written" && st_shown "could not run: next-check.sh: cannot write in"'
rm "$STATE"
