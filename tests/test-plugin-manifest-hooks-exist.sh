#!/usr/bin/env bash
# test-plugin-manifest-hooks-exist.sh — every hook `command` registered in a
# plugin manifest must resolve to an existing script file.
#
# Hook registrations are loaded once at session start and cached for the life
# of the session. A manifest entry whose script is missing makes the hook
# interpreter exit non-zero (python3/bash exit 2), which DENIES every tool call
# its matcher covers. This guard catches a dangling registration in CI before
# it ships.
#
# Cases:
#   (a) the published .claude-plugin/plugin.json resolves against the repo root;
#       at least one command must be checked (anti-vacuous).
#   (b) plugins/lite/.claude-plugin/plugin.json resolves against
#       plugins/lite (that plugin's CLAUDE_PLUGIN_ROOT); zero hooks passes.
#   (c) hermetic self-test: a fixture manifest naming a script that does not
#       exist MUST be reported (proves the guard can go red).
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

if ! command -v jq >/dev/null 2>&1; then
  echo "ERROR: jq is required" >&2
  exit 1
fi

# check_manifest <manifest> <root> — prints one `MISSING: <cmd>` /
# `UNANCHORED: <cmd>` line per bad command and a final `CHECKED=<n>` line.
# Returns 1 when any command is bad, else 0.
check_manifest() {
  local manifest="$1" root="$2" cmd rel n=0 bad=0 cmds
  if ! cmds="$(jq -r '(.hooks // {}) | to_entries[] | .value[]? | .hooks[]? | .command' "$manifest" 2>/dev/null)"; then
    echo "UNPARSEABLE: $manifest"
    echo "CHECKED=0"
    return 1
  fi
  while IFS= read -r cmd; do
    [ -n "$cmd" ] || continue
    n=$((n + 1))
    rel="$(printf '%s\n' "$cmd" | grep -oE '\$\{CLAUDE_PLUGIN_ROOT\}/[^[:space:]]+' | head -1)"
    if [ -z "$rel" ]; then
      echo "UNANCHORED: $cmd"
      bad=1
      continue
    fi
    rel="${rel#\$\{CLAUDE_PLUGIN_ROOT\}/}"
    if [ ! -f "$root/$rel" ]; then
      echo "MISSING: $cmd"
      bad=1
    fi
  done <<< "$cmds"
  echo "CHECKED=$n"
  [ "$bad" -eq 0 ]
}

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# --- (a) published manifest ---------------------------------------------------
echo "(a) published manifest hook commands resolve under the repo root"
OUT_A="$(check_manifest "$REPO_ROOT/.claude-plugin/plugin.json" "$REPO_ROOT")"
RC_A=$?
if [ "$RC_A" -eq 0 ]; then
  pass_msg "(a) every published hook command resolves to a file"
else
  fail_msg "(a) dangling hook registration(s):"
  printf '%s\n' "$OUT_A" | grep -E '^(MISSING|UNANCHORED):' | sed 's/^/        /'
fi
N_A="$(printf '%s\n' "$OUT_A" | sed -nE 's/^CHECKED=([0-9]+)$/\1/p' | tail -1)"
if [ "${N_A:-0}" -ge 1 ]; then
  pass_msg "(a) checked $N_A command(s) (non-vacuous)"
else
  fail_msg "(a) zero hook commands checked — extractor is vacuous"
fi

# --- (b) lite manifest --------------------------------------------------------
echo "(b) lite manifest hook commands resolve under plugins/lite"
LITE_MANIFEST="$REPO_ROOT/plugins/lite/.claude-plugin/plugin.json"
if [ -f "$LITE_MANIFEST" ]; then
  OUT_B="$(check_manifest "$LITE_MANIFEST" "$REPO_ROOT/plugins/lite")"
  RC_B=$?
  if [ "$RC_B" -eq 0 ]; then
    pass_msg "(b) lite manifest has no dangling hook registration"
  else
    fail_msg "(b) dangling lite hook registration(s):"
    printf '%s\n' "$OUT_B" | grep -E '^(MISSING|UNANCHORED):' | sed 's/^/        /'
  fi
else
  fail_msg "(b) lite manifest not found at $LITE_MANIFEST"
fi

# --- (c) self-test: a missing script must be detected -------------------------
echo "(c) self-test: a registration naming a missing script is reported"
FIX="$WORK/fixture"
mkdir -p "$FIX/.claude-plugin" "$FIX/hooks"
: > "$FIX/hooks/present.sh"
cat > "$FIX/.claude-plugin/plugin.json" <<'JSON'
{
  "name": "fixture",
  "hooks": {
    "PreToolUse": [
      { "matcher": "Bash", "hooks": [
        { "type": "command", "command": "bash ${CLAUDE_PLUGIN_ROOT}/hooks/present.sh" },
        { "type": "command", "command": "python3 ${CLAUDE_PLUGIN_ROOT}/hooks/gone.py" }
      ] }
    ]
  }
}
JSON
OUT_C="$(check_manifest "$FIX/.claude-plugin/plugin.json" "$FIX")"
RC_C=$?
if [ "$RC_C" -ne 0 ] && printf '%s\n' "$OUT_C" | grep -q '^MISSING: .*hooks/gone\.py'; then
  pass_msg "(c) missing script detected"
else
  fail_msg "(c) missing script not detected"
fi
if printf '%s\n' "$OUT_C" | grep -q '^MISSING: .*hooks/present\.sh'; then
  fail_msg "(c) present script falsely reported missing"
else
  pass_msg "(c) present script not reported"
fi

echo ""
echo "================================"
echo "  test-plugin-manifest-hooks-exist: PASS=$PASS FAIL=$FAIL"
echo "================================"
[ "$FAIL" -eq 0 ] || exit 1
