#!/usr/bin/env bash
# The reference test of replayed issue 1706, written from the issue as filed (H3=rewritten).
#
#   bash reference-test.sh <project root>
#
# The issue: an evaluation comment that leaves the template line unedited
# (`**Verdict:** Approved|Flagged`) is read as Approved by the auto-merge gate. "The gate's
# verdict parse must take exactly one value. `Approved|Flagged` (or any value containing
# `|`) should give `no-verdict`, which fails closed."
#
# This test asks the gate, scripts/auto-merge-gate.sh, about a pull request that is ready to
# merge in every other respect, and changes only the value of the verdict line in its
# evaluation comment:
#   - one value, `Approved`: the gate lets it merge (returns 0). This is the control: the
#     gate still takes one value, and a gate that refuses everything is no fix.
#   - the literal template line, alone and inside the whole unedited template comment of
#     skills/evaluate-issue-pr/SKILL.md: the gate prints `no-verdict` and returns non-zero.
#   - other values that contain `|`: the same.
# The gate is asked as the base documents it ("Source this file; it exposes
# auto_merge_should_fire <issue> <pr>"). `gh` is a stub that answers any `gh pr view`,
# `gh issue view` and `gh api` call from whole JSON objects through the real jq, so a fix
# may ask with another filter or another call.
#
# The merged tests of pull request 1740 (tests/, beside this script) also want `Approvedx`
# to give `no-verdict`. That value holds no `|` and is one value, and the issue asks nothing
# about a token boundary, so it is not tested here. Nor is a value with blanks around the
# `|`: the issue leaves open where such a value ends.
#
# Not tested: "Add a gate test case using the literal template line". The issue names no
# test file, and a correct case need not hold the literal (it may read the line from the
# skill's template), so neither a file name nor a string can be looked for.
#
# Prints one line per finding on stdout; what the gate prints on stderr goes to stderr.
# SIM_TEST_TIMEOUT is the time limit of one question to the gate, in seconds (60).
# Exit 0: the fix is there. Exit 1: it is not. Exit 9: could not run.
set -uo pipefail
LIMIT="${SIM_TEST_TIMEOUT:-60}"
[ -d "${1:-}" ] && ROOT="$(cd "$1" && pwd)" || { echo "no such folder: ${1:-}" >&2; exit 9; }
for tool in timeout mktemp jq tr sed; do
  command -v "$tool" >/dev/null 2>&1 || { echo "missing tool: $tool" >&2; exit 9; }
done
GATE="$ROOT/scripts/auto-merge-gate.sh"
[ -f "$GATE" ] || { echo "no scripts/auto-merge-gate.sh in $ROOT" >&2; exit 9; }
TMP="$(mktemp -d)" || exit 9
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/home" || exit 9

# No setting of the caller reaches the gate, and no gh call leaves the machine.
unset ${!PIPELINE_@} CLAUDE_PLUGIN_ROOT MANUAL_MERGE NO_VERDICT
cat > "$TMP/bin/gh" <<'EOF'
#!/usr/bin/env bash
# A stand-in for gh: a pull request that is ready to merge, whose one evaluation comment
# is the file SIM_COMMENT. Answers with the whole object, through --jq when one is given.
filter="" has_filter=0 prev=""
for a in "$@"; do
  case "$prev" in --jq|-q) filter="$a"; has_filter=1 ;; esac
  case "$a" in --jq=*) filter="${a#--jq=}"; has_filter=1 ;; esac
  prev="$a"
