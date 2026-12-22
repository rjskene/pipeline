# cases-verify.sh — next-verify-executor.sh (WP5 case 4). Sourced by tests/test-next-check.sh.
echo "== next-verify-executor.sh"

# ve_gh [base] [body] [cross]: pull request 9 from feature/x, and a label edit that works.
ve_gh() {
  next_gh_reset "$D"
  next_gh_rule "$D" 'pr list --repo acme/app --head feature/x *' 0 '[{"number":9}]'
  next_gh_rule "$D" 'pr view 9 --repo acme/app *' 0 "$(jq -cn --arg b "${1:-staging}" --arg t "${2:-Closes #7}" --argjson x "${3:-false}" \
    '{state:"OPEN", baseRefName:$b, isCrossRepository:$x, closingIssuesReferences:[], body:$t}')"
  next_gh_rule "$D" 'issue view 7 *' 0 '{"labels":[{"name":"in-progress"}]}'
  next_gh_rule "$D" 'issue edit 7 *' 0
}
ve_run() {
  : > "$D/ran"
  OUT="$(ck_env "$@" bash "$PLUG/scripts/next-verify-executor.sh" 7 2>"$D/err")"; RC=$?
}
ve_is() { [ "$OUT" = "EXEC=$1 issue=#7 reason=$2" ] || { echo "    got: $OUT"; return 1; }; }
ve_labelled() { grep -q "^issue edit 7 .*--add-label pr-open --remove-label in-progress" "$D/gh.log"; }

ck_project verify; CK_CWD="$P"; ve_gh
ve_run
next_check WP5-4a "a pushed branch, its pull request and no receipt: the check runs, EXEC=green, label pr-open" \
  '[ $RC -eq 0 ] && ve_is green ok && [ "$(ck_ran)" -eq 2 ] && ve_labelled'
ve_run
next_check WP5-4b "a green receipt for the head: no second check" '[ $RC -eq 0 ] && ve_is green ok && [ "$(ck_ran)" -eq 0 ]'
git -C "$W" commit -q --allow-empty -m "feat: x"; git -C "$W" push -q 2>/dev/null; ve_run
next_check WP5-4c "a receipt for an older head: the check runs again" 've_is green ok && [ "$(ck_ran)" -eq 2 ] && [ "$(ck_receipt .head)" = "$(ck_head)" ]'
CK_CWD="$W" ve_run
next_check - "the same answer when called from the worktree" 've_is green ok'
next_gh_rule "$D" 'issue edit 7 *' 1 boom; ve_run
next_check - "a label change that fails: still green, and the reason says so" '[ $RC -eq 0 ] && ve_is green label-failed'

# Each of these is one fault on an otherwise finished executor, whose receipt is green.
ve_not() { # <what> <reason>
  WANT="$2"
  next_check - "$1: incomplete, reason $2, no label" '[ $RC -eq 2 ] && ve_is incomplete "$WANT" && ! grep -q "^issue edit" "$D/gh.log"'
}
ve_fault() { ve_run; ve_not "$1" "$2"; ve_gh; }
ve_gh main;                      ve_fault "a pull request into another base branch" wrong-base
ve_gh staging "Refs #7";         ve_fault "a pull request that does not close the issue" not-closing
ve_gh staging "Closes #70";      ve_fault "a pull request that closes #70" not-closing
ve_gh staging "Closes #7" true;  ve_fault "a fork's pull request from a branch of the same name" no-pr
next_gh_rule "$D" 'pr list *' 0 '[]'; ve_fault "no open pull request" no-pr
next_gh_rule "$D" 'pr list *' 1 down; ve_fault "GitHub does not answer" gh-error
echo x > "$W/new.txt";           ve_fault "a new file that is not committed, with a green receipt" uncommitted
next_check - "and the check does not run on it" '[ "$(ck_ran)" -eq 0 ]'
git -C "$W" add new.txt; git -C "$W" commit -qm "feat: new"; ve_fault "a commit that is not pushed" not-pushed
git -C "$W" push -q 2>/dev/null; ve_run
next_check - "control: pushed, it is green" 've_is green ok && ve_labelled'

# --- red
echo 'echo broken-here; exit 1' > "$W/tests/b.sh"; ck_commit "feat: break"; git -C "$W" push -q 2>/dev/null; ve_gh; ve_run
next_check - "a red check: EXEC=red with the check's reason and its log, no label" \
  '[ $RC -eq 1 ] && [ "$OUT" = "EXEC=red issue=#7 reason=acceptance-red log=$STATE/check-7-$(ck_head | cut -c1-12).log" ] && grep -q broken-here "${OUT##* log=}" && ! grep -q "^issue edit" "$D/gh.log"'
ve_run
next_check - "a red receipt for the head is enough: no second check" '[ $RC -eq 1 ] && [ "$(ck_ran)" -eq 0 ]'
echo 'echo still-broken; exit 1' > "$W/tests/b.sh"; ck_run; ve_run
next_check - "a red check of uncommitted files, still uncommitted: red with that log" '[ $RC -eq 1 ] && [[ "$OUT" == *"reason=acceptance-red log="* ]]'
git -C "$W" checkout -q tests/b.sh; ve_run
next_check - "once they are gone that receipt counts for nothing: the check runs" '[ $RC -eq 1 ] && [ "$(ck_ran)" -eq 2 ]'
echo recheck > "$D/lock/verify"; ck_run; ve_run
next_check - "a lock that needs the acceptance agent: incomplete, reason lock-recheck" '[ $RC -eq 2 ] && ve_is incomplete lock-recheck'
echo ok > "$D/lock/verify"; echo 'exit 0' > "$W/tests/b.sh"; ck_commit "fix: b"; git -C "$W" push -q 2>/dev/null; ve_run
next_check - "an error receipt is not a result: the check runs again" 've_is green ok && [ "$(ck_ran)" -eq 2 ]'

# --- the worktree
git -C "$P" worktree add -q "$P/.claude/worktrees/wt-7-y" -b feature/y; ve_gh
next_gh_rule "$D" 'pr list --repo acme/app --head feature/y *' 0 '[{"number":10}]'; ve_run; ve_not "two worktrees with an open pull request each" pr-ambiguous
git -C "$P" worktree remove --force "$P/.claude/worktrees/wt-7-y"; git -C "$P" worktree remove --force "$W"; ve_gh; ve_run
ve_not "no worktree" no-worktree
OUT="$(ck_env bash "$PLUG/scripts/next-verify-executor.sh" 2>/dev/null)"; RC=$?
next_check - "no issue number: usage error, no line" '[ $RC -eq 2 ] && [ -z "$OUT" ]'
unset CK_CWD
