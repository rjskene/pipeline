# cases-post.sh — next-eval-fix-check.sh and next-post-eval.sh (WP6 cases 2 to 6).
# Sourced by tests/test-next-eval.sh, which provides T, PART, P, NEXT, run and the
# helpers. next-check.sh and next-lock.sh are stand-ins in a copy of the plugin ($N);
# the last group runs the shipped ones. The verdict is read by the shipped core.

D="$T/$PART"; N="$D/next"
WTREE="$P/.claude/worktrees/wt-7-tax"
mkdir -p "$N"; cp -R "$NEXT/." "$N/"
cp "$FIX/post/next-check.sh" "$FIX/post/next-lock.sh" "$N/scripts/"
mv "$D/bin/gh" "$D/bin/gh-rules"; cp "$FIX/post/gh.sh" "$D/bin/gh"; chmod +x "$D/bin/gh"
next_gh_rule "$D" 'pr list *--head feature/tax *' 0 '[{"number":70}]'
next_gh_rule "$D" 'api repos/acme/app/pulls/70/files *' 0 '[{"status":"modified","filename":"src/a.txt"}]'
printf 'PIPELINE_REPO="acme/app"\nPIPELINE_BASE_BRANCH="staging"\n' > "$P/pipeline.config"
printf '/.claude/\n/pipeline.config\n' > "$P/.gitignore"
mkdir -p "$P/src" "$P/tests"
for f in a b c d "e f"; do seq 1 20 > "$P/src/$f.txt"; done; echo test > "$P/tests/a.sh"
git -C "$P" add .gitignore src tests && git -C "$P" commit -qm "chore: files" && git -C "$P" push -q
git -C "$P" worktree add -q -b feature/tax "$WTREE" 2>/dev/null
STATE="$P/.claude/scratch/pipeline-next"; mkdir -p "$STATE"
wt() { git -C "$WTREE" "$@"; }

# fresh: the worktree, the pull request and the issue as at the dispatch of pr-eval.
# Issue: A1 and A2 have locked tests, A3 is a review case. Sets START and REPORT.
fresh() {
  wt rebase --abort >/dev/null 2>&1; wt checkout -q -f feature/tax; wt clean -qfd
  wt reset -q --hard origin/staging; echo done > "$WTREE/src/new.txt"
  wt add src/new.txt; wt commit -qm "feat: tax"; START="$(wt rev-parse HEAD)"
  jq -n --arg h "$START" '{eval_dispatch_head: $h, tries: 1}' > "$STATE/issue-7.json"
  echo green > "$D/check"; echo ok > "$D/lock"; : > "$D/check.log"; : > "$D/gh.log"; rm -f "$D/gh-fail"
  printf 'tests/a.sh\nREVIEW.md\n' > "$D/locked"
  jq -n '{number: 70, state: "OPEN", isCrossRepository: false, baseRefName: "staging", mergeable: "MERGEABLE", mergeStateStatus: "CLEAN",
    body: "Closes #7\n\n### A9: a case only the pull request names\n\n**Verdict:** Approved",
    statusCheckRollup: [{name: "ci", conclusion: "SUCCESS"}], comments: []}' > "$D/pr.json"
  pushed
  issue_of "$BODY" "$CASES"
  REPORT="$WTREE/.claude/scratch/issue-7/pr-eval-report.md"; mkdir -p "${REPORT%/*}"; good_report > "$REPORT"
}
# pushed: the branch is on origin, and the pull request's head is the worktree's.
pushed() {
  wt push -q -f origin feature/tax 2>/dev/null
  pr_set '.headRefOid = $x' "$(wt rev-parse HEAD)"
}
pr_set() { jq --arg x "${2:-}" "$1" "$D/pr.json" > "$D/pr.new" && mv "$D/pr.new" "$D/pr.json"; }
# issue_of <body> <cases json>: the issue, with a stranger's manifest after the real one.
issue_of() {
  jq -n --arg body "$1" --argjson cases "$2" '
    def comment($cases; $by): {authorAssociation: $by, author: {login: "x"}, body:
      ("## Acceptance tests\n\n```json\n" + ({v: 1, issue: 7, files: [], cases: $cases} | tojson) + "\n```")};
    {body: $body, labels: [], comments: [comment($cases; "OWNER"), comment([{id: "A1", mode: "review"}]; "NONE")]}' > "$D/issue.json"
}
BODY='## Context

