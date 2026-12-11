#!/bin/bash
# test-lite-plugin-manifest — pipeline-lite (#1628) installs with ZERO hooks,
# zero agents, zero MCP servers and no commands: asserted on BOTH the manifest
# keys and the convention dirs Claude Code auto-discovers without a key. The
# marketplace entry is located BY NAME (not index); plugins[0] stays `pipeline`.
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LITE="$REPO_ROOT/plugins/lite"
MANIFEST="$LITE/.claude-plugin/plugin.json"
MARKETPLACE="$REPO_ROOT/.claude-plugin/marketplace.json"
PASS=0; FAIL=0
assert() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1"; FAIL=$((FAIL+1)); fi; }

py() { python3 -c "$1" "$MANIFEST" "$MARKETPLACE" 2>/dev/null; }

assert "lite manifest exists" "[ -f '$MANIFEST' ]"
assert "lite manifest is valid JSON" \
  "py 'import json,sys; json.load(open(sys.argv[1]))'"
assert "lite manifest name == pipeline-lite" \
  "py 'import json,sys; sys.exit(0 if json.load(open(sys.argv[1])).get(\"name\")==\"pipeline-lite\" else 1)'"
for key in hooks agents mcpServers commands; do
  assert "lite manifest has no '$key' key" \
    "py 'import json,sys; sys.exit(1 if \"$key\" in json.load(open(sys.argv[1])) else 0)'"
done
assert "no plugins/lite/hooks/ dir (auto-discovered)" "[ ! -e '$LITE/hooks' ]"
assert "no plugins/lite/agents/ dir (auto-discovered)" "[ ! -e '$LITE/agents' ]"
assert "no plugins/lite/.mcp.json (auto-discovered)" "[ ! -e '$LITE/.mcp.json' ]"

ENTRY='import json,sys
mp=json.load(open(sys.argv[2]))
e=[p for p in mp.get("plugins",[]) if p.get("name")=="pipeline-lite"]
'
assert "marketplace has exactly one pipeline-lite entry" \
  "py '${ENTRY}sys.exit(0 if len(e)==1 else 1)'"
assert "pipeline-lite entry source == ./plugins/lite" \
  "py '${ENTRY}sys.exit(0 if e and e[0].get(\"source\")==\"./plugins/lite\" else 1)'"
assert "pipeline-lite entry description states mutual exclusivity" \
  "py '${ENTRY}d=(e[0].get(\"description\") or \"\") if e else \"\"; sys.exit(0 if d and \"mutually exclusive\" in d.lower() else 1)'"
assert "pipeline-lite entry name == lite manifest name" \
  "py '${ENTRY}pj=json.load(open(sys.argv[1])); sys.exit(0 if e and e[0].get(\"name\")==pj.get(\"name\") else 1)'"
assert "plugins[0] is still pipeline" \
  "py 'import json,sys; sys.exit(0 if json.load(open(sys.argv[2]))[\"plugins\"][0].get(\"name\")==\"pipeline\" else 1)'"

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
