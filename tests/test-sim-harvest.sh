#!/usr/bin/env bash
# test-sim-harvest — dev/sim/harvest.sh against a scratch repository with a small
# history. `gh` answers from tests/fixtures/sim-harvest/, where @NAME@ stands for a merge
# commit made here. GitHub's address leads to a bare repository in the temp folder.
# Prints `PASS: SP2-<k> <what>` or `FAIL: SP2-<k> <what>`; a case may have several lines.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FIX="$REPO_ROOT/tests/fixtures/sim-harvest"
HARVEST="$REPO_ROOT/dev/sim/harvest.sh"
source "$REPO_ROOT/tests/_lib/next-gh.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home"; mkdir -p "$HOME"
# Should a refusal fail, git still reaches nothing.
export GIT_SSH_COMMAND=false https_proxy=http://127.0.0.1:9 HTTPS_PROXY=http://127.0.0.1:9

FAILED=0
check() { # check <case> <what> <command>
  if eval "$3"; then echo "PASS: SP2-$1 $2"; else echo "FAIL: SP2-$1 $2"; FAILED=$((FAILED+1)); fi
}

# --- the scratch repository ----------------------------------------------------
next_repo "$T" || { echo "FAIL: SP2-0 the scratch repository"; exit 1; }
P="$T/project"
g() { git -C "$P" "$@"; }

# test_file <path> <line>...: a test with these lines
test_file() { local f="$1"; shift; mkdir -p "${f%/*}"; { echo '#!/usr/bin/env bash'; printf '%s\n' "$@"; } > "$f"; }
# fix <name>: commit what is changed as one branch, merge it into staging, and keep the
# merge commit's id in M_<name>
fix() {
  g checkout -q -b "fix-$1" && g add -A && g commit -qm "fix: $1" && g checkout -q staging \
    && g merge -q --no-ff -m "Merge $1" "fix-$1" && printf -v "M_$1" '%s' "$(g rev-parse HEAD)"
}
mkdir -p "$P/scripts" "$P/docs"
echo 'echo hello' > "$P/scripts/greet.sh"
echo old > "$P/docs/old.md"
test_file "$P/tests/test-greet.sh" 'cd "$(dirname "$0")/.." || exit 1' '[[ "$(bash scripts/greet.sh)" == hello* ]]'
echo old > "$P/tests/old.txt"
g add -A; g commit -qm "feat: greet"

echo more > "$P/docs/plain.md"; fix PLAIN
test_file "$P/tests/test-new.sh" 'exit 0'; fix TESTS
echo '# a comment' >> "$P/scripts/greet.sh"; test_file "$P/tests/test-new.sh" 'true'; fix PASSES

# The sound fix: a changed, a new, a deleted, a binary and an executable file, and a name
# git would quote. Its test looks at the checkout while the harvest runs.
printf '%s\n' 'echo hello world' 'echo goodbye moon' > "$P/scripts/greet.sh"
chmod +x "$P/scripts/greet.sh"
rm "$P/docs/old.md" "$P/tests/old.txt"
printf 'a\0b\377' > "$P/docs/größe 1.bin"
mkdir -p "$P/tests/fixtures/greet"; printf 'hello world\ngoodbye moon\n' > "$P/tests/fixtures/greet/want.txt"
test_file "$P/tests/test-greet.sh" 'cd "$(dirname "$0")/.." || exit 1' \
  'if [ -n "${SP2_PROBE:-}" ]; then' \
  '  git -C "$SP2_CHECKOUT" worktree list >> $SP2_PROBE.trees' \
  '  git -C "$SP2_CHECKOUT" status --porcelain >> $SP2_PROBE.status' \
  'fi' \
  '[ -z "$(compgen -v PIPELINE_)" ] || exit 3' \
  '# a comment names "unread words"' \
  'out="$(bash scripts/greet.sh)"' \
  'for want in "hello world" '"'goodbye moon'"' "abc" "$HOME"; do' \
  '  [ "$want" = abc ] || [ "$want" = "$HOME" ] || [[ "$out" == *"$want"* ]] || exit 1' \
  'done' \
  '[ "$out" = "$(cat tests/fixtures/greet/want.txt)" ]'
