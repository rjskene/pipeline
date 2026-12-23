# Helpers of cases-step.sh: a project that runs for real, and the agents of a run played by
# small functions. Everything but GitHub, the usage endpoint and the waits is the plugin's own.
D="$T/step"; G="$D/gh"; STATE="$P/.claude/scratch/pipeline-next"
GOOD="$(cat "$FIX/intake/body.md")"
{ printf '#!/bin/bash\nDIR=%q\n' "$D"; cat "$FIX/step/gh.sh"; } > "$D/bin/gh"
# The usage endpoint: $D/usage is what it answers. curl writes to -o and prints the status.
cat > "$D/bin/curl" <<STUB
#!/bin/bash
cat > /dev/null
while [ \$# -gt 0 ]; do [ "\$1" != -o ] || cp "$D/usage" "\$2"; shift; done
printf 200
STUB
chmod +x "$D/bin/gh" "$D/bin/curl"
mkdir -p "$T/.claude"; echo '{"claudeAiOauth": {"accessToken": "x"}}' > "$T/.claude/.credentials.json"
printf '%s\n' pipeline.config .claude/ >> "$P/.git/info/exclude"
usage() { # <5-hour %> <7-day %>
  jq -n --argjson f "$1" --argjson s "$2" --arg t "$(date -u -d '+2 hours' +%Y-%m-%dT%H:%M:%SZ)" \
    '{five_hour: {utilization: $f, resets_at: $t}, seven_day: {utilization: $s, resets_at: $t}}' > "$D/usage"
}
config() { printf '%s\n' 'PIPELINE_REPO="o/r"' 'PIPELINE_BASE_BRANCH="staging"' 'PIPELINE_WORKTREE_PREFIX="wt"' \
  'PIPELINE_INSTALL_CMD=""' 'PIPELINE_SEED_CMD=""' 'PIPELINE_TEST_CMD="bash"' 'PIPELINE_NEXT_CHECK_CMD="! [ -e check-red ]"' \
  'PIPELINE_NEXT_CHECK_RETRY_MAX="2"' 'PIPELINE_MERGEABILITY_POLL_SECS="0"' 'PIPELINE_MERGEABILITY_POLL_MAX="2"' \
  'PIPELINE_MERGE_LOOP_CI_WAIT_SECS="1"' 'PIPELINE_CI_REGISTER_WAIT_SECS="0"' 'PIPELINE_CI_REGISTER_POLL_SECS="1"' "$@" > "$P/pipeline.config"; }
mkdir "$D/clean"; cp -a "$D/origin.git" "$P" "$D/clean/"
# fresh: the project as it was, no issue, no pull request, no run.
fresh() {
  rm -rf "$D/origin.git" "$P" "$G"; cp -a "$D/clean/." "$D/"
  mkdir -p "$G/issues" "$G/prs" "$D/tmp"; : > "$G/fail"; : > "$G/log"
  config; usage 10 10; ACT=(); S=run-a; ALL="" DUE=""
}
# issue <N> [labels] [body]
issue() {
  jq -n --arg l "${2-ready}" --arg b "${3-${GOOD//src\/export.py/src\/$1.txt}}" --arg n "$1" \
    '{assoc: "OWNER", state: "OPEN", title: "fix(export): export \($n)", body: $b, labels: ($l | split(",")), comments: []}' > "$G/issues/$1.json"
  sed -i "s#docs/export.md#docs/$1.md#g" "$G/issues/$1.json"
}
labels() { jq -r '.labels | sort | join(",")' "$G/issues/$1.json"; }
said_on() { jq -r '.comments[].body' "$G/$1.json"; }       # issues/<N> or prs/<P>
count_on() { said_on "$1" | grep -c "^$2"; }               # <issues/<N>> <first words of a line>
calls() { grep -cE "$1" "$G/log"; }
state() { jq -r "$2 // empty" "$STATE/issue-$1.json" 2>/dev/null; }
run_state() { jq -r "$1" "$STATE/run-$S.json"; }
wt() { echo "$P/.claude/worktrees/wt-$1-"*; }
summary() { cat "$STATE/summary-$S.md"; }

# step [VAR=value...] [-- arguments]: one call of the script. LINES are its DISPATCH lines, LAST
# its last line; ALL collects the output of every call, and DUE the lines not played yet.
# As the skill does it, the first call of a session has --start; with PLAIN set, only if it is given.
# What follows --start gets its brackets here.
step() {
  local vars=() args=()
  while [ $# -gt 0 ] && [ "$1" != -- ]; do vars+=("$1"); shift; done
  [ $# -eq 0 ] || shift
  while [ $# -gt 0 ] && [ "$1" != --start ]; do args+=("$1"); shift; done
  if [ $# -gt 0 ]; then args+=(--start "[${*:2}]")
  elif [ -z "${PLAIN:-}" ] && [ ! -e "$STATE/run-$S.json" ]; then args+=(--start "[]"); fi
  run "$NEXT/scripts/next-step.sh" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null TMPDIR="$D/tmp" "${vars[@]}" -- --session "$S" "${args[@]}"
  LINES="$(grep '^DISPATCH ' <<<"$OUT")"; LAST="$(tail -n 1 <<<"$OUT")"; ALL+="$OUT"$'\n' DUE+="$LINES"$'\n'
  [ -z "${STEP_LOG:-}" ] || printf '== %s\n%s\n%s\n' "${args[*]}" "$OUT" "$ERR" >> "$STEP_LOG"
}
field() { sed -nE "s/^.* $2=([^ ]*).*$/\1/p" <<<"$1"; }

# guard [<background tasks>]: the plugin's Stop hook on session $S; GRC is its exit, GOUT its text.
guard() {
  GOUT="$(jq -cn --arg s "$S" --argjson t "${1:-[]}" '{hook_event_name: "Stop", session_id: $s, background_tasks: $t}' \
    | (cd "$P" && env -i PATH="$PATH" HOME="$T" CLAUDE_PROJECT_DIR="$P" python3 "$NEXT/hooks/next-run-guard.py" 2>&1))"; GRC=$?
}
SHELL_OUT='[{"type": "shell"}]'
# stop_hook <line> [model] [effort]: the agent stops, and the plugin's own hook sees it.
HOOKED=0
stop_hook() {
  local line="${1#DISPATCH agent=* }" type; type="$(field "$1" agent)"
  HOOKED=$((HOOKED + 1))
  { jq -cn --arg p "$line" '{type: "user", message: {role: "user", content: $p}}'
    jq -cn --arg m "claude-${2:-$(field "$1" model)}-9" '{type: "assistant", message: {model: $m, content: [{type: "text", text: "AGENT-NOTE"}]}}'; } > "$D/transcript"
  [ "${AGENT:-}" ] || AGENT="agent$HOOKED"
  mkdir -p "$T/.claude/projects/p/$S/subagents"; cp "$D/transcript" "$T/.claude/projects/p/$S/subagents/agent-$AGENT.jsonl"
  jq -cn --arg s "$S" --arg a "$AGENT" --arg t "$(sed -E 's/^DISPATCH agent=([^ ]+) .*/\1/' <<<"$1")" --arg f "$D/transcript" --arg e "${3:-$(field "$1" effort)}" \
    '{hook_event_name: "SubagentStop", session_id: $s, agent_id: $a, agent_type: $t, agent_transcript_path: $f, effort: {level: $e}}' \
    | (cd "$P" && env -i PATH="$D/bin:$PATH" HOME="$T" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null CLAUDE_PROJECT_DIR="$P" \
      python3 "$NEXT/hooks/next-on-agent-stop.py" >> "$D/hook.log" 2>&1)
}
# leave <line>: an agent goes; one sent back by its check tries again without a change.
leave() { local AGENT=""; stop_hook "$@"; while [ $? -eq 2 ]; do stop_hook "$@"; done; }

# tree_of <line>: the agent's worktree, only if it is one of the scratch project. Without this
# an empty line would make `cd ""` stay in the repository this test belongs to, and commit there.
# A line that names another folder is written down, and cases-step.sh fails on it.
tree_of() {
  local dir; dir="$(field "$1" worktree)"
  if [[ "$dir" == "$P/.claude/worktrees/"* && -d "$dir" ]]; then echo "$dir"
  else echo "$1" >> "$D/strayed"; echo "$D/no-worktree"; fi
}
# in_wt <line> <command>: in that worktree, with the identity next_repo gave the project.
in_wt() { (cd "$(tree_of "$1")" && eval "$2") >> "$D/agent.log" 2>&1; }
ghs() { "$D/bin/gh" "$@"; }
table() { printf '| Case | Mode | File | Test |\n|---|---|---|---|\n%s\n| A3 | review | - | - |\n' "$1" > "$(tree_of "$2")/.claude/scratch/issue-$(field "$2" issue)/cases.md"; }

# The agents. Each takes the DISPATCH line; the stop hook is called by `play`.
good_acceptance() {
  local n; n="$(field "$1" issue)"
  [ "$(field "$1" task)" != recheck ] || { in_wt "$1" 'git fetch -q origin && git rebase origin/staging && { ! git ls-remote --exit-code origin "refs/heads/'"$(field "$1" branch)"'" || git push -q --force-with-lease origin HEAD; }'; table "$(rows "$n")" "$1"; return; }
  in_wt "$1" "mkdir -p tests && echo 'grep -q done src/$n.txt' > tests/a$n.sh && git add tests && git commit -qm 'test: acceptance tests for #$n'"
  table "$(rows "$n")" "$1"
}
rows() { printf '| A1 | fail-first | tests/a%s.sh | the file says done |\n| A2 | fail-first | tests/a%s.sh | the same |' "$1" "$1"; }
open_pr() { # <line>
  in_wt "$1" 'git push -q -u origin HEAD --force-with-lease'
  local b; b="$(field "$1" branch)"
  [ -n "$(ghs pr list --head "$b" --json number --jq '.[].number')" ] || ghs pr create --base staging --head "$b" --title "fix: export $(field "$1" issue)" --body "Closes #$(field "$1" issue)

## Summary
x

**Assumptions:**
- none

## Pre-existing failures
- none" >/dev/null
}
work() { in_wt "$1" "$2 && git add -A && git commit -qm 'fix: work'"; open_pr "$1"; }
good_executor() {
  local n; n="$(field "$1" issue)"
  case "$(field "$1" task)" in
    ci-fix) work "$1" 'git rm -q ci-red' ;;
    rebase-fix) in_wt "$1" 'git fetch -q origin; git rebase origin/staging || { git checkout --theirs . ; git add -A; GIT_EDITOR=true git rebase --continue; }'; open_pr "$1" ;;
    *) work "$1" "rm -f check-red; mkdir -p src && echo done > src/$n.txt" ;;
  esac
}
report() { # <line> <A1's Verified> [REMAINING]
  printf 'VERIFY=PASS\nREMAINING=%s\n\n| Case | Test or evidence | Verified |\n|---|---|---|\n| A1 | tests/a.sh | %s |\n| A2 | tests/a.sh | yes |\n| A3 | docs, line 1 says so | yes |\n' "${3:-none}" "$2" \
    > "$(tree_of "$1")/.claude/scratch/issue-$(field "$1" issue)/pr-eval-report.md"
}
good_pr_eval() { report "$1" yes; }
nothing() { :; }
on_staging() { # <command>: another change lands on the base
  rm -rf "$D/other"; git clone -q -b staging "$D/origin.git" "$D/other" 2>/dev/null
  (cd "$D/other" && git config user.name b && git config user.email b@example.invalid && eval "$1" && git add -A && git commit -qm "chore: other" && git push -q) >> "$D/agent.log" 2>&1
}
# What the cases ask. sent: how many dispatch lines of the run hold the text.
sent() { grep '^DISPATCH ' <<<"$ALL" | grep -c -- "$1"; }
pr_of() { "$D/bin/gh" pr list --state all --head "feature/$1-fix-export-export-$1" --json number --jq '.[0].number // empty'; }
# parked <N> <token>: the label alone, one comment in the form next-status.sh reads, a line in
# the summary, and a pull request that is still open if there is one.
parked() {
  local pr; pr="$(pr_of "$1")"
  [ "$(labels "$1")" = block-failed ] && [ "$(count_on "issues/$1" '## Parked')" = 1 ] \
    && [ "$(said_on "issues/$1" | grep -A2 '^## Parked' | tail -n 1)" = "Reason: \`$2\`" ] \
    && grep -q "^- #$1: $2 https" <<<"$(summary)" && { [ -z "$pr" ] || [ "$(jq -r .state "$G/prs/$pr.json")" = OPEN ]; }
}
merged() {
  [ "$(labels "$1")" = merged ] && [ "$(jq -r .state "$G/issues/$1.json")" = CLOSED ] && [ "$(jq -r .state "$G/prs/$(pr_of "$1").json")" = MERGED ] \
    && [ ! -e "$(wt "$1")" ] && grep -q "^- #$1 https.*/pull/" <<<"$(summary)"
}
# play: the agents of DUE do their work and leave. ACT[<issue>/<role>/<task>],
# ACT[<role>/<task>] or ACT[<role>] names another function than the good_ one. One that sets LEFT
# has left already.
declare -A ACT=()
play() {
  local lines="$DUE" line role task n act
  DUE=""
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    role="$(field "$line" role)" task="$(field "$line" task)" n="$(field "$line" issue)"
    act="${ACT[$n/$role/$task]:-${ACT[$n/$role]:-${ACT[$role/$task]:-${ACT[$role]:-}}}}"
    [ -n "$act" ] || case "$role" in executor*) act=good_executor ;; *) act="good_$role" ;; esac
    LEFT=""; "$act" "$line"; [ -n "$LEFT" ] || leave "$line"
  done <<<"$lines"
}
# drive [-- arguments]: call and play until the run ends or an instruction matches UNTIL. A call
# that ends without an instruction is made again, as the run skill does it.
drive() {
  local i
  UNTIL="${UNTIL:-^(DONE|PAUSE|REFUSED) }"
  play; step "$@"
  for ((i = 0; i < ${CALLS:-40}; i++)); do
    ! grep -qE "$UNTIL" <<<"$OUT" || break
    play; step
  done
  UNTIL=""
}
