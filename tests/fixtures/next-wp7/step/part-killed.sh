# --- Killed calls -------------------------------------------------------------------------------------------------------
fresh; issue 1; issue 2; touch "$G/kill"; ACT=([2/executor]=nothing [2/executor/implement]=nothing)
CALLS=80 drive
next_check - "a call killed after each kind of change on GitHub loses nothing" 'merged 1 && parked 2 executor-incomplete && [ "$(wc -l < "$G/kill")" -ge 9 ]'
next_check - "... and repeats no comment, label or dispatch" \
  '[ "$(count_on issues/1 "## Acceptance tests")" = 1 ] && [ "$(count_on prs/100 "## PR Evaluation")" = 1 ] && [ "$(calls "^pr merge")" = 1 ] && [ "$(sent "")" = 6 ] \
    && [ -z "$(grep "^issue edit.*--remove-label" "$G/log" | sort | uniq -d)" ]'
