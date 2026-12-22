# cases-summary.sh — next-run-summary.sh (WP2 case 6). Sourced by tests/test-next-roles.sh,
# which provides T, P, NEXT, FIX and run. Nothing writes the record yet, so the lines are
# fixtures in the format of the build plan's section 2.6.
SUMMARY="$NEXT/scripts/next-run-summary.sh"
RECORD="$P/.claude/scratch/pipeline-next/dispatches.jsonl"
# summary <fixture> <session>: summarize a session of that record.
summary() { mkdir -p "$(dirname "$RECORD")"; cp "$FIX/$1.jsonl" "$RECORD"; run "$SUMMARY" -- "$2"; }
# listed <agent>...: the summary lists exactly these dispatches, in this order.
listed() { [ $RC -eq 0 ] && [ "$(sed -nE 's/^  [A-Z]+ .*\(agent ([^,]+), .*/\1/p' <<<"$OUT" | tr '\n' ' ')" = "$*${*:+ }" ]; }
has() { grep -qF -- "$1" <<<"$OUT"; }

echo "== next-run-summary.sh"

run "$SUMMARY" -- s-one
next_check - "no record: it says so and exits 0" '[ $RC -eq 0 ] && has "no record at $RECORD, so nothing was compared"'

summary one-mismatch s-one
next_check WP2-6 "a record with one mismatch in the session: the summary lists exactly that dispatch" \
  'listed a1 && has "3 recorded, 1 not confirmed" && [ "$(wc -l <<<"$OUT")" -eq 2 ]'
next_check - "with what was requested and what ran" \
  'has "  MISMATCH executor issue=12 attempt=1 task=implement: requested opus/high, ran on claude-opus-5-5/medium (agent a1, 2026-12-22T10:00:00Z)"'
RUN_CWD="$T/wt" run "$SUMMARY" -- s-one
next_check - "from a worktree, the main checkout's record is read" 'listed a1'
run "$SUMMARY" -- s-three
next_check - "nothing for the session: it says so and exits 0" 'listed && has "session s-three: none in $RECORD, so nothing was compared"'
grep '"match": true' "$FIX/one-mismatch.jsonl" > "$RECORD"; run "$SUMMARY" -- s-one
next_check - "all as requested: one line that says it" 'listed && [ "$OUT" = "Dispatches of session s-one: 2 recorded, all on the model and effort requested." ]'
: > "$RECORD"; run "$SUMMARY" -- s-one
next_check - "an empty record: nothing for the session" 'listed && has "none in"'

summary damaged s-one
next_check - "a dispatch whose match is unknown or missing is listed too" \
  'listed c2 c3 c4 && has "  UNKNOWN executor issue=12 attempt=1 task=implement: requested opus/high, ran on unread/unread (agent c2, " && [ "$(grep -c "^  UNKNOWN " <<<"$OUT")" -eq 2 ]'
next_check - "lines that cannot be read are named by number and do not stop the summary" \
  'has "4 recorded, 3 not confirmed" && has "Not readable, so not counted: line 3, 6, 7, 8 of $RECORD"'
next_check - "control characters in a field do not reach the terminal" '[ "$(tr -d "[:print:]\n" <<<"$OUT" | wc -c)" -eq 0 ] && [ "$(wc -l <<<"$OUT")" -eq 5 ]'
run "$SUMMARY" -- s-nobody
next_check - "they are named for a session without a dispatch as well" 'listed && has "line 3, 6, 7, 8 of"'

rm "$RECORD"; mkdir "$RECORD"; run "$SUMMARY" -- s-one
next_check - "a record that cannot be read is an error, not an empty summary" '[ $RC -eq 1 ] && [ -z "$OUT" ] && [[ "$ERR" == *"$RECORD could not be read"* ]]'
rmdir "$RECORD"
run "$SUMMARY"; NONE=$RC; run "$SUMMARY" -- a b; TWO=$RC; run "$SUMMARY" -- --all
next_check - "no session id, two of them or a flag is a usage error" '[ "$NONE$TWO$RC" = 222 ] && [ -z "$OUT" ]'
