# --- CI, rows n and o ------------------------------------------------------------------------------
fresh; for n in 1 2 3 4; do issue $n; done
ci_breaks() { work "$1" "mkdir -p src; echo done > src/$(field "$1" issue).txt; touch ci-red"; }
later() { # <state>: approves, and then CI changes its mind, once
  local n="$2"; report "$1" yes; [ -e "$D/once-$n" ] || { touch "$D/once-$n"; echo "$3" > "$G/ci-$(pr_of "$n")"; }
}
ci_red_later() { later "$1" 3 FAILURE; }
ci_gone_later() { later "$1" 4 NONE; }
repairs_ci() { rm "$G/ci-$(pr_of 3)"; work "$1" 'echo x > repaired'; }
rm -f "$D"/once-*
ACT=([1/executor/implement]=ci_breaks [2/executor/implement]=ci_breaks [2/executor/ci-fix]=nothing [3/pr_eval]=ci_red_later [3/executor/ci-fix]=repairs_ci \
  [4/pr_eval]=ci_gone_later)
UNTIL='task=ci-fix' drive
FIXREPORT="$(cat "$(field "$(grep "issue=1 " <<<"$LINES")" report)")"
drive
next_check WP7-1n "CI red at the preflight: a CI fix with the failing check and its log, then on" \
  'merged 1 && [ "$(sent "role=executor issue=1 attempt=1 task=ci-fix")" = 1 ] && grep -q "^- test: https" <<<"$FIXREPORT" && grep -q CI-LOG-END <<<"$FIXREPORT" && [ "$(sent "role=executor_retry issue=1 ")" = 0 ]'
next_check WP7-1n "... a fix that commits nothing counts, and after two: ci-red" 'parked 2 ci-red && [ "$(sent "issue=2 attempt=1 task=ci-fix")" = 2 ]'
next_check WP7-1n "... red at the merge: the verdict is withdrawn before the fix, and the evaluation runs again" \
  'merged 3 && [ "$(sent "issue=3 .*task=ci-fix")" = 1 ] && [ "$(sent "role=pr_eval issue=3 ")" = 2 ] && [ "$(said_on "prs/$(pr_of 3)" | grep "^\*\*Verdict" | paste -sd,)" = "**Verdict:** Approved,**Verdict:** Superseded,**Verdict:** Approved" ]'
next_check WP7-1o "no check on the head at the merge: no-ci" 'parked 4 no-ci'
