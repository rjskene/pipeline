# cases-merge.sh — the copied fullsend-merge-loop.sh and fullsend-merge-green.sh with the
# real wrapper and block script (spike V9). Issue 7 is green, 8 is blocked by the wrapper
# and 9 by the core. Sourced by tests/test-next-gate.sh.

merge_project() {
  gate_project "$1"; ready 8; ready 9
  lock 8 1 "LOCK=mismatch issue=#8 files=file-8.txt"
  comments 9 "OWNER:$(verdict Flagged)"
  next_gh_rule "$D" 'pr merge 70 --repo acme/app --merge --delete-branch --match-head-commit *' 0 ''
  next_gh_rule "$D" 'pr view 70 *--json mergeCommit *' 0 '{"mergeCommit":{"oid":"abc70"}}'
  next_gh_rule "$D" 'pr view 70 *--json closingIssuesReferences,body *' 0 '{"closingIssuesReferences":[],"body":"Closes #7"}'
  next_gh_rule "$D" 'pr comment 70 *' 0 ''
  next_gh_rule "$D" 'issue edit 7 *' 0 ''
  next_gh_rule "$D" 'issue close 7 *' 0 ''
}
# only_merged: the calls that write to GitHub are the merge of 70 and what follows it.
only_merged() {
  [ "$(grep -vE '^(pr (view|list|checks)|issue view|api repos/acme/app/pulls/[0-9]+/files) ' "$D/gh.log" | cut -d' ' -f1-3 | xargs)" \
    = "pr merge 70 pr comment 70 issue edit 7 issue close 7" ] || { sed 's/^/    /' "$D/gh.log"; return 1; }
}
# next-step.sh exports this one for the merge scripts.
SHOTS=PIPELINE_SCREENSHOT_REWRITE_ENABLED=false

merge_project loop
shell $SHOTS 'bash "$S/fullsend-merge-loop.sh" 7 8 9'
[ $RC -eq 0 ] || echo "    $ERR"
next_check - "merge loop: the green pull request merges" 'grep -qx "LOOP: issue=#7 pr=#70 outcome=merged sha=abc70" <<<"$OUT"'
next_check - "merge loop: the wrapper's token blocks" \
  'grep -qx "LOOP: issue=#8 pr=#80 outcome=block-lock-mismatch" <<<"$OUT" && grep -qx "BLOCK: issue=#8 pr=#80 reason=block-lock-mismatch comment=skipped label=skipped" <<<"$OUT" && ! grep -q "^8 " "$D/core.log"'
next_check - "merge loop: the core's token blocks" \
  'grep -qx "LOOP: issue=#9 pr=#90 outcome=block-verdict" <<<"$OUT" && grep -qx "9 90" "$D/core.log"'
next_check - "merge loop: every issue is settled, exit 0" '[ $RC -eq 0 ] && [ "$(tail -n 1 <<<"$OUT")" = "LOOP: done" ]'
next_check - "merge loop: it writes to GitHub for the merged one only" only_merged

next_check ON7-8 "merge loop: the merge names the commit of the branch" \
  '[ "$(grep "^pr merge 70 " "$D/gh.log")" = "pr merge 70 --repo acme/app --merge --delete-branch --match-head-commit $(git -C "$W" rev-parse HEAD)" ]'

merge_project green-loop
shell $SHOTS 'bash "$S/fullsend-merge-green.sh" 7 8 9'
[ $RC -eq 0 ] || echo "    $ERR"
next_check - "merge script: one merges, two are blocked, by the wrapper and by the core" \
  '[ $RC -eq 0 ] && [ "$(grep "^MERGE: " <<<"$OUT")" = "MERGE: issue=#7 pr=#70 reason=green sha=abc70
MERGE: issue=#8 pr=#80 reason=block-lock-mismatch
MERGE: issue=#9 pr=#90 reason=block-verdict" ]'
next_check - "merge script: it writes to GitHub for the merged one only" only_merged

