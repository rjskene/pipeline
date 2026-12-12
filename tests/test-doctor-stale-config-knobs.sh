#!/bin/bash
set -uo pipefail

# scripts/doctor.sh `stale_config_knobs` check: WARN (never FAIL) on uncommented
# host pipeline.config PIPELINE_* keys that have no example entry and no read
# site under the plugin's scripts/hooks/skills/agents/plugins tree.
#
# Runs against the REAL plugin tree and the REAL pipeline.config.example (the
# fixture project carries no example of its own). Fixture key names are built
# at runtime (P=PIPELINE): a literal token under tests/ would be a
# scripts/check-config-drift.sh UNDOCUMENTED finding. Case (a) doubles as the
# self-literal guard: if any scanned file names the removed key, the scan
# treats it as read and the warn disappears.
#
# Shape mirrors tests/test-doctor-project-root.sh: a temp fixture project, a
# PATH-resident `gh` shim, doctor run with cwd inside the fixture. Only the
# `CHECK: stale_config_knobs` line is under test.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
HELPER="$REPO_ROOT/scripts/doctor.sh"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

if [ ! -f "$HELPER" ]; then
  echo "ERROR: required file not found: $HELPER" >&2
  exit 1
fi

P=PIPELINE
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"

cat > "$TMP/bin/gh" <<'GH'
#!/bin/bash
case "$1 $2" in
  "auth status") exit 0 ;;
  "repo view")   exit 0 ;;
  "label list")  printf '%s\n' "[]" ;;
  *) exit 0 ;;
esac
GH
chmod +x "$TMP/bin/gh"

# Fixture project: a git checkout with a minimal pipeline.config (lines 1-2).
fresh_fx() {
  local fx="$TMP/$1"
  rm -rf "$fx"
  mkdir -p "$fx"
  (
    cd "$fx"
    git init -q
    git config user.email t@t
    git config user.name t
    git commit --allow-empty -q -m init
  ) >/dev/null 2>&1
  printf '%s_REPO="owner/repo"\n%s_BASE_BRANCH="staging"\n' "$P" "$P" > "$fx/pipeline.config"
  echo "$fx"
}

run_helper() {
  local fx="$1"
  (
    cd "$fx"
    unset $(compgen -v PIPELINE_ 2>/dev/null) 2>/dev/null || true
    PATH="$TMP/bin:$PATH" CLAUDE_PLUGIN_ROOT="$fx" bash "$HELPER"
  ) > "$fx/out" 2>&1
}

check_line() { grep -E '^CHECK: stale_config_knobs ' "$1/out" || true; }

# (a) removed tmux knob on line 3 -> warn naming key, line and --fix config.
echo "Case a: removed knob present in host"
FX=$(fresh_fx fx-a)
TMUX_KEY="${P}_TMUX_SESSION"
printf '%s="x"\n' "$TMUX_KEY" >> "$FX/pipeline.config"
run_helper "$FX"
L="$(check_line "$FX")"
if [ -z "$L" ]; then
  fail_msg "a: no 'CHECK: stale_config_knobs' line emitted"
elif grep -qE "status=warn .*$TMUX_KEY \\(line 3\\)" <<<"$L" && grep -qF -- '--fix config' <<<"$L"; then
  pass_msg "a: warn names $TMUX_KEY (line 3) and --fix config"
else
  fail_msg "a: expected warn naming $TMUX_KEY (line 3) + --fix config — if the key is missing, a scanned file under scripts/hooks/skills/agents/plugins names this key; got: $L"
fi
grep -qE '^stale_config_knobs[[:space:]]+warn$' "$FX/out" \
  && pass_msg "a: summary table row is warn" \
  || fail_msg "a: summary table row missing or not warn"

# (b) a key with a literal reader (not in the example) -> not named.
echo "Case b: host-only key with a reader"
FX=$(fresh_fx fx-b)
printf '%s_CAPABILITY_REFUSAL_SOURCES="x"\n' "$P" >> "$FX/pipeline.config"
run_helper "$FX"
L="$(check_line "$FX")"
if [ -n "$L" ] && ! grep -qF "${P}_CAPABILITY_REFUSAL_SOURCES" <<<"$L"; then
  pass_msg "b: read key not named"
else
  fail_msg "b: read key named or no check line: $L"
fi

# (c) a dynamic concat-prefix reader covers the key -> not named.
echo "Case c: key covered by a concat-prefix reader"
FX=$(fresh_fx fx-c)
printf '%s_PRICE_FAKE_MODEL_INPUT=1\n' "$P" >> "$FX/pipeline.config"
run_helper "$FX"
L="$(check_line "$FX")"
if [ -n "$L" ] && ! grep -qF "${P}_PRICE_FAKE_MODEL_INPUT" <<<"$L"; then
  pass_msg "c: prefix-covered key not named"
else
  fail_msg "c: prefix-covered key named or no check line: $L"
fi

# (d) a commented stale line -> not named.
echo "Case d: commented stale line"
FX=$(fresh_fx fx-d)
printf '# %s="x"\n' "$TMUX_KEY" >> "$FX/pipeline.config"
run_helper "$FX"
L="$(check_line "$FX")"
if grep -qE '^CHECK: stale_config_knobs status=pass' <<<"$L"; then
  pass_msg "d: commented stale line ignored (pass)"
else
  fail_msg "d: expected pass, got: $L"
fi

# (e) clean host -> pass.
echo "Case e: clean host"
FX=$(fresh_fx fx-e)
run_helper "$FX"
L="$(check_line "$FX")"
grep -qE '^CHECK: stale_config_knobs status=pass' <<<"$L" \
  && pass_msg "e: clean host passes" \
  || fail_msg "e: expected pass, got: $L"

# (f) several stale keys -> still warn, never fail.
echo "Case f: multiple stale keys"
FX=$(fresh_fx fx-f)
printf '%s="x"\n%s_ZETA_GONE=1\n' "$TMUX_KEY" "$P" >> "$FX/pipeline.config"
run_helper "$FX"
L="$(check_line "$FX")"
if grep -qE '^CHECK: stale_config_knobs status=warn' <<<"$L" \
   && grep -qF "${P}_ZETA_GONE (line 4)" <<<"$L" && grep -qE '^2 stale' <<<"${L#*detail=}"; then
  pass_msg "f: two stale keys -> warn, both counted"
else
  fail_msg "f: expected warn with 2 stale keys, got: $L"
fi
grep -qE '^CHECK: stale_config_knobs status=fail' "$FX/out" \
  && fail_msg "f: stale keys produced status=fail" \
  || pass_msg "f: never status=fail"

# (g) a removed container knob (its family is an allowlist prefix; no reader) -> warn.
echo "Case g: removed container knob"
FX=$(fresh_fx fx-g)
CONTAINER_KEY="${P}_CONTAINER_CMD"
printf '%s=x\n' "$CONTAINER_KEY" >> "$FX/pipeline.config"
run_helper "$FX"
L="$(check_line "$FX")"
if grep -qE "status=warn .*$CONTAINER_KEY \\(line 3\\)" <<<"$L"; then
  pass_msg "g: warn names $CONTAINER_KEY (line 3) — allowlist not consulted"
else
  fail_msg "g: expected warn naming $CONTAINER_KEY (line 3), got: $L"
fi

echo ""
echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