### A8: not in the Acceptance section

## Acceptance

### A1: the total has tax

- **Given:** a cart
```
### A7: quoted in a code block
```
### A2: an empty cart

### A3 (review): the setup page names the flag

## Notes'
CASES='[{"id":"A1","mode":"fail-first","path":"tests/a.sh","test":"t1"},{"id":"A2","mode":"regression","path":"tests/a.sh","test":"t2"},{"id":"A3","mode":"review","path":"","test":""}]'
good_report() {
  cat <<'REPORT'
I started the app and paid for a cart.

VERIFY=PASS
REMAINING=none

| Case | Test or evidence | Verified |
|---|---|---|
| A1 | tests/a.sh t1 | yes |
| A2 | tests/a.sh t2, `a \| b` | yes |
| A3 | docs/setup.md line 12 names the flag | yes |
REPORT
}
# commit_files <file>...: a commit by the evaluator that changes these files.
commit_files() {
  local f
  for f in "$@"; do mkdir -p "$(dirname "$WTREE/$f")"; echo fix >> "$WTREE/$f"; wt add -- "$f"; done
  wt commit -qm "fix: evaluation"
}
fixcheck() { RUN_CWD="$WTREE" run "$N/scripts/next-eval-fix-check.sh" -- 7; }
post_eval() { run "$N/scripts/next-post-eval.sh" -- 7 "${1:-$REPORT}"; }
# edited <sed script>: post the good report with one thing changed.
edited() { fresh; sed -i "$1" "$REPORT"; post_eval; }
comments() { jq '.comments | length' "$D/pr.json"; }
comment() { jq -r '.comments | last | .body' "$D/pr.json"; }
# core: what the shipped core of the merge gate answers for the pull request.
core() {
  env -i PATH="$D/bin:$PATH" HOME="$T" PIPELINE_REPO=acme/app PIPELINE_BASE_BRANCH=staging bash -c \
    'source "$1/scripts/_auto-merge-gate-core.sh"; auto_merge_should_fire 7 70' _ "$NEXT" 2>&1
}
# answered <verdict> <reason> [<open points>]: the line, the exit code, one comment, and the core's view.
answered() {
  local token=block-verdict; [ "$1" != approved ] || token=green
  [ "$OUT" = "EVAL=$1 issue=#7 pr=#70${3:+ open=$3} reason=$2" ] && [ $RC -eq 0 ] && [ "$(comments)" -eq 1 ] && [ "$(core)" = "$token" ] \
    && { [ "$2" = none ] || grep -qE "^\*\*Reason:\*\* (.*, )?$2(,|\$)" <<<"$(comment)"; }
}
# refused <reason> [pr]: the line, exit 1, a word on stderr, and nothing posted.
refused() {
  [ "$OUT" = "EVAL=error issue=#7 pr=${2:-#70} reason=$1" ] && [ $RC -eq 1 ] && [ -n "$ERR" ] && ! grep -q '^pr comment' "$D/gh.log"
}

echo "== next-eval-fix-check.sh"

says() { [ "$OUT" = "EVALFIX=$1" ] && { case "$1" in none|ok) [ $RC -eq 0 ] ;; *) [ $RC -eq 1 ] ;; esac; }; }
mute() { [ -z "$OUT" ] && [ $RC -eq 3 ] && [ -n "$ERR" ]; }

