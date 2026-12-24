#!/bin/bash
# test-next-build — scripts/build-next-plugin.sh and what it assembles under
# plugins/next/ (WP1 cases 1 and 2): fresh and stale builds, the closure of the
# copied files, the hooks file, the rules every hand-written file keeps, and the
# hand-written replacements. Later packages add hooks and files, so a case names what
# it needs and never counts.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
EXEMPT="$REPO_ROOT/tests/fixtures/next-wp1/closure-exempt.psv"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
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
COPIED_HOOKS=(enforce-base-branch.py enforce-comment-trust.py check-ci-skip-markers.py
  enforce-test-timeout.py permission-bridge.py)
mapfile -t CMDS < <(jq -r '.hooks[][].hooks[] | select(.type == "command") | .command' "$NEXT/hooks/hooks.json")
# hook_named NAME STDIN: run the registered command of that hook; RC=127 if there is none.
hook_named() {
  local c; OUT="not registered: $1"; RC=127
  for c in "${CMDS[@]}"; do case "$c" in *"/$1\"") hook "$c" "$2" ;; esac; done
}
# not_shipped PLUGIN < commands: the commands that name no file of the plugin.
not_shipped() {
  local c rel
  while IFS= read -r c; do
    rel="$(sed -n 's#.*\${CLAUDE_PLUGIN_ROOT}/\([^" ]*\).*#\1#p' <<<"$c")"
    [ -n "$rel" ] && [ -f "$1/$rel" ] || printf '%s\n' "$c"
  done
}
MISSING=""
for name in "${COPIED_HOOKS[@]}"; do
  grep -qF "/hooks/$name\"" <<<"$(printf '%s\n' "${CMDS[@]}")" || MISSING+=" $name"
done
next_check - "the five copied hooks are registered" '[ -z "$MISSING" ] || { echo "    missing:$MISSING"; false; }'
OUT="$(printf '%s\n' "${CMDS[@]}" | not_shipped "$NEXT")"; [ -z "$OUT" ] || printf '    %s\n' "$OUT"
next_check - "every registered hook names a file the plugin ships" '[ "${#CMDS[@]}" -gt 0 ] && [ -z "$OUT" ]'
next_check - "control: a hook whose file is missing is seen" \
  '[ "$(not_shipped "$NEXT" <<<"python3 \"\${CLAUDE_PLUGIN_ROOT}/hooks/gone.py\"" | wc -l)" -eq 1 ]'
for name in "${COPIED_HOOKS[@]}"; do
  hook_named "$name" '{}'; next_check WP1-2a "$name, an empty event: exit 0 and silent" '[ $RC -eq 0 ] && [ -z "$OUT" ]'
  hook_named "$name" '';   next_check WP1-2b "$name, no input: exit 0" '[ $RC -eq 0 ]'
done
bash_event() { jq -cn --arg c "$1" '{hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$c}}'; }
printf 'PIPELINE_BASE_BRANCH="staging"\nPIPELINE_TEST_CMD="npm test"\n' > "$P/pipeline.config"
hook_named enforce-base-branch.py "$(bash_event 'gh pr create --base main --title x')"
next_check - "enforce-base-branch.py reads the project's config" '[ $RC -eq 2 ] && [[ "$OUT" == *staging* ]]'
hook_named enforce-comment-trust.py "$(bash_event 'gh issue view 1 --json comments')"
next_check - "enforce-comment-trust.py blocks a raw comment read" '[ $RC -eq 2 ] && [[ "$OUT" == *"BLOCKED: raw "* ]]'
# It reads the version of Claude Code from AI_AGENT, which an agent's shell has and CI has not.
AGENT_WAS="${AI_AGENT-}"; unset AI_AGENT
hook_named enforce-test-timeout.py "$(bash_event 'npm test')"
next_check - "enforce-test-timeout.py knows the project's test command" '[ $RC -eq 2 ] && [[ "$OUT" == *"BLOCKED: test run without"* ]]'
export AI_AGENT=claude-code_2-1-326_harness
hook_named enforce-test-timeout.py "$(bash_event 'npm test')"
next_check - "... and on a Claude Code that keeps the change it sets the limit" \
  '[ $RC -eq 0 ] && [ "$(jq -r .hookSpecificOutput.updatedInput.timeout <<<"$OUT")" = 600000 ]'
