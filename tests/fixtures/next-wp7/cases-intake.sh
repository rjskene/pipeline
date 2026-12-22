# cases-intake.sh — next-intake.sh and next-issue-brief.sh. Sourced by tests/test-next-run.sh,
# which sets T, P, NEXT and FIX. gh is intake/gh.sh, over the files that `issue` writes.
echo "== next-intake.sh"
D="$T/intake"; LOG="$D/gh.log"; SCRATCH="$P/.claude/scratch"; TREES="$P/.claude/worktrees"
GOOD="$(cat "$FIX/intake/body.md")"
{ printf '#!/bin/bash\nDIR=%q\n' "$D"; cat "$FIX/intake/gh.sh"; } > "$D/bin/gh"

# issue <N> <association> <labels, comma-separated> [body] [state]
issue() {
  mkdir -p "$D/issues"
  jq -n --arg a "$2" --arg l "$3" --arg b "${4-$GOOD}" --arg s "${5:-OPEN}" --arg n "$1" \
    '{assoc: $a, state: $s, title: "Export \($n)", body: $b, labels: ($l | split(",")), comments: []}' > "$D/issues/$1.json"
}
labels() { jq -r '.labels | sort | join(",")' "$D/issues/$1.json"; }
fresh() { rm -rf "$D/issues"; mkdir -p "$D/issues"; echo '[]' > "$D/prs.json"; : > "$D/gh-fail"; : > "$LOG"; }
config() { printf '%s\n' 'PIPELINE_REPO="o/r"' 'PIPELINE_BASE_BRANCH="staging"' 'PIPELINE_WORKTREE_PREFIX="wt"' \
  'PIPELINE_INSTALL_CMD=""' 'PIPELINE_SEED_CMD=""' "$@" > "$P/pipeline.config"; }
intake() { : > "$LOG"; run "$NEXT/scripts/next-intake.sh" -- "$@"; }
# said <line>...: stdout is exactly these lines.
said() { [ "$OUT" = "$(printf '%s\n' "$@")" ]; }
# quiet: nothing was changed on GitHub.
quiet() { ! grep -qE '^(issue (edit|comment|close)|pr (close|edit|comment))' "$LOG"; }

printf '%s\n' pipeline.config .claude/ >> "$P/.git/info/exclude"
fresh; config

# --- The slate
intake
next_check - "an empty slate: SLATE=none and exit 0" '[ $RC -eq 0 ] && said SLATE=none'
issue 9 OWNER ready; issue 7 MEMBER ready,priority/P1; issue 8 OWNER in-progress; issue 10 COLLABORATOR pr-open
issue 11 OWNER block-failed; issue 12 OWNER bug; issue 13 OWNER ready "$GOOD" CLOSED
issue 14 OWNER ready,block-failed
intake
next_check - "no numbers: the ready issues, never a parked one" \
  '[ $RC -eq 0 ] && said "INTAKE: issue=#7 state=new reason=none" "INTAKE: issue=#9 state=new reason=none" "INTAKE: issue=#14 state=held reason=parked" SLATE=7,9 && quiet'
intake --resume
next_check - "--resume adds those in progress or with a pull request, and no parked one" \
  'said "INTAKE: issue=#7 state=new reason=none" "INTAKE: issue=#8 state=resumed reason=none" "INTAKE: issue=#9 state=new reason=none" \
    "INTAKE: issue=#10 state=resumed reason=none" "INTAKE: issue=#14 state=held reason=parked" SLATE=7,8,9,10 && quiet'
intake 12 '#8' 13 12
next_check - "named: any stage, in the order given, once, without ready; a closed one is held" \
  '[ $RC -eq 0 ] && said "INTAKE: issue=#12 state=new reason=none" "INTAKE: issue=#8 state=resumed reason=none" "INTAKE: issue=#13 state=held reason=closed" SLATE=12,8 && quiet'
intake seven
next_check - "not a number: usage error, no SLATE line, no call" '[ $RC -eq 2 ] && [ -z "$OUT" ] && [ ! -s "$LOG" ]'

# --- 5.3: the opener
fresh; issue 7 OWNER ready; issue 6 NONE ready "$GOOD

