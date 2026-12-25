#!/bin/bash
# docs/dev-structure.md and dev/roles.json are one table, every rule has one row,
# and what the document and the review prompt name exists.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DOC="$REPO_ROOT/docs/dev-structure.md"
ROLES="$REPO_ROOT/dev/roles.json"
BRIEF="$REPO_ROOT/dev/briefs/review.md"

PASS=0; FAIL=0
check() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1"; FAIL=$((FAIL+1)); fi; }

section() { awk -v h="## $1" '$0 == h {on=1; next} /^## /{on=0} on' "$2"; }
doc_table() { # FILE -> "role model effort", sorted
  section "Model and effort" "$1" | awk -F'|' '/^\| `/ {gsub(/[` ]/, "", $2); gsub(/^ +| +$|`/, "", $3); gsub(/^ +| +$|`/, "", $4); print $2, $3, $4}' | sort
}
flat() { tr -s '\n ' '  ' <<<"$1"; } # prose wraps: line breaks folded to spaces
cell() { # SECTION FIRST-CELL-PREFIX COLUMN -> that cell, trimmed
  section "$1" "$DOC" | awk -F'|' -v k="| $2" -v n="$3" 'index($0, k) == 1 {c=$(n+1); gsub(/^ +| +$/, "", c); print c}'
}
has() { # NAME TEXT PART: TEXT, folded, contains PART
  local text part="$3"; text="$(flat "$2")"
  check "$1" '[[ "$text" == *"$part"* ]]'
}
lacks() { # NAME TEXT PART
  local text part="$3"; text="$(flat "$2")"
  check "$1" '[[ "$text" != *"$part"* ]]'
}
json_table() { # FILE
  jq -r '.roles | to_entries[] | "\(.key) \(if .value.same_as then "its session'"'"'s its session'"'"'s" else "\(.value.model) \(.value.effort)" end)"' "$1" | sort
}

check "the document is titled Agent topology" '[ "$(head -1 "$DOC")" = "# Agent topology" ]'
check "roles.json is not empty" '[ "$(json_table "$ROLES" | wc -l)" -ge 9 ]'
check "the document's model table equals dev/roles.json" 'diff <(doc_table "$DOC") <(json_table "$ROLES")'
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
jq '.roles.build.effort = "low"' "$ROLES" > "$T/roles.json"
check "a changed effort is noticed" '! diff <(doc_table "$DOC") <(json_table "$T/roles.json") >/dev/null'
jq 'del(.roles.lab)' "$ROLES" > "$T/roles.json"
check "a removed role is noticed" '! diff <(doc_table "$DOC") <(json_table "$T/roles.json") >/dev/null'

for role in $(jq -r '.roles | to_entries[] | select(.value.kind == "session") | .key' "$ROLES"); do
  check "role $role has one row under Roles" '[ "$(section Roles "$DOC" | grep -c "^| \`$role\` |")" = 1 ]'
done
for n in 1 2 3 4 5 6 7 8 9 10 11 12; do
  check "rule R$n has one row" '[ "$(grep -c "^| R$n |" "$DOC")" = 1 ]'
done

ROLES_TEXT="$(section Roles "$DOC")"
MESSAGES="$(section Messages "$DOC")"
LIMITS="$(section "Isolation and limits" "$DOC")"
PROOF="$(section Proof "$DOC")"
WHOLE="$(cat "$DOC")"

check "the build row's count is '1, standing'" '[ "$(cell Roles "\`build\` |" 2)" = "1, standing" ]'
has "one standing session per role except trunk" "$ROLES_TEXT" 'one standing session, except `trunk`, which is one fresh session per campaign'
has "plan, author and lab are started when first needed, then kept" "$ROLES_TEXT" '`plan`, `author` and `lab` are started when first needed, then kept'
has "a package takes one folder, one branch and one pull request" "$ROLES_TEXT" "one folder and one branch inside the session's worktree, and one pull request"
check "the package's git worktree add line is a code block" 'grep -qxF "    git fetch origin && git worktree add -b claude/<package> .claude/worktrees/<package> origin/staging" <<<"$ROLES_TEXT"'
has "a brief may arrive by message, after get_session shows the row" "$MESSAGES" 'by message, after `get_session` shows the session at its row'
has "a brief by message starts with ROLE:" "$MESSAGES" 'The message starts with `ROLE:`'
has "a session's role does not change" "$MESSAGES" "A session's role comes from its first message and does not change"
has "MODEL and EFFORT lines count only in the brief that starts a session" "$MESSAGES" '`MODEL:` and `EFFORT:` lines count only in the brief that starts a session, and hold for its whole life; in a brief by message they do nothing'
has "the owner's stuck-builder sentence is quoted" "$MESSAGES" "\"If the builder is truly stuck and it's plugging something up then we can just manually fire up new sessions\""

