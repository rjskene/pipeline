# cases-body.sh — next-validate-issue-body.sh and contract/issue-body.md. Sourced by
# tests/test-next-authoring.sh, which provides $T, $NEXT, $FIX and next_check.
echo "== next-validate-issue-body.sh"
VALIDATE="$NEXT/scripts/next-validate-issue-body.sh"
GOOD="$(cat "$FIX/body-good.md")"

# body_run [flag...] < body: the stdout in $OUT, stderr in $T/err, the exit code in $RC.
body_run() { OUT="$(bash "$VALIDATE" "$@" 2>"$T/err")"; RC=$?; }
# body_is <ok|token> <body> [flag...]: the verdict line, the exit code and nothing else.
body_is() {
  local want="$1" body="$2"; shift 2
  body_run "$@" <<<"$body"
  if [ "$want" = ok ]; then [ "$RC $OUT" = "0 BODY=ok" ]; else [ "$RC $OUT" = "1 BODY=invalid reason=$want" ]; fi \
    || { echo "    wanted $want, got $RC $OUT"; false; }
}
# without <sed script>: the good body, edited.
without() { sed -E "$@" <<<"$GOOD"; }

next_check WP3-1a "a complete body: BODY=ok, exit 0" 'body_is ok "$GOOD"'

bad=""
for s in Context Scope Acceptance "Affected areas" Notes; do
  slug="$(tr 'A-Z ' 'a-z-' <<<"$s")"
  body_is "missing-$slug" "$(without "/^## $s\$/d")" || bad+=" missing-$slug"
  body_is "missing-$slug" "$(without "s/^## $s\$/<!-- ## $s -->/")" || bad+=" commented-$slug"
  body_is "duplicate-$slug" "$GOOD"$'\n\n'"## $s"$'\n\nagain' || bad+=" duplicate-$slug"
done
next_check WP3-1b "a body missing any of the five sections, or holding one twice, is refused by name" '[ -z "$bad" ]'

bad=""
for s in Context Scope "Affected areas" Notes; do
  slug="$(tr 'A-Z ' 'a-z-' <<<"$s")"
  # From the heading to the next one, keep only the heading.
  body_is "empty-$slug" "$(awk -v h="## $s" '/^## /{on=($0==h); print; next} !on' <<<"$GOOD")" || bad+=" $slug"
  body_is "empty-$slug" "$(awk -v h="## $s" '/^## /{on=($0==h); print; if(on) print "- <!-- fill\nthis in -->\n---"; next} !on' <<<"$GOOD")" || bad+=" comment-$slug"
done
next_check - "a section with no text, or with only an HTML comment, is refused by name" '[ -z "$bad" ]'

NO_CASE="$(awk '/^## /{on=($0=="## Acceptance"); print; if(on) print "\nNo case yet: waiting for a reproduction.\n"; next} !on' <<<"$GOOD")"
next_check WP3-1c "a body with no case is refused" \
  'body_is no-case "$NO_CASE" && body_is no-case "$(without "/^### A1/,/^## Affected/{/^## Affected/!d}")"'
next_check WP3-1d "a case lacking given, when or expected is refused, and stderr names the case" \
  '(for f in given when expected; do body_is "case-$f" "$(without "/^### A2/,/^### A3/{/\\*\\*$f:/Id}")" && grep -q "^case-$f: A2 " "$T/err" || exit 1; done)'
next_check - "a field without a value is refused, a review case included" \
  'body_is case-when "$(without "s/^(- \\*\\*When:\\*\\*) a reader.*/\\1/")" && grep -q "^case-when: A3 " "$T/err"'
next_check WP3-1e "intake: the same body with CRLF line endings, as GitHub returns it, gets the same verdict" \
  'body_is ok "$(sed "s/\$/\r/" <<<"$GOOD")" && body_is case-given "$(without "/Given:.. any store/d" | sed "s/\$/\r/")"'
printf '%s' "$GOOD" > "$T/body.md"
next_check - "a file, a dash and no argument read the same body" \
  'body_run "$T/body.md" </dev/null; [ "$OUT" = BODY=ok ] && { body_run - < "$T/body.md"; [ "$OUT" = BODY=ok ]; } && { body_run < "$T/body.md"; [ "$OUT" = BODY=ok ]; }'
