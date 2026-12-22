#!/bin/bash
# test-next-build — scripts/build-next-plugin.sh and what it assembles under
# plugins/next/ (WP1 cases 1 and 2): fresh and stale builds, the closure of the
# copied files, the hooks file, and the hand-written replacements.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
EXEMPT="$REPO_ROOT/tests/fixtures/next-wp1/closure-exempt.psv"
source "$REPO_ROOT/tests/lib/next-assert.sh"
source "$REPO_ROOT/tests/lib/next-repo.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

# --- the build ----------------------------------------------------------------------
next_check WP1-1a "a fresh checkout: --check exits 0" \
  'bash "$REPO_ROOT/scripts/build-next-plugin.sh" --check >/dev/null'
next_check WP1-1b "the version-alignment test passes" \
  'bash "$REPO_ROOT/tests/test-plugin-versions-aligned.sh" >/dev/null 2>&1'

# A copy of what the build reads and writes, so that it can be broken.
SB="$T/sandbox"; mkdir -p "$SB/plugins"
cp -a "$REPO_ROOT/scripts" "$REPO_ROOT/hooks" "$SB/"; cp -a "$NEXT" "$SB/plugins/next"
build() { OUT="$(bash "$SB/scripts/build-next-plugin.sh" "$@" 2>&1)"; RC=$?; }
echo '# drift' >> "$SB/scripts/plan-waves.sh"
build --check
next_check WP1-1c "an edited copy source: STALE: <dest>, exit 1" \
  '[ $RC -eq 1 ] && grep -qx "STALE: scripts/plan-waves.sh" <<<"$OUT"'
next_check - "an edited copy source names no other copy" '[ "$(grep -c ^STALE: <<<"$OUT")" -eq 1 ]'
build
next_check - "a rebuild takes the edit in" \
  '[ $RC -eq 0 ] && cmp -s "$SB/scripts/plan-waves.sh" "$SB/plugins/next/scripts/plan-waves.sh"'
echo '# drift' >> "$SB/scripts/usage-gate.sh"; build --check
next_check - "a renamed copy is stale under its own name" 'grep -qx "STALE: scripts/_usage-gate-core.sh" <<<"$OUT"'
build
next_check - "a build never writes a hand-written file" \
  '(cd "$NEXT" && find . -type f | grep -vxFf <(sed "s|^|./|" .assembled; echo ./.assembled) | while read -r f; do cmp -s "$f" "$SB/plugins/next/$f" || exit 1; done)'
echo old > "$SB/plugins/next/scripts/retired.sh"
printf '%s\n' scripts/retired.sh scripts/usage-gate.sh >> "$SB/plugins/next/.assembled"; build --check
next_check - "a ledger entry no longer copied is stale" '[ $RC -eq 1 ] && grep -qx "STALE: scripts/retired.sh" <<<"$OUT"'
build
next_check - "a build prunes it, and keeps one that became hand-written" \
  '[ ! -e "$SB/plugins/next/scripts/retired.sh" ] && [ -f "$SB/plugins/next/scripts/usage-gate.sh" ]'
rm "$SB/scripts/await-pr-checks.sh"; build
next_check - "a missing source: exit 2" '[ $RC -eq 2 ] && grep -qx "MISSING-SOURCE: scripts/await-pr-checks.sh" <<<"$OUT"'
cp "$REPO_ROOT/scripts/await-pr-checks.sh" "$SB/scripts/"
sed -i 's#^ASSEMBLY=(#&\n  "scripts/usage-gate.sh|scripts/usage-gate.sh"#' "$SB/scripts/build-next-plugin.sh"; build
next_check - "an entry that targets a hand-written file: exit 2" '[ $RC -eq 2 ] && grep -q "^HAND-WRITTEN: scripts/usage-gate.sh" <<<"$OUT"'

# --- the closure ----------------------------------------------------------------------
# closure ROOT NEXT EXEMPT — one line per name a copied file mentions that exists in
# ROOT's scripts/ or hooks/ and is neither under NEXT nor properly exempt.
closure() {
  python3 - "$@" <<'PY'
import os, re, sys
root, nxt, exempt_file = sys.argv[1:]
def names(base):
    return {f for d in ("scripts", "hooks") for _, _, fs in os.walk(os.path.join(base, d))
            for f in fs if f.endswith((".sh", ".py"))}
known, shipped = names(root), names(nxt)
exempt = {}
for line in open(exempt_file):
    if line.strip() and not line.startswith("#"):
        name, where, reason = line.rstrip("\n").split("|")
        if not reason: print("NO-REASON:", name)
        exempt.setdefault(name, set()).add(where)
for rel in open(os.path.join(nxt, ".assembled")).read().split():
    if not os.path.isfile(os.path.join(nxt, rel)):
        print("NOT-BUILT:", rel); continue
    for n, line in enumerate(open(os.path.join(nxt, rel)), 1):
        for name in set(re.findall(r"[A-Za-z0-9_][A-Za-z0-9_.-]*\.(?:sh|py)\b", line)):
            if name not in known or name in shipped: continue
            where = exempt.get(name, set())
            if rel in where or ("comment" in where and line.lstrip().startswith("#")): continue
            print("MISSING: %s (%s:%d)" % (name, rel, n))
PY
}
OUT="$(closure "$REPO_ROOT" "$NEXT" "$EXEMPT")"; RC=$?
[ -z "$OUT" ] || printf '%s\n' "$OUT"
next_check WP1-1d "the closure of the copied files is shipped or exempt" '[ $RC -eq 0 ] && [ -z "$OUT" ]'
rm "$SB/plugins/next/scripts/_effort.sh" "$SB/plugins/next/scripts/select-plan-comment.sh"
OUT="$(closure "$REPO_ROOT" "$SB/plugins/next" "$EXEMPT")"
next_check - "the closure test sees a file that is not shipped" 'grep -q "^MISSING: select-plan-comment.sh (scripts/plan-waves.sh:" <<<"$OUT"'
cp "$NEXT/scripts/select-plan-comment.sh" "$NEXT/scripts/_effort.sh" "$SB/plugins/next/scripts/"
echo 'bash "$SELF_DIR/doctor.sh"' >> "$SB/plugins/next/scripts/plan-waves.sh"
OUT="$(closure "$REPO_ROOT" "$SB/plugins/next" "$EXEMPT")"
next_check - "a comment exemption does not cover a call" 'grep -q "^MISSING: doctor.sh (scripts/plan-waves.sh:" <<<"$OUT"'

