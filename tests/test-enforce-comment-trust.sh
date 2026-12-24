#!/bin/bash
set -euo pipefail

# Tests for hooks/enforce-comment-trust.py.
# Defense-in-depth layer three for comment-trust (#549): a PreToolUse(Bash)
# hook that blocks raw `gh issue/pr view --json ...comments...` and
# `gh issue/pr view --comments` reads and direct `fetch-issue-attachments.sh` invocations which bypass the trusted
# comment filter (scripts/filter-trusted-comments.sh, #545). Commands that
# route through the helper, or that read non-comment `--json` fields, pass.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HOOK="$SCRIPT_DIR/../hooks/enforce-comment-trust.py"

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
trap 'rm -rf "$WORKDIR"' EXIT

run_hook() {
  local payload="$1"
  set +e
  printf '%s' "$payload" | env -i HOME="$HOME" PATH="/usr/bin:/bin" \
    python3 "$HOOK" >"$WORKDIR/out" 2>"$WORKDIR/err"
  local rc=$?
  set -e
  echo "$rc"
}

echo "Case A: gh issue view --json body,comments -> blocked"
inc
rc=$(run_hook '{"tool_input":{"command":"gh issue view 549 --repo rjskene/pipeline --json body,comments"}}')
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err" \
   && grep -q "filter-trusted-comments.sh" "$WORKDIR/err"; then
  pass_msg "blocked raw --json body,comments with helper hint"
else
  fail_msg "expected rc=2 + BLOCKED + helper hint, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case B: gh issue view --json comments --jq -> blocked"
inc
rc=$(run_hook '{"tool_input":{"command":"gh issue view 12 --json comments --jq .comments"}}')
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err"; then
  pass_msg "blocked --json comments"
else
  fail_msg "expected rc=2 + BLOCKED, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case C: gh pr view --json title,comments -> blocked"
inc
rc=$(run_hook '{"tool_input":{"command":"gh pr view 540 --repo rjskene/pipeline --json title,comments"}}')
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err"; then
  pass_msg "blocked gh pr view --json comments"
else
  fail_msg "expected rc=2 + BLOCKED, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case D: direct fetch-issue-attachments.sh -> blocked"
inc
rc=$(run_hook '{"tool_input":{"command":"bash ${CLAUDE_PLUGIN_ROOT}/scripts/fetch-issue-attachments.sh 549"}}')
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err" \
   && grep -q "filter-trusted-comments.sh" "$WORKDIR/err"; then
  pass_msg "blocked direct attachment fetch with helper hint"
else
  fail_msg "expected rc=2 + BLOCKED + helper hint, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case E: gh issue view --json=body,comments (= form) -> blocked"
inc
rc=$(run_hook '{"tool_input":{"command":"gh issue view 7 --json=body,comments"}}')
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err"; then
  pass_msg "blocked --json= form"
else
  fail_msg "expected rc=2 + BLOCKED, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case F: filter-trusted-comments.sh helper invocation -> passthrough"
inc
rc=$(run_hook '{"tool_input":{"command":"bash scripts/filter-trusted-comments.sh 549 --repo rjskene/pipeline"}}')
if [ "$rc" = "0" ] && [ ! -s "$WORKDIR/err" ]; then
  pass_msg "passthrough for trusted helper"
else
  fail_msg "expected rc=0 + empty stderr, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case G: gh issue view non-comment --json fields -> passthrough"
inc
rc=$(run_hook '{"tool_input":{"command":"gh issue view 549 --repo rjskene/pipeline --json number,title,body,labels"}}')
if [ "$rc" = "0" ] && [ ! -s "$WORKDIR/err" ]; then
  pass_msg "passthrough for non-comment --json fields"
else
  fail_msg "expected rc=0 + empty stderr, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case H: helper present in compound command -> passthrough (allow-by-presence)"
inc
rc=$(run_hook '{"tool_input":{"command":"scripts/filter-trusted-comments.sh 5 && gh issue view 5 --json body,comments"}}')
if [ "$rc" = "0" ]; then
  pass_msg "passthrough when helper token present"
else
  fail_msg "expected rc=0, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case I: unrelated command (git log) -> passthrough"
inc
rc=$(run_hook '{"tool_input":{"command":"git log --oneline -5"}}')
if [ "$rc" = "0" ]; then
  pass_msg "passthrough for unrelated command"
else
  fail_msg "expected rc=0, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case J: 'comments' word outside --json field list -> passthrough"
