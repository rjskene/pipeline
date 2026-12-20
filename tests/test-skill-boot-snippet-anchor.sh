#!/bin/bash
set -uo pipefail

# Regression test for #810: the ## Boot snippet must locate
# scripts/_resolve-plugin-root.sh via a var-INDEPENDENT anchor (the plugin
# cache glob), NOT via `${CLAUDE_PLUGIN_ROOT:-.}/scripts/...` which is
# chicken-and-egg — when CLAUDE_PLUGIN_ROOT is unset that collapses to
# `./scripts/...` in the consumer cwd, which does not exist, so the
# self-resolve silently no-ops.
#
# IMPORTANT (keep in sync): the `source` line of the canonical snippet keeps a
# LITERAL `_resolve-plugin-root.sh` on it (the directory is a variable PREFIX,
# not the whole path) so it still matches the contract regex
# `source [^ ]*_resolve-plugin-root\.sh` enforced by
# tests/test-skills-source-resolver.sh and tests/test-skill-bash-blocks-self-resolve.sh.
#
# Three assertions:
#  (A) static: no plugin-root SKILL.md Boot block contains the
#      `${CLAUDE_PLUGIN_ROOT:-.}/scripts/_resolve-plugin-root.sh` form, and
#      every one references the cache-glob anchor path.
#  (C) static: every Boot block still matches `source [^ ]*_resolve-plugin-root\.sh`
#      (the existing source-resolver contract — must not regress).
#  (B) hermetic exec: the canonical snippet, run with CLAUDE_PLUGIN_ROOT
#      unset from a cwd that has NO ./scripts, still finds and sources a
#      resolver placed under a fake plugin cache; and a decoy
#      PIPELINE_PLUGIN_CACHE_DIR is IGNORED (location-only bootstrap is
#      hardcoded to ${HOME}/.claude/plugins/cache/claude-pipeline/pipeline).
#  (E) #1292 static: every Boot block carries the local-plugin anchor line,
#      ORDERED after the ${CLAUDE_PLUGIN_ROOT:+…} seed and before the
#      claude-pipeline-local cache glob (ordering, not mere presence).
#  (F) #1679/#1714 static: every Boot block carries the empty-default pin line
#      PIPELINE_PLUGIN_ROOT_PIN="${PIPELINE_PLUGIN_ROOT_PIN:-}" directly after the
#      ${CLAUDE_PLUGIN_ROOT:+…} seed, and every Boot block is byte-identical to
#      the canonical one (skills/evaluate-issue-plan/SKILL.md), which run_snippet
#      executes.
#  (G) #1724/#1714 static: the line directly after the pin line is a `#` comment
#      naming `skills/` and `CLAUDE_PLUGIN_ROOT wins`, with no `placeholder` /
#      `Replace` wording (the pin is optional; the fence runs as-is).
#  (H) #1714 static: the Boot resolver `source` line ends `2>&1 || true` and
#      carries no `2>/dev/null`, so the resolver's stderr NOTE reaches the agent.
#  B6 #1714 hermetic: a pin below the highest cached version surfaces the
#      resolver NOTE on the fence's STDOUT (caller discards stderr).

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$SCRIPT_DIR/.."

# #1292: byte-identical anchor line every Boot fence must carry. Single-quoted
# literal (the line is full of regex metacharacters) matched with `grep -F`.
ANCHOR='_cpr_dir="${_cpr_dir:-$([ "${PIPELINE_USE_LOCAL_PLUGIN:-}" = true ] && git rev-parse --show-toplevel 2>/dev/null | sed '"'"'s|$|/|'"'"')}"'

# #1679/#1714: the Boot pin line — an empty default, so the fence runs correctly
# as-is and a pin pre-set via env or pipeline.config survives.
PIN_LINE='PIPELINE_PLUGIN_ROOT_PIN="${PIPELINE_PLUGIN_ROOT_PIN:-}"'

# Canonical Boot block: CLAUDE_PLUGIN_ROOT seed through the resolver source line.
boot_block() {
  awk '/_cpr_dir="\$\{CLAUDE_PLUGIN_ROOT:\+/{p=1} p{print} /^source "\$\{_cpr_dir\}scripts\/_resolve-plugin-root\.sh"/{exit}' "$1"
}
CANON_BLOCK="$(boot_block "$REPO_ROOT/skills/evaluate-issue-plan/SKILL.md")"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