# --- the hooks ------------------------------------------------------------------------
# As Claude Code runs them: the registered command line, from a project folder that
# is not this repository, with only the plugin's own files beside the hook.
next_repo "$T/hooks"; P="$T/hooks/project"
PLUG="$T/plugin with space"; cp -a "$NEXT" "$PLUG"
hook() { # COMMAND STDIN
  OUT="$(cd "$P" && printf '%s' "$2" | CLAUDE_PROJECT_DIR="$P" CLAUDE_PLUGIN_ROOT="$PLUG" bash -c "$1" 2>&1)"; RC=$?
}
mapfile -t CMDS < <(jq -r '.hooks[][].hooks[].command' "$NEXT/hooks/hooks.json")
next_check - "hooks.json registers the five copied hooks" '[ "${#CMDS[@]}" -eq 5 ]'
for c in "${CMDS[@]}"; do
  name="$(basename "${c%\"}")"
  hook "$c" '{}'; next_check WP1-2a "$name, an empty event: exit 0 and silent" '[ $RC -eq 0 ] && [ -z "$OUT" ]'
  hook "$c" '';   next_check WP1-2b "$name, no input: exit 0" '[ $RC -eq 0 ]'
done
hook_named() { local c; for c in "${CMDS[@]}"; do case "$c" in *"/$1\"") hook "$c" "$2" ;; esac; done; }
bash_event() { jq -cn --arg c "$1" '{hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$c}}'; }
printf 'PIPELINE_BASE_BRANCH="staging"\nPIPELINE_TEST_CMD="npm test"\n' > "$P/pipeline.config"
hook_named enforce-base-branch.py "$(bash_event 'gh pr create --base main --title x')"
next_check - "enforce-base-branch.py reads the project's config" '[ $RC -eq 2 ] && [[ "$OUT" == *staging* ]]'
hook_named enforce-comment-trust.py "$(bash_event 'gh issue view 1 --json comments')"
next_check - "enforce-comment-trust.py blocks a raw comment read" '[ $RC -eq 2 ]'
hook_named enforce-test-timeout.py "$(bash_event 'npm test')"
next_check - "enforce-test-timeout.py knows the project's test command" '[ $RC -eq 2 ]'

# --- the replacements -------------------------------------------------------------------
mkdir -p "$T/home/.claude"; echo '{"claudeAiOauth":{"accessToken":"stub"}}' > "$T/home/.claude/.credentials.json"
echo '{"five_hour":{"utilization":10,"resets_at":"2026-01-01T00:00:00Z"},"seven_day":{"utilization":100}}' > "$T/usage.json"
printf 'PIPELINE_USAGE_GATE_SEVEN_DAY_ENABLED="false"\n' > "$P/pipeline.config"
# The core as a project gets it, without its config: the behaviour the wrapper is for.
gate() { # DIR SCRIPT [VAR=VALUE...]
  local dir="$1" script="$2"; shift 2
  OUT="$(cd "$dir" && env $(compgen -e | sed -n 's/^\(PIPELINE_.*\)$/-u \1/p') HOME="$T/home" "$@" \
    bash "$NEXT/scripts/$script" --fixture "$T/usage.json" --now 2026-01-01T00:00:00Z 2>&1)"; RC=$?
}
gate "$P" _usage-gate-core.sh
next_check - "the gate core alone halts" '[[ "$OUT" == *"decision=halt-7d"* ]]'
gate "$P" usage-gate.sh
next_check - "usage gate loads the config" \
  '[ $RC -eq 0 ] && [ "$(wc -l <<<"$OUT")" -eq 1 ] && [[ "$OUT" == *"decision=proceed reason=seven-day-muted"* ]]'
gate "$P" usage-gate.sh PIPELINE_USAGE_GATE_SEVEN_DAY_ENABLED=true
next_check - "a value set in the environment wins over the file" '[[ "$OUT" == *"decision=halt-7d"* ]]'
git -C "$P" worktree add -q "$T/wt" -b feature/x
gate "$T/wt" usage-gate.sh
next_check - "a worktree reads the main checkout's config" '[[ "$OUT" == *"reason=seven-day-muted"* ]]'
gate "$T" usage-gate.sh
next_check - "outside any project the gate runs on its defaults" '[ $RC -eq 0 ] && [[ "$OUT" == *"decision=halt-7d"* ]]'
gate "$T" usage-gate.sh PIPELINE_PROJECT_ROOT="$P"
next_check - "PIPELINE_PROJECT_ROOT names the project" '[[ "$OUT" == *"reason=seven-day-muted"* ]]'
printf 'if then\n' > "$P/pipeline.config"; gate "$P" usage-gate.sh
next_check - "a broken config still gives one line and exit 0" '[ $RC -eq 0 ] && [ "$(wc -l <<<"$OUT")" -eq 1 ]'

next_check - "check-cross-cutting-guards.sh exits 0 in a project" \
  '(cd "$P" && bash "$NEXT/scripts/check-cross-cutting-guards.sh" >/dev/null)'

next_done
