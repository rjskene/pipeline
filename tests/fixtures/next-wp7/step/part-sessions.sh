# --- Two calls at once, another session ------------------------------------------------------------------------
fresh; issue 1
(step; echo "$OUT" > "$D/one") & (step; echo "$OUT" > "$D/two") & wait
next_check - "two calls at once: one works, the other waits" \
  '[ "$(cat "$D/one" "$D/two" | grep -c "^DISPATCH ")" = 1 ] && [ "$(cat "$D/one" "$D/two" | grep -cx "WAIT reason=agents")" = 1 ] && [ "$(calls "^issue edit")" = 1 ] && [ "$(run_state ".out | length")" = 1 ]'

# Another session takes the run over at each stage: before the agent has done anything, and after.
fresh; issue 1; TOOK=""
step; S=run-b; step -- --resume; B="$LINES"
TOOK+="$(field "$LINES" role)$(field "$LINES" attempt)$(field "$LINES" reason) "
S=run-a; step; TOOK+="${LAST%% *} "
S=run-b; good_acceptance "$B"; S=run-c; step -- --resume; TOOK+="$(field "$LINES" role) "
S=run-d; step -- --resume; TOOK+="$(field "$LINES" role)$(field "$LINES" attempt) "
good_executor "$LINES"; S=run-e; step -- --resume; TOOK+="$(field "$LINES" role) "
S=run-f; step -- --resume; TOOK+="$(field "$LINES" role)$(field "$LINES" attempt) "
echo PENDING > "$G/ci-100"; good_pr_eval "$LINES"; S=run-g; step -- --resume; TOOK+="$LAST "
rm "$G/ci-100"; S=run-h; step -- --resume; TOOK+="${LAST%% *}"
next_check - "a second session with --resume takes an issue over at each stage" \
  'merged 1 && [ "$TOOK" = "acceptance1default DONE executor executor1 pr_eval pr_eval1 WAIT reason=ci DONE" ]'
next_check - "... with no comment twice, and the first session is told" \
  '[ "$(count_on issues/1 "## Acceptance tests")" = 1 ] && [ "$(count_on prs/100 "\*\*Verdict:\*\* Approved")" = 1 ] && [ "$(calls "^pr merge")" = 1 ] && grep -q "run-b has taken" "$STATE/summary-run-a.md"'

# On another machine there is no state at all: the labels, comments and branches are enough.
fresh; for n in 1 2 3; do issue $n; done
dies() { LEFT=1; }                                                        # leaves no record
ACT=([1/acceptance]=dies [2/pr_eval]=dies); UNTIL='^WAIT reason=agents' drive
rm -rf "$STATE"; ACT=(); ALL="" DUE=""; S=run-b; step -- --resume
next_check - "--resume without any state reads each issue's stage from the facts" \
  '[ "$(sed -nE "s/.* role=([a-z_]+) issue=([0-9]+) .*/\2\1/p" <<<"$LINES" | sort | paste -sd,)" = 1acceptance,2executor,3executor ]'
drive
next_check - "... and finishes them all" 'merged 1 && merged 2 && merged 3 && [ "$(count_on issues/2 "## Acceptance tests")" = 1 ]'
