# --- The merge, rows r to t ----------------------------------------------------------------------------
fresh; config 'PIPELINE_REBASE_FIX_MAX="1"'; for n in 1 2 3 4; do issue $n; done
base_conflicts() { # approves, and then the base changes the same file
  local n; n="$(field "$1" issue)"; report "$1" yes
  [ "$n" = 1 ] && [ -e "$D/once-1" ] || { touch "$D/once-$n"; on_staging "mkdir -p src; echo base-\$RANDOM > src/$n.txt"; }
}
forked() { base_conflicts "$1"; touch "$G/fork-$(pr_of 4)"; }
rm -f "$D"/once-*
ACT=([1/pr_eval]=base_conflicts [2/pr_eval]=base_conflicts [4/pr_eval]=forked)
drive
next_check WP7-1r "a conflict with the base: a rebase fix that is not the fresh executor, a new evaluation, then the merge" \
  'merged 1 && [ "$(sent "role=executor issue=1 attempt=1 task=rebase-fix")" = 1 ] && [ "$(sent "role=executor_retry issue=1 ")" = 0 ] && [ "$(sent "role=pr_eval issue=1 ")" = 2 ] && [ "$(count_on "prs/$(pr_of 1)" "\*\*Verdict:\*\* Superseded")" = 1 ]'
next_check WP7-1r "... and when the fixes are used up: rebase-conflict" 'parked 2 rebase-conflict && [ "$(sent "issue=2 .*task=rebase-fix")" = 1 ]'
next_check - "a verdict that cannot be withdrawn: no agent goes out, and the issue is parked" \
  'parked 4 gate-supersede && [ "$(sent "issue=4 .*task=rebase-fix")" = 0 ]'

fresh; issue 1; issue 2; issue 3
UNTIL='role=pr_eval' drive; play
for n in 1 3; do echo PENDING > "$G/ci-$(pr_of $n)"; done
printf '%s\n' 'pr comment 101 *|down, once' > "$G/fail"
step; next_check - "a verdict that could not be posted is posted by the next call" '[ "$LAST" = "WAIT reason=ci" ] && [ "$(count_on "prs/$(pr_of 2)" "## PR Evaluation")" = 0 ]'
: > "$G/fail"
step PIPELINE_MERGE_LOOP_WALL_SECS=1 PIPELINE_MERGE_LOOP_CI_WAIT_SECS=9; DEFERRED="$LAST $(grep -c 'outcome=deferred' <<<"$OUT")"
next_check - "... and only once" '[ "$(count_on "prs/$(pr_of 2)" "## PR Evaluation")" = 1 ]'
"$D/bin/gh" pr comment "$(pr_of 2)" --body '## PR Evaluation

**Verdict:** Approved'
jq '.comments[-1].authorAssociation = "NONE"' "$G/prs/$(pr_of 2).json" > "$D/x" && mv "$D/x" "$G/prs/$(pr_of 2).json"
step; ONE="$LAST"; step; ONE+=" $LAST $(state 1 .stage) $(labels 1)"
i_since() { # <issue> <minutes ago>
  jq --argjson t "$(( $(date +%s) - $2 * 60 ))" '.pending.since = $t' "$STATE/issue-$1.json" > "$D/x" && mv "$D/x" "$STATE/issue-$1.json"
}
i_since 3 230; step; EARLY="$(state 3 .stage) $(labels 3)"
rm "$G/ci-$(pr_of 1)"; i_since 3 241
drive
next_check WP7-1s "CI pending or deferred: the loop is called again and nothing is parked; green CI is merged" \
  'merged 1 && [ "$DEFERRED" = "WAIT reason=ci 3" ] && [ "$ONE" = "WAIT reason=ci WAIT reason=ci merge pr-open" ]'
next_check WP7-1s "... CI that never ends is parked after four hours" '[ "$EARLY" = "merge pr-open" ] && parked 3 gate-ci-pending'
next_check - "the merge loop's own limit leaves room for the gate's waits before the session's timeout" '[ "$(sort -nu "$G/walls" | paste -sd,)" = 1,400 ]'
next_check WP7-1t "any other answer of the gate parks with its token" 'parked 2 gate-verdict-untrusted'
# The loop merges nothing when a whole wait for CI is longer than its own limit.
bad=""
for row in '900 540 400/300' '300 200 200/150' '20 540 400/20'; do
  read -r wait wall want <<<"$row"
  fresh; issue 1; config "PIPELINE_MERGE_LOOP_CI_WAIT_SECS=$wait" "PIPELINE_MERGE_LOOP_WALL_SECS=$wall"
  CALLS=8 drive
  # Calls outside the loop carry the values as configured.
  got="$(grep -vxF "$wall/$wait" "$G/waits" | sort -u | xargs)"
  merged 1 && [ "$got" = "$want" ] || bad+=" [$row: $LAST $got]"
done
next_check - "a wait for CI that does not fit into the merge loop's limit is cut, and the pull request is merged" '[ -z "$bad" ] || { echo "   $bad"; false; }'

# The gate also says block-ci when GitHub does not let it read the pull request.
fresh; issue 1; issue 2; UNTIL='role=pr_eval' drive; play; DUE=""
unreadable() { for n in "$@"; do echo "pr view $(pr_of "$n") * --json comments *by: .authorAssociation*|HTTP 502: Bad Gateway"; done > "$G/fail"; }
unreadable 1 2
for _ in 1 2 3 4 5; do step; done
next_check WP7-1s "... block-ci with green CI, as when the comments cannot be read: the loop is called again and nothing is parked" \
  '[ "$LAST" = "WAIT reason=ci" ] && [ "$(state 1 .stage)" = merge ] && [ "$(labels 1),$(labels 2)" = pr-open,pr-open ] && [ -z "$LINES" ]'
unreadable 2; drive
next_check WP7-1s "... it merges once they can be read, and after twelve tries the other is parked with the gate's reason" \
  'merged 1 && parked 2 gate-ci && said_on issues/2 | grep -q "checks are green, but the gate .* the comments could not be read"'

# The label list of issue 2 fails only after the evaluators have started: the preflight reads the
# labels too, and would park the issue with gate-base.
names_open() { report "$1" yes; sed -i '2a OPEN=the old date format has no test\nOPEN=the help names a flag that is gone' "$(tree_of "$1")/.claude/scratch/issue-1/pr-eval-report.md"; }
fresh; issue 1; issue 2; ACT=([1/pr_eval]=names_open); UNTIL='role=pr_eval' drive; play
echo 'issue view 2 *--json labels --jq \[.labels*|HTTP 502: Bad Gateway' > "$G/fail"; drive
next_check - "labels that the gate cannot read: nothing merges, and the issue is parked with that reason" 'parked 2 gate-labels-unread'
next_check - "the summary says how many open points the evaluation of a merged issue named, and nothing where there are none" \
  'merged 1 && grep -qxE -- "- #1 https://[^ ]*/pull/[0-9]+ \(open points: 2\)" <<<"$(summary)" && [ "$(grep -c "open points" <<<"$(summary)")" = 1 ]'
