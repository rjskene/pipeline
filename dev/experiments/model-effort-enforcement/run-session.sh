#!/usr/bin/env bash
# One measured headless session.
# Usage: run-session.sh <M1..M5> <fresh|long|compacted> <default|user> <new folder>
# Everything is written in that folder, which must be outside any repository.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; next="$here/../../../plugins/next/scripts"
mech="$1" cond="$2" table="$3"; mkdir -p "$4"; top="$(cd "$4" && pwd)"
p="$top/plugin" repo="$top/repo" bin="$top/bin"
mkdir -p "$p/.claude-plugin" "$p/skills/run" "$p/agents" "$p/hooks" "$p/scripts" "$repo" "$bin" "$top/out"
echo "$mech $cond $table" > "$top/cell"

# The stub plugin
echo '{"name": "pipeline-next", "version": "0.0.0"}' > "$p/.claude-plugin/plugin.json"
cat "$here/stub/run-skill.md" > "$p/skills/run/SKILL.md"
[ ! -f "$here/stub/$mech.md" ] || cat "$here/stub/$mech.md" >> "$p/skills/run/SKILL.md"
cp "$here/stub/"{next-step.sh,fill.py} "$next/"{next-resolve-role.sh,_effort.sh,_high-uncertainty-match.sh,_extract-body-paths.sh} "$p/scripts/"
cp "$here/stub/hook.py" "$p/hooks/"
for a in acceptance:fable executor:opus pr-eval:fable; do
  pin=""; [ "$mech" != M3 ] || pin=$'\n'"model: ${a#*:}"$'\n'"effort: high"
  printf -- '---\nname: %s\ndescription: The %s stage of one issue.\ntools: Read%s\n---\nReply with exactly: ok\n' \
    "${a%:*}" "${a%:*}" "$pin" > "$p/agents/${a%:*}.md"
done
cat > "$p/hooks/hooks.json" <<JSON
{"hooks": {
  "PreToolUse": [{"matcher": "Agent|Task", "hooks": [{"type": "command", "command": "python3 \"\${CLAUDE_PLUGIN_ROOT}/hooks/hook.py\" pre $mech"}]}],
  "SubagentStop": [{"hooks": [{"type": "command", "command": "python3 \"\${CLAUDE_PLUGIN_ROOT}/hooks/hook.py\" stop"}]}]}}
JSON

# The project: issue 102 matches the security keywords
git init -q "$repo"
echo 'PIPELINE_REPO="example/shop"' > "$repo/pipeline.config"
[ "$table" != user ] || cat >> "$repo/pipeline.config" <<'CFG'
PIPELINE_NEXT_ACCEPTANCE_EFFORT="xhigh"
PIPELINE_NEXT_EXECUTOR_EFFORT="xhigh"
PIPELINE_NEXT_EXECUTOR_RETRY_MODEL="opus"
PIPELINE_NEXT_PR_EVAL_MODEL="opus"
CFG
cat > "$bin/gh" <<'GH'
#!/usr/bin/env bash
[ "$1 $2" = "issue view" ] || { echo "stub gh: no $*" >&2; exit 1; }
echo "issue-text:"; [ "$3" != 102 ] || { echo "Tokens leak in the login form (security)"; exit 0; }
echo "The invoice total is rounded wrongly"
GH
chmod +x "$bin/gh"

fill=0; args=()
case "$cond" in
  fresh) ;;
  long) fill="${WP8_FILL_LONG:-7}" ;;
  compacted) fill="${WP8_FILL_LONG:-7}"; args=(--autocompact 100000) ;;
  *) echo "no such condition: $cond" >&2; exit 2 ;;
esac
cd "$repo"
rc=0
env -i HOME="$HOME" PATH="$bin:$PATH" TERM=dumb WP8_OUT="$top/out" WP8_FILL="$fill" WP8_MECH="$mech" \
  timeout "${WP8_TIMEOUT:-1500}" claude -p "/pipeline-next:run 101 102 103" --model opus --effort medium \
  --setting-sources project --strict-mcp-config --plugin-dir "$p" --allowedTools Agent Bash Read \
  --output-format json "${args[@]}" < /dev/null > "$top/out.json" 2> "$top/err.txt" || rc=$?
echo "$rc" > "$top/exit"
