# --- A shared test file, a blocked issue, agents that die ----------------------------------------------------
fresh; issue 1; issue 2; issue 3; issue 4 ready "${GOOD//src\/export.py/src\/4.txt}"$'\n\nBlocked by #3'
shares() { # writes a file of its own and one that 1 and 2 both have
  local n; n="$(field "$1" issue)"
  in_wt "$1" "mkdir -p tests; echo 'grep -q done src/$n.txt' > tests/a$n.sh; echo 'grep -q done src/$n.txt' >> tests/both.sh; git add tests; git commit -qm 'test: acceptance'"
  table "| A1 | fail-first | tests/a$n.sh | x |
| A2 | fail-first | tests/both.sh | y |" "$1"
}
dies() { LEFT=1; }                                                        # leaves no record
ACT=([1/acceptance]=shares [2/acceptance]=shares [3/acceptance]=dies)
step; play; step; QUIET="$LAST"
next_check - "an agent that died leaves no record: the run waits" '[ "$QUIET" = "WAIT reason=agents" ]'
ACT[3/acceptance]=nothing; step -- --idle; IDLE="$LINES"
next_check - "--idle: what is out counts as back, and the missing artifact is seen" \
  '[ "$(wc -l <<<"$IDLE")" = 1 ] && [ "$(field "$IDLE" issue)$(field "$IDLE" reason)" = 3fallback ]'
drive
next_check WP7-3 "an issue whose tests touch a file of another moves: its acceptance stage runs again in a later wave" \
  'merged 1 && merged 2 && [ "$(sent "role=acceptance issue=1 ")" = 1 ] && [ "$(sent "role=acceptance issue=2 attempt=1 task=acceptance")" = 2 ] && [ "$(run_state ".waves[1].issues[]")" = 2 ] \
    && grep -q "^MOVE: issue=#2 files=tests/both.sh" <<<"$ALL"'
next_check - "what depends on a parked issue is skipped, stays ready, and is in the summary" \
  'parked 3 acceptance-failed && [ "$(labels 4)" = ready ] && [ "$(sent "issue=4 ")" = 0 ] && grep -qx -- "- #4: depends-on-#3" <<<"$(summary)"'
