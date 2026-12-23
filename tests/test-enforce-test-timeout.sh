#!/bin/bash
set -euo pipefail

# Tests for hooks/enforce-test-timeout.py (#1661).
# A Bash call that runs the test suite or a tests/test*.sh file must carry
# the Bash tool parameter `timeout >= 600000`; otherwise the harness
# auto-backgrounds it at 120s. Matching is by argument structure
# (hooks/command_mask.py), so reads/greps of test files never trip it.
# Fail-open on any unreadable/malformed event.
# run_hook starts the hook without AI_AGENT, so it rejects; the ON6 cases pass
# one, and from Claude Code 2.1.326 on the hook sets the limit instead.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HOOK="$SCRIPT_DIR/../hooks/enforce-test-timeout.py"

PASS=0
FAIL=0
TESTS=0

pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc()      { TESTS=$((TESTS + 1)); }

if [ ! -f "$HOOK" ]; then
  echo "ERROR: hook not found at $HOOK" >&2
  exit 1
fi

WORKDIR=$(mktemp -d)
PROJ=$(mktemp -d)
trap 'rm -rf "$WORKDIR" "$PROJ"' EXIT

# run_hook <raw-stdin> [extra env assignments...]
run_hook() {
  local payload="$1"
  shift
  set +e
  printf '%s' "$payload" | env -u PIPELINE_TEST_CMD -i HOME="$HOME" PATH="/usr/bin:/bin" \
    CLAUDE_PROJECT_DIR="$PROJ" "$@" \
    python3 "$HOOK" >"$WORKDIR/out" 2>"$WORKDIR/err"
  local rc=$?
  set -e
  echo "$rc"
}

# payload <command> [timeout-json-value|-] [run_in_background-json-value]
payload() {
  local cmd="$1" to="${2:--}" bg="${3:-}"
  local ti
  ti=$(jq -nc --arg c "$cmd" '{command:$c}')
  if [ "$to" != "-" ]; then
    ti=$(jq -c --argjson t "$to" '. + {timeout:$t}' <<<"$ti")
  fi
  if [ -n "$bg" ]; then
    ti=$(jq -c --argjson b "$bg" '. + {run_in_background:$b}' <<<"$ti")
  fi
  jq -nc --argjson ti "$ti" '{tool_name:"Bash", tool_input:$ti}'
}

expect_rc() {
  local want="$1" label="$2" raw="$3"
  shift 3
  inc
  local rc
  rc=$(run_hook "$raw" "$@")
  if [ "$rc" != "$want" ]; then
    fail_msg "$label: expected rc=$want got rc=$rc err=$(cat "$WORKDIR/err")"
    return 0
  fi
  if [ "$want" = "2" ] && ! grep -q "timeout: 600000" "$WORKDIR/err"; then
    fail_msg "$label: deny stderr lacks 'timeout: 600000': $(cat "$WORKDIR/err")"
    return 0
  fi
  pass_msg "$label"
}

# shellcheck disable=SC2016  # literal $VARS are test payload, not expansions
DENY_CMDS=(
  'bash scripts/run-test-suite.sh'
  'bash "${CLAUDE_PLUGIN_ROOT}/scripts/run-test-suite.sh" --chunk 1/4'
  'bash tests/test-foo.sh'
  './tests/test_bar.sh'
  'timeout 600 bash /abs/wt/tests/test-x.sh </dev/null && git commit -m x'
  'cd /x && bash tests/test-a.sh 2>&1'
  'bash -c "bash tests/test-a.sh"'
  'eval "$PIPELINE_TEST_CMD"'
  '$PIPELINE_TEST_CMD'
  # #1764: a substitution the shell expands runs its body
  'OUT=$(bash tests/test-a.sh)'
  'echo "$(bash tests/test-a.sh)"'
  'OUT="$(cd /x && bash tests/test-a.sh 2>&1 | tail -5)"'
  'OUT=`bash tests/test-a.sh`'
  'echo "`bash tests/test-a.sh`"'
  'echo "$(echo "$(bash "tests/test-a.sh")")"'
  'echo "${X:-$($PIPELINE_TEST_CMD)}"'
  $'bash <<\'EOF\'\nX="$(bash tests/test-a.sh)"\nEOF'
)

