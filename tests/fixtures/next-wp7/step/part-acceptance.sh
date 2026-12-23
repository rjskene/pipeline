# --- Acceptance, 5.3 rows d to g ------------------------------------------------------------
fresh; for n in 1 2 3 4 5 6; do issue $n; done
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
regresses() { # says regression of a test that is red
  one_passes "$1"; in_wt "$1" 'echo false > tests/a6.sh; git commit -qam "test: acceptance" || true'
}
ACT=([6/acceptance]=regresses [1/acceptance]=nothing [2/acceptance]=one_passes [3/acceptance]=all_pass [4/acceptance]=blocked [5/acceptance]=bends)
agents_sent() { grep -oE "^DISPATCH agent=[^ ]+" <<<"$ALL" | cut -d= -f2 | sort -u; }
# unshipped: of the agent types on stdin, those that name no agent file of the plugin.
unshipped() { local a; while read -r a; do [[ "$a" == pipeline-next:* && -f "$NEXT/agents/${a#*:}.md" ]] || echo "$a"; done; }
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
next_check WP7-4b "... and so is a regression test that fails" \
  'parked 6 acceptance-failed && [ "$(sent "issue=6 ")" = 2 ] && grep -q "tests/a6.sh should be green before the change and is red" <<<"$(said_on issues/6)" && [ "$(count_on issues/6 "## Acceptance tests")" = 0 ]'
next_check - "the Parked comment holds the note of the agent" 'grep -q "^    AGENT-NOTE" <<<"$(said_on issues/4)"'
next_check - "every agent type on a DISPATCH line is an agent the plugin ships" \
  '[ "$(agents_sent | paste -sd,)" = pipeline-next:acceptance,pipeline-next:executor,pipeline-next:pr-eval ] && [ -z "$(agents_sent | unshipped)" ]'
next_check - "... each role's type is one, and a type that is not is found wherever it sorts" \
  'TYPES="$(for r in acceptance executor executor_retry pr_eval repro; do python3 "$NEXT/hooks/next-run-guard.py" --agent-type $r; done)"; [ "$(wc -l <<<"$TYPES")" = 5 ] && [ -z "$(unshipped <<<"$TYPES")" ] \
    && [ "$(printf "%s\n" general-purpose pipeline-next:a pipeline-next:pr-eval | unshipped | paste -sd,)" = general-purpose,pipeline-next:a ]'
