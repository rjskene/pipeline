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
  '(for h in "### Case 2: x" "### a2: x" "### A2 (Review): x" "### A2(review): x" "### 2. x" "### A2" "### A2:" "### A2 (review)" "###  A2: x" "###\tA2: x" "###A2: x" "### A2: x (review)"; do body_is case-heading "$(without "s/^### A2.*/$h/")" || exit 1; done)'
next_check - "a case where no script looks for one is refused, not passed over" \
  '(for h in " ### A2: x" "   ### A2 (review): x" "#### A2: x" "#### A2 x" "## A2: x" "# A2: x" "**A2: x**" "- **A2** x" "__A2__ (review): x" "A2: x" "1. A2 (review): x"; do
      body_is case-heading "$(without "s/^### A2.*/$h/")" || { echo "    passed: $h"; exit 1; }; done)'
next_check - "a case in another section is refused" \
  'body_is case-heading "$GOOD"$'"'"'\n\n### A4: x\n\n- **Given:** a\n- **When:** b\n- **Expected:** c'"'"' && body_is case-heading "$(without "s/^- Quote every/### A9 (review): x\n&/")"'
next_check - "a text that only mentions a case or a paper size passes" \
  'body_is ok "$(without "s/^- None\\./### A4 paper\n\nA2 goes first. See A1: it is **bold**./; s/^- \\*\\*When:\\*\\* a reader/A2 goes first, then A1.\n- A1: 12\n&/")"'
