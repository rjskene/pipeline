# cases-consolidate.sh — the consolidate skill, on the three issues of
# next-wp3/sources/ and one from a stranger. Sourced by tests/test-next-authoring.sh,
# which provides the helpers.
echo "== consolidate"
CONS="$NEXT/skills/consolidate/SKILL.md"
LIST_FENCE="$(fence consolidate 'gh issue list')"
GROUP_FENCE="$(fence consolidate plan-issue-trust-gate.sh)"
CLOSE_FENCE="$(fence consolidate 'gh issue close')"

skill_case consolidate
next_gh_rule "$D" 'issue list *--label needs-consolidation*' 0 '[{"number":21},{"number":22},{"number":23},{"number":24}]'
for n in 21 22 23 24; do
  if [ "$n" = 24 ]; then who=NONE; text="STRANGER BODY"; else who=OWNER; text="$(cat "$FIX/sources/$n.md")"; fi
  next_gh_rule "$D" "api repos/acme/demo/issues/$n*" 0 "{\"author_association\":\"$who\"}"
  next_gh_rule "$D" "issue view $n *" 0 "$(jq -n --arg b "$text" --arg n "$n" '{title: "title \($n)", state: "OPEN", labels: [{name: "needs-consolidation"}], body: $b,
    comments: [{body: "note on \($n)", authorAssociation: "MEMBER", author: {login: "m"}}, {body: "STRANGER COMMENT", authorAssociation: "NONE", author: {login: "s"}}]}')"
done
next_gh_rule "$D" 'issue comment 24 *' 0; next_gh_rule "$D" 'issue edit 24 *' 0
next_gh_rule "$D" 'issue create *' 0 $'https://github.com/acme/demo/issues/30\n'
next_gh_rule "$D" 'issue close *' 0

skill_run "$LIST_FENCE"; NUMBERS="$(xargs <<<"$OUT")"
next_check - "without arguments, every open issue with the label is a source" '[ "$RC" = 0 ] && [ "$NUMBERS" = "21 22 23 24" ]'
: > "$D/gh.log"; skill_run "$(fill "$GROUP_FENCE" '<numbers>' "$NUMBERS")"; READ="$OUT"
next_check WP3-5a "the opener gate runs on every source, before its text is read" \
  '[ "$(grep -cE "^OPENER=(trusted|refused)" <<<"$READ")" = 4 ] && (for n in 21 22 23; do
      [ "$(grep -nE "^api .*issues/$n " "$D/gh.log" | head -1 | cut -d: -f1)" -lt "$(grep -n "^issue view $n " "$D/gh.log" | head -1 | cut -d: -f1)" ] || exit 1; done)'
next_check WP3-5b "a stranger's issue and a stranger's comments are never shown, trusted comments are" \
  '! grep -q STRANGER <<<"$READ" && grep -q "^note on 21" <<<"$READ" && grep -q "^note on 23" <<<"$READ" && [ "$(grep "^issue view 24 " "$D/gh.log")" = "issue view 24 --repo acme/demo --json comments,labels" ]'

# Step 4, as the session does it: every case that was read, numbered again from A1.
CASES="$(awk '/^=====/{on=0} /^## /{on=($0=="## Acceptance"); next}
  on && /^### A/ { n++; sub(/A[0-9]+/, "A" n) } on' <<<"$READ")"
MERGED="$(fill "$(cat "$FIX/sources/21.md")" "$(awk '/^## /{on=($0=="## Acceptance"); next} on' "$FIX/sources/21.md")" "$CASES")"
# close_group <body> <sources>
close_group() { : > "$D/gh.log"; skill_run "$(fill "$CLOSE_FENCE" '<title>' 'fix(session): end sessions' '<labels>' ready,priority/P1 '<sources>' "$2" '<body>' "$1")"; }
close_group "$MERGED" "21 22 23"
grep '^issue create' "$D/gh.log" > "$D/create"
next_check WP3-5c "one new issue holds the cases of all three sources, numbered from A1" \
  '[ "$RC" = 0 ] && [ "$(wc -l < "$D/create")" = 1 ] && grep -q -- "--label ready,priority/P1 " "$D/create" && sent_body "$(cat "$D/create")" > "$D/sent" \
    && [ "$(grep -oE "^### A[0-9]+( \(review\))?" "$D/sent" | cut -c5- | xargs)" = "A1 A2 (review) A3 A4" ] \
    && [ "$(cat "$FIX"/sources/2?.md | grep -E "^- \*\*(Given|When|Expected)" | grep -cvxFf "$D/sent")" = 0 ]'
next_check WP3-5d "each source is closed with a link to it, and no other issue is" \
  '[ "$(grep "^issue close" "$D/gh.log" | sort)" = "$(for n in 21 22 23; do echo "issue close $n --repo acme/demo --reason not planned --comment Consolidated into https://github.com/acme/demo/issues/30"; done)" ] && [ "$(writes | wc -l)" = 4 ] && [ "$(tail -1 <<<"$OUT")" = "NEW=https://github.com/acme/demo/issues/30" ]'

close_group "$(sed 's/^### A3/### A1/' <<<"$MERGED")" "21 22 23"
next_check - "cases that are not renumbered create and close nothing" \
  'grep -qx "BODY=invalid reason=case-number" <<<"$OUT" && [ "$(tail -1 <<<"$OUT")" = "NEW=none" ] && [ -z "$(writes)" ]'
close_group "$(cat "$FIX/body-bug-declined.md")" "21 22 23"
next_check - "a group without a case creates and closes nothing" \
  'grep -qx "BODY=invalid reason=no-case" <<<"$OUT" && [ -z "$(writes)" ]'
next_gh_rule "$D" 'issue close 22 *' 1 $'HTTP 502\n'
close_group "$MERGED" "21 22 23"
next_check - "a source that cannot be closed is named, and the others are closed" \
  'grep -qx "NOT CLOSED: #22" <<<"$OUT" && [ "$(grep -c "^issue close" "$D/gh.log")" = 3 ]'
next_gh_rule "$D" 'issue create *' 1 $'HTTP 502\n'
close_group "$MERGED" "21 22 23"
next_check - "when the new issue cannot be created, no source is closed" \
  '[ "$(tail -1 <<<"$OUT")" = "NEW=none" ] && [ "$(writes | wc -l)" = 1 ]'
next_check - "the skill's text leaves the grouping and the cases to the owner" \
  'grep -q "The owner decides" "$CONS" && grep -q "Show the owner every case word for word. Only if they accept them," "$CONS"'

# hooks_pass and $QUOTED are in cases-create-issues.sh.
next_check - "the plugin's hooks let every command of the repro and consolidate skills through" \
  '(for c in "$READ_FENCE" "$ROLE_FENCE" "$READY_FENCE" "$LIST_FENCE" "$GROUP_FENCE" "$CLOSE_FENCE"; do
      [ -n "$c" ] && hooks_pass "$(fill "$c" "<N>" 12 "<numbers>" "21 22" "<sources>" "21 22" "<body>" "$QUOTED")" || exit 1; done)'