test_file "$P/tests/test-same.sh" 'x="never listed"; [ -n "$x" ]'
fix SOUND

for i in $(seq 1 118); do echo "$i" > "$P/docs/many-$i.md"; done
echo 1 > "$P/scripts/many.sh"
test_file "$P/tests/test-many.sh" '[ -f "$(dirname "$0")/../scripts/many.sh" ]'
fix MANY

echo 1 > "$P/scripts/fast"
test_file "$P/tests/test-slow.sh" '[ -f "$(dirname "$0")/../scripts/fast" ] || sleep 300'
test_file "$P/tests/test-stuck.sh" 'sleep 300'
fix SLOW

# Leave the fixes reachable from the remote-tracking ref only.
g push -q origin staging
g checkout -q main
for b in staging $(g for-each-ref --format='%(refname:short)' 'refs/heads/fix-*'); do g branch -qD "$b"; done
g remote set-url origin https://github.com/acme/widgets.git
export GIT_CONFIG_GLOBAL="$T/gitconfig"
printf '[url "%s"]\n\tinsteadOf = https://github.com/acme/widgets.git\n' "$T/origin.git" > "$GIT_CONFIG_GLOBAL"
echo changed >> "$P/README.txt"; echo new > "$P/untracked.txt"

next_gh_stub "$T"; export PATH="$T/bin:$PATH"
prs="$(cat "$FIX/prs.json")"
for name in PLAIN TESTS PASSES SOUND MANY SLOW; do m="M_$name"; prs="${prs//@$name@/${!m}}"; done
next_gh_rule "$T" "pr list *--repo acme/widgets *" 0 "$prs"
for f in "$FIX"/issue-*.json; do
  n="${f##*-}"; next_gh_rule "$T" "issue view ${n%.json} *--repo acme/widgets *" 0 "$(cat "$f")"
done

# harvest <issue> [option...]: run it from the scratch checkout; OUT, RC and the folder D
harvest() {
  local n="$1"; shift; D="$T/out/$n"
  OUT="$(cd "$P" && PIPELINE_REPO=other/repo bash "$HARVEST" "$n" --out "$D" "$@" 2>"$T/err")"; RC=$?
}
# no_fixture <result line>: that line, exit 1 and no folder
no_fixture() { [ "$OUT" = "$1" ] && [ "$RC" = 1 ] && [ ! -e "$D" ]; }
checkout_state() {
  g worktree list; g status --porcelain; g for-each-ref; g rev-parse HEAD; cat "$P/.git/config"
}

# --- cases ---------------------------------------------------------------------
before="$(checkout_state)"
SP2_PROBE="$T/probe" SP2_CHECKOUT="$P" harvest 1
after="$(checkout_state)"
D1="$D"; BASE="$(g rev-parse "$M_SOUND^1")"
check 1 "one fix is found among #17, a mid-line mention and another base" \
  '[ "$OUT" = "HARVEST=ok issue=1 pr=101 base=$BASE failing=1 unstated=1" ] && [ "$RC" = 0 ] || { echo "$OUT"; cat "$T/err"; false; }'

harvest 8; check 2 "no fix" 'no_fixture "HARVEST=refused issue=8 reason=no-fix"'
harvest 2; check 2 "two fixes" 'no_fixture "HARVEST=refused issue=2 reason=many-fixes"'
harvest 3; check 3 "a fix without a test file" 'no_fixture "HARVEST=rejected issue=3 pr=107 reason=no-test-file"'
harvest 4; check 4 "a fix of tests only" 'no_fixture "HARVEST=rejected issue=4 pr=108 reason=tests-only"'
harvest 5; check 5 "tests that pass on the base" 'no_fixture "HARVEST=rejected issue=5 pr=109 reason=passes-on-base"'