# with_line <line>: the good body with that line in place of `- src/export.py`.
with_line() { while IFS= read -r l; do if [ "$l" = "- src/export.py" ]; then printf '%s\n' "$1"; else printf '%s\n' "$l"; fi; done <<<"$GOOD"; }
# run_reads <body>: the paths the run reads from it, but for the body's own docs/export.md.
run_reads() { (cd "$REPO_ROOT" && source "$NEXT/scripts/_extract-body-paths.sh" && bp_body_paths "$1") | grep -vx docs/export.md | xargs -d '\n'; }
# line_is <ok|token> <what the run reads> <line>: the verdict, and that the run reads just that.
line_is() {
  local T b got; T="$(mktemp -d "$1.XXXX" -p "$TMP_LINES")"
  b="$(with_line "$3")"; got="$(run_reads "$b")"
  body_is "$1" "$b" && [ "$got" = "$2" ] || echo "    wrong: $3 (the run reads '$got')"
}
# lines_are <ok|refused> < lines `<what the run reads>|<line>`, six at a time.
lines_are() {
  local want="$1" reads line n=0; [ "$want" = ok ] || want=affected-path
  TMP_LINES="$T/lines"; rm -rf "$TMP_LINES"; mkdir "$TMP_LINES"
  while IFS='|' read -r reads line; do
    n=$((n + 1)); line_is "$want" "$reads" "$(printf '%b' "$line")" > "$TMP_LINES/$n.out" 2>&1 &
    [ $((n % 6)) != 0 ] || wait
  done
  wait; cat "$TMP_LINES"/*.out
  # Each line left its file, and none says a word.
  [ "$n" -gt 0 ] && [ "$(ls "$TMP_LINES" | grep -c '\.out$')" = "$n" ] && ! cat "$TMP_LINES"/*.out | grep -q .
}
next_check WP3-1g "a path passes in or out of code marks, whatever punctuation or note follows, and the run reads it" 'lines_are ok <<"L"
src/export.py|- `src/export.py`: quote every field
src/export.py|- `src/export.py`, quote every field
src/export.py|- `src/export.py`.
src/export.py|- `src/export.py`; quote every field
src/export.py|- `src/export.py:` quote every field
docs/cli.md src/export.py|- `src/export.py`, `docs/cli.md`
docs/cli.md src/export.py|- docs/cli.md, src/export.py
src/export.py|- src/export.py: quote every field
src/export.py|- src/export.py.
src/export.py|- `src/export.py` (new)
src/export.py|- (src/export.py)
src/export.py|* src/export.py
src/export.py|+ src/export.py
src/export.py|1. `src/export.py`: quoting
src/export.py|src/export.py
src/export.py|  - src/export.py
src/export.py|- [ ] src/export.py
src/export.py|- src/export.py port:80
src/export.py|- src/export.py — two\n  sentences about it
src/export.py|- src/export.py (new)\n- src/export.py
src/export.py|- src/export.py needs Node.js, (--config=x.json) and https://x.org/a
--config=x.json https://x.org/a.md src/export.py|- src/export.py, see --config=x.json and https://x.org/a.md
src/export.py|- quoting in `src/export.py`
src/export.py|- src/export.py and its tests, tests/*.py
README.md|- `README.md`
README.md|- README.md (new)
app/(shop)/cart.tsx|- app/(shop)/cart.tsx
src/export.py|```\nsrc/export.py\n```
src/export.py|- src/export.py <!-- the exporter -->
src/export.py|- ### src/export.py
src/export.py|```\n# src/export.py\n```
L'
next_check WP3-1h "a line from which the run reads no path is refused" 'lines_are refused <<"L"
|- src/export.py#L10-L20
|- `src/export.py#L10`
|- src/export.py:10
|- `src/export.py:10-20`: quoting
|- **src/export.py**
|- **`src/export.py`**: quoting
|- *src/export.py*
|- "src/export.py"
|- \x27src/export.py\x27,
|- [src/export.py](https://x)
|- [src/export.py]
|- `README.md`: a new part
|- README.md, quoting
|- (README.md)
|### src/export.py
|```\n## src\nsrc/export.py\n```
|### Backend
|#src/export.py
|- src/export.py - the header must not change
|- src/export.py: do not touch it
|- src/export.py, which we never edit
|- src/export.py <!-- never change the header -->
|- src/new.rs: do not touch it
|- the exporter
|1. the exporter
|- Backend:
|- execute/export skill text
|The exporter and its page
|- `exportCsv` quotes every field
|- src/new.rs:10
|- src/new.rs#L10
|- **src/new.rs**
|- "src/new.rs"
|```\nsrc/export.py:10\n```
L'
next_check - "so is one of which the run loses a file name, or reads something else" 'lines_are refused <<"L"
docs/cli.md|- src/export.py:10 and docs/cli.md
docs/cli.md|- docs/cli.md, `src/export.py#L10`
docs/cli.md|- docs/cli.md, README.md.
docs/cli.md|- docs/cli.md and\n  "src/export.py"
src/export.py,docs/cli.md|- src/export.py,docs/cli.md
src/{a,b}.py|- src/{a,b}.py
exporter](src/export.py|- [the exporter](src/export.py)
https://x.org/a.md|- https://x.org/a.md
/src/export.py|- /src/export.py
~/export.py|- ~/export.py
../export.py|- ../export.py
-src/export.py|-src/export.py
L'
next_check - "None, one word and what the template says the run passes over pass without a path" 'lines_are ok <<"L"
|None.
|- None
|- None yet, see Notes
|- None: we never change a file
|- Makefile
|- `Makefile`: a new target
|- src/new.rs
|- src/new.rs (new)
|- `src/new.rs`: new
|- `src/new.rs` quotes every field
|- src/
|- `tests/` — the cases
|- tests/*.sh, scripts/*.sh
|- `tests/test-*.sh` (the names)
|- src/[id]/page.tsx
|- src/**
|- .gitignore
L'
next_check - "a line starting with ## in a comment ends the section for the run, so a path below it is refused" \
  'body_is affected-path "$(with_line $'"'"'<!--\n## old\n-->\n- src/export.py'"'"')" && grep -q "a line above that starts with ## ends the section for the run: - src/export.py" "$T/err" \
    && [ -z "$(run_reads "$(with_line $'"'"'<!--\n## old\n-->\n- src/export.py'"'"')")" ]'
next_check - "the refusal quotes the name that the run does not read" \
  'body_is affected-path "$(with_line "- docs/cli.md, src/export.py:10")" && grep -q "^affected-path: the run does not read '"'"'src/export.py:10'"'"'," "$T/err"'
next_check - "the verdict on a path is the same with CRLF line endings" \
  'body_is ok "$(with_line "- \`src/export.py\`:" | sed "s/\$/\r/")" && body_is affected-path "$(with_line "- src/export.py:10" | sed "s/\$/\r/")"'
# In a project that has the files, an extension or a character the run would not take is read.
R="$T/rust"; mkdir -p "$R/src" && git -C "$R" init -q && : > "$R/src/main.rs" && : > "$R/src/a,b.py" && git -C "$R" add .
next_check - "a file of the project is read whatever its extension or its characters" \
  '(cd "$R" && body_is ok "$(with_line "- the entry in src/main.rs")" && body_is ok "$(with_line "- src/a,b.py")") && body_is affected-path "$(with_line "- the entry in src/main.rs")"'
MANY="$(for i in 1 2 3 4 5 6 7 8 9 10 11; do printf '### A%s: x\n- **Given:** a\n- **When:** b\n- **Expected:** c\n\n' "$i"; done)"
MANY="$(awk -v many="$MANY" '/^## /{on=($0=="## Acceptance"); print; if(on) print "\n" many "\n"; next} !on' <<<"$GOOD")"
next_check - "eleven cases count up to A11" \
  'body_is ok "$MANY" && body_is case-number "$(sed "s/^### A11/### A12/" <<<"$MANY")" && body_is case-number "$(sed "s/^### A10/### A1/" <<<"$MANY")"'
next_check - "a level-1 heading ends the section before it" 'body_is empty-notes "$(without "s/^- None\\./# Other\n\n&/")"'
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
next_check - "a comment after a field's label is no text, on however many lines" \
  'body_is case-given "$(without "s/^(- \\*\\*Given:\\*\\*) any store/\\1 <!-- to\n  be done -->/")" && body_is case-given "$(without "s/^(- \\*\\*Given:\\*\\*) any store/\\1 <!-- to do -->/")" \
    && body_is ok "$(without "s/^(- \\*\\*Given:\\*\\*) any store/\\1 a store <!-- to\n  be done -->/")"'
next_check - "an open marker that its paragraph does not close hides nothing" \
  'body_is ok "$(without "s/^- \\*\\*Given:\\*\\* any store/- **Given:** a <!-- left open/; s/^- None\\./&\n-->/")"'
next_check - "nor does one in a code span whose end marker is in another span" \
  'body_is ok "$(without "s/^(- \\*\\*Given:\\*\\*) any store/\\1 a \`<!--\` marker/; s/^- \\*\\*Expected:\\*\\* exit code 2/- **Expected:** no \`-->\` and exit code 2/")"'
next_check - "a numbered list may hold a code block and the fields" \
  'body_is ok "$(without "s/^- None\\./1. \`\`\`sh\n   x\n## Notes\n   \`\`\`\n2) done/; s/^- \\*\\*Given:\\*\\*/1. **Given:**/; s/^- \\*\\*When:\\*\\*/2) __When:__/; s/^- \\*\\*Expected:/- __Expected__:/; s/^- (__Expected__:)\\*\\*/\\1/")"'