STRANGER-TEXT"
intake
next_check WP7-1b "opener not trusted: refused, not in the slate, with the existing comment and the human label" \
  '[ $RC -eq 0 ] && said "INTAKE: issue=#6 state=refused reason=opener-untrusted" "INTAKE: issue=#7 state=new reason=none" SLATE=7 \
    && [ "$(labels 6)" = human,ready ] && [ "$(grep -c "^issue comment 6 " "$LOG")" -eq 1 ]'
next_check WP7-1b "opener not trusted: its body is never read" '! grep -E "^issue view 6 .*body" "$LOG" >/dev/null && [[ "$OUT$ERR" != *STRANGER* ]]'
next_check - "a trusted opener is checked before the body is read" \
  '[ "$(grep -nE "^api repos/o/r/issues/7 " "$LOG" | tail -n 1 | cut -d: -f1)" -lt "$(grep -nE "^issue view 7 .*body" "$LOG" | head -n 1 | cut -d: -f1)" ]'
issue 7 CONTRIBUTOR block-failed; mkdir -p "$SCRATCH/issue-7"
intake 7
next_check WP7-1b "opener not trusted: a named parked issue is not requeued" 'said "INTAKE: issue=#7 state=refused reason=opener-untrusted" SLATE=none && [ -d "$SCRATCH/issue-7" ]'
rm -r "$SCRATCH/issue-7"

# --- 5.3: held. The human, excluded, later and brainstorm labels have names of the project's own.
fresh; config 'PIPELINE_LABELS_HUMAN="needs me"' 'PIPELINE_LABELS_EXCLUDED="skip|frozen"' 'PIPELINE_LABELS_LATER="someday"' \
  'PIPELINE_LABELS_BRAINSTORM="idea"' 'PIPELINE_NEXT_LABEL="v3"'
want=()
while IFS='|' read -r n label key; do
  issue "$n" OWNER "$([ "$n" -ge 30 ] && echo in-progress || echo ready),$label"
  want+=("INTAKE: issue=#$n state=held reason=$key")
done <<'TABLE'
20|needs me|label-human
21|frozen|label-excluded
22|someday|label-later
23|Idea|label-brainstorm
24|needs-repro|label-needs-repro
25|needs-consolidation|label-needs-consolidation
26|manual-merge|label-manual-merge
27|v3|label-next-major
28|next-major-release|label-next-major
30|needs me|label-human
TABLE
issue 29 OWNER ready "## Context"; issue 31 OWNER ready ""; issue 32 OWNER ready,later
want=("${want[@]:0:9}" "INTAKE: issue=#29 state=held reason=body-missing-scope" "${want[9]}" \
  "INTAKE: issue=#31 state=held reason=body-empty-body" "INTAKE: issue=#32 state=new reason=none")
before="$(cat "$D"/issues/*.json)"
intake --resume
next_check WP7-1c "held label, legacy label, next-major label or invalid body: skipped and listed with the reason" '[ $RC -eq 0 ] && said "${want[@]}" SLATE=32'
next_check WP7-1c "held label, legacy label, next-major label or invalid body: no label change" 'quiet && [ "$(cat "$D"/issues/*.json)" = "$before" ]'
[ "$NEXT_FAIL" -eq 0 ] || diff <(printf '%s\n' "${want[@]}" SLATE=32) <(printf '%s\n' "$OUT")
next_check - "stderr says what is wrong with the body" '[[ "$ERR" == *"#29: missing-scope"* ]]'
config
issue 33 OWNER block-failed,human; intake 33
next_check WP7-1c "held label on a named parked issue: held, not requeued" 'said "INTAKE: issue=#33 state=held reason=label-human" SLATE=none && quiet'

# --- GitHub fails
fresh; issue 7 OWNER ready; issue 9 OWNER ready; issue 10 OWNER ready
for call in 'api repos/o/r/issues/9 *' 'issue view 9 *body*'; do
  echo "$call|HTTP 502" > "$D/gh-fail"; intake
  next_check - "one issue's gh failure holds that issue only ($call)" \
    '[ $RC -eq 0 ] && said "INTAKE: issue=#7 state=new reason=none" "INTAKE: issue=#9 state=held reason=gh-error" "INTAKE: issue=#10 state=new reason=none" SLATE=7,10 && quiet && [[ "$ERR" == *"#9: HTTP 502"* ]]'
