# cases-check.sh — next-check.sh (WP5 cases 5 to 7). Sourced by tests/test-next-check.sh.
echo "== next-check.sh"

ck_project green
ck_run; HEAD_SHA="$(ck_head)"
next_check - "all green: one line of spec 6.7, exit 0, nothing on stderr" \
  '[ $RC -eq 0 ] && [ "$OUT" = "CHECK=green issue=#7 head=$HEAD_SHA log=$STATE/check-7-${HEAD_SHA:0:12}.log" ] && [ -f "$LOG" ] && [ ! -s "$D/err" ]'
next_check - "the receipt is green for that head" \
  '[ "$(ck_receipt "[.v,.issue,.head,.check,.reason,.lock]|map(tostring)|join(\" \")")" = "1 7 $HEAD_SHA green ok ok" ]'
next_check - "the acceptance command runs once for each locked file" \
  'diff "$D/ran" <(printf "%s|1|%s\n" "$W" "tests/a one.sh" "$W" tests/b.sh)'
next_check - "the lock calls are those of the build plan, from the worktree" \
  'diff "$D/lock/calls" <(printf "%s|%s\n" "$W" "verify 7" "$W" "files 7 --kind acceptance")'
next_check - "nothing is left in the worktree or beside the receipt" \
  '[ -z "$(git -C "$W" status --porcelain)" ] && [ "$(ls -A "$STATE" | wc -l)" -eq 2 ]'

# --- 5: whose command runs
ck_config "PIPELINE_TEST_CMD='bash \"$D/run.sh\"'"
printf '%s\n' 'PIPELINE_NEXT_ACCEPTANCE_CMD="true"' 'PIPELINE_TEST_CMD="true"' "touch '$D/worktree-config-ran'" > "$W/pipeline.config"
ck_run
next_check WP5-5a "a worktree's own pipeline.config: the main checkout's command runs" \
  '[ $RC -eq 0 ] && [ "$(ck_ran)" -eq 2 ] && [ ! -e "$D/worktree-config-ran" ]'
CK_CWD="$W" ck_run
next_check WP5-5b "the same when the check is called from the worktree" '[ "$(ck_ran)" -eq 2 ] && [ ! -e "$D/worktree-config-ran" ]'
ck_run PIPELINE_PROJECT_ROOT="$W"
next_check WP5-5c "the same when PIPELINE_PROJECT_ROOT names the worktree" '[ "$(ck_ran)" -eq 2 ] && [ ! -e "$D/worktree-config-ran" ]'
rm "$W/pipeline.config"

# --- {files}
ck_config "PIPELINE_TEST_CMD=false" "PIPELINE_NEXT_ACCEPTANCE_CMD='bash \"$D/run.sh\" {files} --last'"
ck_run
next_check - "with {files} the acceptance command runs once" \
  '[ $RC -eq 0 ] && diff "$D/ran" <(printf "%s|3|%s\n" "$W" "tests/a one.sh tests/b.sh --last")'
ck_config "PIPELINE_NEXT_ACCEPTANCE_CMD='bash \"$D/run.sh\" \"{files}\"'"
ck_run
next_check - "{files} in quotes is still one argument for each file" '[ $RC -eq 0 ] && grep -q "|2|" "$D/ran"'

# --- hostile names
ck_project names
N1='tests/$(touch pwned).sh'; N2="tests/x'; touch pwned; '.sh"; N3='tests/`touch pwned` & touch pwned.sh'; N4='-n.sh'
printf '%s\n' "$N1" "$N2" "$N3" "$N4" > "$D/lock/files"
while IFS= read -r f; do echo 'exit 0' > "$W/$f"; done < "$D/lock/files"
ck_commit "test: names"
ck_run
next_check - "a file name cannot add a word, an option or a command" \
  '[ $RC -eq 0 ] && [ ! -e "$W/pwned" ] && diff "$D/ran" <(printf "%s|1|%s\n" "$W" "$N1" "$W" "$N2" "$W" "$N3" "$W" "./$N4")'
ck_config "PIPELINE_NEXT_ACCEPTANCE_CMD='bash \"$D/run.sh\" {files}'"
ck_run
next_check - "nor with {files}" '[ $RC -eq 0 ] && [ ! -e "$W/pwned" ] && [ "$(cat "$D/ran")" = "$W|4|$N1 $N2 $N3 ./$N4" ]'