SKILLS=$(find "$REPO_ROOT/skills" -maxdepth 2 -name SKILL.md | sort)

# (A)+(C) static checks against each Boot block (first 30 lines is the Boot region).
for skill_md in $SKILLS; do
  rel="${skill_md#$REPO_ROOT/}"
  head30="$(head -n 30 "$skill_md")"
  # (A) Must NOT use the chicken-and-egg form.
  if printf '%s' "$head30" | grep -qE '\$\{CLAUDE_PLUGIN_ROOT:-\.\}/scripts/_resolve-plugin-root\.sh'; then
    fail_msg "$rel still uses chicken-and-egg \${CLAUDE_PLUGIN_ROOT:-.}/scripts/_resolve-plugin-root.sh"
  else
    pass_msg "$rel has no chicken-and-egg resolver form"
  fi
  # (A) Must reference the cache-glob anchor.
  if printf '%s' "$head30" | grep -q 'plugins/cache/claude-pipeline/pipeline'; then
    pass_msg "$rel references the plugin-cache anchor"
  else
    fail_msg "$rel does NOT reference the plugin-cache anchor"
  fi
  # (C) Must still match the source-resolver contract regex (DO NOT regress).
  if printf '%s' "$head30" | grep -qE 'source [^ ]*_resolve-plugin-root\.sh'; then
    pass_msg "$rel Boot matches 'source [^ ]*_resolve-plugin-root.sh' contract regex"
  else
    fail_msg "$rel Boot does NOT match the source-resolver contract regex"
  fi
  # (D) #878: must reference the local-marketplace cache glob (preferred to LOCATE
  # the resolver, ahead of the published claude-pipeline glob), so the very first
  # resolver sourced on a dogfood host is the live one — not the stale published copy.
  if printf '%s' "$head30" | grep -q 'plugins/cache/claude-pipeline-local/pipeline'; then
    pass_msg "$rel references the local-marketplace cache anchor (#878)"
  else
    fail_msg "$rel does NOT reference the local-marketplace cache anchor (#878)"
  fi
  # (E) #1292: must carry the local-plugin anchor line, and carry it AFTER the
  # ${CLAUDE_PLUGIN_ROOT:+…} seed but BEFORE the local-marketplace cache glob —
  # otherwise the knob cannot beat a stale cache copy.
  anchor_ln="$(printf '%s\n' "$head30" | grep -nF -- "$ANCHOR" | head -1 | cut -d: -f1)"
  seed_ln="$(printf '%s\n' "$head30" | grep -n 'CLAUDE_PLUGIN_ROOT:+' | head -1 | cut -d: -f1)"
  glob_ln="$(printf '%s\n' "$head30" | grep -n 'plugins/cache/claude-pipeline-local/pipeline' | head -1 | cut -d: -f1)"
  if [ -n "$anchor_ln" ] && [ -n "$seed_ln" ] && [ -n "$glob_ln" ] &&
     [ "$anchor_ln" -gt "$seed_ln" ] && [ "$anchor_ln" -lt "$glob_ln" ]; then
    pass_msg "$rel carries the local-plugin anchor ahead of the cache globs (#1292)"
  else
    fail_msg "$rel does NOT carry the local-plugin anchor ahead of the cache globs (#1292)"
  fi
  # (F) #1679: the pin line sits directly after the seed.
  pin_ln="$(printf '%s\n' "$head30" | grep -nxF -- "$PIN_LINE" | head -1 | cut -d: -f1)"
  if [ -n "$pin_ln" ] && [ -n "$seed_ln" ] && [ "$pin_ln" -eq $((seed_ln + 1)) ]; then
    pass_msg "$rel carries the plugin-root pin line directly after the seed (#1679)"
  else
    fail_msg "$rel does NOT carry the plugin-root pin line directly after the seed (#1679)"
  fi
  # (G) #1724/#1714: the line after the pin is a comment naming what the optional
  # pin holds (absolute dir holding skills/) — no placeholder/Replace wording.
  if [ -n "$pin_ln" ]; then
    after_pin="$(printf '%s\n' "$head30" | sed -n "$((pin_ln + 1))p")"
  else
    after_pin=""
  fi
  if [ "${after_pin#\#}" != "$after_pin" ] &&
     printf '%s' "$after_pin" | grep -qF 'skills/' &&
     printf '%s' "$after_pin" | grep -qF 'CLAUDE_PLUGIN_ROOT wins' &&
     ! printf '%s' "$after_pin" | grep -qF 'placeholder' &&
     ! printf '%s' "$after_pin" | grep -qF 'Replace'; then
    pass_msg "$rel carries the optional-pin comment after the pin line (#1724/#1714)"
  else
    fail_msg "$rel does NOT carry the optional-pin comment after the pin line (#1724/#1714)"
  fi
  # (H) #1714: the resolver source line surfaces stderr (2>&1), never discards it.
  src_line="$(printf '%s\n' "$head30" | grep -E '^source "\$\{_cpr_dir\}scripts/_resolve-plugin-root\.sh"' | head -1)"
  if [ -n "$src_line" ] && [ "${src_line% 2>&1 || true}" != "$src_line" ] &&
     [ "${src_line#*2>/dev/null}" = "$src_line" ]; then
    pass_msg "$rel Boot resolver source line ends '2>&1 || true' (#1714)"
  else
    fail_msg "$rel Boot resolver source line does not end '2>&1 || true' or still has 2>/dev/null (#1714)"
  fi
  # (F) #1679: Boot block byte-identical to the canonical block run_snippet executes.
  if [ -n "$CANON_BLOCK" ] && [ "$(boot_block "$skill_md")" = "$CANON_BLOCK" ]; then
    pass_msg "$rel Boot block is byte-identical to the canonical block"
  else
    fail_msg "$rel Boot block differs from skills/evaluate-issue-plan/SKILL.md"
  fi