next_check - "other spellings of a field, a heading and a bullet pass" \
  'body_is ok "$(without "s/^- \\*\\*Given:\\*\\*/* **given**:/; s/^- \\*\\*When:\\*\\*/When:/; s/^## Scope/## SCOPE ##  /; s/^## Notes/## How to check\n\nx\n\n&/")"'
next_check - "a value on the lines below its label passes" \
  'body_is ok "$(without "s/^(- \\*\\*Given:\\*\\*) any store/\\1\n  - a store/")"'

next_check WP3-1f "the unfilled template is refused as placeholder" 'body_is placeholder "$(cat "$NEXT/contract/issue-body.md")"'
FILLED="$(sed -E 's/<path [^>]*>/src\/a.py/; s/<[[:alpha:]][^>]*>/filled in/' "$NEXT/contract/issue-body.md")"
next_check - "the template with every placeholder filled in passes" 'body_is ok "$FILLED"'
bad=""
while IFS= read -r n; do
  body_is placeholder "$(sed -E "$n!{s/<path [^>]*>/src\/a.py/; s/<[[:alpha:]][^>]*>/filled in/}" "$NEXT/contract/issue-body.md")" || bad+=" line-$n"
done < <(awk '/-->/ {body = 1; next} body && /</ {print NR}' "$NEXT/contract/issue-body.md")
next_check - "the template with any one placeholder left is refused" '[ -z "$bad" ] && [ -n "$FILLED" ]'
next_check - "a placeholder of one word, with a full stop or after a number sign is refused" \
  '(for v in "<path>" "<a value here>." "Blocked by #<number>" "<path>."; do body_is placeholder "$(without "s/^- None\\./- $v/")" || { echo "    passed: $v"; exit 1; }; done)'
next_check - "a number in angle brackets in a text, or an object a program printed, is no placeholder" \
  'body_is ok "$(without "s/^- \\*\\*Expected:\\*\\* exit code 2/- **Expected:** it prints \`issue=#<N>\`, exit code 2/; s/^- None\\./- <Response [200]>\n- <class '"'\\''NoneType'\\''"'>/")"'
next_check - "HTML tags, links and code in angle brackets are not placeholders" \
  'body_is ok "$(without "s/^- None\\./<details open>\n\n<https:\\/\\/example.com\\/a b>\n<img width=\"10\" alt=\"a b\" src=\"x\">\n<br \\/>\n- \`<a name>\`\n<\\/details>/")"'

next_check - "--draft accepts a body without a case, and nothing else that is wrong" \
  'body_is ok "$NO_CASE" --draft && body_is missing-notes "$(sed "/^## Notes/d" <<<"$NO_CASE")" --draft \
    && body_is empty-acceptance "$(sed "/^No case yet/d" <<<"$NO_CASE")" --draft && body_is case-when "$(without "/When:.. a reader/d")" --draft'