echo "Task 1: deny matrix (no timeout)"
for c in "${DENY_CMDS[@]}"; do
  expect_rc 2 "deny no-timeout: $c" "$(payload "$c")"
done

echo "Task 1: deny with too-small timeout"
expect_rc 2 "deny timeout=120000: bash scripts/run-test-suite.sh" \
  "$(payload 'bash scripts/run-test-suite.sh' 120000)"

echo "Task 3: a deny says the whole call was rejected (#1764)"
expect_rc 2 "deny heredoc write + test run" \
  "$(payload $'cat > f <<\'EOF\'\nhi\nEOF\nbash tests/test-a.sh')"
for phrase in 'whole call was rejected' 'nothing in it ran'; do
  inc
  if grep -qF "$phrase" "$WORKDIR/err"; then
    pass_msg "deny message says: $phrase"
  else
    fail_msg "deny message lacks '$phrase': $(cat "$WORKDIR/err")"
  fi
done

echo "A heredoc whose end has the ) of its substitution on the same line"
for end in MSG-1 MSG.1 EOF; do
  expect_rc 2 "deny a test run after a heredoc that ends in $end)" \
    "$(payload "git commit -m \"\$(cat <<'$end'"$'\nx\n'"$end)\" && bash tests/test-foo.sh")"
  expect_rc 0 "allow the same text within it" \
    "$(payload "git commit -m \"\$(cat <<'$end'"$'\nbash tests/test-foo.sh\n'"$end)\"")"
done

echo "Task 1: allow matrix (timeout: 600000)"
for c in "${DENY_CMDS[@]}"; do
  expect_rc 0 "allow timeout=600000: $c" "$(payload "$c" 600000)"
done

echo "Task 1: allow run_in_background without timeout"
expect_rc 0 "allow run_in_background" \
  "$(payload 'bash scripts/run-test-suite.sh' - true)"

echo "Task 1: allow non-test commands"
HEREDOC_CMD=$'cat > /tmp/x.sh <<\'EOF\'\nbash tests/test-a.sh\nEOF'
SUBST_HEREDOC_CMD=$'git commit -m "$(cat <<\'EOF\'\nrun `bash tests/test-a.sh` and $(bash tests/test-a.sh)\nEOF\n)"'
# shellcheck disable=SC2016  # literal $VARS are test payload, not expansions
ALLOW_CMDS=(
  'cat tests/test-foo.sh'
  'grep -n x tests/test-a.sh'
  'git add tests/test-a.sh'
  'sed -n 1,5p scripts/run-test-suite.sh'
  'echo "bash tests/test-a.sh"'
  "$HEREDOC_CMD"
  'ls'
  'bash -c "cat /abs/tests/test-a.sh"'
  'sh -c "wc -l scripts/run-test-suite.sh"'
  'bash -lc "grep -n x /abs/tests/test_b.sh"'
  'bash -n tests/test-a.sh'
  # #1764: substitution text the shell never expands, or that runs no test
  "echo '\$(bash tests/test-a.sh)'"
  "echo '\`bash tests/test-a.sh\`'"
  'echo "run \`bash tests/test-a.sh\`"'
  'echo "\$(bash tests/test-a.sh)"'
  'N="$(grep -c x tests/test-a.sh)"'
  'echo "$(bash -n tests/test-a.sh)"'
  'ls # see `bash tests/test-a.sh`'
  'echo `bash tests/test-a.sh'
  "$SUBST_HEREDOC_CMD"
  $'python3 - <<\'PY\'\ns = "run `bash tests/test-a.sh`"\nPY'
)
for c in "${ALLOW_CMDS[@]}"; do
  expect_rc 0 "allow: ${c//$'\n'/\\n}" "$(payload "$c")"
done

