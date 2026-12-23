#!/bin/bash
set -uo pipefail
#
# tests/test-evaluate-issue-plan-helpers.sh — the scripts/evaluate-issue-plan-*.sh
# helpers that carry evaluate-issue-plan's multi-command shell behind one call.
#
#   G1  every helper answers --help with rc 0
#   G2  opener gate: a write-access opener (OWNER) -> OPENER=trusted, rc 0,
#       no comment posted
#   G3  negative control (only the association differs: NONE) -> REFUSED line,
#       rc 0, exactly one triage comment carrying the legacy wire text
#   G4  opener gate with no <N> -> rc 2
#   ON11-<n>  opener gate, GitHub does not name the opener: up to three reads,
#       then a REFUSED line, rc 0 and no comment; a named opener is read once
#   F1  fetch-plan: issue JSON first, then the trusted plan body, rc 0
#   F2  negative control (only the plan author differs: NONE) -> the STOP
#       line, rc 1
#
# `gh` is a PATH stub logging argv; fixtures live under one mktemp -d.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo ""; echo "-- $1 --"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"

# gh stub: every call appends its argv (one line) to $GH_LOG.
#   api repos/<r>/issues/<n> --jq ...   -> $STUB_ASSOC; before the api call number
#       $STUB_FROM (default 1) it prints nothing, or, with STUB_FAIL=1, an error
#       body with rc 1, as gh does
#   issue view <n> --json body,comments -> one plan comment by $STUB_PLAN_ASSOC
#   issue view <n> --json number,...    -> a minimal issue JSON line
#   issue comment ...                   -> rc 0 (logged only)
cat > "$TMP/bin/gh" <<'STUB'
#!/bin/bash
printf '%s\n' "$*" >> "$GH_LOG"
case "$1 $2" in
  "api repos/"*)
    if [ "$(grep -c '^api ' "$GH_LOG")" -lt "${STUB_FROM:-1}" ]; then
      [ "${STUB_FAIL:-0}" = 0 ] || { echo '{"message":"Bad gateway"}'; exit 1; }
      exit 0
    fi
    printf '%s\n' "${STUB_ASSOC:-}"; exit 0 ;;
  "issue comment") exit 0 ;;
  "issue view")
    case " $* " in
      *" body,comments "*)
        jq -cn --arg a "${STUB_PLAN_ASSOC:-OWNER}" \
          '{body:"issue body", comments:[{authorAssociation:$a, author:{login:"u"}, createdAt:"2026-01-01T00:00:00Z", body:"## Implementation Plan\n\nSTUB-PLAN-BODY\n"}]}'
        exit 0 ;;
      *) echo '{"number":42,"title":"STUB-ISSUE-TITLE","body":"b"}'; exit 0 ;;
    esac ;;
esac
echo "gh stub: unrecognized call: $*" >&2
exit 2
STUB
chmod +x "$TMP/bin/gh"

GATE="$ROOT/scripts/evaluate-issue-plan-opener-gate.sh"
FETCH="$ROOT/scripts/evaluate-issue-plan-fetch-plan.sh"

# run <script> <args...> — env-isolated run; stdout -> $TMP/out, rc -> $RC.
run() {
  : > "$TMP/gh.log"
  RC=0
  env PATH="$TMP/bin:$PATH" GH_LOG="$TMP/gh.log" PIPELINE_REPO=test/repo PIPELINE_BASE_BRANCH=main \
    CLAUDE_PLUGIN_ROOT="$ROOT" "${ENVS[@]}" bash "$@" > "$TMP/out" 2> "$TMP/err" || RC=$?
}
comment_calls() { grep -c '^issue comment' "$TMP/gh.log" || true; }
api_calls() { grep -c '^api ' "$TMP/gh.log" || true; }

scenario "G1: --help"
for f in "$GATE" "$FETCH"; do
  if [ -f "$f" ] && bash "$f" --help >/dev/null 2>&1; then
    pass_msg "$(basename "$f") --help rc 0"
  else
    fail_msg "$(basename "$f") missing or --help rc != 0"
  fi
done

scenario "G2: trusted opener passes, no comment"
ENVS=(STUB_ASSOC=OWNER); run "$GATE" 42
if [ "$RC" -eq 0 ] && grep -qx 'OPENER=trusted assoc=OWNER' "$TMP/out" && [ "$(comment_calls)" = 0 ]; then
  pass_msg "OWNER -> OPENER=trusted, rc 0, no comment"
else
  fail_msg "OWNER: rc=$RC out=$(tr '\n' ' ' < "$TMP/out") comments=$(comment_calls)"
fi

scenario "G3: negative control — untrusted opener refused with one triage comment"
ENVS=(STUB_ASSOC=NONE); run "$GATE" 42
if [ "$RC" -eq 0 ] && _gq="$(head -1 "$TMP/out")" && grep -qF 'REFUSED: untrusted opener (assoc=NONE) for #42' <<<"$_gq" \
   && [ "$(comment_calls)" = 1 ] && _gq="$(grep '^issue comment' "$TMP/gh.log")" && grep -qF 'Untrusted opener (authorAssociation=NONE' <<<"$_gq"; then
  pass_msg "NONE -> REFUSED line, rc 0, one triage comment"
