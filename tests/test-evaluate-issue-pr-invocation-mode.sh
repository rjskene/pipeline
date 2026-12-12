#!/usr/bin/env bash
set -euo pipefail
# The PR-eval invocation-mode contract is the ORCHESTRATOR's: it lives in
# skills/fullsend/SKILL.md Step 7's `**PR-eval invocation mode.**` paragraph
# (and its numbered list), extracted here up to the next bold paragraph.
SRC="skills/fullsend/SKILL.md"
SKILL="$(mktemp)"; trap 'rm -f "$SKILL"' EXIT
awk '!f && index($0, "**PR-eval invocation mode.**") { f=1; print; next }
     f && /^[[:space:]]*\*\*/ { exit }
     f { sub(/^[[:space:]]+/, ""); print }' "$SRC" > "$SKILL"
[ -s "$SKILL" ] || { echo "FAIL: $SRC has no '**PR-eval invocation mode.**' paragraph"; exit 1; }
grep -qi "invocation mode" "$SKILL" || { echo "FAIL: evaluate-issue-pr missing 'Invocation mode' preamble"; exit 1; }
grep -q "Agent(" "$SKILL" || { echo "FAIL: evaluate-issue-pr preamble does not name Agent(...) dispatch"; exit 1; }
grep -qE "worktree.*absolute path|cd .*<worktree" "$SKILL" || { echo "FAIL: evaluate-issue-pr preamble does not require cd to worktree on Agent dispatch"; exit 1; }
grep -q "MANUAL_MERGE=1" "$SKILL" || { echo "FAIL: evaluate-issue-pr does not document inline MANUAL_MERGE=1 plumbing"; exit 1; }

# Issue #748 moved PATH B PR-eval to the inline Agent shape; #1636 retired the
# --spawn transport, so the inline shape is the ONLY mode: one list item that
# covers every path, and no spawn-claude.sh second mode.
MODE1=$(grep -E '^1\. ' "$SKILL" | head -1)
echo "$MODE1" | grep -qF "Inline" || { echo "FAIL: mode-1 list item is not the inline Agent dispatch shape"; exit 1; }
for p in "PATH A" "PATH B" "PATH C" "PATH D"; do
  echo "$MODE1" | grep -qF "$p" || { echo "FAIL: the inline PR-eval mode must list $p"; exit 1; }
done
grep -qE '^2\. ' "$SKILL" && { echo "FAIL: a second PR-eval invocation mode survives (--spawn retired, #1636)"; exit 1; } || true
grep -qE 'spawn-claude|--spawn' "$SKILL" && { echo "FAIL: PR-eval invocation mode still names the --spawn transport"; exit 1; } || true
echo "PASS: evaluate-issue-pr invocation-mode preamble"