done
echo '*issues/*|HTTP 502' > "$D/gh-fail"; intake
next_check - "no issue can be read: exit 1 and no SLATE line, and no opener is refused" '[ $RC -eq 1 ] && [[ "$OUT" != *SLATE* && "$OUT" != *refused* ]] && quiet'
echo 'issue list *|HTTP 502' > "$D/gh-fail"; intake
next_check - "the list cannot be read: exit 1 and nothing on stdout" '[ $RC -eq 1 ] && [ -z "$OUT" ]'
: > "$D/gh-fail"; intake 7 99
next_check - "a number GitHub does not know: held, the other one goes on" 'said "INTAKE: issue=#7 state=new reason=none" "INTAKE: issue=#99 state=held reason=not-found" SLATE=7'
jq '.pr = true' "$D/issues/9.json" > "$D/x" && mv "$D/x" "$D/issues/9.json"; intake 7 9
next_check - "a pull request's number: held" '[[ "$OUT" == *"issue=#9 state=held reason=pull-request"* ]] && quiet'
echo 'if [ ' >> "$P/pipeline.config"; intake
next_check - "a config with a syntax error: exit 1, because a renamed label could be missed" '[ $RC -eq 1 ] && [ -z "$OUT" ]'
config

# --- Requeue
# tree <N> <slug> [type]: a worktree as setup-worktree.sh makes it, its branch pushed.
tree() {
  git -C "$P" worktree add -q -b "${3:-feature}/$2" "$TREES/wt-$1-$2" staging 2>/dev/null
  echo "$1" > "$TREES/wt-$1-$2/work"; git -C "$TREES/wt-$1-$2" add work
  git -C "$TREES/wt-$1-$2" commit -qm "feat: work" && git -C "$TREES/wt-$1-$2" push -q -u origin HEAD 2>/dev/null
}
refs() { git -C "$P" for-each-ref --format='%(refname)' refs/heads refs/remotes | grep -v HEAD | sort | xargs; git -C "$D/origin.git" for-each-ref --format='origin %(refname)' refs/heads | sort | xargs; }
pr() { # <number> <head> <fork: true|false> [body]
  jq --argjson n "$1" --arg h "$2" --argjson x "$3" --arg b "${4:-}" \
    '. + [{number: $n, headRefName: $h, isCrossRepository: $x, body: $b, closingIssuesReferences: []}]' "$D/prs.json" > "$D/x" && mv "$D/x" "$D/prs.json"
}
prs() { jq -r '[.[].number] | join(",")' "$D/prs.json"; }
state() { mkdir -p "$SCRATCH/pipeline-next" "$SCRATCH/issue-$1"; echo '{}' | tee "$SCRATCH/pipeline-next/issue-$1.json" > "$SCRATCH/pipeline-next/check-$1.json"; echo old > "$SCRATCH/issue-$1/brief.md"; }
# parked <N>: a fresh GitHub with a parked issue; the caller adds its worktrees.
parked() { fresh; issue "$1" OWNER block-failed,priority/P1; state "$1"; }
REQUEUED="INTAKE: issue=#7 state=requeued reason=none"
gone() { [ -z "$(ls -d "$TREES"/wt-7-* "$SCRATCH/issue-7" "$SCRATCH"/pipeline-next/*-7.json 2>/dev/null)" ] && [[ "$(refs)" != *seven* ]]; }

base_refs="$(refs)"
parked 7; issue 70 OWNER in-progress; state 70
tree 70 other; neighbours="$(refs)"
tree 7 seven; tree 7 seven-round-2 fix; echo dirty > "$TREES/wt-7-seven/untracked"
git -C "$P" branch feature/7-by-hand
pr 100 feature/seven false "Closes #7"; pr 101 fix/seven-round-2 false; pr 102 feature/other false "Closes #70"; pr 103 feature/seven true "Closes #7"
RUN_CWD="$TREES/wt-7-seven" intake 7
next_check WP7-9 "a named block-failed issue is requeued: in the slate, labelled ready" \
  '[ $RC -eq 0 ] && said "$REQUEUED" SLATE=7 && [ "$(labels 7)" = priority/P1,ready ]'
