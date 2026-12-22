# --- A fix that was never made, and calls that fail each time ------------------------------------------------
flags_once() { report "$1" no; unset "ACT[pr_eval]"; }
to_fresh() { fresh; issue 1; ACT=([pr_eval]=flags_once); UNTIL='role=executor_retry' drive; DUE=""; }
# The commit from before the fix is green and must not pass for the fix.
to_fresh; S=run-b; step -- --resume; A="$(field "$LINES" role)$(field "$LINES" attempt)"; drive
next_check - "a fresh executor lost with its session goes out again, and the issue is merged" '[ "$A" = executor_retry2 ] && merged 1 && [ "$(sent "role=pr_eval ")" = 2 ]'
to_fresh; step -- --idle; A="$(field "$LINES" role) $(field "$LINES" reason)"; drive
next_check - "... one that never started, seen by --idle: another on the fallback model" '[ "$A" = "executor_retry fallback" ] && merged 1'
to_fresh; for _ in 1 2; do step -- --idle; DUE=""; done; drive
next_check - "... and after two that did nothing: executor-incomplete" 'parked 1 executor-incomplete && [ "$(sent "role=executor_retry")" = 2 ]'

conflicts_once() { report "$1" yes; on_staging "mkdir -p src; echo base > src/1.txt"; unset "ACT[pr_eval]"; }
fresh; issue 1; ACT=([pr_eval]=conflicts_once); UNTIL='task=rebase-fix' drive; DUE=""; S=run-b; step -- --resume; A="$(field "$LINES" task)"; drive
next_check - "a rebase fix lost with its session goes out again, before another evaluation" '[ "$A" = rebase-fix ] && merged 1 && [ "$(sent "role=pr_eval ")" = 2 ]'
red_ci() { work "$1" 'mkdir -p src; echo done > src/1.txt; touch ci-red'; }
fresh; issue 1; ACT=([executor/implement]=red_ci); UNTIL='task=ci-fix' drive
for S in run-b run-c run-d; do DUE=""; step -- --resume; done; drive
next_check - "a CI fix lost with three sessions was not tried, so none of the two tries is used up" 'merged 1 && [ "$(sent "task=ci-fix")" = 4 ]'

# --- The Stop hook counts the calls that fail. It would send the session back without end otherwise.
held() { # how often the session is sent back, each time after one more call
  HELD=0
  for _ in 1 2 3 4 5 6 7 8; do step; sleep 1.05; guard; [ "$GRC" = 2 ] || return 0; HELD=$((HELD + 1)); done
}
fresh; issue 1; step; play; echo 'PIPELINE_NEXT_EXECUTOR_MODEL="gpt"' >> "$P/pipeline.config"; step; held
next_check - "a call that fails each time in a run: held five times, then the run is stalled" '[ $RC -eq 1 ] && [ "$HELD" = 5 ] && [ "$(run_state .status)" = stalled ]'
config; drive; next_check - "... and it goes on once the cause is gone" 'merged 1'
fresh; issue 1; UNTIL='role=pr_eval' drive; play; echo PENDING > "$G/ci-$(pr_of 1)"; held
next_check - "... but a call that waits for CI is progress" '[ "$LAST" = "WAIT reason=ci" ] && [ "$HELD" = 8 ] && [ "$(run_state .status)" = running ]'