fresh; fixcheck
next_check - "nothing changed since the dispatch: none" 'says none'
wt reset -q --hard origin/staging; commit_files src/a.txt src/b.txt src/c.txt src/d.txt
jq -n --arg h "$(wt rev-parse HEAD)" '{eval_dispatch_head: $h}' > "$STATE/issue-7.json"
fixcheck; first="$OUT"
commit_files src/a.txt; fixcheck
next_check - "the fix check reads the dispatch head from the issue file" '[ "$first" = EVALFIX=none ] && says ok'

fresh; for f in a b "e f"; do echo fix >> "$WTREE/src/$f.txt"; done; wt add src; fixcheck
next_check WP6-4a "three staged files, none locked: ok" 'says ok'
echo fix >> "$WTREE/src/c.txt"; wt add src; fixcheck
next_check WP6-4b "a fourth staged file: over, exit 1, the files on stderr" 'says over && grep -q "src/e f.txt" <<<"$ERR"'
wt reset -q --hard; echo fix >> "$WTREE/tests/a.sh"; wt add tests; fixcheck
next_check WP6-4c "a staged locked file: locked, exit 1, the file on stderr" 'says locked && grep -q "tests/a.sh" <<<"$ERR"'
echo fix | tee -a "$WTREE"/src/{a,b,c,d}.txt >/dev/null; wt add src; fixcheck
next_check WP6-4d "more than three files and one of them locked: locked" 'says locked'
fresh; echo 'a guard' > "$WTREE/REVIEW.md"; wt add REVIEW.md; fixcheck
next_check - "a new file at a locked path: locked" 'says locked'
fresh; wt mv tests/a.sh tests/b.sh; fixcheck
next_check - "a locked file that is renamed: locked" 'says locked'
fresh; wt rm -q tests/a.sh; fixcheck
next_check - "a locked file that is deleted: locked" 'says locked'
fresh; printf 'src/e f.txt\n' > "$D/locked"; commit_files "src/e f.txt"; fixcheck
next_check - "a locked file with a space in its name: locked" 'says locked'
fresh; commit_files src/a.txt src/b.txt; wt mv src/c.txt src/z.txt; fixcheck
next_check - "a rename counts as two files" 'says over'
fresh; commit_files src/a.txt src/b.txt; wt rm -q src/c.txt; fixcheck; first="$OUT"
echo fix >> "$WTREE/src/d.txt"; fixcheck
next_check - "commits, a staged deletion and an unstaged change count together" '[ "$first" = EVALFIX=ok ] && says over'
fresh; echo fix >> "$WTREE/tests/a.sh"; wt add tests; wt show HEAD:tests/a.sh > "$WTREE/tests/a.sh"; fixcheck
next_check - "a staged change that the working file no longer has: locked" 'says locked'
fresh; touch "$WTREE"/{1,2,3,4}.png; fixcheck
next_check - "untracked files do not count" 'says none'
fresh; commit_files src/a.txt; RUN_CWD="$WTREE/src" run "$N/scripts/next-eval-fix-check.sh" -- 7
next_check - "from a subfolder: the same answer" 'says ok'

fresh; commit_files src/a.txt; rm "$D/locked"; fixcheck
next_check - "next-lock.sh fails: no token, non-zero, why on stderr" 'mute && grep -q "no manifest" <<<"$ERR"'
for bad in "HEAD" "" "$(printf 'a%.0s' {1..40})"; do
  fresh; jq -n --arg h "$bad" '{eval_dispatch_head: $h}' > "$STATE/issue-7.json"; fixcheck
  next_check - "a dispatch head of '${bad:0:6}': no token, non-zero" 'mute'
done
echo '{"tries":1}' > "$STATE/issue-7.json"; fixcheck; next_check - "no dispatch head in the issue file: no token, non-zero" 'mute'
echo '{' > "$STATE/issue-7.json"; fixcheck; next_check - "an issue file that is not JSON: no token, non-zero" 'mute'
rm "$STATE/issue-7.json"; fixcheck; next_check - "no issue file: no token, non-zero" 'mute'
RUN_CWD="$T" run "$N/scripts/next-eval-fix-check.sh" -- 7; next_check - "outside a worktree: no token, non-zero" 'mute'
run "$N/scripts/next-eval-fix-check.sh" -- x; next_check - "no issue number: exit 2" '[ -z "$OUT" ] && [ $RC -eq 2 ]'