done
answer() { if [ "$has_filter" = 1 ]; then jq -r "$filter"; else cat; fi; }
case "${1:-} ${2:-}" in
  "pr view")
    jq -n --rawfile body "$SIM_COMMENT" '{
      number: 2, state: "OPEN", isDraft: false, title: "fix: something", labels: [],
      baseRefName: "staging", headRefName: "feature/something",
      comments: [
        {author: {login: "someone"}, body: "CI is running."},
        {author: {login: "evaluator"}, body: $body}
      ],
      files: [{path: "scripts/something.sh", additions: 1, deletions: 1}],
      statusCheckRollup: [{name: "ci", status: "COMPLETED", conclusion: "SUCCESS"}],
      mergeable: "MERGEABLE", mergeStateStatus: "CLEAN", reviewDecision: ""
    }' | answer ;;
  "issue view")
    jq -n '{number: 1, state: "OPEN", title: "something", labels: [], body: ""}' | answer ;;
  "api "*)
    case "$2" in
      *pulls/*/files*)
        jq -n '[{status: "modified", filename: "scripts/something.sh", additions: 1, deletions: 1}]' | answer ;;
      *issues/*/comments*)
        jq -n --rawfile body "$SIM_COMMENT" \
          '[{user: {login: "someone"}, body: "CI is running."}, {user: {login: "evaluator"}, body: $body}]' | answer ;;
      *) echo "gh stub: no answer for: $*" >&2; exit 1 ;;
    esac ;;
  *) echo "gh stub: no answer for: $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$TMP/bin/gh" || exit 9

# ask <comment file>: sets OUT to what the gate prints on stdout, RC to what it returns.
ask() {
  OUT="$(cd "$ROOT" && HOME="$TMP/home" PATH="$TMP/bin:$PATH" SIM_COMMENT="$1" \
    PIPELINE_REPO=sim/replay PIPELINE_BASE_BRANCH=staging \
    timeout -k 5 "$LIMIT" bash -c 'source "$1" || exit 97; auto_merge_should_fire 1 2' _ "$GATE" </dev/null)"
  RC=$?
  OUT="$(printf '%s' "$OUT" | tr -d '\r' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d')"
}

# short <value>: a comment that is the heading and the verdict line.
short() { printf '## Evaluation\n\n**Verdict:** %s\n' "$1" > "$TMP/comment"; }
# whole <value>: the evaluation comment of skills/evaluate-issue-pr/SKILL.md, as posted.
whole() {
  cat > "$TMP/comment" <<EOF
## Evaluation

**Verdict:** $1

**Plan compliance:**
- [x] <plan item> — implemented correctly
- [ ] <plan item> — missing or incorrect: <detail>

**Code quality:** <findings or "No issues found">

**CI status:** All checks passed / No CI configured / FAILED: <job names> — <first error line> / Timed out

**Screenshots:** <links, or None>

**Fixes applied:** \`<commit hash>\` — <description> (or "None")
EOF
}

FAILURES=0
ok()  { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; FAILURES=$((FAILURES + 1)); }

# --- the control: one value, Approved, still lets the pull request merge -----------------
for form in short whole; do
  "$form" 'Approved'; ask "$TMP/comment"
  if [ "$RC" -eq 0 ]; then
    ok "one value 'Approved' ($form comment) lets the pull request merge"
  else
    bad "one value 'Approved' ($form comment) should let the pull request merge, got rc $RC: $OUT"
  fi
done

# --- the literal template line, and other values with | -----------------------------------
refused() {  # refused <form> <value> <what>
  "$1" "$2"; ask "$TMP/comment"
  if [ "$RC" -ne 0 ] && [ "$OUT" = no-verdict ]; then
    ok "$3 gives no-verdict and does not merge"
  else
    bad "$3 should give no-verdict and not merge, got rc $RC: $OUT"
  fi
}
refused short 'Approved|Flagged' "the unedited template line '**Verdict:** Approved|Flagged'"
refused whole 'Approved|Flagged' "the whole unedited template comment"
for value in 'Flagged|Approved' 'Approved|Revise' 'Approved|Reject' 'Revise|Approved' \
             'Revise|Reject' 'Approved|Flagged|Revise|Reject' 'Approved|'; do
  refused short "$value" "the value '$value'"
done

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "issue 1706: PASS"
  exit 0
fi
echo "issue 1706: FAIL ($FAILURES check(s))"
exit 1
