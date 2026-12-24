# --- The merge, what the gate cannot read ------------------------------------------------------------------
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
fresh; issue 1; issue 2; UNTIL='role=pr_eval' drive; play
echo 'issue view 2 *--json labels --jq \[.labels*|HTTP 502: Bad Gateway' > "$G/fail"; drive
next_check - "labels that the gate cannot read: that one does not merge, and the issue is parked with that reason" 'merged 1 && parked 2 gate-labels-unread'