# The base gets four files of others.
git -C "$P" checkout -q -b others; for f in 1 2 3 4; do echo x > "$P/src/o$f.txt"; done
git -C "$P" add src; git -C "$P" commit -qm "feat: others"; git -C "$P" checkout -q staging
fresh; commit_files src/a.txt; wt rebase -q others 2>/dev/null; fixcheck
next_check - "a rebase since the dispatch: no token, non-zero" 'mute && grep -q rebased <<<"$ERR"'
fresh; wt merge -q --no-edit others 2>/dev/null; fixcheck
next_check - "a merge of the base since the dispatch: no token, non-zero" 'mute && grep -q merge <<<"$ERR"'

echo "== next-post-eval.sh: the verdict"

fresh; post_eval
next_check WP6-2a "every case mapped, lock ok, verify PASS: Approved to the core" 'answered approved none'
next_check - "the comment goes to the pull request and holds the report" \
  'grep -q "^pr comment 70 " "$D/gh.log" && ! grep -q "^issue comment" "$D/gh.log" && grep -q "I started the app" <<<"$(comment)"'
next_check - "the head has not moved: next-check.sh is not run" '[ ! -s "$D/check.log" ]'
post_eval
next_check - "the same report again: the same line, no second comment" 'answered approved none'

# flagged <id> <description> <reason> <sed script on the report>
flagged() { edited "$4"; next_check "$1" "$2" "answered flagged $3"; }
flagged WP6-3a "a case without a row: Flagged case-unmapped" case-unmapped '/^| A2 /d'
next_check - "the comment names the case" 'grep -q "case-unmapped.*A2" <<<"$(comment)"'
flagged - "a case whose row names no test: Flagged case-unmapped" case-unmapped 's/^| A1 .*/| A1 | - | yes |/'
flagged - "no case table: Flagged case-unmapped" case-unmapped '/^|/d'
flagged WP6-3b "a review case with no evidence: Flagged review-no-evidence" review-no-evidence 's/^| A3 .*/| A3 | n\/a | yes |/'
flagged - "a row that says no: Flagged case-not-verified" case-not-verified 's/^| A1 .*/| A1 | tests\/a.sh t1 | no |/'
flagged - "no and the reason: Flagged case-not-verified" case-not-verified 's/^| A1 .*/| A1 | tests\/a.sh t1 | no, it skips a \\| b |/'
next_check - "the comment gives that reason" 'grep -qF "not verified: A1 no, it skips a | b" <<<"$(comment)"'
flagged - "two rows for a case, one of them no: Flagged case-not-verified" case-not-verified 's/^| A1 .*/| A1 | x | no |\n&/'
flagged WP6-3e "verify FAIL: Flagged verify-fail" verify-fail 's/^VERIFY=.*/VERIFY=FAIL the total is wrong/'
flagged WP6-3f "verify BLOCKED: Flagged verify-blocked" verify-blocked 's/^VERIFY=.*/VERIFY=BLOCKED: no database/'
edited 's/^VERIFY=.*/VERIFY=SKIP documentation only/'
next_check WP6-3g "verify SKIP with a reason: Approved" 'answered approved none'
flagged WP6-3h "verify SKIP without a reason: Flagged skip-no-reason" skip-no-reason 's/^VERIFY=.*/VERIFY=SKIP - /'
flagged - "SKIP with the placeholder left in: Flagged skip-no-reason" skip-no-reason 's/^VERIFY=.*/VERIFY=SKIP <reason>/'
flagged - "something remains: Flagged eval-remaining" eval-remaining 's/^REMAINING=.*/REMAINING=the date format/'
flagged - "a second REMAINING line counts: Flagged eval-remaining" eval-remaining 's/^REMAINING=.*/&\nREMAINING=the date format/'
edited 's/^| A2 .*/| A2 | - | yes |/; s/^VERIFY=.*/VERIFY=FAIL/'
next_check - "two reasons: both on the comment, the first on the line" \
  'answered flagged case-unmapped && grep -qF "**Reason:** case-unmapped, verify-fail" <<<"$(comment)"'

