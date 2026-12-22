# --- Acceptance, 5.3 rows d to g ------------------------------------------------------------
fresh; for n in 1 2 3 4 5; do issue $n; done
one_passes() { # a file of regression cases, and one that fails first
  local n; n="$(field "$1" issue)"
  in_wt "$1" "mkdir -p tests; echo true > tests/a$n.sh; echo 'grep -q done src/$n.txt' > tests/b$n.sh; git add tests; git commit -qm 'test: acceptance'"
  table "| A1 | regression | tests/a$n.sh | it is there |
| A2 | fail-first | tests/b$n.sh | it is not |" "$1"
}
all_pass() {
  local n; n="$(field "$1" issue)"
  in_wt "$1" "mkdir -p tests; echo true > tests/a$n.sh; git add tests; git commit -qm 'test: acceptance'"
  printf '| Case | Mode | File | Test |\n|---|---|---|---|\n| A1 | regression | tests/a%s.sh | x |\n| A2 | regression | tests/a%s.sh | y |\n| A3 | regression | tests/a%s.sh | z |\n' $n $n $n \
    > "$(tree_of "$1")/.claude/scratch/issue-$n/cases.md"
}
blocked() { good_acceptance "$1"; table '| A1 | blocked | - | BLOCKED-WHY |
| A2 | fail-first | tests/a4.sh | x |' "$1"; }
bends() { # says fail-first of a test that passes
  in_wt "$1" 'mkdir -p tests; echo true > tests/a5.sh; git add tests; git commit -qm "test: acceptance" || true'; table "$(rows 5)" "$1"
}
ACT=([1/acceptance]=nothing [2/acceptance]=one_passes [3/acceptance]=all_pass [4/acceptance]=blocked [5/acceptance]=bends)
drive
next_check WP7-1d "no artifact: one re-dispatch on the fallback model, then acceptance-failed" \
  'parked 1 acceptance-failed && [ "$(sent "role=acceptance issue=1 ")" = 2 ] && [ "$(sent "role=acceptance issue=1 attempt=2 .*model=opus effort=xhigh reason=fallback")" = 1 ]'
next_check WP7-1e "a case that passes already is locked as a regression case and the issue goes on" \
  'merged 2 && grep -q "| A1 | regression | tests/a2.sh" <<<"$(said_on issues/2)" && [ "$(sent "role=executor issue=2 ")" = 1 ]'
next_check WP7-1f "every case passes: no executor, a tests-only pull request, and evaluation and merge as usual" \
  'merged 3 && [ "$(sent "role=executor.* issue=3 ")" = 0 ] && [ "$(sent "role=pr_eval issue=3 ")" = 1 ] && [ "$(jq -r .title "$G/prs/$(pr_of 3).json")" = "test: export 3" ] \
    && [ "$(jq -r .body "$G/prs/$(pr_of 3).json" | grep -cE "^(Closes #3|## Summary|\*\*Assumptions:\*\*|## Pre-existing failures)$")" = 4 ]'
next_check WP7-1g "a case that cannot be made to fail: acceptance-blocked with the reason, no retry" \
  'parked 4 acceptance-blocked && [ "$(sent "issue=4 ")" = 1 ] && grep -q BLOCKED-WHY <<<"$(said_on issues/4)"'
next_check WP7-4a "the script runs each file itself: a fail-first test that passes is no artifact" \
  'parked 5 acceptance-failed && [ "$(sent "issue=5 ")" = 2 ] && grep -q "tests/a5.sh should be red before the change and is green" <<<"$(said_on issues/5)" && [ "$(count_on issues/5 "## Acceptance tests")" = 0 ]'
next_check - "the Parked comment holds the note of the agent" 'grep -q "^    AGENT-NOTE" <<<"$(said_on issues/4)"'
next_check - "every agent type on a DISPATCH line is an agent the plugin ships" \
  '(set -e; types="$(grep -oE "^DISPATCH agent=[^ ]+" <<<"$ALL" | sed "s/.*://" | sort -u)"; [ "$(wc -l <<<"$types")" = 3 ]; for a in $types; do [ -f "$NEXT/agents/$a.md" ]; done)'