# The loop rebases and pushes before the gate, so the worktree and origin still agree.
# 7 and 8 change one file, which stacks 8 on 7; 7 also needs a rebase onto the base.
merge_project rebased
lock 8 0 "LOCK=ok issue=#8 files=none"
printf '%s\n' 1 2 3 4 5 6 7 8 9 > "$P/shared.txt"
git -C "$P" add shared.txt; git -C "$P" commit -qm "chore: shared"; git -C "$P" push -q
for n in 7 8; do
  w="$P/.claude/worktrees/wt-$n-x"
  git -C "$w" rebase -q staging; sed -i "s/^$((n * 2 - 9))\$/issue $n/" "$w/shared.txt"
  git -C "$w" commit -qam "feat: shared $n"; git -C "$w" push -qf
  next_gh_rule "$D" "pr view ${n}0 *--json files *" 0 '{"files":[{"path":"shared.txt"}]}'
  next_gh_rule "$D" "pr checks ${n}0 *" 0 '[{"name":"tests","state":"SUCCESS","link":"x"}]'
  next_gh_rule "$D" "pr merge ${n}0 *" 0 ''
  next_gh_rule "$D" "pr view ${n}0 *--json mergeCommit *" 0 "{\"mergeCommit\":{\"oid\":\"abc${n}0\"}}"
  next_gh_rule "$D" "pr view ${n}0 *--json closingIssuesReferences,body *" 0 "{\"closingIssuesReferences\":[],\"body\":\"Closes #$n\"}"
  next_gh_rule "$D" "pr comment ${n}0 *" 0 ''; next_gh_rule "$D" "issue edit $n *" 0 ''; next_gh_rule "$D" "issue close $n *" 0 ''
done
echo more > "$P/base.txt"; sed -i 's/^1$/one/' "$P/shared.txt"
git -C "$P" add base.txt shared.txt; git -C "$P" commit -qm "chore: base moves"; git -C "$P" push -q
shell $SHOTS 'bash "$S/fullsend-merge-loop.sh" 7 8'
next_check - "merge loop: a rebased and a stacked pull request still merge" \
  '[ "$(grep -c "^REBASE: pr=#[78]0 REBASE=done$" <<<"$ERR")" -eq 2 ] && [ "$(grep -c "^STACK: " <<<"$ERR")" -eq 2 ] && [ "$(grep -o "outcome=[a-z-]*" <<<"$OUT" | xargs)" = "outcome=merged outcome=merged" ] || { echo "    $OUT / $ERR"; false; }'

# From a worktree the loop finds the other worktrees by PIPELINE_PROJECT_ROOT only.
merge_project from-worktree
CWD="$W" shell $SHOTS PIPELINE_PROJECT_ROOT="$P" 'bash "$S/fullsend-merge-loop.sh" 7 8'
next_check - "merge loop: called in a worktree" \
  '[ "$(grep -o "outcome=[a-z-]*" <<<"$OUT" | xargs)" = "outcome=merged outcome=block-lock-mismatch" ]'

# A browser check that is still running is waited for, not blocked.
merge_project waits
config "${BROWSER[@]}"
checks 7 "[$OK,$(check "e2e suite" "")]"
next_gh_rule "$D" 'pr checks 70 *' 0 '[{"name":"e2e suite","state":"IN_PROGRESS","link":"x"}]'
{ declare -f next_gh_rule checks; printf 'GREEN=%q\n' "[$OK,$(check "e2e suite" SUCCESS)]"; echo 'checks 7 "$GREEN"'; } > "$D/on-sleep"
shell $SHOTS 'bash "$S/fullsend-merge-loop.sh" 7'
next_check - "merge loop: a running browser check is waited for, then it merges" \
  'grep -qx "LOOP: issue=#7 pr=#70 outcome=merged sha=abc70" <<<"$OUT" || { echo "    $OUT"; false; }'

# So is a head that GitHub shows late, for longer than the gate reads: the next call merges.
merge_project late-head
next_gh_rule "$D" 'pr checks 70 *' 0 '[{"name":"tests","state":"SUCCESS","link":"x"}]'
for _ in {1..400}; do git -C "$W" rev-parse HEAD~1; done > "$D/head-7"
shell $SHOTS 'bash "$S/fullsend-merge-loop.sh" 7'; first="$OUT"
: > "$D/head-7"
shell $SHOTS 'bash "$S/fullsend-merge-loop.sh" 7'
next_check - "merge loop: a head that GitHub shows late leaves the pull request pending, then it merges" \
  '[ "$(grep -E "outcome|pending" <<<"$first" | xargs)" = "LOOP: issue=#7 pr=#70 outcome=block-ci LOOP: pending issues=7" ] && grep -qx "LOOP: issue=#7 pr=#70 outcome=merged sha=abc70" <<<"$OUT" || { echo "    $first / $OUT"; false; }'