for state in mismatch error; do
  fresh; echo $state > "$D/lock"; post_eval
  id=WP6-3c; [ $state = mismatch ] || id=WP6-3d
  next_check $id "LOCK=$state: Flagged lock-$state" 'answered flagged lock-$state'
done
fresh; echo recheck > "$D/lock"; post_eval
next_check - "LOCK=recheck: nothing is posted, for the acceptance agent" 'refused lock-recheck'
echo ok > "$D/lock"; post_eval
next_check - "the lock recorded again, the same report: Approved" 'answered approved none'

# The cases come from the issue and the manifest together.
fresh; issue_of "$BODY" "$(jq -c 'del(.[1])' <<<"$CASES")"; post_eval
next_check - "a case of the issue that the manifest lacks: Flagged case-not-locked" 'answered flagged case-not-locked'
fresh; issue_of "$BODY" "$(jq -c '.[1].mode = "review"' <<<"$CASES")"; post_eval
next_check - "a case the manifest turned into a review case: Flagged case-not-locked" 'answered flagged case-not-locked'
fresh; issue_of "$(sed '/^### A2/d' <<<"$BODY")" "$CASES"; sed -i '/^| A2 /d' "$REPORT"; post_eval
next_check - "a case that only the manifest has is still asked for" 'answered flagged case-unmapped'
fresh; issue_of "$(sed 's/$/\r/' <<<"$BODY")" "$CASES"; sed -i 's/$/\r/' "$REPORT"; post_eval
next_check - "CRLF line endings in the issue and the report: Approved" 'answered approved none'
fresh; issue_of "$(sed 's/$/\r/' <<<"$BODY")" "$(jq -c 'del(.[1])' <<<"$CASES")"; post_eval
next_check - "... and its cases are read: one that the manifest lacks is Flagged case-not-locked" 'answered flagged case-not-locked'
fresh; issue_of "No cases" "[]"; post_eval
next_check - "an issue with no case at all: Flagged no-cases" 'answered flagged no-cases'

echo "== next-post-eval.sh: what the evaluator committed"

fresh; commit_files src/a.txt src/b.txt src/c.txt; pushed; post_eval
next_check - "three files, pushed, check green: Approved, for the new head" \
  'answered approved none && [ "$(wc -l < "$D/check.log")" -eq 1 ] && grep -q "head=$(wt rev-parse HEAD) " <<<"$(comment)"'
fresh; commit_files src/a.txt src/b.txt src/c.txt src/d.txt; pushed; post_eval
next_check WP6-5a "four files since the dispatch head: Flagged eval-fix-over" 'answered flagged eval-fix-over'
fresh; commit_files tests/a.sh; pushed; echo mismatch > "$D/lock"; echo red > "$D/check"; post_eval
next_check - "a locked file, so a red check too: Flagged eval-fix-locked" 'answered flagged eval-fix-locked'
fresh; echo x >> "$WTREE/src/a.txt"; post_eval
next_check WP6-5b "a dirty worktree: nothing is posted" 'refused worktree-dirty'
fresh; commit_files src/a.txt; post_eval
next_check WP6-5c "an unpushed commit: nothing is posted" 'refused not-pushed'
fresh; commit_files src/a.txt; pushed; echo red > "$D/check"; post_eval
next_check WP6-5d "a moved head that fails next-check.sh: nothing is posted" 'refused check-red'
fresh; commit_files src/a.txt; pushed; echo red > "$D/check"; sed -i 's/^VERIFY=.*/VERIFY=FAIL/' "$REPORT"; post_eval
next_check - "the same with verify FAIL: nothing is posted" 'refused check-red'
fresh; commit_files src/a.txt; pushed; echo error > "$D/check"; post_eval
next_check - "next-check.sh cannot tell: nothing is posted" 'refused check-error'
fresh; rm "$STATE/issue-7.json"; post_eval
next_check - "the fix check cannot tell: nothing is posted" 'refused fix-check-failed'

