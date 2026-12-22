# cases-record.sh — `record`: the manifest and the case table (WP4 case 1).

lock_project record; record; M="$(json "$OUT")"
BLOBS="$(git -C "$W" ls-tree -r HEAD | sed -nE 's/^([0-9]+) blob ([0-9a-f]+)\t(run-tests.sh|tests.*)$/\3 \2 \1/p' | sort)"
next_check WP4-1a "record: the manifest lists the two test files and the guard file with blob ids and kinds" \
  '[ "$RC" -eq 0 ] && [ "$(jq -r ".files[] | \"\(.path) \(.blob) \(.mode)\"" <<<"$M" | sort)" = "$BLOBS" ] \
   && [ "$(jq -r ".files[] | \"\(.path) \(.kind)\"" <<<"$M" | xargs)" = "tests/test_cart.py acceptance tests/test_old.py acceptance run-tests.sh guard" ]'
next_check WP4-1b "record: the regression case is marked, beside the others" \
  '[ "$(jq -r ".cases[] | \"\(.id) \(.mode) \(.path) \(.test)\"" <<<"$M")" = "A1 fail-first tests/test_cart.py test_total_has_tax
A2 regression tests/test_old.py test_empty_cart
A3 review  " ]'
next_check - "record: the manifest names its issue, its base and its commit" \
  '[ "$(jq -r "\"\(.v) \(.issue) \(.base_sha) \(.acceptance_sha)\"" <<<"$M")" = "1 7 $(git -C "$P" rev-parse staging) $(git -C "$W" rev-parse HEAD)" ]'
next_check - "record: the comment opens with the heading and holds the table as given" \
  '[ "$(head -n 1 <<<"$OUT")" = "## Acceptance tests" ] && [[ "$OUT" == *"$TABLE"* ]]'
next_check - "record posts nothing: gh is not called" '[ ! -s "$D/gh.log" ]'

FIRST="$OUT"
KEEP="$TABLE"; TABLE="Read both files.

$KEEP

That is all."
record
next_check - "record finds the table inside the agent's whole reply" '[ "$OUT" = "$FIRST" ]'
TABLE="$KEEP"; printf '%s' "$KEEP" | tr -d ' ' | sed 's/$/\r/' > "$D/cases.md"
lock record 7 --cases ../cases.md
next_check - "record reads the table from a file, with other spacing and line ends" \
  '[ "$RC" -eq 0 ] && [ "$(json "$OUT")" = "$M" ]'
TABLE="${KEEP/tests\/test_cart.py | test_total_has_tax/\`./tests/test_cart.py\` | test[a\\|b]}"; record
next_check - "record takes a code span, a leading ./ and an escaped bar" \
  '[ "$(json "$OUT" | jq -r ".cases[0] | \"\(.path) \(.test)\"")" = "tests/test_cart.py test[a|b]" ]'

# refused <description> <table> <message>: record prints nothing and says why.
refused() {
  TABLE="$2"; record
  next_check - "record refuses $1" '[ "$RC" -eq 4 ] && [ -z "$OUT" ] && [[ "$ERR" == *"'"$3"'"* ]]'
}
refused "a reply without a table" "no table" "no case table"
refused "two tables" "$KEEP

$KEEP" "more than one case table"
refused "an unescaped bar" "${KEEP/test_empty_cart/a|b}" "four cells"
refused "an unknown mode" "${KEEP/regression/passes}" "unknown mode"
refused "a case given twice" "${KEEP/A2/A1}" "in the table twice"
refused "a test case without a file" "${KEEP/tests\/test_old.py/-}" "names no file"
refused "a file the commit does not have" "${KEEP/test_old/test_none}" "not a file in the commit"
refused "a folder as a test file" "${KEEP/tests\/test_old.py/tests}" "not a file in the commit"
TABLE="${KEEP/review | - | -/blocked | - | the total is random}"; record
next_check - "record stops with its own exit code on a blocked case and says why" \
  '[ "$RC" -eq 3 ] && [ -z "$OUT" ] && [[ "$ERR" == *"A3: the total is random"* ]]'
TABLE="$KEEP"
echo more >> "$W/tests/test_cart.py"; record
next_check - "record refuses a test file with an edit that is not committed" \
  '[ "$RC" -eq 4 ] && [ -z "$OUT" ] && [[ "$ERR" == *"tests/test_cart.py"* ]]'