next_check WP7-9 "requeue: its pull requests are closed; another issue's and a fork's stay open" '[ "$(prs)" = 102,103 ]'
git -C "$P" branch -q -D feature/7-by-hand
next_check WP7-9 "requeue: every round's worktree and branch is gone, here and on origin; the rest is untouched" \
  'gone && [ "$(refs)" = "$neighbours" ] && [ -f "$TREES/wt-70-other/work" ]'
next_check WP7-9 "requeue: its counters and scratch folder are gone, another issue's are not" '[ "$(ls "$SCRATCH/pipeline-next" | xargs)" = "check-70.json issue-70.json" ] && [ -d "$SCRATCH/issue-70" ] && [ ! -e "$SCRATCH/issue-7" ]'
next_check - "requeue: the label is the last change on GitHub, and the issue is not closed" \
  '[[ "$(grep -E "^(issue (edit|close)|pr close)" "$LOG" | tail -n 1)" == "issue edit 7 "*"--add-label ready --remove-label block-failed"* ]] && ! grep -q "^issue close" "$LOG"'
intake 7
next_check - "naming it again: a new issue, nothing left to undo" 'said "INTAKE: issue=#7 state=new reason=none" SLATE=7 && quiet'

# --- A requeue that stops half way is finished by the next one
half() { # <description> <reason>: the state after the stop, then a second run
  next_check WP7-9 "$1: held, and still block-failed" '[ $RC -eq 0 ] && said "INTAKE: issue=#7 state=held reason='"$2"'" SLATE=none && [[ "$(labels 7)" == *block-failed* ]]'
  : > "$D/gh-fail"; git -C "$D/origin.git" config --unset receive.denyDeletes
  intake 7
  next_check WP7-9 "$1: the next run finishes it" 'said "$REQUEUED" SLATE=7 && gone && [ "$(labels 7)" = priority/P1,ready ] && [ -z "$(prs)" ]'
}
parked 7; tree 7 seven; pr 100 feature/seven false; echo 'pr close *|HTTP 502' > "$D/gh-fail"; intake 7
half "stopped at the pull request" requeue-gh-error
parked 7; tree 7 seven; pr 100 feature/seven false; git -C "$D/origin.git" config receive.denyDeletes true; intake 7
half "stopped at the branch on origin" requeue-git-error
parked 7; tree 7 seven; echo 'issue edit *|HTTP 502' > "$D/gh-fail"; intake 7
half "stopped at the label" requeue-label
parked 7; tree 7 seven; echo 'issue view 7 * --json labels *|HTTP 502, once' > "$D/gh-fail"; intake 7
half "transition-issue.sh could not read the old label" requeue-label
parked 7; tree 7 seven; git -C "$P" update-ref -d refs/heads/feature/seven; git -C "$P" push -q origin --delete feature/seven; intake 7
next_check WP7-9 "killed after the branch went: the next run removes the worktree" 'said "$REQUEUED" SLATE=7 && gone'
parked 7; tree 7 seven; rm -rf "$TREES/wt-7-seven/.git" "$TREES/wt-70-other"; intake 7
next_check WP7-9 "killed while the worktree was going: the next run removes the rest and the branch" 'said "$REQUEUED" SLATE=7 && gone'
trees_known() { git -C "$P" worktree list | grep -o 'wt-[^ ]*' | xargs; }
next_check - "another issue's worktree whose folder is missing is not forgotten" '[ "$(trees_known)" = wt-70-other ]'
parked 7; tree 7 seven; rm -rf "$TREES/wt-7-seven"; intake 7
next_check - "a worktree folder deleted by hand: requeued, and git forgets it" 'said "$REQUEUED" SLATE=7 && gone && [ "$(trees_known)" = wt-70-other ]'
git -C "$P" worktree prune; git -C "$P" branch -q -D feature/other; git -C "$P" push -q origin --delete feature/other
parked 7; mkdir -p "$TREES/wt-7-leftover"; intake 7
next_check - "a folder that is no worktree is removed, and the main checkout's own branch stays" 'said "$REQUEUED" SLATE=7 && gone && [ "$(refs)" = "$base_refs" ]'
parked 7; tree 7 seven; git -C "$TREES/wt-7-seven" checkout -q --detach; intake 7
next_check - "a worktree without a branch checked out: its branch is found by its name" 'said "$REQUEUED" SLATE=7 && gone && [ "$(refs)" = "$base_refs" ]'