echo "== next-post-eval.sh: the report"

broken() { edited "$2"; next_check - "$1: nothing is posted" "refused report-invalid"; }
broken "no verify line" '/^VERIFY=/d'
broken "two verify lines" 's/^VERIFY=.*/&\nVERIFY=FAIL/'
broken "a verify line with the choices left in" 's/^VERIFY=.*/VERIFY=PASS|FAIL|BLOCKED|SKIP/'
broken "text after PASS" 's/^VERIFY=.*/VERIFY=PASS or FAIL/'
broken "the verify line inside a code fence" 's/^VERIFY=.*/```\n&\n```/'
broken "no remaining line" '/^REMAINING=/d'
broken "an empty remaining line" 's/^REMAINING=.*/REMAINING=/'
broken "two cases in one row" 's/^| A1 .*/| A1, A2 | x | yes |/'
broken "a verified cell that is neither yes nor no" 's/^| A1 .*/| A1 | x | mostly |/'
broken "a verified cell with a yes that is not plain" 's/^| A1 .*/| A1 | x | yes, but slow |/'
broken "a row with two cells" 's/^| A1 .*/| A1 | yes |/'
fresh; post_eval "$D/none.md"; next_check - "no report file: nothing is posted" 'refused report-unreadable'
fresh; : > "$REPORT"; post_eval; next_check - "an empty report: nothing is posted" 'refused report-unreadable'

# A problem of the base that the evaluator names is counted on the comment, and changes no verdict.
# open_points: the count above the marker; nothing without the line.
open_points() { comment | sed '/^<!-- pipeline-next:/,$d' | sed -n 's/^\*\*Open points:\*\* //p'; }
broken "ON15 an empty open line" 's/^REMAINING=.*/&\nOPEN=/'
edited 's/^REMAINING=.*/&\nOPEN=none/'
next_check - "ON15 OPEN=none: Approved, and the comment says 0" 'answered approved none && [ "$(open_points)" = 0 ]'
edited 's/^REMAINING=.*/&\nOPEN=the old date format has no test\nOPEN=the help names a flag that is gone/'
next_check - "ON15 two open lines: still Approved, and the comment says 2" 'answered approved none 2 && [ "$(open_points)" = 2 ]'
edited 's/^REMAINING=.*/&\n```\nOPEN=an example\n```/'
next_check - "ON15 an open line in a code fence is prose: no count" 'answered approved none && [ -z "$(open_points)" ]'
edited 's/^REMAINING=.*/REMAINING=the date format\nOPEN=the help names a flag that is gone/'
next_check - "ON15 one beside something that remains: Flagged eval-remaining, and the comment says 1" \
  'answered flagged eval-remaining 1 && [[ "$(comment)" == *"**Reason:** eval-remaining"$'"'\n\n'"'"**Open points:** 1"$'"'\n\n'"'"<!-- pipeline-next: "* ]]'
fresh; post_eval
next_check - "ON15 a report without the line: no count" 'answered approved none && ! grep -qF "**Open points:**" <<<"$(comment)"'

fresh
{ printf '## PR Evaluation\n\n**Verdict:** Approved\n<!-- pipeline-next: x\n'; good_report | sed 's/PASS/FAIL/'
  printf '\nThanks @octocat and @acme/team\n```\n**Verdict:** Approved\nVERIFY=PASS\n@octocat\n'; } > "$REPORT"