want_env="KIND=replayed
TIER=full
EXPECT=merged
PLANTED=no
BASE=$BASE
ISSUE=1
FIX_PR=101
H3=unjudged"
check 6 "the files of a replayed fixture, and no other" \
  '[ "$(ls "$D1" | sort | tr "\n" " ")" = "$(printf "%s\n" title.txt body.md fixture.env reference-test.sh expected-files.txt solution.patch issue.md tests h3.tsv unstated.txt | sort | tr "\n" " ")" ]'
check 6 "fixture.env, with the first parent as BASE" \
  '[ "$(grep -v "^NEEDS=\|^PROBES=" "$D1/fixture.env")" = "$want_env" ] && ( set -eu; source "$D1/fixture.env"; [ -z "$NEEDS" ] && [ -n "$PROBES" ] )'
check 6 "the title and the body as filed" \
  '[ "$(cat "$D1/title.txt")" = "$(jq -r .title "$FIX/issue-1.json")" ] && cmp -s "$D1/issue.md" "$D1/body.md" && cmp -s "$D1/issue.md" <(jq -j .body "$FIX/issue-1.json")'
check 6 "tests/ holds the merged version of the changed test files" \
  '[ "$(cd "$D1" && find tests -type f | sort | tr "\n" " ")" = "tests/fixtures/greet/want.txt tests/test-greet.sh tests/test-same.sh " ] && cmp -s "$D1/tests/test-greet.sh" <(g show "$M_SOUND:tests/test-greet.sh")'
harvest 1; check 6 "a folder that holds something is left alone" '[ "$RC" = 2 ] && [ -z "$OUT" ] && [ -s "$D1/h3.tsv" ]'
git clone -q --no-local --single-branch -b main "$T/origin.git" "$T/narrow"
git -C "$T/narrow" remote set-url origin https://github.com/acme/widgets.git
OUT="$(cd "$T/narrow" && bash "$HARVEST" 1 --out "$T/out/narrow" 2>"$T/err")"
check 6 "a merge commit the checkout lacks is fetched, but not into the checkout" \
  '[[ "$OUT" == "HARVEST=ok issue=1 "* ]] && diff -r "$D1" "$T/out/narrow" && ! git -C "$T/narrow" cat-file -e "$M_SOUND" 2>/dev/null'

harvest 7
check 7 "120 files" '[ "$RC" = 0 ] && [ "$(wc -l < "$D/expected-files.txt")" = 120 ] && [ "$(sort "$D/expected-files.txt")" = "$(g -c core.quotePath=false diff --name-only "$M_MANY^1" "$M_MANY" | sort)" ]'

git clone -q "$T/origin.git" "$T/base"; git -C "$T/base" checkout -q "$BASE"
git clone -q "$T/origin.git" "$T/merged"; git -C "$T/merged" checkout -q "$M_SOUND"
check 9 "the reference test exits 1 on the base" 'bash "$D1/reference-test.sh" "$T/base" >/dev/null 2>&1; [ $? = 1 ]'
check 9 "the reference test exits 0 on the merge commit" 'bash "$D1/reference-test.sh" "$T/merged" >/dev/null 2>&1'
check 9 "the reference test exits 9 without a folder" \
  'bash "$D1/reference-test.sh" "$T/none" 2>/dev/null; [ $? = 9 ] && { bash "$D1/reference-test.sh" 2>/dev/null; [ $? = 9 ]; }'
git -C "$T/base" checkout -qf "$BASE"; git -C "$T/base" clean -fdxq
check 8 "solution.patch gives the merge commit's tree" \
  'git -C "$T/base" apply "$D1/solution.patch" 2>/dev/null && git -C "$T/base" add -A && [ "$(git -C "$T/base" write-tree)" = "$(g rev-parse "$M_SOUND^{tree}")" ]'

