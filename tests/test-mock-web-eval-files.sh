#!/bin/bash
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PASS=0; FAIL=0
pass_msg(){ echo "  PASS: $1"; PASS=$((PASS+1)); }
fail_msg(){ echo "  FAIL: $1"; FAIL=$((FAIL+1)); }
assert(){ if eval "$2"; then pass_msg "$1"; else fail_msg "$1"; fi; }

# Group 1 — file existence
assert "mock-web-eval/target/index.html exists"     "[ -f '$REPO_ROOT/mock-web-eval/target/index.html' ]"
assert "mock-web-eval/target/app.js exists"         "[ -f '$REPO_ROOT/mock-web-eval/target/app.js' ]"
assert "mock-web-eval/target/style.css exists"      "[ -f '$REPO_ROOT/mock-web-eval/target/style.css' ]"

# Group 2 — index.html declares the three interaction regions
IDX="$REPO_ROOT/mock-web-eval/target/index.html"
assert "index has toggle button"        "grep -q 'id=\"toggle-btn\"' '$IDX'"
assert "index has toggle panel"         "grep -q 'id=\"toggle-panel\"' '$IDX'"
assert "index has toggle indicator"     "grep -q 'id=\"toggle-indicator\"' '$IDX'"
assert "index has echo form"            "grep -q 'id=\"echo-form\"' '$IDX'"
assert "index has echo input"           "grep -q 'id=\"echo-input\"' '$IDX'"
assert "index has echo output"          "grep -q 'id=\"echo-output\"' '$IDX'"
assert "index has list root"            "grep -q 'id=\"item-list\"' '$IDX'"
assert "index has list add button"      "grep -q 'id=\"item-add\"' '$IDX'"
assert "index loads app.js"             "grep -q 'src=\"app.js\"' '$IDX'"
assert "index loads style.css"          "grep -q 'href=\"style.css\"' '$IDX'"

# Group 3 — app.js wires the three interactions
APP="$REPO_ROOT/mock-web-eval/target/app.js"
assert "app.js binds toggle-btn click"   "grep -qE 'toggle-btn.*addEventListener|getElementById..toggle-btn..\..*addEventListener' '$APP'"
assert "app.js flips toggle-panel hidden" "grep -q 'toggle-panel' '$APP' && grep -q 'hidden' '$APP'"
assert "app.js flips indicator class"     "grep -q 'toggle-indicator' '$APP' && grep -qE 'classList\.(toggle|add|remove)' '$APP'"
assert "app.js binds echo-form submit"    "grep -q 'echo-form' '$APP' && grep -q 'submit' '$APP'"
assert "app.js writes to echo-output"     "grep -q 'echo-output' '$APP'"
assert "app.js binds item-add"            "grep -q 'item-add' '$APP'"
assert "app.js mutates item-list"         "grep -q 'item-list' '$APP' && grep -qE 'appendChild|insertAdjacentHTML' '$APP'"
assert "app.js supports list item remove" "grep -qE 'removeChild|\.remove\(' '$APP'"
assert "app.js <= 100 lines"              "[ \"\$(wc -l < '$APP')\" -le 100 ]"

# Group 4 — style.css indicator states
CSS="$REPO_ROOT/mock-web-eval/target/style.css"
assert "style.css defines .indicator.off"  "grep -qE '\.indicator\.off' '$CSS'"
assert "style.css defines .indicator.on"   "grep -qE '\.indicator\.on' '$CSS'"
assert "style.css off has background"      "_gq=\"\$(grep -A2 '\.indicator\.off' '$CSS')\" && grep -qE 'background(-color)?' <<<\"\$_gq\""
assert "style.css on has background"       "_gq=\"\$(grep -A2 '\.indicator\.on' '$CSS')\" && grep -qE 'background(-color)?' <<<\"\$_gq\""

# Group 4b — style.css #item-add button restyle (#254)
assert "style.css defines #item-add selector"     "grep -qE '#item-add[[:space:]]*\\{' '$CSS'"
assert "style.css #item-add has green background" "_gq=\"\$(awk '/#item-add[[:space:]]*\\{/,/\\}/' '$CSS')\" && grep -qiE 'background(-color)?:[[:space:]]*#16a34a' <<<\"\$_gq\""
assert "style.css #item-add has white color"      "_gq=\"\$(awk '/#item-add[[:space:]]*\\{/,/\\}/' '$CSS')\" && grep -qiE 'color:[[:space:]]*(#fff|#ffffff|white)' <<<\"\$_gq\""
assert "style.css #item-add has border-radius 8px" "_gq=\"\$(awk '/#item-add[[:space:]]*\\{/,/\\}/' '$CSS')\" && grep -qE 'border-radius:[[:space:]]*8px' <<<\"\$_gq\""
assert "style.css #item-add has padding"          "_gq=\"\$(awk '/#item-add[[:space:]]*\\{/,/\\}/' '$CSS')\" && grep -qE 'padding:[[:space:]]*8px[[:space:]]+16px' <<<\"\$_gq\""
assert "style.css #item-add has border:none/0"    "_gq=\"\$(awk '/#item-add[[:space:]]*\\{/,/\\}/' '$CSS')\" && grep -qE 'border:[[:space:]]*(none|0)' <<<\"\$_gq\""
assert "style.css defines #item-add:hover"        "grep -qE '#item-add:hover[[:space:]]*\\{' '$CSS'"
assert "style.css #item-add:hover has darker green" "_gq=\"\$(awk '/#item-add:hover[[:space:]]*\\{/,/\\}/' '$CSS')\" && grep -qiE 'background(-color)?:[[:space:]]*#15803d' <<<\"\$_gq\""