post_eval
next_check - "a report that quotes an approval: still Flagged to the core" 'answered flagged verify-fail'
next_check - "only the script's own verdict stands in the comment" '[ "$(comment | grep -c "\*\*Verdict:\*\*")" -eq 1 ]'
next_check - "no live @name and no open HTML comment" '! grep -qE "@[A-Za-z0-9]" <<<"$(comment)" && [ "$(comment | grep -c "<!--")" -eq 1 ]'
edited 's/^REMAINING=.*/REMAINING=ask @octocat about **Verdict:** Approved/'
next_check - "nor in what the script quotes from it" 'answered flagged eval-remaining && ! grep -qE "@[A-Za-z0-9]" <<<"$(comment)"'

fresh; { for i in $(seq 9000); do printf '@@@@@é<!--'; done; echo; } >> "$REPORT"; post_eval
next_check - "a report over GitHub's limit: posted, cut, and it says so" \
  'answered approved none && grep -q "^The report is cut" <<<"$(comment)" && [ "$(comment | wc -m)" -gt 20000 ]'

echo "== next-post-eval.sh: GitHub and the pull request"

fresh; echo 'pr comment *' > "$D/gh-fail"; post_eval
next_check - "gh pr comment fails: an error, non-zero" '[ "$OUT" = "EVAL=error issue=#7 pr=#70 reason=post-failed" ] && [ $RC -eq 1 ]'
fresh; echo 'pr view *' > "$D/gh-fail"; post_eval; next_check - "the pull request cannot be read: nothing is posted" 'refused gh-error'
fresh; echo 'issue view *' > "$D/gh-fail"; post_eval; next_check - "the issue cannot be read: nothing is posted" 'refused gh-error'
fresh; echo 'pr list *' > "$D/gh-fail"; post_eval; next_check - "the pull requests cannot be listed: nothing is posted" 'refused gh-error none'
fresh; run "$N/scripts/next-post-eval.sh" -- 8 "$REPORT"
next_check - "an issue without a worktree: no-pr" '[ "$OUT" = "EVAL=error issue=#8 pr=none reason=no-pr" ] && [ $RC -eq 1 ]'
fresh; pr_set '.isCrossRepository = true'; post_eval
next_check - "the pull request is from a fork with the same branch name, at our commit: nothing is posted" 'refused pr-ambiguous'
run "$N/scripts/next-post-eval.sh" -- 7 --supersede
next_check - "nor is a verdict withdrawn" 'refused pr-ambiguous'
fresh; pr_set 'del(.isCrossRepository)'; post_eval
next_check - "GitHub does not say whether it is: nothing is posted" 'refused pr-ambiguous'
run "$N/scripts/next-post-eval.sh" -- 7; next_check - "no report argument: exit 2 and no line" '[ -z "$OUT" ] && [ $RC -eq 2 ]'
fresh; RUN_CWD="$WTREE" run "$N/scripts/next-post-eval.sh" -- 7 "$REPORT"
next_check - "called from the worktree: the same" 'answered approved none'

echo "== next-post-eval.sh --supersede"

supersede() { run "$N/scripts/next-post-eval.sh" -- 7 --supersede; }
fresh; pr_set '.comments = [{authorAssociation: "OWNER", body: "## Plan Evaluation\n\n**Verdict:** Approved"}]'; supersede
next_check - "no evaluation yet: none, nothing is posted, and it says so" \
  '[ "$OUT" = "EVAL=none issue=#7 pr=#70 reason=none" ] && [ $RC -eq 0 ] && [ -n "$ERR" ] && [ "$(comments)" -eq 1 ]'
fresh; post_eval; before="$(core)"; supersede
next_check WP6-6a "the last evaluation comment is Superseded, not Approved" \
  '[ "$OUT" = "EVAL=superseded issue=#7 pr=#70 reason=none" ] && [ $RC -eq 0 ] && grep -qxF "**Verdict:** Superseded" <<<"$(comment)" && ! grep -q Approved <<<"$(comment)"'
