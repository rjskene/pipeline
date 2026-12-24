# --- What a stage agent could do without the run noticing (ON4) ----------------------------------------------
# A table that leaves a case out. The issue has A1, A2 and A3, the last one a (review) case.
fresh; for n in 1 2 3; do issue $n; done
leaves_out() { good_acceptance "$1"; sed -i '/^| A[23] /d' "$(tree_of "$1")/.claude/scratch/issue-$(field "$1" issue)/cases.md"; }
once_out() { leaves_out "$1"; unset "ACT[2/acceptance]"; }
ACT=([1/acceptance]=leaves_out [2/acceptance]=once_out)
drive
next_check ON4-6 "a table that leaves out cases goes back once and then ends as acceptance-failed, before any executor" \
  'parked 1 acceptance-failed && [ "$(sent "role=acceptance issue=1 ")" = 2 ] && [ "$(sent "role=executor.* issue=1 ")" = 0 ] && grep -q "leaves out A2, A3" <<<"$(said_on issues/1)" && [ "$(count_on issues/1 "## Acceptance tests")" = 0 ]'
next_check ON4-7 "... and with a whole table the second time it goes on" 'merged 2 && [ "$(sent "role=acceptance issue=2 ")" = 2 ]'
next_check ON4-7 "a complete table goes on at once" 'merged 3 && [ "$(sent "role=acceptance issue=3 ")" = 1 ]'

# The same on a re-check, and a case heading below another heading, which is no case of the issue.
fresh; issue 1; issue 2 ready "$(sed 's#src/export.py#src/2.txt#; s/^## Affected areas$/<!--\n## Old cases\n### A4: gone\n-->\n&/' <<<"$GOOD")"
moves() { good_executor "$1"; on_staging "mkdir -p tests; echo 'grep -q done src/1.txt # base' > tests/a1.sh"; }
rechecks_less() {
  in_wt "$1" 'git fetch -q origin; git rebase origin/staging || { git checkout --ours tests; git add -A; GIT_EDITOR=true git rebase --continue; }; git push -q --force-with-lease origin HEAD'
  table '| A1 | fail-first | tests/a1.sh | x |' "$1"
}
ACT=([1/executor]=moves [1/acceptance/recheck]=rechecks_less); drive
next_check ON4-8 "a re-check whose table leaves out a case goes back once too" \
  'parked 1 acceptance-failed && [ "$(sent "role=acceptance issue=1 .*task=recheck")" = 2 ] && grep -q "leaves out A2" <<<"$(said_on issues/1)"'
next_check ON4-8 "a case heading outside the Acceptance section is not missed" 'merged 2 && [ "$(sent "role=acceptance issue=2 ")" = 1 ]'
fresh; issue 1; UNTIL='role=acceptance' drive; play; echo 'issue view 1 *--json body --jq*|down, once' > "$G/fail"; drive
next_check ON4-8 "an issue that cannot be read once uses up no try" 'merged 1 && [ "$(sent "role=acceptance ")" = 1 ]'

# The title of the pull request.
fresh; for n in 1 2 3 4; do issue $n; done
retitle() { change_pr "$(pr_of "$1")" --arg t "$2" '.title=$t'; }
change_pr() { local f="$G/prs/$1.json"; shift; jq "$@" "$f" > "$D/x" && mv "$D/x" "$f"; }
badly_named() { good_executor "$1"; retitle "$(field "$1" issue)" "Export the names"; }
renames() { [ "$(field "$1" attempt)" = 1 ] && [ "$(field "$1" role)" = executor ] && { badly_named "$1"; return; }; retitle "$(field "$1" issue)" "fix(export): quote the names"; }
red_first() { work "$1" 'touch check-red'; }
fresh_renames() { if [ "$(field "$1" reason)" = fallback ]; then retitle "$(field "$1" issue)" "fix: the names"; else badly_named "$1"; fi; }
passing() {
  in_wt "$1" 'mkdir -p tests; echo true > tests/a3.sh; git add tests; git commit -qm "test: acceptance"'
  table '| A1 | regression | tests/a3.sh | x |
| A2 | regression | tests/a3.sh | y |' "$1"; sed -i 's/^| A3 .*/| A3 | regression | tests\/a3.sh | z |/' "$(tree_of "$1")/.claude/scratch/issue-3/cases.md"
}
ACT=([1/executor]=renames [2/executor]=badly_named [3/acceptance]=passing [4/executor]=red_first [4/executor_retry]=fresh_renames)
UNTIL='role=executor issue=1 attempt=2' drive
READ="$(cat "$(field "$(grep "role=executor issue=1 attempt=2" <<<"$ALL")" report)" 2>/dev/null)"
drive
next_check ON4-9 "a title that is not conventional sends the executor back once, with that reason, and the corrected one goes on" \
  'merged 1 && [ "$(sent "role=executor issue=1 ")" = 2 ] && grep -q "gh pr edit [0-9]* --title" <<<"$READ" && [ "$(jq -r .title "$G/prs/$(pr_of 1).json")" = "fix(export): quote the names" ]'