echo "Task 1: fail-open"
expect_rc 0 "fail-open: empty stdin" ''
expect_rc 0 "fail-open: malformed JSON" '{not json'
expect_rc 0 "fail-open: missing tool_input" '{"tool_name":"Bash"}'
expect_rc 0 "fail-open: non-numeric timeout" \
  "$(payload 'bash tests/test-foo.sh' '"abc"')"
expect_rc 0 "fail-open: unterminated quote" \
  "$(payload "bash tests/test-foo.sh 'unterminated")"

echo "Task 2: configured PIPELINE_TEST_CMD (pipeline.config)"
printf 'PIPELINE_TEST_CMD="npm test"\n' >"$PROJ/pipeline.config"
expect_rc 2 "config deny: npm test" "$(payload 'npm test')"
expect_rc 2 "config deny: npm test -- --watch=false" "$(payload 'npm test -- --watch=false')"
expect_rc 0 "config allow: npm install" "$(payload 'npm install')"
expect_rc 0 "config allow: npm test with timeout=600000" "$(payload 'npm test' 600000)"

echo "Task 2: env PIPELINE_TEST_CMD overrides config"
expect_rc 2 "env deny: make check" "$(payload 'make check')" PIPELINE_TEST_CMD='make check'
expect_rc 0 "env override: npm test no longer matched" "$(payload 'npm test')" PIPELINE_TEST_CMD='make check'
rm -f "$PROJ/pipeline.config"

# #1708: a test run backgrounded with a bare `&` whose stdout goes to a
# file returns at once, so it needs no timeout - but only when every command
# after it is instant (echo/printf/true/:). Each deny case differs from an
# allow case in one property (no stdout file, `&&`, a non-instant follower,
# a second foreground test, or nesting inside `bash -c`).
echo "Task 2: backgrounded-to-file shape"
# shellcheck disable=SC2016  # literal $VARS are test payload, not expansions
BG_ALLOW_CMDS=(
  'bash scripts/run-test-suite.sh > .claude/scratch/suite.log 2>&1 &'
  'nohup bash tests/test-a.sh >/tmp/a.log 2>&1 & echo started'
  'bash scripts/run-test-suite.sh &> .claude/scratch/s.log &'
  'bash scripts/run-test-suite.sh > s.log 2>&1 & echo started'
  'bash ${CLAUDE_PLUGIN_ROOT}/scripts/run-test-suite.sh > "$OUT/s.log" 2>&1 &'
  # #1764: `>|` and quoted log targets
  'bash tests/test-a.sh >| a.log 2>&1 &'
  'bash tests/test-a.sh 1>| a.log 2>&1 & echo started'
  'bash tests/test-a.sh >|"$D/a.log" 2>&1 &'
  "bash tests/test-a.sh > 'a.log' 2>&1 &"
  'bash tests/test-a.sh >> "my logs/a.log" 2>&1 & echo started'
)
for c in "${BG_ALLOW_CMDS[@]}"; do
  expect_rc 0 "bg allow: $c" "$(payload "$c")"
done
# shellcheck disable=SC2016  # literal $VARS are test payload, not expansions
BG_DENY_CMDS=(
  'bash scripts/run-test-suite.sh &'
  'bash scripts/run-test-suite.sh 2> err.log &'
  'bash scripts/run-test-suite.sh > s.log 2>&1 && echo done'
  'bash scripts/run-test-suite.sh > s.log 2>&1 & wait'
  'bash scripts/run-test-suite.sh > s.log 2>&1 & bash scripts/wait-for-sentinel.sh s.log RESULT'
  'bash scripts/run-test-suite.sh > s.log 2>&1 & "${CLAUDE_PLUGIN_ROOT}/scripts/wait-for-sentinel.sh" s.log RESULT'
  'bash tests/test-a.sh > a.log 2>&1 & while ! grep -q RESULT a.log; do sleep 5; done'
  'bash tests/test-a.sh > a.log 2>&1 & sleep 300'
  'bash tests/test-a.sh > a.log 2>&1 & fg'
  'bash tests/test-a.sh > a.log 2>&1 & tail --pid=$! -f a.log'
  'bash tests/test-a.sh > a.log 2>&1 & bash tests/test-b.sh'
  'bash -c "bash tests/test-a.sh > a.log 2>&1 &"'
  '(bash tests/test-a.sh > a.log 2>&1 &)'
  'bash tests/test-a.sh > $(mktemp) 2>&1 &'
  'cd /x && bash tests/test-a.sh 2>&1'
  'bash tests/test-a.sh 2>| a.log &'
  'bash tests/test-a.sh >| a.log 2>&1'
  'bash tests/test-a.sh >| a.log 2>&1 & wait'
  'bash tests/test-a.sh | tee ">| a.log" &'
  'X="$(bash tests/test-a.sh)"; bash tests/test-b.sh > b.log 2>&1 &'
)
for c in "${BG_DENY_CMDS[@]}"; do
  expect_rc 2 "bg deny: $c" "$(payload "$c")"
