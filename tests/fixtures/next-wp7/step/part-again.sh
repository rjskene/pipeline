# --- One call too many, and a first call that did not get far -----------------------------------------------
# quiet <arguments>: the call answers DONE with the summary of session $S, and no issue, pull
# request, worktree or other run is touched.
seen() { cat "$G"/issues/*.json "$G"/prs/*.json 2>/dev/null; git -C "$P" worktree list; cat "$STATE"/run-*.json "$STATE"/issue-*.json 2>/dev/null; }
quiet() {
  local before calls_before; before="$(seen)" calls_before="$(wc -l < "$G/log")"
  step "$@"
  [ $RC -eq 0 ] && [ "$OUT" = "DONE summary=$STATE/summary-$S.md" ] && [ -s "$STATE/summary-$S.md" ] \
    && [ "$(seen)" = "$before" ] && [ "$(wc -l < "$G/log")" = "$calls_before" ]
}
planned() { grep '^SLATE=' <<<"$OUT"; }
may_stop() { guard; [ "$GRC" = 0 ]; }
nothing_starts() { [ $RC -eq 1 ] && [ -z "$OUT" ] && [ "$(labels 1),$(labels 2)" = ready,ready ]; }
PLAIN=1

# The review's example: the run was for #1, and #2 is ready too.
fresh; issue 1; issue 2; drive -- --start 1
next_check - "after DONE one more plain call answers DONE again and leaves the other ready issue alone" \
  'merged 1 && quiet && [ "$(labels 2)" = ready ] && [ ! -e "$(wt 2)" ] && may_stop'
next_check - "... so does one with --resume, as from a late cron" 'quiet -- --resume'
next_check - "... with --idle" 'quiet -- --idle'
next_check - "... and with an issue but without --start, which says what is missing" 'quiet -- 2 && grep -q -- "only --start begins another" <<<"$ERR"'
rm "$STATE/summary-$S.md"
step; next_check - "a summary that is gone is written again" '[ "$LAST" = "DONE summary=$STATE/summary-$S.md" ] && merged 1 && [ "$(labels 2)" = ready ]'
drive -- --start ""
next_check - "--start begins the next run of the session, over what is ready" 'merged 2 && [ "$(run_state ".slate[]")" = 2 ]'

# What the owner types reaches the script through the skill's line, where the harness puts it in
# place of $ARGUMENTS as it stands. types <text>: that line, run by a shell.
SKILL_LINE="$(sed -n '/next-step[.]sh/{p;q}' "$NEXT/skills/run/SKILL.md")"
types() {
  local line="${2-$SKILL_LINE}"
  line="${line//'${CLAUDE_PLUGIN_ROOT}'/"$NEXT"}"; line="${line//'${CLAUDE_SESSION_ID}'/"$S"}"
  printf '%s\n' "${line//'$ARGUMENTS'/"$1"}" > "$D/line.sh"
  run "$D/line.sh" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null TMPDIR="$D/tmp"
}
three() { fresh; issue 1; issue 2; issue 3 block-failed; }
three; types '#3'
next_check - "/pipeline-next:run #3 through the skill's line: the named park starts over, and no other issue" \
  '[ "$(planned)" = "SLATE=3" ] && [ "$(labels 1),$(labels 2),$(labels 3)" = ready,ready,in-progress ]'
bad=""
while IFS='|' read -r want campaign text; do
  three; types "$(printf '%b' "$text")"
  [ "$(planned)" = "SLATE=$want" ] && [ "$(run_state .campaign)" = "$campaign" ] || bad+=" [$text: $(planned)]"
done <<'L'
1,2|false|#1 #2
2|false|2
2|true|#2 --campaign
2|true|--campaign\t#2
1|false|\n#1\n
1,2|false|
1,2|true|--campaign
L
next_check - "... with and without the number sign, flags beside them, or nothing: the slate is what was typed" '[ -z "$bad" ] || { echo "   $bad"; false; }'
bad=""
three
for text in '#1, #2' '#1 and #2' '*' '#' '#1#2' "'#1" '#1 --all'; do
  types "$text"; [ $RC -ne 0 ] && [ -z "$OUT" ] && [ "$(labels 1),$(labels 2),$(labels 3)" = ready,ready,block-failed ] || bad+=" [$text]"
done
next_check - "words it does not know start nothing" '[ -z "$bad" ] && [ ! -e "$STATE/run-$S.json" ] || { echo "   $bad"; false; }'
# Without the quotes a # begins a comment, and the shell drops it and what follows.
bad="" BARE="${SKILL_LINE//"'"/}" NO_BRACKETS="${SKILL_LINE/'[$ARGUMENTS]'/'$ARGUMENTS'}"
for line in "$BARE" "$NO_BRACKETS" "${NO_BRACKETS//"'"/}" "${BARE/'[$ARGUMENTS]'/2 --end #3}" "${BARE/'[$ARGUMENTS]'/--end #3}"; do for text in '#1 #2' '--campaign #3' '2 #3' '2 --campaign #3' '#3 --campaign'; do
  [[ "$line" != *"'"* ]] || text="${text%%#*}"
  types "$text" "$line"; [ $RC -eq 2 ] && [ -z "$OUT" ] && grep -q "in quotes" <<<"$ERR" && [ "$(labels 1),$(labels 2),$(labels 3)" = ready,ready,block-failed ] || bad+=" [$line: $text]"
done; done
next_check - "nor does the line that lost its quotes or its brackets, wherever the # stands, and it says why" \
  '[ -z "$bad" ] && [ ! -e "$STATE/run-$S.json" ] || { echo "   $bad"; false; }'
types '#2' "$BARE"
next_check - "... but where the # stands in one word with the bracket, nothing is lost with the quotes" '[ "$(planned)" = "SLATE=2" ]'
three
for form in '' '#1'; do step -- $form; done
next_check - "... and leave no request behind that a later call would start" 'nothing_starts'

# The first call fails, before and in a session that has a run behind it.
fresh; issue 1; issue 2; echo 'issue view 1 *|down' > "$G/fail"
step -- --start 1 --campaign; FIRST="$RC$(grep -cE '^(DISPATCH|WAIT|DONE)' <<<"$OUT")"; : > "$G/fail"; step
next_check - "a first call that failed is repeated without its arguments, and only what was asked for starts" \
  '[ "$FIRST" = 10 ] && [ "$(planned)" = "SLATE=1" ] && [ "$(run_state .campaign)" = true ] && [ "$(labels 2)" = ready ] && [ -z "$(ls "$STATE" | grep request)" ]'
drive; echo 'issue view 2 *|down' > "$G/fail"
step -- --start 2; FIRST="$RC"; : > "$G/fail"; step
next_check - "... also after an earlier run of the session" '[ "$FIRST" = 1 ] && [ "$(planned)" = "SLATE=2" ]'
fresh; issue 1; issue 2; touch "$G/no-ci"; step -- --start 1; FIRST="$LAST"; rm "$G/no-ci"; step -- 2
next_check - "... and after a refusal, once there is CI" \
  '[ "$FIRST" = "REFUSED reason=no-ci" ] && [ "$(planned)" = "SLATE=1" ] && [ "$(labels 2)" = ready ] && grep -q ignored <<<"$ERR"'
fresh; issue 1; issue 2
for form in "" --resume --idle 2; do
  # shellcheck disable=SC2086
  step -- $form; next_check - "in a session that never had a run nothing starts without --start: ${form:-plain}" 'nothing_starts && grep -q "only --start begins one" <<<"$ERR"'
done
step -- --start 1,2; FIRST=$RC; step
next_check - "a mistyped list of issues, and then the plain call: nothing starts" '[ "$FIRST" = 2 ] && nothing_starts'
echo if >> "$P/pipeline.config"; step -- --start 1; FIRST="$RC"; config; step
next_check - "... the same after a config that could not be read" '[ "$FIRST" = 1 ] && nothing_starts'
mkdir -p "$STATE"; echo '{}' > "$STATE/request-$S.json"; step
next_check - "... and after a call killed while it kept the request" nothing_starts

# After a halt, and with another session's run about.
fresh; issue 1; issue 2; usage 10 100; step -- --start 1; HALTED="$(run_state .status)"; usage 10 10
next_check - "after a halt a call too many answers DONE, also with --resume" '[ "$HALTED" = halted ] && quiet && quiet -- --resume && [ "$(labels 1)" = ready ]'
S=run-b; step -- --start 2; S=run-a
next_check - "... and does not take over the run of another session" 'quiet -- --resume && S=run-b && [ "$(run_state .status)" = running ]'
S=run-a; step -- --start --resume
next_check - "--start --resume does" 'grep -q "^TAKEOVER: sessions=run-b issues=2" <<<"$OUT"'
S=run-b; next_check - "the session whose run was taken over is told, and starts nothing" 'step && quiet && grep -q "run-a has taken" <<<"$(summary)"'
S=run-a; drive; S=run-b
next_check - "... also when that other run has ended" '[ "$(labels 2)" = merged ] && quiet && [ "$(labels 1)" = ready ]'