next_check ON4-9 "... and one that stays ends as executor-incomplete" \
  'parked 2 executor-incomplete && [ "$(sent "role=executor.* issue=2 ")" = 2 ] && grep -q "What happened:.* title[.]" <<<"$(said_on issues/2)" && grep -q "not a conventional commit title: Export the names" <<<"$(said_on issues/2)"'
next_check ON4-10 "the run's own test: title passes" 'merged 3 && [ "$(sent "role=executor.* issue=3 ")" = 0 ] && [ "$(jq -r .title "$G/prs/$(pr_of 3).json")" = "test: export 3" ]'
next_check ON4-9 "a fresh executor that only corrects the title has done its work, though it made no commit" \
  'merged 4 && [ "$(sent "role=executor_retry issue=4 ")" = 2 ]'
unseen() { fresh_renames "$1"; [ "$(field "$1" reason)" != fallback ] || LEFT=1; }   # leaves no record
fresh; issue 1; ACT=([executor]=red_first [executor_retry]=unseen); UNTIL='^WAIT reason=agents' drive
[ "$(sent "role=executor_retry issue=1 ")" = 2 ]; SENT=$?; step -- --idle; drive
next_check ON4-9 "... also when it left no record" '[ "$SENT" = 0 ] && merged 1 && [ "$(sent "role=executor_retry issue=1 ")" = 2 ]'
fresh; issue 1; ACT=([executor]=red_first [executor_retry]=unseen); UNTIL='^WAIT reason=agents' drive
[ "$(sent "role=executor_retry issue=1 ")" = 2 ]; SENT=$?; S=run-b; step -- --resume; drive
next_check ON4-9 "... and when another session took the run over" '[ "$SENT" = 0 ] && merged 1 && [ "$(sent "role=executor_retry issue=1 ")" = 2 ]'
# Taken over before the correction: the agent knows of the title only from its report.
told() {
  if [ "$(field "$1" attempt)" = 1 ]; then badly_named "$1"
  elif grep -qs "gh pr edit [0-9]* --title" "$(field "$1" report)"; then retitle "$(field "$1" issue)" "fix(export): quote the names"; fi
}
fresh; issue 1; ACT=([executor]=told); UNTIL='role=executor issue=1 attempt=2' drive
[ "$(sent "role=executor issue=1 attempt=2 ")" = 1 ]; SENT=$?; S=run-b DUE=""; step -- --resume; drive
next_check ON4-9 "... and when another session took the run over before the correction, the executor gets the same report again" \
  '[ "$SENT" = 0 ] && merged 1 && [ "$(sent "role=executor issue=1 attempt=2 .*report=[^ ]*/failure-report.md")" = 2 ]'

# The state the run decides by, changed while its agents are out.
leaks() { grep '^LEAK: ' <<<"$(summary)"; }
rewrites() { good_executor "$1"; jq '.note="x"' "$STATE/issue-1.json" > "$D/x"; cp "$D/x" "$STATE/issue-1.json"; }
fresh; issue 1; ACT=([executor]=rewrites); drive
next_check ON4-11 "a changed issue-<n>.json while agents are out is listed as a leak" \
  'merged 1 && [ "$(leaks)" = "LEAK: issues=1 paths=.claude/scratch/pipeline-next/issue-1.json" ]'
fresh; issue 1; issue 2
hooks_write() { good_executor "$1"; echo '{}' >> "$STATE/dispatches.jsonl"; echo '{}' > "$STATE/issue-77.json"; }
ACT=([1/executor]=hooks_write); UNTIL='role=executor' drive
# The Stop hook writes the run file when it gives up.
jq '.status="stalled"' "$STATE/run-$S.json" > "$D/x"; cp "$D/x" "$STATE/run-$S.json"
drive
next_check ON4-12 "a changed dispatches.jsonl gives none, nor does the run file, which the Stop hook writes, nor the state of an issue that is not out" 'merged 1 && merged 2 && [ -z "$(leaks)" ] && [ "$(grep -c "{}" "$STATE/dispatches.jsonl")" = 1 ]'