inc
rc=$(run_hook '{"tool_input":{"command":"gh issue view 5 --json body --jq \".body\" # see comments later"}}')
if [ "$rc" = "0" ]; then
  pass_msg "passthrough when comments not in --json fields"
else
  fail_msg "expected rc=0, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case K: empty tool_input -> passthrough"
inc
rc=$(run_hook '{"tool_input":{}}')
if [ "$rc" = "0" ]; then
  pass_msg "passthrough for empty payload"
else
  fail_msg "expected rc=0, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

# ---------------------------------------------------------------------------
# Issue #1321 — the hook decides from DEQUOTED SEGMENTS (hooks/command_mask.py)
# rather than a whole-text regex: a `gh issue view … --json …comments` spelling
# that lives only inside a grep/awk PATTERN operand, a heredoc BODY, or an
# echo'd quoted string never yields a segment HEADED by `gh` (M/N/O/P/T allow).
# Shell-headed segments recurse one level (Q/U: `bash -c` / `bash -lc`) and
# wrapper words are skipped (S: `xargs`), so those still deny. R closes a
# pre-existing miss: the field list is read from the dequoted word, so a
# QUOTED `--json "body,comments"` denies too.
# Quoting inside the single-quoted bash payload: an inner single quote is
# spliced in as '"'"' (close ', open " containing ', close ", reopen '); `\"`
# is a JSON double quote and `\n` a JSON newline (Case J's convention).
# ---------------------------------------------------------------------------

echo "Case M: grep PATTERN operand spelling the raw form -> passthrough (#1321)"
inc
rc=$(run_hook '{"tool_input":{"command":"grep -nE '"'"'gh issue view 42 --json body,comments'"'"' skills/"}}')
if [ "$rc" = "0" ]; then
  pass_msg "passthrough for quoted grep pattern operand"
else
  fail_msg "expected rc=0, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case N: heredoc BODY spelling the raw form -> passthrough (#1321)"
inc
rc=$(run_hook '{"tool_input":{"command":"cat <<'"'"'EOF'"'"'\ngh issue view 42 --json body,comments\nEOF"}}')
if [ "$rc" = "0" ]; then
  pass_msg "passthrough for heredoc body"
else
  fail_msg "expected rc=0, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case N2: a heredoc whose end has the ) of its substitution on the same line"