else
  fail_msg "NONE: rc=$RC out=$(tr '\n' ' ' < "$TMP/out") log=$(tr '\n' ' ' < "$TMP/gh.log")"
fi

scenario "G4: missing <N> -> rc 2"
ENVS=(STUB_ASSOC=OWNER); run "$GATE"
if [ "$RC" -eq 2 ]; then pass_msg "no <N> -> rc 2"; else fail_msg "no <N> -> rc $RC"; fi

# on11 <name> <api calls> <comments> <the whole stdout> — rc is 0 in every case.
on11() {
  if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "$4" ] && [ "$(api_calls)" = "$2" ] && [ "$(comment_calls)" = "$3" ]; then
    pass_msg "$1"
  else
    fail_msg "$1: rc=$RC out=$(tr '\n' ' ' < "$TMP/out") api=$(api_calls) comments=$(comment_calls)"
  fi
}
UNREAD='REFUSED: opener unread (assoc=unread) for #42; nothing posted.'
STRANGER='REFUSED: untrusted opener (assoc=NONE) for #42; surfaced for human triage.'

scenario "ON11: an opener that GitHub does not name"
ENVS=(STUB_FROM=9); run "$GATE" 42
on11 "ON11-1 nothing three times -> unread, rc 0, three reads, no comment" 3 0 "$UNREAD"
if [ "$(grep -c '#42: could not read who opened the issue' "$TMP/err")" = 1 ]; then
  pass_msg "ON11-2 one line on stderr says so"
else
  fail_msg "ON11-2 stderr: $(tr '\n' ' ' < "$TMP/err")"
fi
ENVS=(STUB_FROM=9 STUB_FAIL=1); run "$GATE" 42
on11 "ON11-3 three failures with an error body -> the same" 3 0 "$UNREAD"
ENVS=(STUB_FROM=3 STUB_FAIL=1 STUB_ASSOC=OWNER); run "$GATE" 42
on11 "ON11-4 an answer on the third read -> trusted, no comment" 3 0 "OPENER=trusted assoc=OWNER"
ENVS=(STUB_FROM=2 STUB_ASSOC=NONE); run "$GATE" 42
on11 "ON11-5 a stranger named on the second read -> one comment" 2 1 "$STRANGER"
ENVS=(STUB_ASSOC=OWNER); run "$GATE" 42
on11 "ON11-6 a trusted opener is read once" 1 0 "OPENER=trusted assoc=OWNER"
ENVS=(STUB_ASSOC=NONE); run "$GATE" 42
on11 "ON11-7 a named stranger is read once and gets one comment" 1 1 "$STRANGER"

: > "$TMP/gh.log"; RC=0
(cd "$TMP" && env -u PIPELINE_REPO PIPELINE_PROJECT_ROOT="$TMP" PATH="$TMP/bin:$PATH" GH_LOG="$TMP/gh.log" bash "$GATE" 42) > "$TMP/out" 2>&1 || RC=$?
if [ "$RC" -eq 1 ] && ! grep -q '^REFUSED' "$TMP/out" && [ ! -s "$TMP/gh.log" ]; then
  pass_msg "ON11-8 no PIPELINE_REPO -> rc 1 as before, no gh call"
else
  fail_msg "ON11-8 no PIPELINE_REPO: rc=$RC out=$(tr '\n' ' ' < "$TMP/out")"
fi

scenario "F1: fetch-plan prints the issue, then the trusted plan"
ENVS=(STUB_PLAN_ASSOC=OWNER); run "$FETCH" 42
ISSUE_LN=$(grep -n 'STUB-ISSUE-TITLE' "$TMP/out" | head -1 | cut -d: -f1)
PLAN_LN=$(grep -n 'STUB-PLAN-BODY' "$TMP/out" | head -1 | cut -d: -f1)
if [ "$RC" -eq 0 ] && [ -n "$ISSUE_LN" ] && [ -n "$PLAN_LN" ] && [ "$ISSUE_LN" -lt "$PLAN_LN" ]; then
  pass_msg "OWNER plan -> issue JSON (line $ISSUE_LN) before plan body (line $PLAN_LN), rc 0"
else
  fail_msg "OWNER plan: rc=$RC out=$(tr '\n' ' ' < "$TMP/out") err=$(tr '\n' ' ' < "$TMP/err")"
fi

scenario "F2: negative control — untrusted plan author -> STOP line, rc 1"
ENVS=(STUB_PLAN_ASSOC=NONE); run "$FETCH" 42
if [ "$RC" -eq 1 ] && grep -qx 'No implementation plan found for issue #42.' "$TMP/out" && ! grep -qF 'STUB-PLAN-BODY' "$TMP/out"; then
  pass_msg "NONE plan -> STOP line, rc 1, plan not printed"
else
  fail_msg "NONE plan: rc=$RC out=$(tr '\n' ' ' < "$TMP/out")"
fi

echo ""
echo "=============================="
echo "  PASS: $PASS   FAIL: $FAIL"
echo "=============================="
[ "$FAIL" -eq 0 ]
