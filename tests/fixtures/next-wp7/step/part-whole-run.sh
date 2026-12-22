# --- A whole run of two issues -------------------------------------------------------------------------
fresh; issue 7; issue 9
wrong_model() { good_acceptance "$1"; leave "$1" sonnet; LEFT=1; }
echo old > "$P/old.txt"; mkdir "$P/notes"; echo a > "$P/notes/a.txt"      # there before the run
leaks_one() { good_executor "$1"; echo x > "$P/leak.txt"; }
leaks_more() { good_pr_eval "$1"; echo x > "$P/notes/b.txt"; echo '# mine' >> "$P/pipeline.config"; }
ACT=([9/acceptance]=wrong_model [7/executor]=leaks_one [9/pr_eval]=leaks_more)
UNTIL='role=pr_eval issue=9' drive
HEADS="$(state 7 .eval_dispatch_head) $(state 9 .eval_dispatch_head)"
REAL="$(git -C "$(wt 7)" rev-parse HEAD) $(git -C "$(wt 9)" rev-parse HEAD)"
next_check - "the pr-eval dispatch writes its head to the issue file" \
  '[ "$HEADS" = "$REAL" ] && [ "$(wc -c <<<"$HEADS")" = 82 ] && [ "$(jq -r .sha "$G/prs/100.json")" = null ]'
drive
next_check - "a whole run of two issues, from ready to merged, one dispatch for each stage" \
  'merged 7 && merged 9 && [ "$(sent "")" = 6 ] && [ "$(run_state .status)" = "done" ] && [ "$(git -C "$D/origin.git" show staging:src/7.txt)" = "done" ] && [ "$(git -C "$D/origin.git" show staging:src/9.txt)" = "done" ]'
next_check - "the summary lists a mismatch the stop hook wrote" \
  '[ "$(jq -c "select(.match == false) | .issue" "$STATE/dispatches.jsonl")" = 9 ] && grep -qE "^  MISMATCH acceptance issue=9 .* ran on [a-z0-9-]*sonnet" <<<"$(summary)"'
LEAK="$(grep '^LEAK: ' <<<"$(summary)")"
next_check - "a file written into the main checkout while an agent was out is listed with its issue" \
  'grep -qE "^LEAK: issues=7,9 paths=leak.txt$" <<<"$LEAK"'
next_check - "a new file in a folder that was already untracked is listed" 'grep -qE "paths=(.*,)?notes/b.txt(,|$)" <<<"$LEAK"'
next_check - "a changed pipeline.config while an agent was out is listed" 'grep -qE "paths=(.*,)?pipeline.config(,|$)" <<<"$LEAK"'
next_check - "... and what was there before is not, nor is anything repaired" \
  '[ "$(wc -l <<<"$LEAK")" = 2 ] && ! grep -qE "old.txt|notes/a|scratch" <<<"$LEAK" && [ -e "$P/leak.txt" ] && [ -e "$P/notes/b.txt" ]'
calls_before="$(wc -l < "$G/log")"; step -- --idle
next_check - "--idle on a run that has ended prints DONE again and starts nothing" '[ "$LAST" = "DONE summary=$STATE/summary-$S.md" ] && [ "$(wc -l < "$G/log")" = "$calls_before" ]'