RAW='gh issue view 5 --json comments'
for end in NOTE-1 NOTE.1 EOF; do
  open="gh pr comment 5 --body \"\$(cat <<'$end'"
  for form in "0|$open"$'\nnever run\n'"$RAW"$'\n'"$end)\"" "2|$open"$'\nx\n'"$end)\" && $RAW"; do
    inc
    rc=$(run_hook "$(jq -cn --arg c "${form#*|}" '{tool_input:{command:$c}}')")
    if [ "$rc" = "${form%%|*}" ]; then
      pass_msg "rc=$rc for $(printf %q "${form#*|}")"
    else
      fail_msg "expected rc=${form%%|*}, got rc=$rc for $(printf %q "${form#*|}")"
    fi
  done
done

echo "Case O: echo of a double-quoted raw form -> passthrough (#1321)"
inc
rc=$(run_hook '{"tool_input":{"command":"echo \"gh issue view 42 --json body,comments\""}}')
if [ "$rc" = "0" ]; then
  pass_msg "passthrough for echo'd quoted string"
else
  fail_msg "expected rc=0, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case P: awk PROGRAM operand spelling the raw form -> passthrough (#1321)"
inc
rc=$(run_hook '{"tool_input":{"command":"awk '"'"'/gh issue view 42 --json comments/{print}'"'"' x.md"}}')
if [ "$rc" = "0" ]; then
  pass_msg "passthrough for quoted awk program operand"
else
  fail_msg "expected rc=0, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case Q: bash -c '<raw form>' -> blocked (control, #1321 depth-1 recursion)"
inc
rc=$(run_hook '{"tool_input":{"command":"bash -c '"'"'gh issue view 42 --json body,comments'"'"'"}}')
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err"; then
  pass_msg "blocked bash -c body (executed operand)"
else
  fail_msg "expected rc=2 + BLOCKED, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case R: gh issue view --json \"body,comments\" (quoted field list) -> blocked (#1321)"
inc
rc=$(run_hook '{"tool_input":{"command":"gh issue view 42 --json \"body,comments\""}}')
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err"; then
  pass_msg "blocked quoted --json field list"
else
  fail_msg "expected rc=2 + BLOCKED, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case S: xargs-wrapped gh issue view --json comments -> blocked (control, #1321 wrapper skip)"
inc
rc=$(run_hook '{"tool_input":{"command":"echo 5 | xargs -I{} gh issue view {} --json comments"}}')
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err"; then
  pass_msg "blocked xargs-wrapped raw read"
else
  fail_msg "expected rc=2 + BLOCKED, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case T: heredoc BODY naming fetch-issue-attachments.sh -> passthrough (#1321)"
inc
rc=$(run_hook '{"tool_input":{"command":"cat <<'"'"'EOF'"'"'\nbash scripts/fetch-issue-attachments.sh 5\nEOF"}}')
if [ "$rc" = "0" ]; then
  pass_msg "passthrough for helper name inside heredoc body"
else
  fail_msg "expected rc=0, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case U: bash -lc '<raw form>' -> blocked (control, #1321 ^-[a-zA-Z]*c\$ recursion trigger)"
inc
rc=$(run_hook '{"tool_input":{"command":"bash -lc '"'"'gh issue view 42 --json body,comments'"'"'"}}')
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err"; then
  pass_msg "blocked bash -lc body (executed operand)"
else
  fail_msg "expected rc=2 + BLOCKED, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case V: filter-trusted-comments.sh fetch-attachments <N> fence -> passthrough (#1340)"
inc
rc=$(run_hook '{"tool_input":{"command":"bash \"${CLAUDE_PLUGIN_ROOT}/scripts/filter-trusted-comments.sh\" fetch-attachments 549"}}')
if [ "$rc" = "0" ] && [ ! -s "$WORKDIR/err" ]; then
  pass_msg "passthrough for the sanctioned fetch-attachments fence"
else
  fail_msg "expected rc=0 + empty stderr, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case W: bare fetch-issue-attachments.sh direct call still blocked (#1340 control)"
inc
rc=$(run_hook '{"tool_input":{"command":"bash \"${CLAUDE_PLUGIN_ROOT}/scripts/fetch-issue-attachments.sh\" 549"}}')
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err" \
   && grep -q "filter-trusted-comments.sh" "$WORKDIR/err" \
   && grep -q "filter-trusted-comments.sh fetch-attachments" "$WORKDIR/err"; then
  pass_msg "bare direct fetch-issue-attachments.sh call still denied"
else
  fail_msg "expected rc=2 + BLOCKED + helper hint, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case W2: legacy-scan deny (unterminated quote) names the fetch-attachments subcommand (#1357)"
inc
rc=$(run_hook '{"tool_input":{"command":"bash scripts/fetch-issue-attachments.sh \"549"}}')
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err" \
   && grep -q "filter-trusted-comments.sh" "$WORKDIR/err" \
   && grep -q "filter-trusted-comments.sh fetch-attachments" "$WORKDIR/err"; then
  pass_msg "legacy-scan deny names fetch-attachments subcommand"
else
  fail_msg "expected rc=2 + BLOCKED + fetch-attachments hint, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

# --- Line-continuation shape (#1342) ----------------------------------------
# A bare `\`+newline continuation before the real command head must not mask
# the command from this guard — same as the single-line form.

echo "Case X: env-assignment + continuation + gh issue view --json body,comments blocks (#1342)"
inc
CONT_PAYLOAD=$(python3 -c 'import json,sys; print(json.dumps({"tool_input":{"command":"FOO=1 \\\ngh issue view 5 --json body,comments"}}))')
rc=$(run_hook "$CONT_PAYLOAD")
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err"; then
  pass_msg "Case X: blocked (continuation-masked head still resolves to gh issue view)"
else
  fail_msg "Case X: expected rc=2 + BLOCKED, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Case Y: env-assignment + continuation + bash fetch-issue-attachments.sh blocks (#1342 Step 1a fence shape)"
inc
CONT_PAYLOAD=$(python3 -c 'import json,sys; print(json.dumps({"tool_input":{"command":"PIPELINE_REPO=\"$PIPELINE_REPO\" \\\nbash scripts/fetch-issue-attachments.sh 5"}}))')
rc=$(run_hook "$CONT_PAYLOAD")
if [ "$rc" = "2" ] && grep -q "BLOCKED:" "$WORKDIR/err"; then
  pass_msg "Case Y: blocked (continuation-masked head still resolves to bash fetch-issue-attachments.sh)"
else
  fail_msg "Case Y: expected rc=2 + BLOCKED, got rc=$rc err=$(cat "$WORKDIR/err")"
fi

echo "Cases ON8: the comments option of gh issue view and gh pr view"
n=0
# on8 <exit code> <command>: a refusal names the form and gives the hint of today.
on8() {
  inc; n=$((n + 1))
  rc=$(run_hook "$(jq -cn --arg c "$2" '{tool_input:{command:$c}}')")
  local ok=1 form="--comments"
  [[ "$2" != *"--json comments"* ]] || form="--json ...comments..."
  if [ "$1" = 2 ]; then
    grep -qF "BLOCKED: raw \`gh ... view $form\` bypasses the comment-trust filter." "$WORKDIR/err" \
      && grep -q "filter-trusted-comments.sh" "$WORKDIR/err" || ok=0
  else
    [ ! -s "$WORKDIR/err" ] || ok=0
  fi
  if [ "$rc" = "$1" ] && [ "$ok" = 1 ]; then pass_msg "ON8-$n exit $1: $2"
  else fail_msg "ON8-$n expected exit $1, got $rc: $2 ($(cat "$WORKDIR/err"))"; fi
}
# One command per line.
while IFS= read -r c; do on8 2 "$c"; done <<'REFUSED'
gh issue view 5 --comments
gh pr view 5 --comments
gh issue view 5 -c
gh issue view 5 -wc
gh issue view 5 -cRo/r
gh issue view 5 --comments=true
gh issue view 5 --json body --comments
x=$(gh issue view 5 --comments 2>&1)
bash -c 'gh issue view 5 --comments'
gh issue view 5 --comments --jq ".body
gh pr view 5 -c --jq ".body
gh --repo o/r issue view 5 --comments
gh --repo o/r pr view 5 --json comments
gh issue view 5 -cw=false
gh pr view 5 -cw=false
gh issue view 5 -c # don't page
gh pr view 5 -c   # the reviewer's remarks
gh issue view 5 2>&1 --comments
gh issue view 5 2>&1 -c
gh issue view 5 &>f --comments
gh issue view 5 >|f -c
gh issue view $(cat n) --comments
gh issue view $(cat n | head -1) -c
gh issue view `cat n | head -1` -c
gh issue view $(jq -r '.a | .b' f) --json comments
echo "$(gh issue view 5 --comments)"
X="`gh pr view 5 -c`"
\gh issue view 5 -c
gh issue view 5 \-c
gh issue view 5 --com\ments
gh issue view 5 $'\x2dc'
gh issue view 5 $'-c'
gh issue view 5 -{c,w}
gh issue view 5 {-c,-w}
gh issue view 5 ${V:+--comments}
gh issue view 5 ${V:+-c}
gh issue view 5 -$F
gh issue view 5 --$F
gh issue -R o/r view 5 -c
gh issue --repo o/r view 5 --comments
gh issue -wc view 5
sudo -u bob gh issue view 5 -c
echo 5 | xargs -I {} gh issue view {} --comments
2>/dev/null gh issue view 5 -c
"$GH" issue view 5 --comments
find . -exec gh issue view 5 -c \;
bash -c "gh issue view 5 \"-c\""
bash -c "gh issue view 5 -c # don't"
gh issue view 5 -q .body -c
gh issue view 5 -c=true
gh issue view 5 -wc=1
gh issue view 5 --comments=0
if true; then gh issue view 5 -c; fi
gh issue view 5 ${V:+${W:+-c}}
gh issue view 5 ${X:--c}
gh issue view 5 ${V/1/-c}
gh issue view ${N}${V:+--comments}
gh issue view 5$IFS-c
gh issue view 5 {a,-c}
gh issue view 5 $"-c"
gh issue view "$(gh pr list --search "head:$B" --jq ".[0].n")" -c
gh issue view "$(cat n)" "$(gh issue view 6 --comments)"
gh issue view 5 --json body --json comments
gh issue view 5 --json comments>out.json
gh pr view 5 --json title,comments>out.json --jq .title --json comments
echo ${x/ #/}; gh issue view 5 -c
REFUSED
on8 2 $'gh issue view 5 -c\necho "never closed'
on8 2 $'gh pr view 5 --comments\necho "never closed'
on8 2 $'# don\'t page\ngh pr view 5 -c'
on8 2 $'gh issue view 5 \\\n  -c'
on8 2 $'bash <<EOF\ngh issue view 5 -c\nEOF'
on8 2 $'cat <<EOF\n$(gh issue view 5 --comments)\nEOF'
while IFS= read -r c; do on8 0 "$c"; done <<'PASSED'
gh issue view 5 --comments=false
gh issue view 5 --comments=false --jq ".body
gh issue view 5 -R o/r --json body
gh issue view 5 -Rcli/cli --json body
gh pr comment 5 --body "read with gh issue view 5 --comments"
bash scripts/filter-trusted-comments.sh 5 && gh issue view 5 --comments
gh issue view 5 -wc=false
gh issue view 5 -c=false
gh issue view 5 --json body | jq -c .
gh issue view 5 --json body | jq -c . # don't page
gh issue view 5 --json body | grep -c x # it's fine
gh issue view $(jq -c .n f) --json body
gh issue view $(head -c1 f) --json body 2>&1 | grep -c x
gh issue view "$N" --repo "$REPO" --json title,body -q '{title,body}'
gh issue view 5 --json body --jq '.body | split(",")'
gh issue view "${N:-current}" --json body 2>/dev/null
gh issue view https://github.com/o/my-cool/issues/$N --json body
gh pr view 5 -Rcli/cli --json body -t '{{.body}}'
gh pr view -w 5
ls # gh issue view 5 --comments
echo gh issue view 5 --comments
grep -rn 'gh issue view 5 -c' skills/
git commit -m "fix: gh issue view 5 -c is refused"
gh issue view 5 --json body > >(jq -c .)
gh issue comment 5 --body "see gh pr view 5 -c"
gh issue list --search comments -L 5
gh pr checks 5 | grep -c pass
gh issue view 5 --json number,title,body,labels,state 2>&1; echo -c
gh issue view 5 --json body && bash -c 'ls'
gh issue view "$N" --json body --jq .body > "$TMP/${N}-context.md"
gh pr view "$PR" --json statusCheckRollup > "/tmp/pr-${PR}-checks.json"
gh issue view 12 --json title,body > ${OUT}/${N}-description.md
gh pr view "claude/${NAME}-check" --json state --jq .state
gh pr view "$(gh pr list --search "head:$B" --json number --jq ".[0].number")" --json state
gh issue view "$(basename "$PWD" | tr -cd 0-9)" --json title
gh pr view "${NAME}-check" --json state
gh issue view 5 --json body > "$(date +%F)-checks.json"
gh issue view 5 --json body > "${F%.md}-copy.md"
gh pr view "${BRANCH,,}" --json state
gh pr view "$(echo "$B" | sed -E 's/.*-([0-9]+)$/\1/')" --json state
gh pr view "$(gh pr list --json number,title --jq '.[] | {number, title}')" --json state
gh pr view "$(gh pr list --search "head:$B -is:draft" --json number --jq ".[0].number")" --json state
gh issue view "$(grep -oE "[0-9]+ -c" "$F" | head -1)" --json title
gh pr view "${PR:-$(git branch --show-current)}" --json state
gh pr view 5 --json title --json state
gh issue view 5 --json body>comments
gh issue list --json number,comments > issues.json
PASSED
on8 0 $'cat <<\'EOF\'\n$(gh issue view 5 --comments) and gh issue view 5 -c\nEOF'
on8 0 $'gh issue view 5 --json body | jq -c . # don\'t page\necho "a -c"'

echo "Case L: hook registered dogfood-only in .claude/settings.json"
inc
SETTINGS="$SCRIPT_DIR/../.claude/settings.json"
set +e
python3 - "$SETTINGS" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    data = json.load(f)
for entry in data.get("hooks", {}).get("PreToolUse", []):
    if entry.get("matcher") == "Bash":
        for h in entry.get("hooks", []):
            if h.get("type") == "command" \
               and "enforce-comment-trust.py" in h.get("command", ""):
                sys.exit(0)
print("enforce-comment-trust.py NOT registered in .claude/settings.json",
      file=sys.stderr)
sys.exit(1)
PY
reg_rc=$?
set -e
if [ "$reg_rc" = "0" ]; then
  pass_msg "registered under PreToolUse/Bash in .claude/settings.json"
else
  fail_msg "enforce-comment-trust.py not registered in .claude/settings.json"
fi

echo ""
echo "================================"
echo "  $TESTS cases: $PASS passed, $FAIL failed"
echo "================================"

[ "$FAIL" -eq 0 ] || exit 1