# --- 6: stopping at the first red
ck_project order
ck_config "PIPELINE_TEST_CMD='bash \"$D/run.sh\"'" "PIPELINE_NEXT_CHECK_CMD='touch \"$D/check-ran\"'"
ck_run
next_check WP5-6a "control: all green, the check command runs" '[ $RC -eq 0 ] && [ "$(ck_ran)" -eq 2 ] && [ -e "$D/check-ran" ]'
rm "$D/check-ran"; echo mismatch > "$D/lock/verify"; ck_run
next_check WP5-6b "a lock mismatch: red, and no command runs" \
  '[ $RC -eq 1 ] && [[ "$OUT" == CHECK=red\ * ]] && [ "$(ck_ran)" -eq 0 ] && [ ! -e "$D/check-ran" ] && [ "$(ck_receipt "\"\(.reason) \(.step) \(.lock)\"")" = "lock-mismatch lock mismatch" ]'
next_check - "its log names the files and says to restore them" '[ "$(grep -A 2 "^A locked file" "$LOG" | tail -n 2)" = "$(printf "  tests/a one.sh\n  tests/b.sh")" ] && grep -qi "^restore each one" "$LOG"'
for tok in recheck error silent nonsense; do
  echo "$tok" > "$D/lock/verify"; ck_run
  want=lock-error; [ "$tok" != recheck ] || want=lock-recheck
  next_check WP5-6c "the lock says $tok: error, exit 2, reason $want, and no command runs" \
    '[ $RC -eq 2 ] && [[ "$OUT" == "CHECK=error issue=#7 "* ]] && [ "$(ck_receipt .reason)" = "$want" ] && [ "$(ck_ran)" -eq 0 ]'
done
rm "$D/lock/verify"; touch "$D/lock/files-fail"; ck_run
next_check - "the file list cannot be read: error, and no command runs" '[ $RC -eq 2 ] && [ "$(ck_receipt .reason)" = lock-error ] && [ "$(ck_ran)" -eq 0 ]'
rm "$D/lock/files-fail"
echo 'echo the-first-failed; exit 3' > "$W/tests/a one.sh"; ck_commit "test: red"; ck_run
next_check WP5-6d "a red acceptance test: the next file and the check command do not run" \
  '[ $RC -eq 1 ] && [ "$(ck_ran)" -eq 1 ] && [ ! -e "$D/check-ran" ] && [ "$(ck_receipt "\"\(.reason) \(.head)\"")" = "acceptance-red $(ck_head)" ]'
next_check - "the log ends with the output, the exit code and the command" \
  'tail -n 6 "$LOG" | grep -x the-first-failed >/dev/null && tail -n 1 "$LOG" | grep "^Exit code 3 from: .*run.sh" >/dev/null'
echo 'exit 0' > "$W/tests/a one.sh"; ck_commit "fix: green"
ck_config "PIPELINE_TEST_CMD='bash \"$D/run.sh\"'" "PIPELINE_NEXT_CHECK_CMD='echo lint; false'"; ck_run
next_check - "a red check command: red, reason check-red" '[ $RC -eq 1 ] && [ "$(ck_ran)" -eq 2 ] && [ "$(ck_receipt .reason)" = check-red ]'

# --- 7: nothing else runs. The runner logs every call, also one without a file.
ck_config "PIPELINE_TEST_CMD='bash \"$D/run.sh\"'" "PIPELINE_TYPECHECK_CMD='touch \"$D/typecheck-ran\"'"; ck_run
next_check WP5-7a "no check command set: one call for each locked file and nothing else" \
  '[ $RC -eq 0 ] && [ "$(ck_ran)" -eq 2 ] && ! grep -q "|0|" "$D/ran" && [ ! -e "$D/typecheck-ran" ]'
: > "$D/lock/files"; ck_run
next_check WP5-7b "no locked acceptance file: green, and the test command does not run without one" \
  '[ $RC -eq 0 ] && [ "$(ck_ran)" -eq 0 ] && grep -q "no locked acceptance file; skipped" "$LOG"'
ck_config "PIPELINE_NEXT_CHECK_CMD=false"; ck_run
next_check - "no locked acceptance file: the check command still runs" '[ $RC -eq 1 ] && [ "$(ck_receipt .reason)" = check-red ]'
echo mismatch > "$D/lock/verify"; ck_run
next_check - "no locked acceptance file: the lock still counts" '[ $RC -eq 1 ] && [ "$(ck_receipt .reason)" = lock-mismatch ]'
rm "$D/lock/verify"