next_check - "an empty body is refused" 'body_is empty-body "" && body_is empty-body $'"'"'\r\n \r\n'"'"
next_check - "an unreadable file or an unknown flag exits 2 and prints no verdict" \
  'body_run "$T/none"; [ "$RC$OUT" = 2 ] && { body_run --nope </dev/null; [ "$RC$OUT" = 2 ]; } && { body_run "$T/body.md" "$T/body.md"; [ "$RC$OUT" = 2 ]; }'

next_check - "case numbers that repeat, skip or start late are refused" \
  'body_is case-number "$(without "s/^### A2/### A1/")" && body_is case-number "$(without "s/^### A3/### A4/")" && body_is case-number "$(without "/^### A1/,/^### A2/{/^### A2/!d}")"'
next_check - "a case heading in another form is refused, not passed over" \
  '(for h in "### Case 2: x" "### a2: x" "### A2 (Review): x" "### A2(review): x" "### 2. x" "### A2" "### A2:" "### A2 (review)"; do body_is case-heading "$(without "s/^### A2.*/$h/")" || exit 1; done)'
FENCED=$'```md\n## Notes\n### A9: not a case\n- **Given:** <a value here>\n```'
next_check - "headings and fields inside a code fence do not count" \
  'body_is ok "$GOOD"$'"'"'\n'"'"'"$FENCED" && body_is missing-notes "$(without "/^## Notes/d")"$'"'"'\n'"'"'"$FENCED" \
    && body_is case-expected "$(without "/^- ..Expected:.. exit/d" | sed "s/unknown format/**Expected:** x/")"'
next_check - "a longer fence, a tilde fence and a one-line fence close where they do on GitHub" \
  'body_is ok "$(printf "%s\n" "## Context" "~~~~" "\`\`\`" "~~~" "## Scope" "~~~~~" "\`\`\`one line\`\`\`" "$(sed 1d <<<"$GOOD")")"'
next_check - "a case inside an HTML comment does not count" \
  'body_is no-case "$(without "s/^### A1/<!--\n&/; s/^## Affected/-->\n&/")"'
next_check - "a comment marker in a code span opens no comment" \
  'body_is ok "$(without "s/^- None\\./- Keep the \`<!-- pipeline --> \` and \`<!--\` markers/; s/^The export/A \`<!--\` in a cell breaks it. &/")"'
next_check - "other spellings of a field, a heading and a bullet pass" \
  'body_is ok "$(without "s/^- \\*\\*Given:\\*\\*/* **given**:/; s/^- \\*\\*When:\\*\\*/When:/; s/^## Scope/## SCOPE ##  /; s/^## Notes/## How to check\n\nx\n\n&/")"'
next_check - "a value on the lines below its label passes" \
  'body_is ok "$(without "s/^(- \\*\\*Given:\\*\\*) any store/\\1\n  - a store/")"'

next_check WP3-1f "the unfilled template is refused as placeholder" 'body_is placeholder "$(cat "$NEXT/contract/issue-body.md")"'
FILLED="$(sed -E 's/<[[:alpha:]][^>]*>/filled in/' "$NEXT/contract/issue-body.md")"
next_check - "the template with every placeholder filled in passes" 'body_is ok "$FILLED"'
bad=""
while IFS= read -r n; do
  body_is placeholder "$(sed -E "$n!s/<[[:alpha:]][^>]*>/filled in/" "$NEXT/contract/issue-body.md")" || bad+=" line-$n"
done < <(awk '/-->/ {body = 1; next} body && /</ {print NR}' "$NEXT/contract/issue-body.md")
next_check - "the template with any one placeholder left is refused" '[ -z "$bad" ] && [ -n "$FILLED" ]'
next_check - "HTML tags, links and code in angle brackets are not placeholders" \
  'body_is ok "$(without "s/^- None\\./<details open>\n\n<https:\\/\\/example.com\\/a b>\n<img width=\"10\" alt=\"a b\" src=\"x\">\n<br \\/>\n- \`<a name>\`\n<\\/details>/")"'

next_check - "--draft accepts a body without a case, and nothing else that is wrong" \
  'body_is ok "$NO_CASE" --draft && body_is missing-notes "$(sed "/^## Notes/d" <<<"$NO_CASE")" --draft \
    && body_is empty-acceptance "$(sed "/^No case yet/d" <<<"$NO_CASE")" --draft && body_is case-when "$(without "/When:.. a reader/d")" --draft'