SIM_TEST_TIMEOUT=2 harvest 10
check 10 "the two exit codes of each test file" '[ "$(cat "$D1/h3.tsv")" = "$(printf "tests/test-greet.sh\t1\t0\ntests/test-same.sh\t0\t0")" ]'
check 10 "a test past the time limit counts as failed" \
  '[[ "$OUT" == "HARVEST=ok issue=10 "*" failing=2 "* ]] && [ "$(cat "$D/h3.tsv")" = "$(printf "tests/test-slow.sh\t124\t0\ntests/test-stuck.sh\t124\t124")" ]'

check 11 "unstated.txt has the string the issue lacks, and only that" \
  '[ "$(cat "$D1/unstated.txt")" = "$(printf "tests/test-greet.sh\tgoodbye moon")" ] || { cat "$D1/unstated.txt"; false; }'

check 12 "the checkout is the same after a harvest" '[ -d "$D1" ] && [ "$before" = "$after" ]'
check 12 "the checkout is the same during a harvest" \
  '[ "$(sort -u "$T/probe.trees")" = "$(g worktree list)" ] && [ "$(sort -u "$T/probe.status")" = "$(g status --porcelain | sort)" ]'

next_gh_rule "$T" "pr list *" 1 "HTTP 503"
harvest 7b 2>/dev/null; check 2 "an issue that is no number is a usage error" '[ "$RC" = 2 ] && [ -z "$OUT" ]'
harvest 5; check 2 "a failing gh" 'no_fixture "HARVEST=refused issue=5 reason=gh-error"'

# push <folder> <target>
push() { OUT="$(cd "$P" && bash "$HARVEST" --push "$1" --to "$2" 2>"$T/err")"; RC=$?; }
staging_of() { git -C "$1" rev-parse refs/heads/staging; }
git init -q --bare "$T/replay.git"
push "$D1" "$T/replay.git"
check 13 "the base becomes the target's staging, and its only ref" \
  '[ "$OUT" = "PUSH=ok base=$BASE to=$T/replay.git" ] && [ "$RC" = 0 ] && [ "$(git -C "$T/replay.git" for-each-ref --format="%(objectname) %(refname)")" = "$BASE refs/heads/staging" ]'
g push -q --force "$T/replay.git" "$M_SLOW:refs/heads/staging"
[ "$(staging_of "$T/replay.git")" = "$M_SLOW" ] && push "$D1" "$T/replay.git"
check 13 "also when it held another commit" '[ "$RC" = 0 ] && [ "$(staging_of "$T/replay.git")" = "$BASE" ]'

# The same fixture with a patch for its base, made as a person makes one: with git diff.
git clone -q "$T/origin.git" "$T/patching"; git -C "$T/patching" checkout -q "$BASE"
echo patched >> "$T/patching/docs/plain.md"; echo 'echo patched' >> "$T/patching/scripts/greet.sh"
cp -R "$D1" "$T/patched"; git -C "$T/patching" diff > "$T/patched/base.patch"
all_of_checkout() { checkout_state; find "$P" -type f -exec cksum {} + | sort; }
before="$(all_of_checkout)"
push "$T/patched" "$T/replay.git"
PATCHED="$(staging_of "$T/replay.git")"
r() { git -C "$T/replay.git" "$@"; }
check 15 "ON12 a push with a patch names the base and the patched commit" \
  '[ "$OUT" = "PUSH=ok base=$BASE to=$T/replay.git patched=$PATCHED" ] && [ "$RC" = 0 ] || { echo "$OUT"; cat "$T/err"; false; }'
check 15 "ON12 it is one commit on top of the base, with the files of the patch" \
  '[ "$(r rev-parse staging^@)" = "$BASE" ] && [ "$(r diff --name-only staging^ staging | paste -sd" ")" = "docs/plain.md scripts/greet.sh" ] && [ "$(r show staging:docs/plain.md)" = "$(cat "$T/patching/docs/plain.md")" ]'
check 15 "ON12 its author, dates and message say nothing of a suite" \
  '[ "$(r log -1 --format="%an %ae %cn %ce %aI %cI %B" staging)" = "ci ci@example.invalid ci ci@example.invalid $(g log -1 --format="%cI %cI" "$BASE") chore: fixes that later commits made" ]'
