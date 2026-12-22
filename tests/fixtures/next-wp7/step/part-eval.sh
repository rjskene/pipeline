# --- The evaluation, rows p and q --------------------------------------------------------------------
fresh; for n in 5 6 7 8 9; do issue $n; done
later() { # <state>: approves, and then CI changes its mind, once
  local n="$2"; report "$1" yes; [ -e "$D/once-$n" ] || { touch "$D/once-$n"; echo "$3" > "$G/ci-$(pr_of "$n")"; }
}
edits_locked() { # approves, after a change of its own that it may not make, once
  local n; n="$(field "$1" issue)"; report "$1" yes
  [ -e "$D/once-$n" ] || { touch "$D/once-$n"; in_wt "$1" 'echo "# mine" >> tests/a5.sh; git commit -qam "fix: test"; git push -q'; }
}
approves_once() { [ -e "$D/once-8" ] || later "$1" 8 FAILURE; }            # and writes nothing the second time
fixes_8() { rm "$G/ci-$(pr_of 8)"; work "$1" 'echo x > repaired8'; }
slow_github() { # pushes a small fix, and GitHub shows the commit before it for some reads
  local pr; pr="$(pr_of 9)"; printf '6\n%s\n' "$(git -C "$(wt 9)" rev-parse HEAD)" > "$G/old-$pr"
  in_wt "$1" 'echo "# fine" >> src/9.txt; git commit -qam "fix: small"; git push -q'; report "$1" yes
}
restores() { work "$1" 'git checkout HEAD~1 -- tests/a5.sh'; }
too_much() {
  local n; n="$(field "$1" issue)"; report "$1" yes
  [ -e "$D/once-$n" ] || { touch "$D/once-$n"; in_wt "$1" 'touch src/m1 src/m2 src/m3 src/m4; git add -A; git commit -qm "fix: more"; git push -q'; }
}
says_no() { report "$1" 'no: EVAL-WHY'; }
rm -f "$D"/once-*
ACT=([5/pr_eval]=edits_locked [5/executor_retry]=restores [6/pr_eval]=too_much [6/executor_retry]=touches [7/pr_eval]=says_no [7/executor_retry]=touches \
  [8/pr_eval]=approves_once [8/executor/ci-fix]=fixes_8 [9/pr_eval]=slow_github)
touches() { work "$1" 'echo y > "src/again-$(date +%N)"'; }
drive
next_check WP7-1p "an evaluator that edits a locked file is Flagged with eval-fix-locked, and the fresh executor goes out" \
  'merged 5 && grep -q "^\*\*Reason:\*\* eval-fix-locked" <<<"$(said_on "prs/$(pr_of 5)")" && [ "$(sent "role=executor_retry issue=5 ")" = 1 ]'
next_check WP7-1p "... and one that changes too much with eval-fix-over" \
  'merged 6 && grep -q "^\*\*Reason:\*\* eval-fix-over" <<<"$(said_on "prs/$(pr_of 6)")" && [ "$(sent "role=executor_retry issue=6 ")" = 1 ]'
next_check WP7-1q "Flagged: the fresh executor gets the evaluation, once; Flagged again: eval-flagged" \
  'parked 7 eval-flagged && [ "$(sent "role=executor_retry issue=7 ")" = 1 ] && grep -q EVAL-WHY "$(wt 7)/.claude/scratch/issue-7/failure-report.md" && [ "$(sent "role=pr_eval issue=7 ")" = 2 ]'
next_check - "a report left over from an earlier evaluation is never posted for a new head" \
  'parked 8 eval-missing && [ "$(sent "role=pr_eval issue=8 ")" = 3 ] && [ "$(count_on "prs/$(pr_of 8)" "\*\*Verdict:\*\* Approved")" = 1 ] && [ "$(count_on "prs/$(pr_of 8)" "\*\*Verdict:\*\* Superseded")" = 1 ]'
next_check - "a push GitHub does not show yet is waited for and is no failed attempt" \
  'merged 9 && [ "$(sent "role=pr_eval issue=9 ")" = 1 ] && [ "$(head -n 1 "$G/old-$(pr_of 9)")" = 0 ]'