done

# expect_set <label> <raw> <AI_AGENT>: exit 0, nothing on stderr, and one object that keeps
# every field of the input, sets the limit and decides nothing about permission.
expect_set() {
  local rc
  inc
  rc=$(run_hook "$2" "AI_AGENT=$3")
  if [ "$rc" = 0 ] && [ ! -s "$WORKDIR/err" ] && [ "$(jq -s length "$WORKDIR/out")" = 1 ] \
      && jq -e --argjson in "$2" '(keys == ["hookSpecificOutput"]) and (.hookSpecificOutput
        | .hookEventName == "PreToolUse" and .updatedInput == ($in.tool_input + {timeout: 600000})
          and (.additionalContext | contains("600000")) and (keys == ["additionalContext", "hookEventName", "updatedInput"]))' \
        "$WORKDIR/out" >/dev/null; then
    pass_msg "$1"
  else
    fail_msg "$1: rc=$rc out=$(cat "$WORKDIR/out") err=$(cat "$WORKDIR/err")"
  fi
}
# expect_silent <label> <raw>: a call that passes today passes unchanged on a new version.
expect_silent() {
  local rc
  inc
  rc=$(run_hook "$2" AI_AGENT="$NEW")
  if [ "$rc" = 0 ] && [ ! -s "$WORKDIR/out" ] && [ ! -s "$WORKDIR/err" ]; then pass_msg "$1"
  else fail_msg "$1: rc=$rc out=$(cat "$WORKDIR/out") err=$(cat "$WORKDIR/err")"; fi
}
NEW=claude-code_2-1-326_harness
RUN='bash tests/test-a.sh'
FULL=$(jq -c '.tool_input += {description: "run a test", dangerouslyDisableSandbox: true}' <<<"$(payload "$RUN" - false)")

echo "A Claude Code that keeps a hook's change: the limit is set"
expect_set "ON6-1 2.1.326, no limit: it is set and every other field stays" "$FULL" "$NEW"
expect_set "ON6-2 a limit of 300000 is raised" "$(payload "$RUN" 300000)" "$NEW"
expect_set "ON6-3 a new major version, seen from an agent" "$(payload "$RUN")" claude-code_3-0-0_agent
expect_set "ON6-3 a version with nothing after it" "$(payload "$RUN")" claude-code_2-2-0
echo "Any other: rejected with the message of today"
expect_rc 2 "ON6-4 2.1.325 rejects" "$FULL" AI_AGENT=claude-code_2-1-325_harness
inc
if [ ! -s "$WORKDIR/out" ] && grep -qF 'BLOCKED: test run without Bash timeout >= 600000' "$WORKDIR/err"; then
  pass_msg "ON6-4 ... and prints no change"
else
  fail_msg "ON6-4 ... out=$(cat "$WORKDIR/out") err=$(cat "$WORKDIR/err")"
fi
for agent in claude-code_x '' other_2-1-400_x claude-code_2-1-3260x; do
  expect_rc 2 "ON6-5 AI_AGENT='$agent' rejects" "$FULL" "AI_AGENT=$agent"