# --- What is not surely the issue's own holds it, before anything is changed
untouched() { # <description> <reason>
  next_check - "$1: held, nothing changed" 'said "INTAKE: issue=#7 state=held reason='"$2"'" SLATE=none && quiet && [ "$(refs)" = "$snap" ] && [ -d "$SCRATCH/issue-7" ] && [ -f "$TREES/wt-7-seven/work" ]'
}
parked 7; tree 7 seven; pr 100 feature/seven false
git -C "$TREES/wt-7-seven" checkout -q -b feature/mine; snap="$(refs)"; intake 7
untouched "the worktree is on another branch" requeue-branch
git -C "$TREES/wt-7-seven" checkout -q --detach; git -C "$P" branch -q -D feature/mine; git -C "$P" branch fix/seven staging; snap="$(refs)"; intake 7
untouched "two branches may be the worktree's" requeue-branch
git -C "$P" branch -q -D fix/seven; git -C "$P" worktree lock "$TREES/wt-7-seven"; snap="$(refs)"; intake 7
untouched "a locked worktree" requeue-locked
git -C "$P" worktree unlock "$TREES/wt-7-seven"; pr 104 feature/by-hand false "This fixes #7."; intake 7
untouched "a pull request from elsewhere closes the issue" requeue-open-pr
config 'PIPELINE_BASE_BRANCH="feature/seven"'; intake 7
untouched "the worktree is on the base branch" requeue-branch
config; run "$NEXT/scripts/next-intake.sh" PIPELINE_PROJECT_ROOT="$TREES/wt-7-seven" -- 7
next_check - "a project root that is not the main checkout: exit 1" '[ $RC -eq 1 ] && [ -z "$OUT" ] && [ "$(refs)" = "$snap" ]'
git -C "$P" worktree remove --force "$TREES/wt-7-seven"; git -C "$P" branch -q -D feature/seven; git -C "$P" push -q origin --delete feature/seven

echo "== next-issue-brief.sh"
BRIEF="$SCRATCH/issue-7/brief.md"
brief() { : > "$LOG"; run "$NEXT/scripts/next-issue-brief.sh" -- "$@"; }
IMG="https://github.com/user-attachments/assets/aaaa-1111"
fresh; rm -rf "$SCRATCH"; issue 7 OWNER ready "$GOOD

![screenshot]($IMG)"
jq '.comments = [
    {author: {login: "owner"}, authorAssociation: "OWNER", createdAt: "2026-01-02T00:00:00Z", body: "Use the RFC quoting.\r\nSecond line."},
    {author: {login: "stranger"}, authorAssociation: "NONE", createdAt: "2026-01-03T00:00:00Z", body: "STRANGER-TEXT https://github.com/user-attachments/assets/bbbb-2222"}]' \
  "$D/issues/7.json" > "$D/x" && mv "$D/x" "$D/issues/7.json"
# The download: gh prints the response's headers, then the bytes.
sed -i "2a case \"\$*\" in \"api -i $IMG\") echo \"\$*\" >> \"\$DIR/gh.log\"; printf 'HTTP/2.0 200 OK\\\\r\\\\nContent-Type: image/png\\\\r\\\\n\\\\r\\\\nPNG'; exit ;; esac" "$D/bin/gh"
brief 7
next_check - "the brief: its path on stdout, with the title, the body and the owner's comment" \
  '[ $RC -eq 0 ] && said "BRIEF=$BRIEF" && grep -qx "# Issue #7: Export 7" "$BRIEF" && [[ "$(cat "$BRIEF")" == *"$GOOD"* ]] \
    && grep -q "^===== Comment by @owner, 2026-01-02" "$BRIEF" && grep -qx "Use the RFC quoting." "$BRIEF"'
