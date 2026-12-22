# --- Usage, rows u and v ------------------------------------------------------------------------------------------
fresh; config 'PIPELINE_USAGE_GATE_SEVEN_DAY_ENABLED="false"'; usage 10 100; issue 1
step
next_check - "usage gate reads the config at a wave" '[ "$(sent "role=acceptance issue=1")" = 1 ] && [ "$(run_state .status)" = running ]'
usage 95 100; step; next_check - "over the limit with an agent out: it waits for the agent" '[ "$LAST" = "WAIT reason=agents" ]'
play; step; PAUSED="$OUT"; CRON="$(sed -n 's/^PAUSE .* cron=//p' <<<"$OUT")"
next_check WP7-1u "pause-5h: no agent goes out, and the run is paused with the time to go on" \
  '[ -z "$LINES" ] && grep -qE "^PAUSE resume_at=20[0-9T:-]+Z cron=/" <<<"$LAST" && [ "$(labels 1)" = in-progress ] && [ "$(run_state ".waves[0].issues[0]")" = 1 ]'
next_check WP7-5a "... the state is saved: status paused, the finished stage kept, nobody out" \
  '[ "$(run_state ".status, (.out | length)" | paste -sd,)" = paused,0 ] && [ "$(state 1 .want.role)" = executor ] && [ "$(count_on issues/1 "## Acceptance tests")" = 1 ]'
next_check - "the PAUSE line names a file with the cron block" \
  '[ -s "$CRON" ] && grep -q "/pipeline-next:run --resume" "$CRON" && grep -qF "bash \"$NEXT/scripts/next-step.sh\" --session $S --resume, in the foreground with the Bash timeout at 600000" "$CRON" && ! grep -q CLAUDE_PLUGIN_ROOT "$CRON"'
usage 10 100
GATECMD="$(grep -oE 'bash "[^"]*/usage-gate\.sh"' "$CRON" | head -n 1)"
GATE="$(cd "$P" && env -i PATH="$D/bin:$PATH" HOME="$T" bash -c "$GATECMD" 2>&1)"
next_check - "usage gate reads the config on resume" 'grep -q "decision=proceed reason=seven-day-muted" <<<"$GATE"'
drive -- --resume
next_check WP7-1u "... and the call of the cron goes on where it stopped" 'merged 1 && [ "$(sent "")" = 3 ] && [ "$(count_on issues/1 "## Acceptance tests")" = 1 ]'

fresh; issue 1; issue 2 ready "${GOOD//src\/export.py/src\/2.txt}"$'\n\nBlocked by #1'
step; play; usage 10 100; step
next_check WP7-1v "halt-7d: the run ends with a summary that has the resume command and every issue" \
  '[ "$LAST" = "DONE summary=$STATE/summary-$S.md" ] && [ "$(run_state .status)" = halted ] && grep -q "/pipeline-next:run --resume" <<<"$(summary)" && [ "$(sed -n "/Still open/,/^## D/p" <<<"$(summary)" | grep -c "^- #")" = 2 ]'
usage 10 10; S=run-b; drive -- --resume
next_check WP7-1v "... and that command, in another session, finishes them" 'merged 1 && merged 2 && [ "$(sent "")" = 6 ]'
