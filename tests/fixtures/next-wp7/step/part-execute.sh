# --- Execute, rows h to k ----------------------------------------------------------------------
fresh; for n in 1 2 3 4; do issue $n; done
red() { work "$1" "echo LOG-END-$(field "$1" attempt) > check-red; mkdir -p src; echo done > src/$(field "$1" issue).txt"; }
red_then_nothing() { work "$1" 'touch check-red'; }
ACT=([1/executor]=red_then_fixed [2/executor]=red [3/executor]=red [3/executor_retry]=red [4/executor]=edits_test)
UNTIL='role=executor' drive
FOUR="$LINES"; WAITS=""
line_of() { grep " issue=$1 " <<<"$FOUR"; }
# 1 and 4 are sent back by the hook once, and repair it.
AGENT=hook1; red "$(line_of 1)"; stop_hook "$(line_of 1)"; RC1=$?
AGENT=hook4; work "$(line_of 4)" "mkdir -p src; echo done > src/4.txt; echo true > tests/a4.sh"; : > "$D/hook.log"; stop_hook "$(line_of 4)"; RC4=$?
AGENT=""; HOOK4="$(cat "$D/hook.log")"
step; WAITS="$LAST $(run_state '.out | length')"
AGENT=hook1; good_executor "$(line_of 1)"; stop_hook "$(line_of 1)"; RC1+=$?
AGENT=hook4; work "$(line_of 4)" 'git checkout HEAD~1 -- tests/a4.sh'; stop_hook "$(line_of 4)"; RC4+=$?
AGENT=""; DUE="$(line_of 2; line_of 3)"; drive
next_check WP7-1h "red in the check loop: the same executor goes on, and no other is sent" \
  'merged 1 && [ "$RC1" = 20 ] && [ "$WAITS" = "WAIT reason=agents 4" ] && [ "$(sent "role=executor.* issue=1 ")" = 1 ]'
next_check WP7-1i "still red: one fresh executor with the failure report, which can finish it" \
  'merged 2 && [ "$(sent "role=executor_retry issue=2 attempt=2 task=implement .*report=/.*/issue-2/failure-report.md$")" = 1 ] && [ "$(sent "role=executor issue=2 ")" = 1 ]'
next_check WP7-1j "a fresh executor that is red too: check-red, and no third one" \
  'parked 3 check-red && [ "$(sent "role=executor.* issue=3 ")" = 2 ] && grep -q "    .*check-red" <<<"$(said_on issues/3)"'
next_check WP7-1k "a changed locked file is a red check that names it, and it counts as a try" \
  'merged 4 && [ "$RC4" = 20 ] && grep -q "tests/a4.sh" <<<"$HOOK4" && grep -q "try 1 of 2" <<<"$HOOK4" && [ "$(sent "role=executor.* issue=4 ")" = 1 ]'
next_check - "a parked issue does not stop the others, and no issue is missing from the summary" \
  '[ "$(grep -c "^- #" <<<"$(summary)")" = 4 ]'

# An executor that leaves nothing, and an evaluation without a report: one more, then a park.
fresh; issue 1; issue 2; issue 3
no_push() { in_wt "$1" 'mkdir -p src && echo done > src/3.txt && git add -A && git commit -qm x'; open_pr "$1"; in_wt "$1" 'git commit -q --allow-empty -m more'; }
ACT=([1/executor]=nothing [2/pr_eval]=nothing [3/executor]=no_push)
drive
next_check - "no pull request: one more executor on the fallback model, then executor-incomplete" \
  'parked 1 executor-incomplete && [ "$(sent "role=executor.* issue=1 ")" = 2 ] && [ "$(sent "role=executor issue=1 attempt=2 .*effort=xhigh reason=fallback")" = 1 ]'
next_check - "no report: one more evaluation on the fallback model, then eval-missing" \
  'parked 2 eval-missing && [ "$(sent "role=pr_eval issue=2 ")" = 2 ] && [ "$(sent "role=pr_eval issue=2 attempt=2 .*reason=fallback")" = 1 ]'
next_check - "work that was not pushed is no artifact either" 'parked 3 executor-incomplete && grep -q "not-pushed" <<<"$(said_on issues/3)"'
