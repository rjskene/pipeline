# cases-manifest.sh — which comment is the manifest, `files`, and failing closed (WP4
# cases 5 and 6, and the line of the spec's 6.5).

lock_ready trust; GOOD="$OUT"; M="$(json "$GOOD")"
# with <jq filter>: the comment with a changed manifest.
with() { echo "${GOOD/"$M"/"$(jq -c "$1" <<<"$M")"}"; }
BAD_BLOB="$(with '.files[0].blob = "0123456789012345678901234567890123456789"')"
post "$GOOD" "NONE:$BAD_BLOB" "CONTRIBUTOR:$BAD_BLOB"
next_check WP4-5a "a later manifest by a non-collaborator is not used" 'verdict ok 0 none'
post "NONE:$GOOD"
next_check WP4-5b "a manifest by a non-collaborator alone: LOCK=error" 'verdict error 4 none'
post "$BAD_BLOB" "COLLABORATOR:$GOOD" "OWNER:thanks" "OWNER:As in the comment:
$BAD_BLOB"
next_check - "the last trusted manifest wins, and a comment that only quotes one is none" 'verdict ok 0 none'
post "$GOOD" "$BAD_BLOB"
next_check - "the last trusted manifest wins over an older one that fits" 'verdict mismatch 1 tests/test_cart.py'
post "$GOOD" "$(with '.issue = 8')"
next_check - "a manifest for another issue is passed over" 'verdict ok 0 none'
post "$(with '.issue = 8')"
next_check - "a manifest for another issue alone: LOCK=error" 'verdict error 4 none'
post "$(with 'del(.files[].mode)')"
next_check - "a manifest without file modes is read" 'verdict ok 0 none'
rm "$W/tests/test_cart.py"; echo new > "$W/other"; ln -s ../other "$W/tests/test_cart.py"
next_check - "and still sees a symlink to the same content" 'verdict mismatch 1 tests/test_cart.py'
git -C "$W" checkout -q -- tests; rm "$W/other"
post "${GOOD//$'\n'/$'\r\n'}"
next_check - "a manifest with CRLF line ends is read" 'verdict ok 0 none'

# malformed <description> <comment>: an error, although an older manifest fits.
malformed() {
  post "$GOOD" "$2"
  next_check - "a malformed manifest after a good one ($1): LOCK=error" \
    'verdict error 4 none && [[ "$ERR" == *malformed* ]] && { lock files 7; [ "$RC" -eq 4 ] && [ -z "$OUT" ]; }'
}
malformed "no JSON block" "## Acceptance tests"
malformed "broken JSON" "${GOOD/'"v":1'/'"v":'}"
malformed "cut off" "${GOOD%?\`\`}"
malformed "two JSON blocks" "$GOOD
$(sed -n '/^```json/,$p' <<<"$GOOD")"
malformed "another version" "$(with '.v = 2')"
malformed "the issue as text" "$(with '.issue = "7"')"
malformed "no files" "$(with 'del(.files)')"
malformed "a file without a blob" "$(with 'del(.files[0].blob)')"
malformed "a short blob" "$(with '.files[0].blob = "abc"')"
malformed "an unknown kind" "$(with '.files[0].kind = "test"')"
malformed "an unknown mode" "$(with '.files[0].mode = "777"')"
malformed "a path outside the project" "$(with '.files[2].path = "../run-tests.sh"')"
malformed "an absolute path" "$(with '.files[2].path = "/run-tests.sh"')"
malformed "a line break in a path" "$(with '.files[2].path = "a\nb"')"
malformed "a file listed twice" "$(with '.files += [.files[0]]')"
malformed "a case whose file is not locked" "$(with 'del(.files[0])')"
malformed "a base that is no commit id" "$(with '.base_sha = "staging"')"

# --- failing closed -----------------------------------------------------------------
post; verdict error 4 none; NONE=$?; LINES+="$OUT"$'\n'
next_check WP4-6a "no manifest: LOCK=error, non-zero exit" '[ "$NONE" -eq 0 ]'
lock files 7
next_check - "files without a manifest prints nothing and exits non-zero" '[ "$RC" -ne 0 ] && [ -z "$OUT" ]'
next_gh_reset "$D"; next_gh_rule "$D" 'issue view *' 1 "HTTP 502"
next_check WP4-6b "a failing gh call: LOCK=error, non-zero exit" 'verdict error 4 none && [[ "$ERR" == *"HTTP 502"* ]]'
lock files 7
next_check - "files with a failing gh call prints nothing and exits non-zero" '[ "$RC" -ne 0 ] && [ -z "$OUT" ]'
next_gh_reset "$D"; next_gh_rule "$D" 'issue view *' 0 ""
next_check - "an empty answer from gh: LOCK=error" 'verdict error 4 none'
post "$(with '.base_sha = "0123456789012345678901234567890123456789"')"
next_check - "a base commit that git does not have: LOCK=error" 'verdict error 4 none'
post "$GOOD"; mv "$D/origin.git" "$D/gone.git"
next_check - "a base branch that cannot be fetched: LOCK=error" 'verdict error 4 none'
mv "$D/gone.git" "$D/origin.git"
for key in PIPELINE_REPO PIPELINE_BASE_BRANCH; do
  lock "$key=" verify 7
  next_check - "no $key: LOCK=error" '[ "$RC" -eq 4 ] && [ "$OUT" = "LOCK=error issue=#7 files=none" ]'
done
mkdir "$D/plain"; LOCK_CWD="$D/plain" lock PIPELINE_REPO=acme/app PIPELINE_BASE_BRANCH=staging verify 7
next_check - "outside a git worktree: LOCK=error" '[ "$RC" -eq 4 ] && [ "$OUT" = "LOCK=error issue=#7 files=none" ]'
for args in "" "verify" "verify x" "verify 7 8" "files 7 --kind test" "record 7" "check 7"; do
  # shellcheck disable=SC2086
  lock $args
  next_check - "usage error (${args:-no argument}): exit 2 and nothing on stdout" '[ "$RC" -eq 2 ] && [ -z "$OUT" ]'
done

next_check - "verify prints the line of spec 6.5" \
  '[ "$(printf %s "$LINES" | cut -d" " -f1 | sort -u | xargs)" = "LOCK=error LOCK=mismatch LOCK=ok LOCK=recheck" ] \
   && [ -z "$(printf %s "$LINES" | grep -vE "^LOCK=(ok|mismatch|recheck|error) issue=#[0-9]+ files=[^ ]+$")" ]'

# --- files --------------------------------------------------------------------------
lock files 7; ALL="$OUT"
lock files 7 --kind acceptance; ACC="$OUT"
lock files 7 --kind guard
next_check - "files prints the locked paths, one per line" \
  '[ "$ALL" = "$(printf "%s\n" tests/test_cart.py tests/test_old.py run-tests.sh)" ] \
   && [ "$ACC" = "$(printf "%s\n" tests/test_cart.py tests/test_old.py)" ] && [ "$OUT" = run-tests.sh ] && [ "$RC" -eq 0 ]'
