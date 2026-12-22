# cases-waves.sh — next-waves.sh (WP7-2, WP7-3 and its other outcomes). Sourced by
# tests/test-next-run.sh, which provides T, PART, P, NEXT and run. The planners and
# next-lock.sh are the real ones; only gh is a stub.

WV_D="$T/$PART"; WV="$NEXT/scripts/next-waves.sh"
wv_config() { printf '%s\n' 'PIPELINE_REPO="acme/app"' 'PIPELINE_BASE_BRANCH="staging"' "$@" > "$P/pipeline.config"; }
# wv_issue <N> <body> [label] [state]: an issue as gh returns it.
wv_issue() {
  next_gh_rule "$WV_D" "issue view $1 *" 0 "$(jq -cn --argjson n "$1" --arg b "$2" --arg l "${3:-}" --arg s "${4:-OPEN}" \
    '{number: $n, title: "t", body: $b, state: $s, comments: [], labels: (if $l == "" then [] else [{name: $l}] end)}')"
}
# wv_locked <N> [<acceptance file>...]: the issue's manifest comment. Every manifest also
# locks the same guard file.
wv_locked() {
  local n="$1" blob=0123456789012345678901234567890123456789; shift
  next_gh_rule "$WV_D" "issue view $n * body,comments" 0 "$(jq -cn --argjson n "$n" --arg h "$blob" '
    def file($k): {path: ., blob: $h, mode: "100644", kind: $k};
    {v: 1, issue: $n, base_sha: $h, acceptance_sha: $h, cases: [{id: "A1", mode: "review", path: "", test: ""}],
     files: ([$ARGS.positional[] | file("acceptance")] + ["REVIEW.md" | file("guard")])}
    | {body: "b", comments: [{createdAt: "2026-12-01T00:00:00Z", authorAssociation: "OWNER", author: {login: "o"},
        body: "## Acceptance tests\n\n```json\n\(tojson)\n```"}]}' --args -- "$@")"
}
wv_reset() { next_gh_reset "$WV_D"; wv_config; }
# wv_is <line>...: exit 0 with exactly these lines.
wv_is() {
  [ "$RC" -eq 0 ] && [ "$OUT" = "$(printf '%s\n' "$@")" ] || { echo "    got $RC: $OUT / $ERR"; return 1; }
}
# wv_failed <text>: exit 1, the text on stderr and nothing on stdout.
wv_failed() { [ "$RC" -eq 1 ] && [ -z "$OUT" ] && [[ "$ERR" == *"$1"* ]] || { echo "    got $RC: $OUT / $ERR"; return 1; }; }
wv_usage() { run "$WV" -- "$@"; [ "$RC" -eq 2 ] && [ -z "$OUT" ]; }

echo "== next-waves.sh"

# --- plan: files, priority and dependencies
wv_reset
wv_issue 1 $'## Affected areas\n- `src/cart.py`'
wv_issue 2 $'## Affected areas\n- `src/cart.py`'
wv_issue 3 $'## Affected areas\n- `src/tax.py`'
run "$WV" -- plan 1 2 3
next_check WP7-2a "two issues naming the same file go to different waves by default" \
  'wv_is "LEG=1 WAVE=1 ISSUES=1,3" "LEG=1 WAVE=2 ISSUES=2"'
run "$WV" PIPELINE_OPTIMISTIC_EXECUTE=true -- plan 1 2 3
next_check WP7-2b "the same wave when PIPELINE_OPTIMISTIC_EXECUTE=true" 'wv_is "LEG=1 WAVE=1 ISSUES=1,2,3"'
wv_config 'PIPELINE_OPTIMISTIC_EXECUTE="true"'; run "$WV" -- plan 1 2 3
next_check WP7-2c "the same when the project's config sets it" 'wv_is "LEG=1 WAVE=1 ISSUES=1,2,3"'
run "$WV" PIPELINE_OPTIMISTIC_EXECUTE=false -- plan 1 2 3
next_check - "a value in the environment wins over the config" 'wv_is "LEG=1 WAVE=1 ISSUES=1,3" "LEG=1 WAVE=2 ISSUES=2"'
wv_config
git -C "$P" worktree add -q "$WV_D/wt" 2>/dev/null
RUN_CWD="$WV_D/wt" run "$WV" -- plan 1 2 2 1
next_check - "from a worktree, with an issue given twice: planned once" \
  'wv_is "LEG=1 WAVE=1 ISSUES=1" "LEG=1 WAVE=2 ISSUES=2"'