done
# expect_reject <label> <raw> [ENV=VAL...]: rejected on a new version, as on an old one.
expect_reject() {
  local rc
  inc
  rc=$(run_hook "$2" AI_AGENT="$NEW" "${@:3}")
  if [ "$rc" = 2 ] && [ ! -s "$WORKDIR/out" ] && grep -qF 'BLOCKED: test run without Bash timeout >= 600000' "$WORKDIR/err"; then
    pass_msg "$1"
  else fail_msg "$1: rc=$rc out=$(cat "$WORKDIR/out") err=$(cat "$WORKDIR/err")"; fi
}
# with <JSON of one more field>: a test run whose input holds it
with() { printf '{"tool_name":"Bash","tool_input":{"command":"%s",%s}}' "$RUN" "$1"; }
echo "The call that goes back is the one that came in, or it is rejected"
WIDE='{"tool_name":"Bash","tool_input":{"command":"git commit -m \"fix: limit — done ✓ 😀\" && bash tests/test-a.sh","description":"café"}}'
expect_set "ON6-11 characters outside ASCII, read as UTF-8, come back equal" "$WIDE" "$NEW"
expect_set "ON6-11 the same characters as JSON escapes" "$(jq -ac . <<<"$WIDE")" "$NEW"
for encoding in cp1252 latin-1 ascii:surrogateescape; do
  expect_reject "ON6-12 the same, read as $encoding, is rejected" "$(tr -d '✓😀' <<<"$WIDE")" PYTHONIOENCODING=$encoding
done
expect_reject "ON6-12 a call in ASCII, read as cp1252, is rejected too" "$FULL" PYTHONIOENCODING=cp1252
expect_reject "ON6-13 half a surrogate pair" "$(with '"description":"\ud83d"')"
expect_reject "ON6-13 half a surrogate pair in the name of a field" "$(with '"\udc00":1')"
expect_reject "ON6-13 a byte that is no UTF-8" "$(with $'"description":"\xff"')"
expect_reject "ON6-14 a whole number that a double cannot hold" "$(with '"other":{"list":[9007199254740993]}')"
expect_reject "ON6-14 a number that is too large" "$(with '"other":1e999')"
expect_reject "ON6-14 a value that is no number" "$(with '"other":NaN')"
expect_set "ON6-15 nested values come back equal" "$(with '"other":{"list":[1,-2.5,1e10,true,null,""]}')" "$NEW"
echo "What passes today passes unchanged"
expect_silent "ON6-6 a call with the limit" "$(payload "$RUN" 600000)"
expect_silent "ON6-7 a call in the background" "$(payload "$RUN" - true)"
expect_silent "ON6-8 a command that runs no test" "$(payload 'cat tests/test-a.sh')"
expect_silent "ON6-9 a test left behind with & and a log file" "$(payload "$RUN > a.log 2>&1 & echo started")"
expect_silent "ON6-9 a timeout that is no number" "$(payload "$RUN" '"abc"')"
expect_silent "ON6-9 an event it cannot read" '{not json'

echo "A denial is logged; a set limit is not"
log_lines() { find "$PROJ/.claude/logs" -type f -exec cat {} + 2>/dev/null | wc -l; }
rm -rf "$PROJ/.claude"; mkdir -p "$PROJ/.claude/logs"
run_hook "$FULL" AI_AGENT="$NEW" PIPELINE_LOGS_ENABLED=true >/dev/null; SET_LINES=$(log_lines)
run_hook "$FULL" PIPELINE_LOGS_ENABLED=true >/dev/null; DENY_LINES=$(log_lines)
inc
if [ "$SET_LINES" = 0 ] && [ "$DENY_LINES" -gt 0 ]; then pass_msg "ON6-10 the log holds the denial alone"
else fail_msg "ON6-10 log lines: set=$SET_LINES deny=$DENY_LINES"; fi

echo ""
echo "Results: $PASS passed, $FAIL failed, $TESTS total"
[ "$FAIL" -eq 0 ]