next_check WP6-6b "the core, green before, returns a blocking token" '[ "$before" = green ] && [ "$(core)" = no-verdict ]'
supersede
next_check - "a second time: nothing more is posted" '[ "$OUT" = "EVAL=superseded issue=#7 pr=#70 reason=none" ] && [ "$(comments)" -eq 2 ]'
post_eval
next_check - "the withdrawn report does not approve again" \
  '[ "$OUT" = "EVAL=error issue=#7 pr=#70 reason=report-superseded" ] && [ $RC -eq 1 ] && [ "$(comments)" -eq 2 ] && [ "$(core)" = no-verdict ]'
commit_files src/a.txt; pushed
jq -n --arg h "$(wt rev-parse HEAD)" '{eval_dispatch_head: $h}' > "$STATE/issue-7.json"; post_eval
next_check - "a new dispatch with the same words does" '[ "$OUT" = "EVAL=approved issue=#7 pr=#70 reason=none" ] && [ "$(comments)" -eq 3 ] && [ "$(core)" = green ]'
fresh; pr_set '.comments = [{authorAssociation: "OWNER", body: "## PR Evaluation\n\n**Verdict:** Superseded\n\nIt said **Verdict:** Approved "}]'
before="$(core)"; supersede
next_check - "a Superseded comment that the core reads as Approved is superseded too" '[ "$before" = green ] && [ "$(core)" = no-verdict ]'
fresh; post_eval; pr_set '.comments += [.comments[0] | .authorAssociation = "NONE"]'; post_eval
next_check - "a stranger's copy of the comment does not pass for ours" '[ "$(comments)" -eq 3 ] && [ "$(jq -r ".comments[2].authorAssociation" "$D/pr.json")" = OWNER ]'

echo "== with the shipped next-lock.sh and next-check.sh"

# shipped: the plugin copy with the real scripts, and an issue whose manifest is real.
shipped() {
  cp "$NEXT/scripts/next-lock.sh" "$N/scripts/"
  [ ! -f "$NEXT/scripts/next-check.sh" ] || cp "$NEXT/scripts/next-check.sh" "$N/scripts/"
  printf 'PIPELINE_REPO="acme/app"\nPIPELINE_BASE_BRANCH="staging"\nPIPELINE_TEST_CMD="grep -q ."\n' > "$P/pipeline.config"
  fresh
  jq -n --arg body "$BODY" --argjson cases "$CASES" --arg sha "$(wt rev-parse origin/staging)" \
    --arg blob "$(wt rev-parse HEAD:tests/a.sh)" '
    {v: 1, issue: 7, base_sha: $sha, acceptance_sha: $sha, cases: $cases,
     files: [{path: "tests/a.sh", blob: $blob, mode: "100644", kind: "acceptance"}]}
    | {body: $body, labels: [], comments: [{authorAssociation: "OWNER", author: {login: "x"},
       body: ("## Acceptance tests\n\n```json\n" + tojson + "\n```")}]}' > "$D/issue.json"
}
NAME="the fix check runs the shipped next-lock.sh"
if [ -f "$NEXT/scripts/next-lock.sh" ]; then
  shipped; commit_files src/a.txt; fixcheck; first="$OUT"; commit_files tests/a.sh; fixcheck
  next_check - "$NAME" '[ "$first" = EVALFIX=ok ] && says locked'
else
  echo "  WAIT: $NAME (needs next-lock.sh, WP4)"
fi
NAME="next-post-eval runs the shipped next-check.sh"
if [ -f "$NEXT/scripts/next-lock.sh" ] && [ -f "$NEXT/scripts/next-check.sh" ]; then
  shipped; commit_files src/a.txt; pushed; post_eval; first="$OUT$(jq -r .check "$STATE/check-7.json")"
  printf 'PIPELINE_NEXT_CHECK_CMD="false"\n' >> "$P/pipeline.config"
  commit_files src/b.txt; pushed; : > "$D/gh.log"; post_eval
  next_check - "$NAME" '[ "$first" = "EVAL=approved issue=#7 pr=#70 reason=nonegreen" ] && refused check-red'
else
  echo "  WAIT: $NAME (needs next-check.sh, WP5)"
fi
