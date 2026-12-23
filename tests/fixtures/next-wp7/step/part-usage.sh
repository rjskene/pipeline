# --- Usage, rows u and v ------------------------------------------------------------------------------------------
fresh; config 'PIPELINE_USAGE_GATE_SEVEN_DAY_ENABLED="false"'; usage 10 100; issue 1
step
next_check - "usage gate reads the config at a wave" '[ "$(sent "role=acceptance issue=1")" = 1 ] && [ "$(run_state .status)" = running ]'
usage 95 100; RESETS="$(date -u -d "$(jq -r .five_hour.resets_at "$D/usage") + 5 minutes" +%Y-%m-%dT%H:%M:%SZ)"; step; next_check - "over the limit with an agent out: it waits for the agent" '[ "$LAST" = "WAIT reason=agents" ]'
play; step; PAUSED="$OUT"; CRON="$(sed -n 's/^PAUSE .* cron=//p' <<<"$OUT")"
next_check WP7-1u "pause-5h: no agent goes out, and the run is paused with the time to go on" \
  '[ -z "$LINES" ] && grep -q "^PAUSE resume_at=$RESETS cron=/" <<<"$LAST" && [ "$(labels 1)" = in-progress ] && [ "$(run_state ".waves[0].issues[0]")" = 1 ]'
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
resume_command() { summary | sed -n 's/^The weekly usage limit stopped the run. Go on with: //p'; }
step; play; usage 10 100; step
next_check WP7-1v "halt-7d: the run ends with a summary that has the resume command and every issue" \
  '[ "$LAST" = "DONE summary=$STATE/summary-$S.md" ] && [ "$(run_state .status)" = halted ] && [ "$(resume_command)" = "/pipeline-next:run 1 2" ] && [ "$(sed -n "/Still open/,/^## D/p" <<<"$(summary)" | grep -c "^- #")" = 2 ]'
usage 10 10; CMD="$(resume_command)"; S=run-b
# shellcheck disable=SC2086
drive -- --start ${CMD#/pipeline-next:run}
next_check WP7-1v "... and that command, in another session, finishes them" 'merged 1 && merged 2 && [ "$(sent "")" = 6 ]'

# The command is for this run alone: not for what else is ready, nor for another session's run.
fresh; issue 1; issue 2; issue 3; step -- --start 1 --campaign; play; usage 10 100; step; CMD="$(resume_command)"; usage 10 10
S=run-b; step -- --start 2; S=run-a; DUE=""
# shellcheck disable=SC2086
drive -- --start ${CMD#/pipeline-next:run}
next_check - "a halted run of one issue goes on with that one, beside another session's run" \
  '[ "$CMD" = "/pipeline-next:run 1 --campaign" ] && merged 1 && [ "$(run_state .campaign)" = true ] && [ "$(labels 3)" = ready ] && [ "$(jq -r .status "$STATE/run-run-b.json")" = running ]'