# --- what a check says about a head
ck_project dirty
echo more >> "$W/README.txt"; ck_run
next_check - "an uncommitted change: the commands run, but red, and the receipt claims no head" \
  '[ $RC -eq 1 ] && [ "$(ck_ran)" -eq 2 ] && [ "$(ck_receipt "\"\(.check) \(.reason) <\(.head)> \(.tree_head)\"")" = "red uncommitted <> $(ck_head)" ] && grep -q "README.txt" "$LOG"'
git -C "$W" checkout -q README.txt; echo new > "$W/forgotten.txt"; ck_run
next_check - "a new file that is not committed: the same" '[ $RC -eq 1 ] && [ -z "$(ck_receipt .head)" ] && grep -q "?? forgotten.txt" "$LOG"'
rm "$W/forgotten.txt"; echo 'exit 1' > "$W/tests/b.sh"; ck_run
next_check - "a test that fails on uncommitted files: its own failure is the reason, and still no head" \
  '[ $RC -eq 1 ] && [ "$(ck_receipt "\"\(.reason) <\(.head)>\"")" = "acceptance-red <>" ]'
git -C "$W" checkout -q tests/b.sh
echo 'echo x > left.txt' > "$W/tests/b.sh"; ck_commit "test: litter"; ck_run
next_check - "a test that leaves a file git does not ignore: red, so the executor ignores it" \
  '[ $RC -eq 1 ] && [ "$(ck_receipt "\"\(.reason) <\(.head)>\"")" = "uncommitted <>" ]'
rm -f "$W/left.txt"; echo 'git commit -q --allow-empty -m "chore: x"' > "$W/tests/b.sh"; ck_commit "test: moves"; ck_run
next_check - "a commit made while it runs: red, and the receipt claims no head" \
  '[ $RC -eq 1 ] && [ "$(ck_receipt "\"\(.reason) <\(.head)>\"")" = "head-moved <>" ]'
echo 'exit 0' > "$W/tests/b.sh"; ck_commit "test: quiet"
# Git ignores none of it here: a project need not.
git -C "$W" rm -q .gitignore; ck_commit "chore: ignore nothing"
mkdir -p "$W/.claude/x"; echo x > "$W/.claude/x/y"; echo x > "$W/pipeline.config"; echo x > "$W/.env"; ln -s "$P" "$W/.venv"
ck_config "PIPELINE_TEST_CMD='bash \"$D/run.sh\"'" 'PIPELINE_SYNC_ENVS=".env"' 'PIPELINE_SYNC_VENVS=".venv"'; ck_run
next_check - "what the worktree setup put there is not uncommitted work" '[ $RC -eq 0 ]'
OUT="$(ck_env bash "$PLUG/scripts/next-check.sh" --uncommitted "$W")"; RC=$?
next_check - "--uncommitted: prints nothing for a clean worktree" '[ $RC -eq 0 ] && [ -z "$OUT" ]'
echo x > "$W/z.txt"; OUT="$(ck_env bash "$PLUG/scripts/next-check.sh" --uncommitted "$W")"
next_check - "--uncommitted: and the file otherwise" '[ "$OUT" = "?? z.txt" ]'

# --- the time limit
ck_project slow
# A child in the test's own group, and one that left it, as a browser does.
printf '%s\n' "sleep 301 & echo \$! >> '$D/pids'" "setsid sleep 302 & echo \$! >> '$D/pids'" 'sleep 303' > "$W/tests/b.sh"
ck_commit "test: hangs"
alive() { local p; for p in $(cat "$D/pids"); do kill -0 "$p" 2>/dev/null && return 0; done; return 1; }
ck_run PIPELINE_NEXT_CHECK_TIMEOUT_SECS=2
next_check - "the time limit bounds the run: red, reason timeout" '[ $RC -eq 1 ] && [ "$(ck_receipt .reason)" = timeout ] && [ $TOOK -lt 15 ]'
next_check - "and the test's children are gone, also one in its own process group" '[ "$(wc -l < "$D/pids")" -eq 2 ] && ! alive'
printf '%s\n' "sleep 304 & echo \$! >> '$D/pids'" > "$W/tests/b.sh"; ck_commit "test: leaves a child"; : > "$D/pids"
ck_run PIPELINE_NEXT_CHECK_TIMEOUT_SECS=60
next_check - "a child left behind by a green test does not hold the check, and is ended" '[ $RC -eq 0 ] && [ $TOOK -lt 30 ] && [ -s "$D/pids" ] && ! alive'
printf '%s\n' 'sleep 2.5' > "$W/tests/b.sh"; cp "$W/tests/b.sh" "$W/tests/a one.sh"; ck_commit "test: slow each"
ck_run PIPELINE_NEXT_CHECK_TIMEOUT_SECS=4
next_check - "the limit is for the whole run, not for each file" '[ $RC -eq 1 ] && [ "$(ck_receipt .reason)" = timeout ] && [ "$(ck_ran)" -eq 2 ]'
touch "$D/lock/hang"; ck_run PIPELINE_NEXT_CHECK_TIMEOUT_SECS=2
next_check - "a lock call that hangs: error, not red" '[ $RC -eq 2 ] && [ "$(ck_receipt .reason)" = lock-error ] && [ $TOOK -lt 15 ]'
rm "$D/lock/hang"