has "limit: 6 slices at once in total" "$LIMITS" '6 slices at once in total'
has "limit: 4 slices while a campaign holds the lease" "$LIMITS" 'in total, 4 while a campaign holds the lease'
has "limit: an agent that only reads is not a slice" "$LIMITS" 'an agent that only reads, or writes only in a temp folder, is not one'
has "limit: the step back to 3 and 2" "$LIMITS" 'the build session goes back to 3 and 2 and says so in its report'
has "limit: one full test run at a time, by the build session" "$LIMITS" 'One full test run at a time, run by the build session'
has "limit: 1 trunk and 1 lab measurement, never a campaign and a measurement together" "$LIMITS" '1 `trunk` and 1 `lab` measurement, and no campaign and measurement at the same time'
for old in '3 slices at once' 'working subsessions' 'slices per build session' '2 `build` sessions beside' 'fourth build session'; do
  lacks "the old limit is gone: $old" "$WHOLE" "$old"
done
has "dev-status.sh lists packages and slices" "$LIMITS" 'one `SESSION:` line per worktree branch, so it lists packages and slices too'

check "the deep row's why" '[ "$(cell "Model and effort" "\`deep\` |" 4)" = "used only where a brief names it" ]'
has "DEV-AGENT: deep is listed" "$(section "Model and effort" "$DOC")" '`DEV-AGENT: deep`'
R="Rules and what enforces them"
has "R7 is enforced on start_session and on a brief by message" "$(cell "$R" "R7 |" 3)" 'G6 on `start_session` and on a brief the lead sends by message'
has "R7 does not catch a brief without ROLE:" "$(cell "$R" "R7 |" 4)" 'a brief sent without a leading `ROLE:` line'
has "R10 does not catch the rest of the turn" "$(cell "$R" "R10 |" 4)" 'the rest of the turn in which the effort setting changed'

for row in D1 D6; do
  has "$row is accepted by the owner" "$(cell Proof "$row " 2)" 'accepted by the owner on 2026-12-21'
done
has "D11 is confirmed by the owner" "$(cell Proof "D11 " 2)" 'confirmed by the owner on 2026-12-21'
has "the structure is in force" "$PROOF" 'The structure is in force.'
lacks "nothing is left for the owner to confirm" "$WHOLE" 'for the owner to confirm'

for f in $(grep -ohE '\bdev/(scripts|hooks|briefs)/[a-z-]+\.(sh|py|md)|\btests/test-dev-[a-z-]+\.sh' "$DOC" "$BRIEF" | sort -u); do
  check "$f exists" '[ -f "$REPO_ROOT/$f" ]'
done
check "the review prompt opens with the line the guard reads" '[ "$(head -1 "$BRIEF")" = "DEV-AGENT: review pr={{PR}} head={{HEAD}}" ]'
check "the review prompt shows the lines merge-pr.sh reads" 'grep -E "^ +\*\*Verdict:\*\* Approved$" "$BRIEF" >/dev/null && grep -E "^ +\*\*Head:\*\* \{\{HEAD\}\}$" "$BRIEF" >/dev/null'
check "the only placeholders are PR, HEAD and DONE" '[ "$(grep -oE "\{\{[A-Z]+\}\}" "$BRIEF" | sort -u | tr -d "\n")" = "{{DONE}}{{HEAD}}{{PR}}" ]'

