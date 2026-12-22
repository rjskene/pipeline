# --- The start ---------------------------------------------------------------------------
fresh; issue 7; touch "$G/no-ci"
step
next_check WP7-1a "no CI on pull requests: refused with the reason, and nothing is made or labelled" \
  '[ $RC -eq 0 ] && [ "$LAST" = "REFUSED reason=no-ci" ] && grep -q "^CHECK: ci status=fail" <<<"$OUT" && [ ! -e "$STATE/run-$S.json" ] \
    && [ "$(labels 7)" = ready ] && [ "$(calls "^(issue (edit|comment)|pr create)")" = 0 ] && [ -z "$(git -C "$P" branch --list "feature/*")" ]'
rm "$G/no-ci"; issue 9 in-progress
mkdir -p "$T/.claude/projects/p"
jq -cn '{type: "assistant", message: {model: "claude-sonnet-9"}}' > "$T/.claude/projects/p/$S.jsonl"
step CLAUDE_EFFORT=low
next_check WP7-8 "the routing table is the first output of a run" '[ "$(head -n 1 <<<"$OUT")" = "Routing table" ]'
next_check - "one MISMATCH line when the session runs on another model or effort" \
  '[ "$(grep -c "^MISMATCH" <<<"$OUT")" = 1 ] && grep -qx "MISMATCH orchestrator expected=opus/medium actual=claude-sonnet-9/low" <<<"$OUT"'
next_check - "the first call sends the acceptance agent into a worktree of the issue, on its label" \
  '[ "$(wc -l <<<"$LINES")" = 1 ] && [ "$(field "$LINES" task)" = acceptance ] && [ -s "$(field "$LINES" worktree)/.claude/scratch/issue-7/brief.md" ] \
    && [ "$(git -C "$(wt 7)" branch --show-current)" = "$(field "$LINES" branch)" ] && [ "$(labels 7)" = in-progress ]'
next_check - "the open dispatches are the list out of the run file" '[ "$(run_state ".status, .v, (.out | length), .out[0].issue" | paste -sd,)" = running,1,1,7 ]'
step
next_check - "a call too many prints WAIT and changes nothing" \
  '[ "$OUT" = "WAIT reason=agents" ] && [ "$(calls "^issue edit")" = 1 ] && [ "$(run_state ".out | length")" = 1 ]'
step -- 9
next_check - "issues named during a run are ignored with a note" '[ "$LAST" = "WAIT reason=agents" ] && grep -q "ignored" <<<"$ERR"'
step -- --bad; next_check - "an unknown option is a usage error without an instruction" '[ $RC -eq 2 ] && [ -z "$OUT" ]'

fresh; issue 8
jq '.assoc = "NONE"' "$G/issues/8.json" > "$D/x" && mv "$D/x" "$G/issues/8.json"
step
next_check - "a run in which nothing is ready is DONE, and its summary has the refused issue" \
  '[ "$LAST" = "DONE summary=$STATE/summary-$S.md" ] && grep -q "^- #8: opener-untrusted" <<<"$(summary)" && [ "$(run_state .status)" = "done" ]'