# --- what cannot run
ck_project broken
ck_config; ck_run
next_check - "no command to run the tests: error" '[ $RC -eq 2 ] && [ "$(ck_receipt .reason)" = no-command ]'
printf 'if then\n' > "$P/pipeline.config"; ck_run
next_check - "a config with a syntax error: error" '[ $RC -eq 2 ] && [ "$(ck_receipt .reason)" = config-error ]'
OUT="$(ck_env bash "$PLUG/scripts/next-check.sh" 7 "$P/.claude/worktrees" 2>/dev/null)"; RC=$?
next_check - "a folder that is not a worktree: error, not a check of the checkout around it" \
  '[ $RC -eq 2 ] && [ "$OUT" = "CHECK=error issue=#7 head=none log=none" ]'
OUT="$(ck_env bash "$PLUG/scripts/next-check.sh" 7x "$W" 2>/dev/null)"; RC=$?
next_check - "an issue that is not a number: usage error, no line" '[ $RC -eq 2 ] && [ -z "$OUT" ]'

# --- the real lock script
LOCK_CASE="next-check runs the shipped next-lock.sh"
if [ -f "$NEXT/scripts/next-lock.sh" ]; then
  ck_project shipped-lock
  BASE_SHA="$(git -C "$P" rev-parse staging)"
  jq -cn --arg base "$BASE_SHA" --arg acc "$(ck_head)" --arg a "$(git -C "$W" rev-parse "HEAD:tests/a one.sh")" --arg b "$(git -C "$W" rev-parse HEAD:tests/b.sh)" \
    '{v:1, issue:7, base_sha:$base, acceptance_sha:$acc,
      files:[{path:"tests/a one.sh", blob:$a, kind:"acceptance", mode:"100644"}, {path:"tests/b.sh", blob:$b, kind:"acceptance", mode:"100644"}],
      cases:[{id:"A1", mode:"fail-first", path:"tests/a one.sh", test:"a"}, {id:"A2", mode:"fail-first", path:"tests/b.sh", test:"b"}]}' > "$D/manifest"
  # Its comment, in each shape gh returns comments in.
  BODY="$(printf '## Acceptance tests\n\n| Case | Test |\n|---|---|\n| A1 | a |\n\n```json\n%s\n```\n' "$(cat "$D/manifest")")"
  jq -n --arg b "$BODY" '{title:"x", body:"y", labels:[], comments:[{id:"c1", author:{login:"owner"}, authorAssociation:"OWNER", createdAt:"2026-12-01T00:00:00Z", url:"https://github.com/acme/app/issues/7#issuecomment-1", body:$b}]}' > "$D/view.json"
  jq -n --arg b "$BODY" '[{id:1, user:{login:"owner"}, author_association:"OWNER", created_at:"2026-12-01T00:00:00Z", updated_at:"2026-12-01T00:00:00Z", body:$b}]' > "$D/api.json"
  next_gh_rule "$D" 'issue view 7*' 0 "$(cat "$D/view.json")"
  next_gh_rule "$D" 'api *issues/7/comments*' 0 "$(cat "$D/api.json")"
  real_run() { : > "$D/ran"; OUT="$(ck_env bash "$NEXT/scripts/next-check.sh" 7 "$W" 2>"$D/err")"; RC=$?; }
  real_run; REAL_OK="$RC $(ck_ran) $OUT"
  echo 'true # weaker' > "$W/tests/b.sh"; ck_commit "test: weaken"; real_run; REAL_BAD="$RC $(ck_ran) $OUT"
  next_check - "$LOCK_CASE" \
    '[[ "$REAL_OK" == "0 2 CHECK=green "* && "$REAL_BAD" == "1 0 CHECK=red "* ]] && [ "$(ck_receipt .reason)" = lock-mismatch ] || { echo "    $REAL_OK / $REAL_BAD"; false; }'
else
  echo "  WAIT: $LOCK_CASE (needs next-lock.sh, WP4)"
fi
