# cases-verify.sh — `verify`: what is an edit, what is a re-check, and which wins (WP4
# cases 2 to 4). LINES collects one line of each token.
LINES=""

# --- no change, and the edits of the branch ---------------------------------------
lock_ready edits
next_check WP4-2a "no change: LOCK=ok" 'verdict ok 0 none'; LINES+="$OUT"$'\n'
echo code2 > "$W/app.py"; branch_commit
next_check - "a commit that touches no locked file: LOCK=ok" 'verdict ok 0 none'
LOCK_CWD="$W/tests" lock verify 7
next_check - "verify works from a folder inside the worktree" '[ "$OUT" = "LOCK=ok issue=#7 files=none" ]'
START="$(git -C "$W" rev-parse HEAD)"
# edited <description> <files> <commands>: a mismatch, before and after the commit.
edited() {
  (cd "$W" && eval "$3")
  next_check - "$1, not committed: LOCK=mismatch" 'verdict mismatch 1 "'"$2"'"'
  branch_commit
  next_check - "$1, committed: LOCK=mismatch" 'verdict mismatch 1 "'"$2"'"'
  git -C "$W" reset -q --hard "$START"; git -C "$W" clean -qfd
}
echo weaker >> "$W/tests/test_cart.py"; branch_commit
next_check WP4-2b "an edited test on the branch: LOCK=mismatch files=<that file>" \
  'verdict mismatch 1 tests/test_cart.py'; LINES+="$OUT"$'\n'
git -C "$W" show "$START:tests/test_cart.py" > "$W/tests/test_cart.py"
next_check - "a committed edit that only the working file takes back: LOCK=mismatch" \
  'verdict mismatch 1 tests/test_cart.py'
git -C "$W" reset -q --hard "$START"
edited "an edit" tests/test_cart.py 'echo weaker >> tests/test_cart.py'
edited "a deleted file" tests/test_cart.py 'rm tests/test_cart.py'
edited "a symlink to the same content" tests/test_cart.py 'mv tests/test_cart.py other; ln -s ../other tests/test_cart.py'
edited "a lost executable bit" run-tests.sh 'chmod -x run-tests.sh'
edited "a folder that became a symlink" tests/test_cart.py,tests/test_old.py 'mv tests moved; ln -s moved tests'
edited "a file that became a folder" tests/test_cart.py 'rm tests/test_cart.py; mkdir tests/test_cart.py; echo x > tests/test_cart.py/x'
edited "two edited files" tests/test_cart.py,run-tests.sh 'echo x >> run-tests.sh; echo x >> tests/test_cart.py'

# --- the base moves ---------------------------------------------------------------
lock_ready moved
echo other > "$P/other.txt"; base_commit
next_check - "the base moved, no locked file touched, no rebase: LOCK=ok" 'verdict ok 0 none'
OLD="$(git -C "$W" rev-parse HEAD)"; rebase
next_check WP4-3 "a conflict-free rebase that touches no locked file: LOCK=ok" \
  '[ "$OLD" != "$(git -C "$W" rev-parse HEAD)" ] && verdict ok 0 none'
sed -i '1s/.*/line 1 base/' "$P/tests/test_old.py"; base_commit
next_check WP4-4a "a locked file also changed on the base: LOCK=recheck" 'verdict recheck 3 tests/test_old.py'
LINES+="$OUT"$'\n'
BEFORE="$(git -C "$W" rev-parse HEAD)"
echo weaker >> "$W/tests/test_cart.py"
next_check - "a branch edit in another file wins over the recheck" 'verdict mismatch 1 tests/test_cart.py'
git -C "$W" checkout -q -- tests; echo weaker >> "$W/tests/test_old.py"
next_check - "a branch edit in the same file wins over the recheck, before a rebase" 'verdict mismatch 1 tests/test_old.py'
git -C "$W" checkout -q -- tests; rebase
next_check WP4-4b "after a rebase that merged both changes: LOCK=recheck" \
  '[ "$(sed -n "1p;9p" "$W/tests/test_old.py" | xargs)" = "line 1 base line 9 accepted" ] && verdict recheck 3 tests/test_old.py'
AFTER="$(git -C "$W" rev-parse HEAD)"
sed -i '5s/.*/weaker/' "$W/tests/test_old.py"
next_check - "a branch edit on top of the merged file: LOCK=mismatch" 'verdict mismatch 1 tests/test_old.py'
branch_commit
next_check - "the same edit, committed: LOCK=mismatch" 'verdict mismatch 1 tests/test_old.py'
git -C "$W" reset -q --hard "$AFTER"
git -C "$W" show "$BEFORE:tests/test_old.py" > "$W/tests/test_old.py"
next_check - "the locked content put back over the base's change: still LOCK=recheck" 'verdict recheck 3 tests/test_old.py'
git -C "$W" checkout -q -- tests