AI_AGENT="$AGENT_WAS"; [ -n "$AI_AGENT" ] || unset AI_AGENT

# --- the hand-written files -------------------------------------------------------------
OUT="$(bash "$NEXT/scripts/fullsend-clear-block-label.sh" 7 8 2>&1)"; RC=$?
next_check - "the merge loop finds the script that takes back a block label, which has nothing to do" \
  '[ $RC -eq 0 ] && [ "$OUT" = "$(printf "CLEAR: issue=#%s pr=#none label=absent reason=none\n" 7 8)" ]'
# hand_written PLUGIN: every file the build ledger does not list.
hand_written() {
  (cd "$1" && find . -type f ! -name .assembled ! -path '*/__pycache__/*' | sed 's#^\./##' | grep -vxFf .assembled | sort)
}
# Labels change only through the copied label scripts. Intake reads the legacy label and
# the agent guard spells the two flags to deny them, so those two are not scanned.
label_hits() {
  local f
  hand_written "$1" | grep -vxF -e scripts/next-intake.sh -e hooks/next-agent-guard.py | while IFS= read -r f; do
    (cd "$1" && grep -nHE -e 'manual-merge|--(add|remove)-label|gh api.*/labels' "$f")
  done
}
# The rule and its scan are the root lint's own, which does not reach plugins/next.
eval "$(sed -n '/^_scan() {/,/^}/p' "$REPO_ROOT/tests/test-no-pipefail-filter-pipe-grep-q.sh")"
pipe_hits() {
  local f always
  hand_written "$1" | grep '\.sh$' | while IFS= read -r f; do
    # A sourced script runs under its caller's pipefail.
    case "${f##*/}" in _*) always=1 ;; *) always=0 ;; esac
    _scan "$1/$f" "$f" "$always" 1
  done
}
OUT="$(label_hits "$NEXT")"; [ -z "$OUT" ] || printf '%s\n' "$OUT"
next_check - "no manual-merge and no label edit in a hand-written file" '[ -z "$OUT" ]'
OUT="$(pipe_hits "$NEXT")"; [ -z "$OUT" ] || printf '%s\n' "$OUT"
next_check - "no pipe into grep -q under pipefail" '[ -z "$OUT" ]'

# The same scans on a plugin with one offender for each, beside files they must pass over.
C="$T/control"; mkdir -p "$C/scripts" "$C/hooks" "$C/skills/x"
echo scripts/copy.sh > "$C/.assembled"
echo 'gh issue edit 1 --add-label x' | tee "$C/scripts/copy.sh" "$C/scripts/next-intake.sh" "$C/hooks/next-agent-guard.py" > "$C/scripts/bad.sh"
echo 'gh issue edit 1 --remove-label x' > "$C/hooks/bad.py"; echo 'the manual-merge label' > "$C/skills/x/SKILL.md"
echo 'gh api -X DELETE repos/a/b/issues/1/labels/x' > "$C/scripts/api.sh"
next_check - "control: a label edit is seen in a script, a hook and a skill, and nowhere else" \
  '[ "$(label_hits "$C" | cut -d: -f1 | sort | xargs)" = "hooks/bad.py scripts/api.sh scripts/bad.sh skills/x/SKILL.md" ]'
PIPE="printf x | grep"
printf 'set -uo pipefail\n%s -q x\n' "$PIPE" | tee "$C/scripts/copy.sh" > "$C/scripts/piped.sh"
printf '%s -q x\n' "$PIPE" | tee "$C/scripts/_sourced.sh" > "$C/scripts/no-pipefail.sh"
next_check - "control: a pipe into it is seen in a script with pipefail and in a sourced one, and nowhere else" \
  '[ "$(pipe_hits "$C" | cut -d: -f1 | sort | xargs)" = "scripts/_sourced.sh scripts/piped.sh" ]'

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
