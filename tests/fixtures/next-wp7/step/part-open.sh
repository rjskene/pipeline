# --- The open points of an evaluation, in the summary -------------------------------------------------------
names() { # <line> <OPEN= line>...: approves, with these lines in the head of the report
  report "$1" yes
  printf '%s\n' "${@:2}" > "$D/x"; sed -i "2r $D/x" "$(tree_of "$1")/.claude/scratch/issue-$(field "$1" issue)/pr-eval-report.md"
}
names_two() { names "$1" "OPEN=the old date format has no test" "OPEN=the help names a flag that is gone"; }
in_summary() { grep -E "^- #$1 " <<<"$(summary)" | grep -oE ' \(open points: .*' || echo none; } # <issue>

# Issue 2 names two, meets a conflict with the base, and its second evaluation names none.
names_two_once() { names_two "$1"; on_staging "mkdir -p src; echo base > src/2.txt"; unset "ACT[2/pr_eval]"; }
fresh; issue 1; issue 2; issue 3; ACT=([1/pr_eval]=names_two [2/pr_eval]=names_two_once); drive
next_check - "the summary says how many open points the evaluation of a merged issue named" \
  'merged 1 && [ "$(in_summary 1)" = " (open points: 2)" ]'
next_check - "... only the last evaluation counts: one that names none takes the points of the one before away" \
  'merged 2 && [ "$(sent "role=pr_eval issue=2 ")" = 2 ] && [ "$(count_on "prs/$(pr_of 2)" "\*\*Open points:\*\* 2")" = 1 ] && [ "$(in_summary 2)" = none ]'
next_check - "... and a merged issue without open points has no such words" 'merged 3 && [ "$(in_summary 3)" = none ]'

# The report of issue 2 says none, and holds the words of the comment's own line further down.
names_none() {
  names "$1" "OPEN=none"
  printf '\n%s\n' "**Open points:** 9" >> "$(tree_of "$1")/.claude/scratch/issue-2/pr-eval-report.md"
}
fresh; issue 1; issue 2; ACT=([1/pr_eval]=names_two [2/pr_eval]=names_none); UNTIL='role=pr_eval' drive; play
for n in 1 2; do echo PENDING > "$G/ci-$(pr_of $n)"; done
step; BEFORE_LOSS="$LAST $(state 1 .stage) $(state 2 .stage) $(count_on "prs/$(pr_of 2)" "\*\*Open points:\*\* 0") $(count_on "prs/$(pr_of 2)" "\*\*Open points:\*\* 9")"
rm -rf "$STATE" "$G"/ci-*; ALL="" DUE=""; S=run-b; step -- --resume; drive
next_check - "--resume without any state takes the open points from the verdict on the pull request" \
  '[ "$BEFORE_LOSS" = "WAIT reason=ci merge merge 1 1" ] && merged 1 && merged 2 && [ "$(sent "role=pr_eval ")" = 0 ] && [ "$(in_summary 1),$(in_summary 2)" = " (open points: 2),none" ]'