done

# (B) hermetic exec of the canonical snippet.
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
FAKE_HOME="$TMP/home"
CACHE="$FAKE_HOME/.claude/plugins/cache/claude-pipeline/pipeline/0.99.0/scripts"
mkdir -p "$CACHE"
cat > "$CACHE/_resolve-plugin-root.sh" <<'RESOLVER'
export CLAUDE_PLUGIN_ROOT="RESOLVED_OK"
RESOLVER
CWD="$TMP/consumer"   # consumer cwd with NO ./scripts
mkdir -p "$CWD"

run_snippet() {  # args: 1=extra env assignments evaluated before the snippet, 2=cwd (default $CWD),
                 #       3=pin value exported as PIPELINE_PLUGIN_ROOT_PIN (default: empty)
  local block="$CANON_BLOCK"
  (
    cd "${2:-$CWD}"
    export HOME="$FAKE_HOME"
    unset CLAUDE_PLUGIN_ROOT PIPELINE_PLUGIN_ROOT_PIN
    export PIPELINE_PLUGIN_ROOT_PIN="${3:-}"   # #1714: block runs byte-for-byte
    unset PIPELINE_USE_LOCAL_PLUGIN   # keep B1/B2/B3 hermetic if the knob leaks in
    eval "$1"
    # canonical Boot block extracted from skills/evaluate-issue-plan/SKILL.md
    eval "$block"
    printf '%s' "${CLAUDE_PLUGIN_ROOT:-UNRESOLVED}"
  )
}

# B1: resolves via cache glob when CLAUDE_PLUGIN_ROOT unset + cwd has no ./scripts.
if [ "$(run_snippet ':')" = "RESOLVED_OK" ]; then
  pass_msg "canonical snippet sources resolver via cache glob (var unset, no ./scripts)"
else
  fail_msg "canonical snippet failed to source resolver (got '$(run_snippet ':')')"
fi

# B2: PIPELINE_PLUGIN_CACHE_DIR is deliberately IGNORED by the location-only snippet.
DECOY="$TMP/decoy/scripts"; mkdir -p "$DECOY"
cat > "$DECOY/_resolve-plugin-root.sh" <<'DECOYR'
export CLAUDE_PLUGIN_ROOT="DECOY_WINS"
DECOYR
if [ "$(run_snippet "export PIPELINE_PLUGIN_CACHE_DIR=$TMP/decoy")" = "RESOLVED_OK" ]; then
  pass_msg "snippet ignores PIPELINE_PLUGIN_CACHE_DIR (location-only bootstrap hardcodes \${HOME} cache)"
else
  fail_msg "snippet unexpectedly honored PIPELINE_PLUGIN_CACHE_DIR"
fi