wv_reset
wv_issue 1 "x"; wv_issue 2 "Blocked by: #3"; wv_issue 3 "x"; wv_issue 4 "Depends on #2 and #1"; wv_issue 5 "x" priority/P1
run "$WV" -- plan 1 2 3 4 5
next_check - "a higher priority runs first, and a blocked issue after its blocker" \
  'wv_is "LEG=1 WAVE=1 ISSUES=5" "LEG=1 WAVE=2 ISSUES=1,3" "LEG=1 WAVE=3 ISSUES=2" "LEG=1 WAVE=4 ISSUES=4"'
wv_issue 1 "Blocked by #3" priority/P0; wv_issue 2 "Blocked by #1" priority/P0
run "$WV" -- plan 1 2 3 5
next_check - "an issue whose blocker has a lower priority runs after it" \
  'wv_is "LEG=1 WAVE=1 ISSUES=5" "LEG=1 WAVE=2 ISSUES=3" "LEG=1 WAVE=3 ISSUES=1" "LEG=1 WAVE=4 ISSUES=2"'

# --- plan: what cannot be placed
wv_reset
wv_issue 1 "x"; wv_issue 2 "Depends on #20"; wv_issue 3 "Blocked by #2"; wv_issue 4 "Blocked by #21"
wv_issue 20 "x"; wv_issue 21 "x" "" CLOSED
run "$WV" -- plan 1 2 3 4
next_check - "blocked by an open issue outside the slate: skipped, with what waits for it; a closed blocker is met" \
  'wv_is "LEG=1 WAVE=1 ISSUES=1,4" "SKIP: issue=#2 reason=blocked-by-#20" "SKIP: issue=#3 reason=blocked-by-#2"'
run "$WV" -- plan --campaign 3 2
next_check - "every issue skipped: SKIP lines alone, exit 0" \
  'wv_is "SKIP: issue=#3 reason=blocked-by-#2" "SKIP: issue=#2 reason=blocked-by-#20"'
next_gh_rule "$WV_D" 'issue view 20 *' 1 "GraphQL: Could not resolve to an issue or pull request with the number of 20. (repository.issue)"
run "$WV" -- plan 1 2
next_check - "a blocker that does not exist: only that issue is skipped" \
  'wv_is "LEG=1 WAVE=1 ISSUES=1" "SKIP: issue=#2 reason=blocker-not-found-#20"'
next_gh_rule "$WV_D" 'issue view 20 *' 1 "HTTP 502"; run "$WV" -- plan 1 2
next_check - "a blocker that cannot be read: no plan" 'wv_failed "HTTP 502"'

wv_reset
wv_issue 1 "x"; wv_issue 2 "Blocked by #3"; wv_issue 3 "Blocked by #2"; wv_issue 4 "Blocked by #3"; wv_issue 5 "Depends on #5"
run "$WV" -- plan 1 2 3 4 5
WV_CYCLE=("SKIP: issue=#2 reason=dependency-cycle" "SKIP: issue=#3 reason=dependency-cycle"
  "SKIP: issue=#4 reason=dependency-cycle" "SKIP: issue=#5 reason=dependency-cycle")
next_check - "a dependency cycle, an issue behind it and one that names itself: skipped, the rest is planned" \
  'wv_is "LEG=1 WAVE=1 ISSUES=1" "${WV_CYCLE[@]}"'
run "$WV" -- plan --campaign 1 2 3 4 5
next_check - "the same with --campaign" 'wv_is "LEG=1 WAVE=1 ISSUES=1" "${WV_CYCLE[@]}"'

# --- plan: legs
wv_reset
for n in 1 2 3; do wv_issue "$n" "x"; done
run "$WV" -- plan --campaign 1 2 3
next_check - "three issues make legs of two and one" 'wv_is "LEG=1 WAVE=1 ISSUES=1,2" "LEG=2 WAVE=1 ISSUES=3"'
wv_config 'PIPELINE_CAMPAIGN_MAX_BC="3"'; run "$WV" -- plan --campaign 1 2 3
next_check - "a project can raise the cap" 'wv_is "LEG=1 WAVE=1 ISSUES=1,2,3"'
wv_config; wv_issue 2 "x" priority/P0; wv_issue 3 "Blocked by #1"
run "$WV" -- plan --campaign 1 2 3
next_check - "waves count from 1 in each leg, and a blocked issue is in a later leg" \
  'wv_is "LEG=1 WAVE=1 ISSUES=2" "LEG=1 WAVE=2 ISSUES=1" "LEG=2 WAVE=1 ISSUES=3"'