# Group 5 — gitignore excludes host UID/GID env file
GI="$REPO_ROOT/.gitignore"
assert ".gitignore excludes mock-web-eval/target/.env.mock-web-eval" "grep -qE '^/?mock-web-eval/target/\.env\.mock-web-eval\$' '$GI'"

# Group 9 — counter section
assert "index has counter section"      "grep -q 'id=\"counter-section\"' '$IDX'"
assert "index has counter inc button"   "grep -q 'id=\"counter-inc\"' '$IDX'"
assert "index has counter dec button"   "grep -q 'id=\"counter-dec\"' '$IDX'"
assert "index has counter value span"   "grep -q 'id=\"counter-value\"' '$IDX'"
assert "counter value has aria-live=polite" "grep -E 'id=\"counter-value\"[^>]*aria-live=\"polite\"|aria-live=\"polite\"[^>]*id=\"counter-value\"' '$IDX' >/dev/null"
assert "app.js binds counter-inc click" "grep -q 'counter-inc' '$APP' && grep -qE 'counter-inc.*addEventListener|getElementById..counter-inc..\..*addEventListener' '$APP'"
assert "app.js binds counter-dec click" "grep -q 'counter-dec' '$APP' && grep -qE 'counter-dec.*addEventListener|getElementById..counter-dec..\..*addEventListener' '$APP'"
assert "app.js writes counter-value"    "grep -q 'counter-value' '$APP'"
assert "style.css defines #counter-section flex" "_gq=\"\$(grep -A3 '#counter-section' '$CSS')\" && grep -qE 'display:\s*flex' <<<\"\$_gq\""
assert "style.css styles #counter-value"          "grep -qE '#counter-value' '$CSS'"
assert "index has counter reset button"  "grep -q 'id=\"counter-reset\"' '$IDX'"
assert "index counter reset has style hook class" "grep -qE 'id=\"counter-reset\"[^>]*class=\"[^\"]*counter-reset[^\"]*\"|class=\"[^\"]*counter-reset[^\"]*\"[^>]*id=\"counter-reset\"' '$IDX'"
assert "app.js wires counter-reset to zero" "grep -q 'counter-reset' '$APP' && grep -qE 'counterValue\.textContent\s*=\s*.0.' '$APP'"

# Group 10 — footer
assert "index has page-footer"            "grep -q 'id=\"page-footer\"' '$IDX'"
assert "index has build-timestamp span"   "grep -q 'id=\"build-timestamp\"' '$IDX'"
assert "app.js sets build-timestamp"      "grep -q 'build-timestamp' '$APP' && grep -qE 'toLocaleString|toISOString' '$APP'"
assert "app.js prefixes Built:"           "grep -qE \"Built:\" '$APP'"
assert "style.css styles #page-footer"   "grep -qE '#page-footer[[:space:]]*\\{' '$CSS'"
assert "footer has top border"            "_gq=\"\$(grep -A4 '#page-footer' '$CSS')\" && grep -qE 'border-top' <<<\"\$_gq\""
assert "footer has muted color"           "_gq=\"\$(grep -A6 '#page-footer' '$CSS')\" && grep -qE 'color:[[:space:]]*#[0-9a-fA-F]{3,6}|color:[[:space:]]*(gray|grey|dimgray)' <<<\"\$_gq\""

# Group 11 — .mcp.json Playwright MCP wiring
MCP="$REPO_ROOT/.mcp.json"
assert ".mcp.json exists at repo root"           "[ -f \"$MCP\" ]"
assert ".mcp.json is valid JSON"                  "jq empty <\"$MCP\" 2>/dev/null"
assert ".mcp.json registers playwright server"    "jq -e .mcpServers.playwright <\"$MCP\" >/dev/null"
assert ".mcp.json playwright command is npx"      "_gq=\"\$(jq -er .mcpServers.playwright.command <\"$MCP\")\" && grep -qx npx <<<\"\$_gq\""
assert ".mcp.json playwright args include @playwright/mcp" \
  "_gq=\"\$(jq -r .mcpServers.playwright.args[] <\"$MCP\")\" && grep -q @playwright/mcp <<<\"\$_gq\""
assert ".mcp.json pins @playwright/mcp to 0.0.75 (matches Dockerfile)" \
  "_gq=\"\$(jq -r .mcpServers.playwright.args[] <\"$MCP\")\" && grep -q @playwright/mcp@0.0.75 <<<\"\$_gq\""
PCFG="$REPO_ROOT/pipeline.config.example"
assert "pipeline.config.example exists"                   "[ -f \"$PCFG\" ]"
assert "pipeline.config.example PIPELINE_SYNC_FILES contains .mcp.json" \
  "grep -E '^PIPELINE_SYNC_FILES=\"[^\"]*\.mcp\.json' \"$PCFG\""

echo ""
echo "================================"
echo "  PASS=$PASS FAIL=$FAIL"
echo "================================"
[ "$FAIL" -eq 0 ] || exit 1