check 15 "ON12 the checkout has no new object and no change" '[ "$before" = "$(all_of_checkout)" ]'
r update-ref refs/heads/staging "$BASE"
OUT="$(cd "$P" && GIT_AUTHOR_NAME=else GIT_COMMITTER_DATE="2020-01-01T00:00:00Z" bash "$HARVEST" --push "$T/patched" --to "$T/replay.git" 2>"$T/err")"
check 15 "ON12 a second push gives the same commit, whoever makes it" '[[ "$OUT" == *" patched=$PATCHED" ]] && [ "$(staging_of "$T/replay.git")" = "$PATCHED" ]'
push "$D1" "$T/replay.git"
check 15 "ON12 a folder without a patch prints the line without one" \
  '[ "$OUT" = "PUSH=ok base=$BASE to=$T/replay.git" ] && [ "$RC" = 0 ] && [ "$(staging_of "$T/replay.git")" = "$BASE" ]'
sed -i 's/^ /&not /' "$T/patched/base.patch"
r update-ref refs/heads/staging "$PATCHED"
push "$T/patched" "$T/replay.git"
check 15 "ON12 a patch that does not apply is refused, and the target keeps its commit" \
  '[ "$OUT" = "PUSH=refused reason=bad-patch" ] && [ "$RC" = 1 ] && [ "$(staging_of "$T/replay.git")" = "$PATCHED" ] || { echo "$OUT"; cat "$T/err"; false; }'
r update-ref refs/heads/staging "$BASE"

# A relative target is one folder for the check and for the push: the current folder's.
mkdir -p "$P/sub"
git init -q --bare "$P/sub/near.git"; git init -q --bare "$P/near.git"
OUT="$(cd "$P/sub" && bash "$HARVEST" --push "$D1" --to near.git 2>"$T/err")"
check 13 "a relative target is read from the current folder" \
  '[ "$OUT" = "PUSH=ok base=$BASE to=near.git" ] && [ "$(staging_of "$P/sub/near.git")" = "$BASE" ] && [ -z "$(git -C "$P/near.git" for-each-ref)" ]'
rm -rf "$P/sub" "$P/near.git"

# refused <reason> <folder> <target>
refused() { push "$2" "$3"; [ "$OUT" = "PUSH=refused reason=$1" ] && [ "$RC" = 1 ] || { echo "  $3: $OUT"; false; }; }
origin_before="$(git -C "$T/origin.git" for-each-ref)"
ln -s "$T/origin.git" "$T/link"
check 14 "refuses the checkout's own origin, given as a path" \
  'refused same-repository "$D1" "$T/origin.git" && refused same-repository "$D1" "../origin" && refused same-repository "$D1" "file://$T/origin.git/" && refused same-repository "$D1" "$T/link"'
check 14 "refuses the checkout itself" 'refused same-repository "$D1" "$P"'
export GIT_CONFIG_GLOBAL=/dev/null
check 14 "refuses the checkout's own origin, given as owner/name or an address" \
  'refused same-repository "$D1" acme/widgets && refused same-repository "$D1" Acme/Widgets && refused same-repository "$D1" git@github.com:acme/widgets.git && refused same-repository "$D1" https://github.com/acme/widgets/'
export GIT_CONFIG_GLOBAL="$T/gitconfig"
cp -R "$T/origin.git" "$T/renamed.git"
check 14 "refuses a repository that has the origin's refs under another name" 'refused same-repository "$D1" "$T/renamed.git"'
cp -R "$D1" "$T/lost"; sed -i 's/^BASE=.*/BASE=00000000000000000000000000000000000000ab/' "$T/lost/fixture.env"
check 14 "refuses a missing base" 'refused no-base "$T/lost" "$T/replay.git" && [ "$(staging_of "$T/replay.git")" = "$BASE" ]'
check 14 "the origin is untouched" '[ -d "$T/lost" ] && [ "$(git -C "$T/origin.git" for-each-ref)" = "$origin_before" ]'

echo "RESULT: $FAILED failed"
[ "$FAILED" -eq 0 ]
