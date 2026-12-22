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
check "CLAUDE.md points to the document" 'grep -F "docs/dev-structure.md" "$REPO_ROOT/CLAUDE.md" >/dev/null'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