# git reads a leading `:` in a path it is given as the start of a pattern.
lock_project colon
mkdir "$W/:(glob)x"; echo new > "$W/:(glob)x/test_a.py"; echo new > "$W/:test_b.py"; branch_commit
TABLE="${KEEP/tests\/test_cart.py/:(glob)x\/test_a.py}"; TABLE="${TABLE/tests\/test_old.py/:test_b.py}"; record
next_check - "record takes test files whose path starts with a colon" \
  '[ "$RC" -eq 0 ] && [ "$(json "$OUT" | jq -r ".files[] | select(.kind == \"acceptance\").path" | sort | xargs)" = ":(glob)x/test_a.py :test_b.py" ]'
post "$OUT"
next_check - "... and verify reads them" 'verdict ok 0 none'
echo edit >> "$W/:test_b.py"
next_check - "... and sees an edit to one" 'verdict mismatch 1 :test_b.py'
TABLE="$KEEP"

# Helpers, guard files and what a project may put in its config.
lock_project guards
mkdir -p "$P/ci/deep" "$P/.claude/skills/"{verify,verifier-web,run-app,other}
echo a > "$P/ci/deep/a.yml"; echo review > "$P/REVIEW.md"
for s in verify verifier-web run-app other; do echo "$s" > "$P/.claude/skills/$s/SKILL.md"; done
base_commit; rebase
mkdir "$W/tests/data"; echo helper > "$W/tests/data/cart.json"; git -C "$W" rm -q app.py; branch_commit
printf '%s\n' 'PIPELINE_NEXT_LOCK_PATHS="run-tests.sh ./ci/' '  missing.cfg tests"' >> "$P/pipeline.config"
echo 'PIPELINE_NEXT_LOCK_PATHS=""' > "$W/pipeline.config"
record; M="$(json "$OUT")"; kinds() { jq -r --arg k "$1" '.files[] | select(.kind == $k).path' <<<"$M" | xargs; }
next_check - "guard files are the configured paths and folders, REVIEW.md and the three skill folders" \
  '[[ " $(kinds guard) " == *" .claude/skills/run-app/SKILL.md .claude/skills/verifier-web/SKILL.md .claude/skills/verify/SKILL.md REVIEW.md ci/deep/a.yml run-tests.sh "* ]] && [[ "$M" != *skills/other* ]]'
next_check - "only a file that a case names is an acceptance file, also inside a configured folder" \
  '[ "$(kinds acceptance)" = "tests/test_cart.py tests/test_old.py" ] && [[ " $(kinds guard) " == *" tests/data/cart.json "* ]]'
next_check - "a deleted file is not locked" '[ -n "$M" ] && [[ "$M" != *app.py* ]]'
next_check - "a configured path that is not there is reported" '[[ "$ERR" == *"missing.cfg (PIPELINE_NEXT_LOCK_PATHS)"* ]]'
echo 'if then' >> "$P/pipeline.config"; record
next_check - "a config that cannot be loaded stops record" '[ "$RC" -eq 4 ] && [ -z "$OUT" ]'

# No acceptance commit.
lock_project nocommit; git -C "$W" reset -q --hard staging
TABLE='| Case | Mode | File | Test |
|---|---|---|---|
| A1 | fail-first | tests/test_old.py | a |'; record
next_check - "record refuses a fail-first case without an acceptance commit" \
  '[ "$RC" -eq 4 ] && [ -z "$OUT" ] && [[ "$ERR" == *"no acceptance commit"* ]]'
TABLE="${TABLE/fail-first/regression}"; record
next_check - "record locks an existing test for a regression case without a commit" \
  '[ "$RC" -eq 0 ] && [ "$(json "$OUT" | jq -r ".files[0].path")" = tests/test_old.py ]'
TABLE='| Case | Mode | File | Test |
|---|---|---|---|
| A1 | review | - | - |'
lock PIPELINE_NEXT_LOCK_PATHS= record 7 --cases -; post "$OUT"
next_check - "an issue with review cases only and no guard file: nothing locked, LOCK=ok, an empty list" \
  '[ "$(json "$OUT" | jq -c .files)" = "[]" ] && verdict ok 0 none && lock files 7 && [ "$RC" -eq 0 ] && [ -z "$OUT" ]'
TABLE="$KEEP"
