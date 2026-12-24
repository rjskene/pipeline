# --- Calls that take long, and what a killed one leaves at work -------------------------------------------------
# until_there <file>: a command that waits for it, a minute at most.
until_there() { echo "for i in \$(seq 300); do [ ! -e $1 ] || break; sleep 0.2; done"; }
appears() { for _ in $(seq 300); do [ ! -e "$1" ] || return 0; sleep 0.1; done; return 1; }
# call: one call in a process group of its own, which is PID.
call() {
  (cd "$P" && exec env -i PATH="$D/bin:$PATH" HOME="$T" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null TMPDIR="$D/tmp" \
    setsid bash "$NEXT/scripts/next-step.sh" --session "$S" "$@" > "$D/called" 2>&1) &
  PID=$!
}
GO="$D/go"

# The harness moves a long call to the background: it works on, and the session has no line yet.
fresh; rm -f "$GO"; config "PIPELINE_INSTALL_CMD='$(until_there "$GO")'"; issue 1
call --start "[1]"; appears "$STATE/setup-1.pid"
step; SECOND="$LAST"; guard "$SHELL_OUT"; WITH=$GRC; guard; WITHOUT=$GRC
next_check - "a call while an earlier one is at work: wait for that one, not for agents" '[ "$SECOND" = "WAIT reason=call" ] && [ -z "$LINES" ]'
next_check - "... the session may stop while it runs in the background, and not when nothing would wake it" '[ $WITH = 0 ] && [ $WITHOUT = 2 ]'
touch "$GO"; wait "$PID"; guard "$SHELL_OUT"
next_check - "... it prints the one agent to start, and then a shell command alone does not let the session stop" \
  '[ "$(grep -c "^DISPATCH " "$D/called")" = 1 ] && [ "$(run_state ".out | length")" = 1 ] && [ $GRC = 2 ] && grep -q "ended in the background" <<<"$GOUT"'
DUE="$(grep "^DISPATCH " "$D/called")"; ALL="$DUE"$'\n'; drive; next_check - "... and the run goes on" 'merged 1 && [ "$(sent "")" = 3 ]'

# A killed call leaves its merge loop at work, which keeps the lock.
fresh; rm -f "$GO"; issue 1; UNTIL='role=pr_eval' drive; play; echo PENDING > "$G/ci-$(pr_of 1)"
sed -i "2i [ \"\$1 \$2\" != 'pr checks' ] || { touch '$D/checks'; $(until_there "$GO"); }" "$D/bin/gh"; rm -f "$D/checks"
call; appears "$D/checks"; kill -9 "$PID"; rm "$G/ci-$(pr_of 1)"; (sleep 5; touch "$GO") &
step; next_check - "the merge loop of a killed call: the next one waits until it is over, and then works" '[ -e "$GO" ] && ! grep -q "reason=\(agents\|call\)" <<<"$OUT"'
sed -i 2d "$D/bin/gh"; drive; next_check - "... with one merge in the end" 'merged 1 && [ "$(calls "^pr merge")" = 1 ]'

# An install that never ends.
printf '#!/bin/bash\n[[ "$*" != *setup-worktree.sh* ]] || set -- "$1" "$2" 1 "${@:4}"\nexec %q "$@"\n' "$(command -v timeout)" > "$D/bin/timeout"; chmod +x "$D/bin/timeout"
fresh; config 'PIPELINE_INSTALL_CMD="sleep 60"'; issue 1; drive; rm "$D/bin/timeout"
next_check - "an install without an end is cut off, and after three tries the issue is parked" \
  'parked 1 acceptance-failed && [ "$(sent "")" = 0 ] && grep -q "not done after [0-9]* seconds" <<<"$(said_on issues/1)"'

# Killed while git fills the new worktree.
half() {
  fresh; rm -f "$GO"; on_staging 'echo "a.slow filter=slow" > .gitattributes; echo x > a.slow; echo z > zz.txt'
  git -C "$P" config filter.slow.smudge "$(until_there "$GO"); cat"; issue 1
  call --start "[1]"; appears "$P/.git/worktrees/wt-1-fix-export-export-1/index.lock"; kill -9 -- "-$PID"
  HALF="$(cat "$P"/.git/worktrees/*/locked)"
}
whole() { [ "$HALF" = initializing ] && [ -n "$LINES" ] && [ -z "$(git -C "$(wt 1)" status --porcelain 2>&1)" ] && [ -e "$(wt 1)/zz.txt" ]; }
half; (sleep 3; touch "$GO") & step
next_check - "a call killed while its setup goes on: the next one waits for that, and the worktree is whole" '[ -e "$GO" ] && whole'
half; kill -9 -- "-$(cat "$STATE/setup-1.pid")"; touch "$GO"; step
next_check - "... with the setup killed too: the half-filled worktree is made again" whole
drive; next_check - "... and the issue is merged" 'merged 1'