PROMPT="$(cat "$BRIEF")"
KINDS="$(awk '/^\*\*It blocks\*\*/ {on=1} /^For each blocking finding/ {on=0} on' "$BRIEF")"
check "the review prompt lists six kinds that block" '[ "$(grep -cE "^[0-9]+\. " <<<"$KINDS")" = 6 ]'
for kind in 'a wrong result on a real input' 'a test that passes without checking anything' \
  'anything in a gate file (`.github/`, `.claude/settings.json`, `dev/hooks/`, `dev/scripts/merge-pr.sh`, `dev/briefs/review.md`, `tests/*.allow`, `tests/test-dev-*`), or in the text of a brief about one' \
  'a `DONE` item that is a behaviour and does not hold, or that you could not check' \
  'an instruction that someone will carry out and cannot, or that leads to a wrong action' "the owner's words misquoted"; do
  text="$(flat "$KINDS" | sed 's/  */ /g')"
  check "it blocks: $kind" '[[ "$text" == *"$kind"* ]]'
done
prompt() { # NAME PART: the prompt, folded to single spaces, contains PART
  local text part="$2"; text="$(flat "$PROMPT" | sed 's/  */ /g')"
  check "$1" '[[ "$text" == *"$part"* ]]'
}
prompt "a blocking finding names its consequence" 'For each blocking finding, say what goes wrong before a follow-up could fix it. If you cannot name that, it does not block'
prompt "everything else is a follow-up" '**Everything else is a follow-up.** It is recorded and the pull request merges.'
prompt "Flagged only for a finding that blocks" 'or `**Verdict:** Flagged` when at least one finding blocks, and only then'
prompt "a second review reads what changed since" 'In place of the whole diff, read the lines of the pull request'"'"'s files that changed since its commit'
prompt "and which follow-ups still hold" 'check which of the earlier follow-ups still hold'
prompt "the whole pull request when no earlier review counts" 'None counts, the command fails, or the commit cannot be fetched: review the whole pull request.'
check "the heading merge-pr.sh reads" 'grep -xF "    ### Follow-ups" "$BRIEF" >/dev/null && grep -F "###[ \\t]+Follow-ups" "$REPO_ROOT/dev/scripts/merge-pr.sh" >/dev/null'

# The prompt's own command, on made-up logs. It is run from a folder inside a linked
# worktree that has a stale log of its own, where a reviewer may start.
CMD="$(sed -n 's/^ *`\(jq -rs .*agent-audit.*\)`$/\1/p' "$BRIEF" | sed 's/{{PR}}/7/g')"
M="$T/main"; LOG="$M/.claude/scratch/dev/agent-audit.jsonl"; git init -q -b staging "$M"
git -C "$M" -c user.name=t -c user.email=t@e.com commit -q --allow-empty -m init
mkdir -p "${LOG%/*}"; git -C "$M" worktree add -q "$M/.claude/worktrees/w" -b w
START="$M/.claude/worktrees/w/docs"; mkdir -p "$START" "$M/.claude/worktrees/w/.claude/scratch/dev"
rec() { jq -cn --arg h "$1" --argjson ok "$2" --argjson pr "${3:-7}" --arg k "${4:-review}" '{kind:$k, pr:$pr, head:$h, ok:$ok}'; }
rec stale true > "$M/.claude/worktrees/w/.claude/scratch/dev/agent-audit.jsonl"
counts() { # NAME WANT, the log on stdin; not at the end of a pipe, where its result is lost
  cat > "$LOG"; GOT="$(cd "$START" && bash -c "$CMD" 2>/dev/null)"
  check "$1" "[ -n \"\$CMD\" ] && [ \"\$GOT\" = '$2' ]"
}
counts "a good review counts, read from a folder in a worktree with a stale log" a < <(rec a true)
counts "a later bad record for the head takes it back" "" < <(rec a true; rec a false)
counts "the last record of each head decides" a < <(rec a false; rec a true; rec b false)
counts "not another pull request, another agent or a bad review" "" < <(rec a true 8; rec b true 7 slice; rec c false)
counts "nothing for a log it cannot read" "" < <(rec a true; echo 'not json')
rm "$LOG"; GOT="$(cd "$START" && bash -c "$CMD" 2>/dev/null)"; RC=$?
check "nor without a log, and it says so" '[ -n "$CMD" ] && [ -z "$GOT" ] && [ "$RC" -ne 0 ]'
rec a true > "$LOG"; GOT="$(cd "$M" && bash -c "$CMD" 2>/dev/null)"
check "the same from the root of the main checkout" '[ "$GOT" = a ]'

