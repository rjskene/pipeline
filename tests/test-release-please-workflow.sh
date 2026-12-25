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

# The release PR is opened with the job's own token, for which GitHub starts no
# workflow. So the release workflow starts ci.yml on the release branch itself.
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
# `gh pr list` answers from $PRS through the caller's own --jq; every call is logged.
echo "$*" >> "$GH_LOG"
[ "$1 $2" = "pr list" ] || exit 0
while [ $# -gt 0 ]; do
  [ "$1" = --jq ] && { jq -r "$2" <<<"$PRS"; exit; }
  shift
done
SH
chmod +x "$TMP/gh"
# run_step <open pull requests as JSON> — the exit code in RC, the calls in LOG.
run_step() {
  : > "$TMP/log"
  RC=0
  PRS="$1" GH_LOG="$TMP/log" GITHUB_REPOSITORY="owner/repo" PATH="$TMP:$PATH" \
    bash -e "$TMP/step.sh" > "$TMP/out" 2>&1 || RC=$?
  LOG="$(cat "$TMP/log")"
}
REL="release-please--branches--main--components--pipeline"
STARTS="workflow run ci.yml --repo owner/repo --ref"

run_step "[{\"headRefName\":\"$REL\"}]"
assert "workflow starts ci.yml on the release branch" '[ "$RC" = 0 ] && [ "$(tail -n 1 <<<"$LOG")" = "$STARTS $REL" ]'

run_step "[{\"headRefName\":\"staging\"},{\"headRefName\":\"$REL\"}]"
FIRST="$(head -n 1 <<<"$LOG") "
assert "the branch is that of the open Release PR into main" '[[ "$FIRST" == "pr list --repo owner/repo "* && "$FIRST" == *" --base main "* && "$FIRST" == *" --state open "* && "$(tail -n 1 <<<"$LOG")" == "$STARTS $REL" ]]'

run_step '[{"headRefName":"staging"}]'
assert "nothing is started when no Release PR is open" '[ "$RC" = 0 ] && [[ "$LOG" == "pr list "* && "$LOG" != *"workflow run"* ]] && [ "$(wc -l < "$TMP/out")" = 1 ]'

ACTION_AT="$(grep -n 'uses: googleapis/release-please-action@v4' "$WF" | head -n 1 | cut -d: -f1 || true)"
STEP_AT="$(grep -n "name: $STEP" "$WF" | head -n 1 | cut -d: -f1 || true)"
assert "the step comes after the release-please action" '[ -n "$ACTION_AT" ] && [ -n "$STEP_AT" ] && [ "$STEP_AT" -gt "$ACTION_AT" ]'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