# --- plan: failures
next_gh_rule "$WV_D" 'issue view 2 *' 1 "HTTP 502"; run "$WV" -- plan 1 2 3
next_check - "an issue that cannot be read: no plan" 'wv_failed "could not read the issues"'
printf 'PIPELINE_REPO="acme/app"\nif\n' > "$P/pipeline.config"; run "$WV" -- plan 1
next_check - "a config with a syntax error: no plan" 'wv_failed "syntax error"'
echo > "$P/pipeline.config"; run "$WV" -- plan 1
next_check - "no repository set: no plan" 'wv_failed PIPELINE_REPO'
next_check - "wrong arguments: exit 2 and no output" \
  'wv_usage && wv_usage plan && wv_usage plan --campaign && wv_usage plan x && wv_usage plan 0 && wv_usage recheck --campaign 1 && wv_usage other 1'

# A planner that loses, repeats or garbles an issue, in a temp copy of the scripts.
wv_reset; wv_issue 1 "x"; wv_issue 2 "x"
cp -r "$NEXT/scripts" "$WV_D/scripts"; mv "$WV_D/scripts/plan-waves.sh" "$WV_D/scripts/real.sh"
wv_broken() {
  printf '#!/bin/bash\nout="$(bash "${0%%/*}/real.sh" "$@")"\ncase "$*" in *--emit-edges*) echo "$out" ;; *) echo "%s" ;; esac\n' "$1" \
    > "$WV_D/scripts/plan-waves.sh"
  run "$WV_D/scripts/next-waves.sh" -- plan 1 2
}
next_check - "an issue the planner loses or repeats: no plan" \
  'wv_broken "Wave 1: execute #1 in parallel"; wv_failed "each issue once" && { wv_broken "Wave 1: execute #1, #2, #2 in parallel"; wv_failed "each issue once"; }'
next_check - "a planner line that is not a wave: no plan" 'wv_broken "Wave 1: execute"; wv_failed "not a wave"'

# --- recheck
wv_reset
wv_locked 1 tests/test_a.py "tests/a, 100%.py"; wv_locked 2 tests/test_b.py "tests/a, 100%.py" tests/test_a.py
wv_locked 3 tests/test_b.py; wv_locked 4
run "$WV" -- recheck 1 2
next_check WP7-3a "two acceptance commits touch the same test file: the lower-priority issue moves" \
  'wv_is "MOVE: issue=#2 files=tests/a%2C%20100%25.py,tests/test_a.py" "KEEP=1"'
run "$WV" -- recheck 2 1
next_check WP7-3b "the order of the arguments is the priority" \
  'wv_is "MOVE: issue=#1 files=tests/test_a.py,tests/a%2C%20100%25.py" "KEEP=2"'
run "$WV" -- recheck 1 2 3 4
next_check - "an issue stays if it has no acceptance file, or shares one only with an issue that moves" \
  'wv_is "MOVE: issue=#2 files=tests/a%2C%20100%25.py,tests/test_a.py" "KEEP=1,3,4"'
run "$WV" PIPELINE_OPTIMISTIC_EXECUTE=true -- recheck 1 2 3
next_check - "PIPELINE_OPTIMISTIC_EXECUTE=true: recheck keeps every issue" 'wv_is "KEEP=1,2,3"'
next_gh_rule "$WV_D" 'issue view 4 *' 0 '{"body":"b","comments":[]}'; run "$WV" -- recheck 1 2 4
next_check - "an issue without a manifest: no result, not an empty list" 'wv_failed "issue #4 could not be read"'
next_gh_rule "$WV_D" 'issue view 4 *' 1 "HTTP 502"; run "$WV" -- recheck 1 4
next_check - "a list that cannot be read: no result" 'wv_failed "issue #4 could not be read"'

# --- closure
wv_reset
wv_issue 1 'Edit `src/cart.py`'; wv_issue 2 "Blocked by #1"; wv_issue 3 "Depends on #2"; wv_issue 4 "x"; wv_issue 5 'Edit `src/cart.py`'
run "$WV" -- closure 1 4 3 2
next_check - "closure: what depends on the parked issue, directly or not" 'wv_is "CLOSURE=2,3"'
run "$WV" -- closure 1 5 4; WV_WITHOUT="$RC $OUT"; run "$WV" -- closure 1 1 5 4
next_check - "closure: an issue that names the same file counts, whether or not the parked issue is among the arguments" \
  'wv_is "CLOSURE=5" && [ "$WV_WITHOUT" = "0 CLOSURE=5" ]'
run "$WV" -- closure 4 1 2; WV_NONE="$RC $OUT"; run "$WV" -- closure 4
next_check - "closure: none" 'wv_is "CLOSURE=none" && [ "$WV_NONE" = "0 CLOSURE=none" ]'
next_gh_rule "$WV_D" 'issue view 2 *' 1 "HTTP 502"; run "$WV" -- closure 1 2 3
next_check - "closure: an issue that cannot be read: no result" 'wv_failed "issue #1"'