MERGED="$(section "Done and merged" "$DOC")"
has "a second Flagged stops the work until the owner speaks" "$MERGED" 'After a second `Flagged` on the same pull request, fixing and reviewing stop until the owner gives the word'
has "the author answers the blocking findings" "$MERGED" 'the author fixes each blocking finding, or rebuts it'
has "what blocks is in the prompt" "$MERGED" 'one of the six kinds that the prompt lists'
has "the scope of a second review" "$MERGED" 'at the lines changed since the first, and at which follow-ups still hold, not at the whole pull request again'
has "a review without a good audit record is no first one" "$MERGED" 'A review without a good audit record does not count as a first one'
has "the follow-up issue and its label" "$MERGED" 'one issue, `Follow-ups of #<PR>: <title>`, with the label `excluded`'
for part in 'followups=N' 'issue=<URL>' 'issue=failed' 'FOLLOWUP:'; do has "the document explains $part" "$MERGED" "\`$part\`"; done
has "the document explains followups=unread" "$MERGED" '`followups=unread` means that a heading of the review names follow-ups in another form than `### Follow-ups`'
has "and that the issue links the review" "$MERGED" 'the pull request merges all the same, and the issue holds a link to that review in place of the points'
has "no push for a follow-up" "$MERGED" 'The author does not push for a follow-up'
has "the plan session names the issue" "$MERGED" 'names the issue in the next brief whose `OWNS` holds the files'
has "who closes the issue" "$MERGED" 'closes the issue once its pull request has merged, or says there which points are left'
has "a review with no heading on follow-ups prints neither" "$MERGED" 'A review with no heading that names follow-ups prints neither.'
has "which follow-ups get built" "$MERGED" '**Which follow-ups get built.** A point gets a package only when it shows a wrong result for an input that a user, a run or a session really gives, or when it concerns a merge gate.'
has "a small point rides along" "$MERGED" 'A point that costs a line or two in a file that a package opens anyway rides with that package.'
has "the plan session closes the rest" "$MERGED" 'The `plan` session closes every other point with one line of reason, and closes the issue when none of its points is left to build. A round of packages ends when no point meets the rule.'
has "a review still writes every finding" "$MERGED" 'A review goes on writing every true finding: the rule sorts what is built, not what is written.'
GATES="$(awk '/^\*\*Gate files\*\*/ {on=1} /^$/ {on=0} on' <<<"$MERGED")"
for g in .github/ .claude/settings.json dev/hooks/ dev/scripts/merge-pr.sh dev/briefs/review.md 'tests/*.allow' 'tests/test-dev-*'; do
  has "the document lists the gate file $g" "$GATES" "\`$g\`"
  has "the review prompt lists the gate file $g" "$(sed -n '/^3\. /,/^4\. /p' <<<"$KINDS")" "\`$g\`"
done
has "R6 does not catch a finding sorted wrongly" "$(cell "$R" "R6 |" 4)" 'a finding that blocks, filed by the review as a follow-up or left in an `Approved` review'
has "nor a review comment that no review wrote" "$(cell "$R" "R6 |" 4)" 'a `## Review` comment that no review wrote, for a head on which a review ran at the right row and ended without posting'
has "R8 names the follow-up issue as the exception" "$(cell "$R" "R8 |" 2)" "the exception is the follow-up issue, which holds the review's words or a link to that review"
has "and so does the lead row" "$(cell Roles "\`lead\` |" 5)" "author issues, apart from the follow-up issue \`merge-pr.sh\` opens, which holds the review's words or a link to that review"
check "CLAUDE.md points to the document" 'grep -F "docs/dev-structure.md" "$REPO_ROOT/CLAUDE.md" >/dev/null'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
