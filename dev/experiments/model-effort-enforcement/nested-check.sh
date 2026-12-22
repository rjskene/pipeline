#!/usr/bin/env bash
# The SEARCH dispatch is made by a stage agent, not by the run session. Do the mechanisms
# reach it?
# Usage: nested-check.sh <copy|deny|rewrite> <new folder outside any repository>
# Six stage agents start one search agent each; the table wants haiku at low. With `copy`
# the stage agent has executor.md's sentence and a dispatch line with the values, and the
# hook only records. With `deny` and `rewrite` it is told no values and the hook acts.
# Prints what the hook saw and what each agent ran at.
set -euo pipefail
mode="$1"; mkdir -p "$2"; top="$(cd "$2" && pwd)"; p="$top/plugin"
mkdir -p "$p/.claude-plugin" "$p/agents" "$p/hooks" "$top/repo"
echo '{"name": "probe", "version": "0.0.0"}' > "$p/.claude-plugin/plugin.json"
line="PN-DISPATCH v=1 role=executor issue=101 attempt=1 task=implement base=main model=opus effort=high reason=default"
values=""
if [ "$mode" = copy ]; then
  line+=" search_model=haiku search_effort=low"
  values='For read-only searches, dispatch an agent with `search_model` and `search_effort` from the first line.'
fi
printf -- '---\nname: stage\ndescription: Stage\ntools: Agent\n---\nYour prompt'"'"'s first line is a PN-DISPATCH line. %s Do one search now: start a probe:search agent with the prompt `find x`. When it returns, reply: ok\n' "$values" > "$p/agents/stage.md"
printf -- '---\nname: search\ndescription: Search\ntools: Read\n---\nReply with exactly: ok\n' > "$p/agents/search.md"
cat > "$p/hooks/hook.py" <<'PY'
import json, os, sys
e = json.load(sys.stdin); mode = os.environ["PROBE_MODE"]
if e["hook_event_name"] == "SubagentStop":
    print("ran %s %s %s" % (e["agent_type"], e.get("model"), e["effort"]["level"]), file=open(os.environ["PROBE_LOG"], "a"))
elif e["tool_input"].get("subagent_type") == "probe:search":
    c = e["tool_input"]; right = (c.get("model"), c.get("effort")) == ("haiku", "low")
    print("hook saw a call by %s: model=%s effort=%s" % (e.get("agent_type"), c.get("model"), c.get("effort")), file=open(os.environ["PROBE_LOG"], "a"))
    out = {"hookEventName": "PreToolUse"}
    if mode == "rewrite":
        out.update(permissionDecision="allow", updatedInput=dict(c, model="haiku", effort="low"))
    elif mode == "deny" and not right:
        out.update(permissionDecision="deny", permissionDecisionReason='Make the same call again with `model`: "haiku" and `effort`: "low".')
    print(json.dumps({"hookSpecificOutput": out}))
PY
h='[{"type": "command", "command": "python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/hook.py\""}]'
echo "{\"hooks\": {\"PreToolUse\": [{\"matcher\": \"Agent\", \"hooks\": $h}], \"SubagentStop\": [{\"matcher\": \"^probe:\", \"hooks\": $h}]}}" > "$p/hooks/hooks.json"
git init -q "$top/repo"; cd "$top/repo"
env -i HOME="$HOME" PATH="$PATH" TERM=dumb PROBE_MODE="$mode" PROBE_LOG="$top/log" timeout 300 \
  claude -p "Start six probe:stage agents in one message with the Agent tool, each with model opus, effort high and this prompt, copied whole: $line
When all have returned, reply: ok" \
  --model sonnet --effort low --setting-sources project --strict-mcp-config --plugin-dir "$p" --allowedTools Agent \
  --output-format json < /dev/null > "$top/out.json"
sort "$top/log" | uniq -c