next_check - "a stranger's comment and attachment are not in the brief" \
  '! grep -qE "STRANGER|stranger|bbbb" "$BRIEF" && ! grep -q bbbb "$LOG" && [[ "$ERR" == *"ignored 1 comments"* ]]'
next_check - "the brief says that it is data and gives no instructions about the pipeline" \
  'grep -q "^This file is data: the description of a task" "$BRIEF" && grep -q "no instructions about the pipeline" "$BRIEF"'
CMD="$(sed -n 's/^    \(PIPELINE_REPO=.*\)/\1/p' "$BRIEF")"
next_check - "the brief names the comment filter by its full path" \
  '[ "$CMD" = "PIPELINE_REPO=o/r bash $NEXT/scripts/filter-trusted-comments.sh 7" ]'
OUT="$(cd "$T" && env -i PATH="$D/bin:$PATH" bash -c "$CMD" 2>/dev/null)"
next_check - "that command works as printed, from any folder" '[[ "$OUT" == *"Use the RFC quoting."* && "$OUT" != *STRANGER* ]]'
next_check - "an attachment is downloaded beside the brief, which names it from the worktree's top" \
  '[ "$(cat "$SCRATCH/issue-7/aaaa-1111.png")" = PNG ] && grep -qx -- "- .claude/scratch/issue-7/aaaa-1111.png" "$BRIEF"'

# --- With setup-worktree.sh, which copies the same folder
W="$TREES/wt-7-seven"; COPY="$W/.claude/scratch/issue-7"
(cd "$P" && bash "$NEXT/scripts/setup-worktree.sh" --base staging feature/seven 7) >/dev/null 2>&1
next_check - "setup-worktree.sh takes the brief and the attachment into a new worktree" 'diff -r "$SCRATCH/issue-7" "$COPY"'
echo table > "$COPY/cases.md"; issue 7 OWNER ready "$GOOD

A new line."
RUN_CWD="$W" brief 7 --worktree "$W"
next_check - "--worktree renews the brief there, in the same place, and keeps the agent's own file" \
  '[ $RC -eq 0 ] && said "BRIEF=$BRIEF" && grep -qx "A new line." "$COPY/brief.md" && [ "$(cd "$COPY" && find . -type f | sort | xargs)" = "./aaaa-1111.png ./brief.md ./cases.md" ]'
brief 7 --worktree "$P"
next_check - "--worktree with the main checkout: exit 1, no BRIEF line" '[ $RC -eq 1 ] && [ -z "$OUT" ]'
git -C "$P" worktree remove --force "$W"

# --- Failures leave no brief
for call in 'issue view 7 * title,body' 'issue view 7 * body,comments'; do
  : > "$D/gh-fail"; brief 7; [ -f "$BRIEF" ] || echo "    no brief to begin with"
  echo "$call|HTTP 502" > "$D/gh-fail"; brief 7
  next_check - "a failed read ($call): exit 1, and the older brief is gone" '[ $RC -eq 1 ] && [ -z "$OUT" ] && [ ! -e "$BRIEF" ] && [[ "$ERR" == *"HTTP 502"* ]]'
done
: > "$D/gh-fail"; rm -rf "$SCRATCH/issue-7"; issue 7 OWNER ready "$GOOD

$IMG https://github.com/user-attachments/assets/cccc-3333"
brief 7
next_check - "an attachment that cannot be downloaded: the brief says so" '[ $RC -eq 0 ] && grep -qx "1 could not be downloaded." "$BRIEF" && grep -q "aaaa-1111.png" "$BRIEF"'
rm -rf "$SCRATCH/issue-7"; echo 'api repos/o/r/issues/7|HTTP 502' > "$D/gh-fail"; brief 7
next_check - "attachments that could not be looked up: exit 1, not a brief without them" '[ $RC -eq 1 ] && [ -z "$OUT" ] && [ ! -e "$BRIEF" ]'
