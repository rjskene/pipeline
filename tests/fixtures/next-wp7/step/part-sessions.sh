# --- Two calls at once, another session ------------------------------------------------------------------------
fresh; issue 1
(step; echo "$OUT" > "$D/one") & (step; echo "$OUT" > "$D/two") & wait
next_check - "two calls at once: one works, the other waits" \
  '[ "$(cat "$D/one" "$D/two" | grep -c "^DISPATCH ")" = 1 ] && [ "$(cat "$D/one" "$D/two" | grep -cxE "WAIT reason=(call|agents)")" = 1 ] && [ "$(calls "^issue edit")" = 1 ] && [ "$(run_state ".out | length")" = 1 ]'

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

# Two runs taken over. Each has issues of the other as held or as parked; the one written last must
# not decide.
both_open() { [ "$(run_state '.issues["1"].state, .issues["2"].state' | paste -sd,)" = open,open ]; }
fresh; issue 1; issue 3; issue 2 ready "${GOOD//src\/export.py/src\/2.txt}"$'\n\nBlocked by #1'
S=run-b; step -- 1 2; sleep 1.1; S=run-a; step; HELD="$(run_state '.issues["2"].reason')"
S=run-c; DUE=""; step -- --resume; next_check - "taken over: an issue that is open in one run and held in the other is open" '[ "$HELD" = in-other-run ] && both_open'
drive; next_check - "... and all are finished, also one of a later wave" 'merged 1 && merged 2 && merged 3 && [ "$(sent "role=executor issue=1 ")" = 1 ]'
fresh; issue 1; issue 2; ACT=([1/acceptance]=nothing)
step; for _ in 1 2 3; do play; step; done; FIRST="$(labels 1)"
S=run-b; DUE="" ACT=(); step -- 1; sleep 1.1; S=run-a; step; S=run-c; step -- --resume
next_check - "... also one that was parked in the first run and started over in the second, once" \
  '[ "$FIRST" = block-failed ] && both_open && [ "$(run_state "[.waves[].issues[]] | sort | join(\",\")")" = 1,2 ]'
fresh; issue 1; issue 2; S=run-a; step -- 1; S=run-b; step -- --resume 2; SAID="$(grep "^NOTE: #2 was named" <<<"$OUT")"; DUE="$LINES"; drive
next_check - "an issue named beside --resume that the taken runs do not have: the owner is told, also in the summary" \
  '[ -n "$SAID" ] && merged 1 && [ "$(labels 2)" = ready ] && grep -qF "$SAID" <<<"$(summary)"'
