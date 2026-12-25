#!/bin/bash
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WF="$REPO_ROOT/.github/workflows/release-please.yml"
PASS=0; FAIL=0
assert() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1"; FAIL=$((FAIL+1)); fi; }

assert "release-please workflow exists" "[ -f '$WF' ]"
assert "workflow triggers on push to main" "grep -qE '^[[:space:]]*branches:[[:space:]]*\[[[:space:]]*main[[:space:]]*\]' '$WF'"
assert "workflow uses googleapis/release-please-action@v4" "grep -qE 'googleapis/release-please-action@v4' '$WF'"
assert "workflow declares contents: write permission" "grep -qE 'contents:[[:space:]]*write' '$WF'"
assert "workflow declares pull-requests: write permission" "grep -qE 'pull-requests:[[:space:]]*write' '$WF'"
assert "workflow uses manifest mode (manifest-file input)" "grep -qE 'manifest-file:' '$WF'"
assert "workflow points to release-please-config.json" "grep -qE 'config-file:[[:space:]]*release-please-config\.json' '$WF'"

# The release PR is opened with the job's own token, so GitHub holds its run of
# ci.yml for approval. The release workflow starts one on the branch itself.
# The step's own script runs here against a stand-in for gh.
CI="$REPO_ROOT/.github/workflows/ci.yml"
assert "ci.yml can be started by a dispatch" "grep -qE '^  workflow_dispatch:' '$CI'"
assert "workflow declares actions: write permission" "grep -qE '^  actions:[[:space:]]*write' '$WF'"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
STEP="start CI on the release branch"
awk -v name="      - name: $STEP" '
  $0 == name { step = 1; next }
  step && /^      - / { exit }
  step && /^        run: \|$/ { run = 1; next }
  run && /^          / { print substr($0, 11); next }
  run && !/^[[:space:]]*$/ { exit }
' "$WF" > "$TMP/step.sh"
cat > "$TMP/gh" <<'SH'
#!/bin/bash
# Answers the step's three reads through the caller's own --jq, and logs every
# call: the open PRs from $PRS, the commit of a branch from $HEAD_SHA, the runs
# from $RUNS, by the asked commit, event and workflow.
echo "$*" >> "$GH_LOG"
call="$1 $2"
jq=. commit="" event="" workflow=""
while [ $# -gt 0 ]; do
  case "$1" in
    --jq) jq="$2" ;;
    --commit) commit="$2" ;;
    --event) event="$2" ;;
    --workflow) workflow="$2" ;;
  esac
  shift
done
case "$call" in
  "pr list") jq -r "$jq" <<<"$PRS" ;;
  "api repos/owner/repo/git/ref/heads/release-please--"*)
    jq -r "$jq" <<<"{\"object\":{\"sha\":\"$HEAD_SHA\"}}" ;;
  "run list")
    jq --arg c "$commit" --arg e "$event" --arg w "$workflow" \
      '[.[] | select(($c == "" or .c == $c) and ($e == "" or .e == $e) and ($w == "" or .w == $w))]' \
      <<<"$RUNS" | jq -r "$jq" ;;
  "workflow run") ;;
  *) exit 1 ;;
esac
SH
chmod +x "$TMP/gh"
# run_step <open pull requests> [runs] — the exit code in RC, the calls in LOG.
run_step() {
  : > "$TMP/log"
  RC=0
  PRS="$1" RUNS="${2:-[]}" HEAD_SHA=c2 GH_LOG="$TMP/log" GITHUB_REPOSITORY="owner/repo" \
    PATH="$TMP:$PATH" bash -e "$TMP/step.sh" > "$TMP/out" 2>&1 || RC=$?
  LOG="$(cat "$TMP/log")"
}
REL="release-please--branches--main--components--pipeline"
OWN="{\"headRefName\":\"$REL\",\"isCrossRepository\":false}"
PROMOTION='{"headRefName":"staging","isCrossRepository":false}'
FORK='{"headRefName":"release-please--x","isCrossRepository":true}'
STARTS="workflow run ci.yml --repo owner/repo --ref"

run_step "[$OWN]"
assert "workflow starts ci.yml on the release branch" '[ "$RC" = 0 ] && [ "$(tail -n 1 <<<"$LOG")" = "$STARTS $REL" ]'

run_step "[$PROMOTION,$OWN]"
FIRST="$(head -n 1 <<<"$LOG") "
assert "the branch is that of the open Release PR into main" '[[ "$FIRST" == "pr list --repo owner/repo "* && "$FIRST" == *" --base main "* && "$FIRST" == *" --state open "* && "$(tail -n 1 <<<"$LOG")" == "$STARTS $REL" ]]'

run_step "[$FORK,$OWN]"
assert "a branch of that name in a fork is not taken" '[ "$RC" = 0 ] && [ "$(tail -n 1 <<<"$LOG")" = "$STARTS $REL" ]'

run_step "[$PROMOTION]"
assert "nothing is started when no Release PR is open" '[ "$RC" = 0 ] && [[ "$LOG" == "pr list "* && "$LOG" != *"workflow run"* ]] && [ "$(wc -l < "$TMP/out")" = 1 ]'

# The step runs on every push to main, also when the release branch stayed put.
run_step "[$OWN]" '[{"c":"c2","e":"workflow_dispatch","w":"ci.yml"}]'
assert "a commit that CI was started for is not checked a second time" '[ "$RC" = 0 ] && [[ "$LOG" == "pr list "* && "$LOG" != *"workflow run"* ]] && [ "$(wc -l < "$TMP/out")" = 1 ]'

# An earlier commit's run, and the held pull_request run of this one.
run_step "[$OWN]" '[{"c":"c1","e":"workflow_dispatch","w":"ci.yml"},{"c":"c2","e":"pull_request","w":"ci.yml"}]'
assert "a new commit is checked, also with its held run there" '[ "$RC" = 0 ] && [ "$(tail -n 1 <<<"$LOG")" = "$STARTS $REL" ]'

assert "the step hands gh the job's token" 'sed -n "/name: $STEP/,/run: |/p" "$WF" | grep -cE "^          GH_TOKEN: \\$\{\{ github\.token \}\}$" >/dev/null'

ACTION_AT="$(grep -n 'uses: googleapis/release-please-action@v4' "$WF" | head -n 1 | cut -d: -f1 || true)"
STEP_AT="$(grep -n "name: $STEP" "$WF" | head -n 1 | cut -d: -f1 || true)"
assert "the step comes after the release-please action" '[ -n "$ACTION_AT" ] && [ -n "$STEP_AT" ] && [ "$STEP_AT" -gt "$ACTION_AT" ]'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