# B3 (#878): when BOTH a local-marketplace and a published resolver are present,
# the snippet LOCATES the local-marketplace one (dogfood live tree), not the
# stale published copy. Place a distinct resolver under the local-marketplace
# cache glob; B1's published resolver (RESOLVED_OK) must lose.
LOCAL_CACHE="$FAKE_HOME/.claude/plugins/cache/claude-pipeline-local/pipeline/0.99.0/scripts"
mkdir -p "$LOCAL_CACHE"
cat > "$LOCAL_CACHE/_resolve-plugin-root.sh" <<'LOCALR'
export CLAUDE_PLUGIN_ROOT="LOCAL_WINS"
LOCALR
if [ "$(run_snippet ':')" = "LOCAL_WINS" ]; then
  pass_msg "snippet prefers local-marketplace cache glob over published (#878)"
else
  fail_msg "snippet did NOT prefer local-marketplace glob (got '$(run_snippet ':')')"
fi

# B4 (#1292): with PIPELINE_USE_LOCAL_PLUGIN=true and a cwd inside a git
# checkout, the snippet anchors on that checkout's toplevel — beating BOTH cache
# globs — so a `--plugin-dir` session with no (or a stale) cache still sources
# the LIVE resolver.
GITREPO="$TMP/localcheckout"
mkdir -p "$GITREPO/scripts"
cat > "$GITREPO/scripts/_resolve-plugin-root.sh" <<'GITR'
export CLAUDE_PLUGIN_ROOT="LOCAL_PLUGIN_WINS"
GITR
git init -q "$GITREPO" >/dev/null 2>&1
if [ "$(run_snippet "export PIPELINE_USE_LOCAL_PLUGIN=true" "$GITREPO")" = "LOCAL_PLUGIN_WINS" ]; then
  pass_msg "snippet anchors on the local checkout when PIPELINE_USE_LOCAL_PLUGIN=true (#1292)"
else
  fail_msg "snippet did NOT anchor on the local checkout with the knob set (got '$(run_snippet "export PIPELINE_USE_LOCAL_PLUGIN=true" "$GITREPO")')"
fi

# B4 negative twin: same git cwd, knob UNSET — the anchor must stay inert and the
# local-marketplace cache glob must still win (proves the anchor is knob-gated).
if [ "$(run_snippet ':' "$GITREPO")" = "LOCAL_WINS" ]; then
  pass_msg "anchor is knob-gated: knob unset in a git cwd still resolves via the cache glob (#1292)"
else
  fail_msg "anchor fired without the knob (got '$(run_snippet ':' "$GITREPO")')"
fi

# B5 (#1679): an env-set pin makes the cache-located resolver pick the
# pinned (lower) version. Fresh fake HOME; both versions carry the REAL resolver.
PIN_HOME="$TMP/pinhome"
PIN_CACHE="$PIN_HOME/.claude/plugins/cache/claude-pipeline/pipeline"
for v in 0.25.6 0.26.0; do
  mkdir -p "$PIN_CACHE/$v/scripts"
  cp "$REPO_ROOT/scripts/_resolve-plugin-root.sh" "$PIN_CACHE/$v/scripts/"
done
B5="$(run_snippet "export HOME=$PIN_HOME" "$CWD" "$PIN_CACHE/0.25.6" 2>/dev/null)"
if [ "${B5##*/}" = "0.25.6" ]; then
  pass_msg "B5: env-set pin resolves to the pinned lower version (#1679)"
else
  fail_msg "B5: env-set pin did not win (got '$B5')"
fi

# B5 negative twin: fence as-is (empty pin) — no pin applies and the highest
# cached version resolves (not UNRESOLVED).
B5N="$(run_snippet "export HOME=$PIN_HOME" "$CWD" 2>/dev/null)"
if [ "${B5N##*/}" = "0.26.0" ]; then
  pass_msg "B5 twin: as-is (empty pin) falls through to 0.26.0 (#1679/#1714)"
else
  fail_msg "B5 twin: as-is (empty pin) did not fall through to 0.26.0 (got '$B5N')"
fi

# B6 (#1714): the resolver's NOTE (stderr) reaches the fence's STDOUT via 2>&1.
# The caller discards stderr, so the NOTE can only arrive through the fence.
B6="$(run_snippet "export HOME=$PIN_HOME" "$CWD" "$PIN_CACHE/0.25.6" 2>/dev/null)"
case "$B6" in
  *"NOTE: plugin root pinned to 0.25.6; newer cached version 0.26.0 present"*)
    pass_msg "B6: pin NOTE surfaces on the fence's stdout (#1714)" ;;
  *)
    fail_msg "B6: pin NOTE absent from the fence's stdout (got '$B6')" ;;
esac

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