# `git merge-file` reports a conflict on these three files; `git rebase` merges them.
lock_project repeated
D1='def test():' C1='# c' R1='    return' A1='    assert x' X1='    x = 1'
git -C "$W" reset -q --hard HEAD^
printf '%s\n' "" "$D1" "$C1" "$R1" "$C1" "$A1" "$A1" "$X1" > "$P/tests/test_old.py"; base_commit; rebase
printf '%s\n' "" "$D1" "$C1" "$C1" "$C1" "$A1" "$X1" > "$W/tests/test_old.py"
echo new > "$W/tests/test_cart.py"; branch_commit
record && post "$OUT"
printf '%s\n' "" "$A1" "$R1" "$D1" "$D1" "$C1" "$R1" "$C1" "$C1" "$A1" "$A1" "$X1" > "$P/tests/test_old.py"; base_commit
git -C "$W" show HEAD:tests/test_old.py > "$D/locked"; git -C "$P" show HEAD^:tests/test_old.py > "$D/old"
next_check - "control: git merge-file sees a conflict where the rebase has none" \
  '! git merge-file -p "$D/locked" "$D/old" "$P/tests/test_old.py" >/dev/null 2>&1 && rebase && [ -z "$(git -C "$W" status --porcelain)" ]'
next_check - "a clean rebase of a file with repeated lines: LOCK=recheck" 'verdict recheck 3 tests/test_old.py'
echo weaker >> "$W/tests/test_old.py"
next_check - "an edit on top of it: LOCK=mismatch" 'verdict mismatch 1 tests/test_old.py'

# The re-check: the executor's code is on the branch by now and must not be locked.
echo code3 > "$W/app.py"; branch_commit; record --recheck; M="$(json "$OUT")"; post "$FIRST" "$OUT"
next_check - "record --recheck keeps the files of the last manifest and takes no other from the branch" \
  '[ "$(jq -r ".files[].path" <<<"$M" | xargs)" = "tests/test_cart.py tests/test_old.py run-tests.sh" ]'
next_check - "after record --recheck: LOCK=ok" 'verdict ok 0 none'

# A guard file that only the base changes, and a file that the base deletes.
lock_ready guard; sed -i '3s/.*/guard base/' "$P/run-tests.sh"; base_commit; rebase
next_check - "a guard file changed on the base and rebased: LOCK=recheck" 'verdict recheck 3 run-tests.sh'
git -C "$P" rm -q run-tests.sh; base_commit
next_check - "a guard file deleted on the base: LOCK=recheck" 'verdict recheck 3 run-tests.sh'
rebase
next_check - "and rebased: LOCK=recheck" '[ ! -e "$W/run-tests.sh" ] && verdict recheck 3 run-tests.sh'

# A conflict: one side whole is no edit, a mix is.
lock_ready conflict; sed -i '9s/.*/line 9 base/' "$P/tests/test_old.py"; base_commit; rebase
for side in ours theirs; do
  git -C "$W" checkout -q "--$side" tests/test_old.py
  git -C "$W" add tests/test_old.py; GIT_EDITOR=true git -C "$W" rebase --continue >/dev/null 2>&1
  next_check - "a conflict settled with one side whole ($side): LOCK=recheck" 'verdict recheck 3 tests/test_old.py'
  git -C "$W" reset -q --hard ORIG_HEAD; rebase
done
sed -i '/^[<=>]/d' "$W/tests/test_old.py"
git -C "$W" add tests/test_old.py; GIT_EDITOR=true git -C "$W" rebase --continue >/dev/null 2>&1
next_check - "a conflict settled by hand: LOCK=mismatch" 'verdict mismatch 1 tests/test_old.py'

# Merges are stacked: the branch holds a sibling's commit that has just reached the base.
lock_ready stacked
git -C "$P" worktree add -q "$D/other" -b feature/issue-8 staging
sed -i '1s/.*/line 1 sibling/' "$D/other/tests/test_old.py"; git -C "$D/other" commit -qam "feat: sibling"
git -C "$W" rebase -q feature/issue-8; git -C "$D/other" push -q origin HEAD:staging
git -C "$P" update-ref refs/remotes/origin/staging staging
next_check - "a base that moved since the last fetch is fetched first: LOCK=recheck, not mismatch" \
  'verdict recheck 3 tests/test_old.py'

# --- the line ---------------------------------------------------------------------
lock_project paths
echo x > "$W/tests/a b,c%.py"; branch_commit
TABLE="$KEEP
| A4 | fail-first | tests/a b,c%.py | t |"; record; post "$OUT"; TABLE="$KEEP"
next_check - "a path with a space, a comma and a percent sign: LOCK=ok" 'verdict ok 0 none'
lock files 7
next_check - "files prints such a path as it is" 'grep -qxF "tests/a b,c%.py" <<<"$OUT"'
echo y > "$W/tests/a b,c%.py"
next_check - "verify escapes such a path in files=" 'verdict mismatch 1 "tests/a%20b%2Cc%25.py"'
LINES+="$OUT"$'\n'
printf x > "$W/tests/two
lines.py"; branch_commit; record
next_check - "record refuses a path with a line break" '[ "$RC" -eq 4 ] && [ -z "$OUT" ] && [[ "$ERR" == *"control character"* ]]'
