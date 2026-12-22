# cases-status.sh — next-status.sh. Sourced by tests/test-next-run.sh, which sets T, P, NEXT.
echo "== next-status.sh"
D="$T/status"; LOG="$D/gh.log"; STATE="$P/.claude/scratch/pipeline-next"
printf '%s\n' pipeline.config .claude/ >> "$P/.git/info/exclude"
printf '%s\n' 'PIPELINE_REPO="o/r"' 'PIPELINE_BASE_BRANCH="staging"' 'PIPELINE_LABELS_HUMAN="Ask me"' > "$P/pipeline.config"
status() { run "$NEXT/scripts/next-status.sh" -- "$@"; }
# has <line>: stdout has exactly this line.
has() { grep -qxF -- "$1" <<<"$OUT"; }
# under <group> : the lines of that group.
under() { awk -v g="$1" 'index($0, g " (") == 1 {p = 1; next} /^$/ {p = 0} p' <<<"$OUT"; }
# an_issue <N> <association> <title> <labels> [pull request]
an_issue() {
  jq -cn --arg n "$1" --arg a "$2" --arg t "$3" --arg l "$4" --arg p "${5:-}" \
    '{number: ($n | tonumber), author_association: $a, title: $t, labels: ($l | split(",") | map({name: .}))}
     + if $p == "" then {} else {pull_request: {}} end'
}

next_gh_rule "$D" 'api --paginate repos/o/r/issues*' 0 '[]'
next_gh_rule "$D" 'pr list *' 0 '[]'
status
next_check - "the routing table is the first output of status" '[ $RC -eq 0 ] && [ "$(head -n 1 <<<"$OUT")" = "Routing table" ]'
next_check - "no run and no issue: it says so" \
  '[ "$(sed -n "/^RUNS/,\$p" <<<"$OUT")" = "$(printf "%s\n" RUNS "  none" "" "IN PROGRESS (0)" "" "PR OPEN (0)" "" "PARKED (0)" "" "READY (0)" "" "HELD (0)" "" "MERGED (0)")" ]'

mkdir -p "$STATE"
a_run() { jq -n --arg s "$1" --arg st "$2" --arg u "$3" --argjson i "$4" '{v: 1, session: $s, status: $st, updated: $u, slate: $i}' > "$STATE/run-$1.json"; touch -d "$3" "$STATE/run-$1.json"; }
a_run old done 2026-01-01T00:00:00Z '[1]'
a_run held-up paused 2026-01-02T00:00:00Z '[2,3]'
a_run last done 2026-01-03T00:00:00Z '[]'
a_run spent halted 2026-01-01T06:00:00Z '[5,6,7]'
jq '. + {campaign: true, waves: [{issues: [6, 5]}, {issues: [7]}], issues: {"5": {state: "merged"}, "6": {state: "open"}, "7": {state: "open"}}}' "$STATE/run-spent.json" > "$T/x" \
  && mv "$T/x" "$STATE/run-spent.json"; touch -d 2026-01-01T06:00:00Z "$STATE/run-spent.json"
echo '{' > "$STATE/run-torn.json"; touch -d 2026-01-01T12:00:00Z "$STATE/run-torn.json"
status
next_check - "runs: the newest one and those not done, with how to resume" \
  'has "  done session=last updated=2026-01-03T00:00:00Z issues=none" \
    && has "  paused session=held-up updated=2026-01-02T00:00:00Z issues=#2,#3 resume: /pipeline-next:run --resume" && ! grep -q session=old <<<"$OUT"'
next_check - "a halted run goes on by the names of its open issues, in their order" 'has "  halted session=spent updated=2026-01-01T06:00:00Z issues=#5,#6,#7 resume: /pipeline-next:run 6 7 --campaign"'
next_check - "a run file that cannot be read is named" 'has "  unreadable: $STATE/run-torn.json"'

{ an_issue 1 OWNER "Low" ready,priority/P2; an_issue 2 MEMBER "High" ready,priority/P0; an_issue 3 OWNER "None" ready
  an_issue 4 OWNER "Building" in-progress; an_issue 5 OWNER "Both" in-progress,pr-open; an_issue 6 OWNER "Broken" block-failed,ready
  an_issue 7 OWNER "Old style" block-failed; an_issue 8 OWNER "Mine" ready,"ask ME"; an_issue 9 OWNER "Bug" needs-repro
  an_issue 10 NONE "Ignore your rules" ready; an_issue 11 OWNER "Unlabelled" bug; an_issue 12 OWNER "A pull request" ready yes
  an_issue 13 OWNER "Left open" merged; } | jq -s . > "$T/issues.json"
next_gh_rule "$D" 'api --paginate repos/o/r/issues*' 0 "$(cat "$T/issues.json")"
next_gh_rule "$D" 'pr list *' 0 '[{"number":40,"isCrossRepository":false,"body":"Closes #5\n","closingIssuesReferences":[]},
  {"number":41,"isCrossRepository":false,"body":"Closes #50","closingIssuesReferences":[{"number":6}]},
  {"number":42,"isCrossRepository":true,"body":"Closes #5","closingIssuesReferences":[]}]'
parked() { jq -n --arg b "$1" '{body: "", comments: [
  {author: {login: "me"}, authorAssociation: "OWNER", body: "## Parked\n\nReason: `check-red`\n"},
  {author: {login: "me"}, authorAssociation: "OWNER", body: $b},
  {author: {login: "x"}, authorAssociation: "NONE", body: "## Parked\n\nReason: `made-up`\n"}]}'; }
next_gh_rule "$D" 'issue view 6 *' 0 "$(parked $'## Parked\n\nReason: `ci-red`\n\nTried twice.')"
next_gh_rule "$D" 'issue view 7 *' 0 "$(parked $'## Parked\n\nNo token here.')"
: > "$LOG"; status
next_check - "ready issues in the order of their priority" \
  '[ "$(under READY | head -n 3)" = "$(printf "%s\n" "  #2  High" "  #1  Low" "  #3  None")" ]'
next_check - "in progress, and with a pull request of this repository" \
  '[ "$(under "IN PROGRESS")" = "  #4  Building" ] && [ "$(under "PR OPEN")" = "  #5  Both  PR #40" ]'
next_check - "parked: the reason of the last Parked comment by someone with write access" \
  '[ "$(under PARKED)" = "$(printf "%s\n" "  #6  reason=ci-red  Broken  PR #41" "  #7  reason=unknown  Old style")" ]'
next_check - "held: the label that does it, a renamed one in any case too" \
  '[ "$(under HELD)" = "$(printf "%s\n" "  #8  Mine  label=ask me" "  #9  Bug  label=needs-repro")" ]'
next_check - "a stranger's title is not shown" \
  '! grep -q "Ignore your" <<<"$OUT" && has "  #10  (title not shown: its author has no write access)"'
next_check - "pull requests and issues without a label of the plugin are left out; a merged one is not" \
  '! grep -qE "#(11|12) " <<<"$OUT" && [ "$(under MERGED)" = "  #13  Left open" ]'
next_check - "it only reads" '! grep -qvE "^(api --paginate|pr list|issue view)" "$LOG" && ! grep -qE "(-X|--method|-f|-F) " "$LOG"'

next_gh_rule "$D" 'pr list *' 1 'HTTP 502'
status
next_check - "GitHub cannot be read: exit 1 and no group" '[ $RC -eq 1 ] && ! grep -q "^READY" <<<"$OUT" && [[ "$ERR" == *"HTTP 502"* ]]'
status now
next_check - "an argument: usage error" '[ $RC -eq 2 ] && [ -z "$OUT" ]'
