#!/bin/bash
set -uo pipefail
#
# tests/test-fullsend-merge-rebase.sh — scripts/fullsend-merge-rebase.sh (#1536):
# the deterministic merge-time rebase. One stdout line REBASE=skip|done|conflict|dirty|error
# [FILES=<csv> HEAD=<pre-rebase-sha>], exit 0 on every decision; refuses the
# main checkout (exit 2).
#
#   S1 no overlap + MERGEABLE/CLEAN        -> REBASE=skip, HEAD unchanged
#   S2 different hunks of f.txt both sides -> REBASE=done, pushed, base ancestor
#   S3 same line both sides                -> REBASE=conflict FILES=f.txt HEAD=<H0>, clean abort
#   S4 worktree-dir is the main checkout   -> exit 2, no mutation
#   S5 --help exit 0; no args exit 2
#   S5b --no-gh default view is MERGEABLE/CLEAN
#   S7 two-commit branch conflicting in f.txt AND g.txt -> FILES=f.txt,g.txt HEAD=<H0>
#      (the rebase stops on commit 1; merge-tree surfaces the second path)
#   S8 rebase needed + modified tracked file -> REBASE=dirty FILES=pipeline.config
#      HEAD=<H0>; HEAD, remote tip and the unstaged edit untouched (no stash)
#   S9 rebase needed + only an untracked file -> REBASE=done (untracked ignored)
#   S10 git refuses the rebase (git shim, no rebase in progress)
#      -> REBASE=error REASON=<first stderr line>; no rebase --abort
#   S11 --onto <sibling-tip> on a clean stack -> REBASE=done, sibling ancestor,
#       origin feature/x == HEAD
#   S12 --onto <ref> already contained in HEAD -> REBASE=skip, no push
#   S13 --onto <base-sha> --from <Y> on a branch stacked over Y -> REBASE=done,
#       Y's commits dropped, own change kept
#   S14 --onto <sibling-tip> editing the same line -> REBASE=conflict FILES=f.txt
#       HEAD=<H0>, clean abort
#   S15 --onto rebases even when the check would say skip (MERGEABLE/CLEAN)
#   S16 --from without --onto -> usage exit 2
#   S17 PR into next, overlap with main only -> REBASE=skip
#   S18 PR into next, overlap with next -> REBASE=done onto origin/next; main's own
#       commit is not in the history
#   S19 --no-gh, no baseRefName: .claude/base-branch gives next, no gh call
#   S20 any other base -> PIPELINE_BASE_BRANCH, as before
#   S21 origin/next missing -> REBASE=error, nothing rebased or pushed
#   S22 live PR base wins over a stale .claude/base-branch; one gh call
#   S23 the rebase check dies before it chose a base -> REBASE=error
#
# Fixtures: a bare origin, a main checkout (git_init_sandbox) and a feature
# checkout via `git worktree add`. Runs with --no-gh + REBASE_CHECK_VIEW_JSON; a
# failing `gh` stub proves no network call is made.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/scripts/fullsend-merge-rebase.sh"
# shellcheck source=tests/_lib/git-sandbox.sh
source "$ROOT/tests/_lib/git-sandbox.sh"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo ""; echo "-- $1 --"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"
cat > "$TMP/bin/gh" <<'STUB'
#!/bin/bash
echo "gh stub: unexpected call: $*" >&2
touch "${GH_CALLED_MARK:-/dev/null}"
exit 99
STUB
chmod +x "$TMP/bin/gh"

# Identity for the script's own rebase (committer) as well as fixture commits.
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t.t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t.t
unset PIPELINE_NEXT_BRANCH
export PIPELINE_BASE_BRANCH=main
export PIPELINE_REPO=fake/repo
export GH_CALLED_MARK="$TMP/gh-called"
export REBASE_CHECK_VIEW_JSON='{"mergeable":"MERGEABLE","mergeStateStatus":"CLEAN"}'

# make_fixture <name> <base-edit> <feature-edit>
#   f.txt has 10 lines; <base-edit>/<feature-edit> are sed scripts applied on
#   main (pushed after the feature branch is cut) and on the feature branch.
#   Empty <base-edit> edits g.txt on main instead (no overlap).
make_fixture() {
  local name="$1" base_edit="$2" feat_edit="$3"
  local d="$TMP/$name"
  mkdir -p "$d/main"
  git init -q --bare "$d/origin.git"
  git_init_sandbox "$d/main"
  git -C "$d/main" checkout -q -b main
  seq 1 10 > "$d/main/f.txt"; printf 'g\n' > "$d/main/g.txt"
  git -C "$d/main" add f.txt g.txt
  git -C "$d/main" commit -q -m base
  git -C "$d/main" remote add origin "$d/origin.git"
  git -C "$d/main" push -q origin main 2>/dev/null
  git -C "$d/main" worktree add -q -b feature/x "$d/wt" main 2>/dev/null
  sed -i "$feat_edit" "$d/wt/f.txt"
  git -C "$d/wt" commit -q -am feature
  git -C "$d/wt" push -q -u origin feature/x 2>/dev/null
  if [ -n "$base_edit" ]; then
    sed -i "$base_edit" "$d/main/f.txt"
  else
    printf 'g2\n' >> "$d/main/g.txt"
  fi
  git -C "$d/main" commit -q -am "base edit"
  git -C "$d/main" push -q origin main 2>/dev/null
}

run() { # <args...> -> $TMP/out (stdout), $TMP/err (stderr), RC
  RC=0
  env PATH="$TMP/bin:$PATH" bash "$SCRIPT" "$@" > "$TMP/out" 2> "$TMP/err" || RC=$?
}

scenario "S1: no overlap + MERGEABLE/CLEAN -> REBASE=skip"
make_fixture s1 "" 's/^2$/two/'
H0=$(git -C "$TMP/s1/wt" rev-parse HEAD)
run --no-gh "$TMP/s1/wt" 101
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=skip" ] \
   && [ "$(git -C "$TMP/s1/wt" rev-parse HEAD)" = "$H0" ]; then
  pass_msg "stdout exactly REBASE=skip, HEAD unchanged"
else
  fail_msg "S1 rc=$RC out=[$(cat "$TMP/out")] err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S2: different hunks of f.txt -> REBASE=done"
make_fixture s2 's/^9$/nine/' 's/^2$/two/'
run --no-gh "$TMP/s2/wt" 102
LOCAL=$(git -C "$TMP/s2/wt" rev-parse HEAD)
REMOTE=$(git -C "$TMP/s2/wt" ls-remote origin refs/heads/feature/x | cut -f1)
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=done" ] \
   && [ "$LOCAL" = "$REMOTE" ] \
   && git -C "$TMP/s2/wt" merge-base --is-ancestor origin/main HEAD; then
  pass_msg "rebased onto origin/main and pushed (origin feature == HEAD)"
else
  fail_msg "S2 rc=$RC out=[$(cat "$TMP/out")] local=$LOCAL remote=$REMOTE err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S3: same line both sides -> REBASE=conflict FILES=f.txt"
make_fixture s3 's/^5$/base-five/' 's/^5$/feat-five/'
H0=$(git -C "$TMP/s3/wt" rev-parse HEAD)
run --no-gh "$TMP/s3/wt" 103
GD=$(git -C "$TMP/s3/wt" rev-parse --absolute-git-dir)
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=conflict FILES=f.txt HEAD=$H0" ] \
   && [ "$(git -C "$TMP/s3/wt" rev-parse HEAD)" = "$H0" ] \
   && [ -z "$(git -C "$TMP/s3/wt" status --porcelain)" ] \
   && [ ! -d "$GD/rebase-merge" ] && [ ! -d "$GD/rebase-apply" ]; then
  pass_msg "conflict reported, rebase aborted, worktree clean"
else
  fail_msg "S3 rc=$RC out=[$(cat "$TMP/out")] err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S4: main checkout refused (exit 2, no mutation)"
H0=$(git -C "$TMP/s3/main" rev-parse HEAD)
run --no-gh "$TMP/s3/main" 104
if [ "$RC" -eq 2 ] && grep -qF 'refusing' "$TMP/err" \
   && [ "$(git -C "$TMP/s3/main" rev-parse HEAD)" = "$H0" ] \
   && [ -z "$(git -C "$TMP/s3/main" status --porcelain)" ]; then
  pass_msg "main checkout -> exit 2 'refusing', untouched"
else
  fail_msg "S4 rc=$RC err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S5: --help exit 0; no args exit 2"
run --help; H_RC=$RC
run; N_RC=$RC
if [ "$H_RC" -eq 0 ] && [ "$N_RC" -eq 2 ]; then
  pass_msg "--help rc 0, no args rc 2"
else
  fail_msg "S5 help rc=$H_RC noargs rc=$N_RC"
fi

scenario "S5b: --no-gh with REBASE_CHECK_VIEW_JSON unset defaults to MERGEABLE/CLEAN"
RC=0
env -u REBASE_CHECK_VIEW_JSON PATH="$TMP/bin:$PATH" bash "$SCRIPT" --no-gh "$TMP/s1/wt" 101 > "$TMP/out" 2> "$TMP/err" || RC=$?
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=skip" ] && grep -qF 'MERGE_STATE=CLEAN' "$TMP/err"; then
  pass_msg "default view is MERGEABLE/CLEAN"
else
  fail_msg "S5b rc=$RC out=[$(cat "$TMP/out")] err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S6: --no-gh made no gh call"
if [ ! -e "$GH_CALLED_MARK" ]; then
  pass_msg "gh never invoked"
else
  fail_msg "gh stub was invoked under --no-gh"
fi

scenario "S7: two commits conflicting in two files -> FILES=f.txt,g.txt"
d="$TMP/s7"
mkdir -p "$d/main"
git init -q --bare "$d/origin.git"
git_init_sandbox "$d/main"
git -C "$d/main" checkout -q -b main
seq 1 10 > "$d/main/f.txt"; printf 'g\n' > "$d/main/g.txt"
git -C "$d/main" add f.txt g.txt
git -C "$d/main" commit -q -m base
git -C "$d/main" remote add origin "$d/origin.git"
git -C "$d/main" push -q origin main 2>/dev/null
git -C "$d/main" worktree add -q -b feature/x "$d/wt" main 2>/dev/null
sed -i 's/^5$/feat-five/' "$d/wt/f.txt"
git -C "$d/wt" commit -q -am "feature f"
sed -i '1s/.*/feat-g/' "$d/wt/g.txt"
git -C "$d/wt" commit -q -am "feature g"
git -C "$d/wt" push -q -u origin feature/x 2>/dev/null
sed -i 's/^5$/base-five/' "$d/main/f.txt"
sed -i '1s/.*/base-g/' "$d/main/g.txt"
git -C "$d/main" commit -q -am "base edit"
git -C "$d/main" push -q origin main 2>/dev/null
H0=$(git -C "$d/wt" rev-parse HEAD)
run --no-gh "$d/wt" 107
GD=$(git -C "$d/wt" rev-parse --absolute-git-dir)
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=conflict FILES=f.txt,g.txt HEAD=$H0" ] \
   && [ "$(git -C "$d/wt" rev-parse HEAD)" = "$H0" ] \
   && [ -z "$(git -C "$d/wt" status --porcelain)" ] \
   && [ ! -d "$GD/rebase-merge" ] && [ ! -d "$GD/rebase-apply" ]; then
  pass_msg "both conflicting paths listed, rebase aborted, worktree clean"
else
  fail_msg "S7 rc=$RC out=[$(cat "$TMP/out")] err=[$(tr '\n' ' ' < "$TMP/err")]"
fi


scenario "S8: rebase needed + modified tracked file -> REBASE=dirty, untouched"
make_fixture s8 's/^9$/nine/' 's/^2$/two/'
d="$TMP/s8"
printf 'X=1\n' > "$d/wt/pipeline.config"
git -C "$d/wt" add pipeline.config
git -C "$d/wt" commit -q -m "tracked config"
git -C "$d/wt" push -q origin feature/x 2>/dev/null
H0=$(git -C "$d/wt" rev-parse HEAD)
R0=$(git -C "$d/wt" ls-remote origin refs/heads/feature/x | cut -f1)
printf 'Y=2\n' >> "$d/wt/pipeline.config"
run --no-gh "$d/wt" 108
R1=$(git -C "$d/wt" ls-remote origin refs/heads/feature/x | cut -f1)
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=dirty FILES=pipeline.config HEAD=$H0" ] \
   && [ "$(git -C "$d/wt" rev-parse HEAD)" = "$H0" ] \
   && [ "$R1" = "$R0" ] \
   && [ "$(git -C "$d/wt" status --porcelain)" = " M pipeline.config" ]; then
  pass_msg "dirty reported, HEAD/remote unchanged, edit not stashed"
else
  fail_msg "S8 rc=$RC out=[$(cat "$TMP/out")] status=[$(git -C "$d/wt" status --porcelain)] err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S9: rebase needed + only an untracked file -> REBASE=done"
make_fixture s9 's/^9$/nine/' 's/^2$/two/'
printf 'tmp\n' > "$TMP/s9/wt/scratch.tmp"
run --no-gh "$TMP/s9/wt" 109
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=done" ]; then
  pass_msg "untracked files do not block the rebase"
else
  fail_msg "S9 rc=$RC out=[$(cat "$TMP/out")] err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S10: git refuses the rebase (no rebase in progress) -> REBASE=error"
make_fixture s10 's/^9$/nine/' 's/^2$/two/'
d="$TMP/s10"
REAL_GIT=$(command -v git)
mkdir -p "$TMP/shim"
cat > "$TMP/shim/git" <<SHIM
#!/bin/bash
printf '%s\n' "\$*" >> "$TMP/shim.log"
is_rebase=0
for w in "\$@"; do
  [ "\$w" = rebase ] && is_rebase=1
  [ "\$w" = --abort ] && is_rebase=0 && break
done
if [ "\$is_rebase" = 1 ]; then
  echo "fatal: simulated refusal" >&2
  exit 128
fi
exec "$REAL_GIT" "\$@"
SHIM
chmod +x "$TMP/shim/git"
H0=$(git -C "$d/wt" rev-parse HEAD)
R0=$(git -C "$d/wt" ls-remote origin refs/heads/feature/x | cut -f1)
RC=0
env PATH="$TMP/shim:$TMP/bin:$PATH" bash "$SCRIPT" --no-gh "$d/wt" 110 > "$TMP/out" 2> "$TMP/err" || RC=$?
R1=$(git -C "$d/wt" ls-remote origin refs/heads/feature/x | cut -f1)
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=error REASON=fatal: simulated refusal" ] \
   && ! grep -qF -- '--abort' "$TMP/shim.log" \
   && [ "$(git -C "$d/wt" rev-parse HEAD)" = "$H0" ] \
   && [ "$R1" = "$R0" ]; then
  pass_msg "refused rebase reported as error, no abort, branch untouched"
else
  fail_msg "S10 rc=$RC out=[$(cat "$TMP/out")] log=[$(tr '\n' ' ' < "$TMP/shim.log")] err=[$(tr '\n' ' ' < "$TMP/err")]"
fi
# add_sibling <name> <sed-edit> — a feature/y worktree off main's first commit
# with one commit on f.txt, pushed to origin; prints nothing, sets Y.
add_sibling() {
  local d="$TMP/$1"
  git -C "$d/main" worktree add -q -b feature/y "$d/wty" main~1 2>/dev/null
  sed -i "$2" "$d/wty/f.txt"
  git -C "$d/wty" commit -q -am sibling
  git -C "$d/wty" push -q -u origin feature/y 2>/dev/null
  Y=$(git -C "$d/wty" rev-parse HEAD)
}

scenario "S11: --onto <sibling-tip> on a clean stack -> REBASE=done"
make_fixture s11 "" 's/^2$/two/'
add_sibling s11 's/^9$/nine/'
d="$TMP/s11"
run --no-gh --onto "$Y" "$d/wt" 111
LOCAL=$(git -C "$d/wt" rev-parse HEAD)
REMOTE=$(git -C "$d/wt" ls-remote origin refs/heads/feature/x | cut -f1)
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=done" ] \
   && git -C "$d/wt" merge-base --is-ancestor "$Y" HEAD \
   && [ "$LOCAL" = "$REMOTE" ]; then
  pass_msg "stacked onto the sibling tip and pushed (origin feature/x == HEAD)"
else
  fail_msg "S11 rc=$RC out=[$(cat "$TMP/out")] local=$LOCAL remote=$REMOTE err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S12: --onto <ref> already in HEAD -> REBASE=skip, no push"
make_fixture s12 "" 's/^2$/two/'
d="$TMP/s12"
H0=$(git -C "$d/wt" rev-parse HEAD)
R0=$(git -C "$d/wt" ls-remote origin refs/heads/feature/x | cut -f1)
run --no-gh --onto "$(git -C "$d/wt" rev-parse HEAD~1)" "$d/wt" 112
R1=$(git -C "$d/wt" ls-remote origin refs/heads/feature/x | cut -f1)
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=skip" ] \
   && [ "$(git -C "$d/wt" rev-parse HEAD)" = "$H0" ] && [ "$R1" = "$R0" ]; then
  pass_msg "already on the ref: skip, HEAD and origin unchanged"
else
  fail_msg "S12 rc=$RC out=[$(cat "$TMP/out")] err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S13: --onto <base-sha> --from <Y> drops Y's commits"
make_fixture s13 "" 's/^2$/two/'
add_sibling s13 's/^9$/nine/'
d="$TMP/s13"
git -C "$d/wt" rebase -q "$Y" >/dev/null 2>&1
git -C "$d/wt" push -q --force-with-lease origin HEAD 2>/dev/null
BASE_SHA=$(git -C "$d/main" rev-parse main)
run --no-gh --onto "$BASE_SHA" --from "$Y" "$d/wt" 113
LOCAL=$(git -C "$d/wt" rev-parse HEAD)
REMOTE=$(git -C "$d/wt" ls-remote origin refs/heads/feature/x | cut -f1)
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=done" ] \
   && ! git -C "$d/wt" merge-base --is-ancestor "$Y" HEAD \
   && git -C "$d/wt" merge-base --is-ancestor "$BASE_SHA" HEAD \
   && [ "$(sed -n 2p "$d/wt/f.txt")" = two ] && [ "$(sed -n 9p "$d/wt/f.txt")" = 9 ] \
   && [ "$LOCAL" = "$REMOTE" ]; then
  pass_msg "un-stacked: Y dropped, own change kept, pushed"
else
  fail_msg "S13 rc=$RC out=[$(cat "$TMP/out")] f=[$(tr '\n' ' ' < "$d/wt/f.txt")] err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S14: --onto a sibling editing the same line -> REBASE=conflict FILES=f.txt"
make_fixture s14 "" 's/^2$/two/'
add_sibling s14 's/^2$/sib-two/'
d="$TMP/s14"
H0=$(git -C "$d/wt" rev-parse HEAD)
run --no-gh --onto "$Y" "$d/wt" 114
GD=$(git -C "$d/wt" rev-parse --absolute-git-dir)
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=conflict FILES=f.txt HEAD=$H0" ] \
   && [ "$(git -C "$d/wt" rev-parse HEAD)" = "$H0" ] \
   && [ -z "$(git -C "$d/wt" status --porcelain)" ] \
   && [ ! -d "$GD/rebase-merge" ] && [ ! -d "$GD/rebase-apply" ]; then
  pass_msg "stack conflict reported, rebase aborted, worktree clean"
else
  fail_msg "S14 rc=$RC out=[$(cat "$TMP/out")] err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S15: --onto bypasses the rebase check (MERGEABLE/CLEAN still rebases)"
make_fixture s15 "" 's/^2$/two/'
add_sibling s15 's/^9$/nine/'
d="$TMP/s15"
run --no-gh "$d/wt" 115
NOONTO=$(cat "$TMP/out")
REBASE_CHECK_VIEW_JSON='{"mergeable":"MERGEABLE","mergeStateStatus":"CLEAN"}' run --no-gh --onto "$Y" "$d/wt" 115
if [ "$NOONTO" = "REBASE=skip" ] && [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=done" ] \
   && git -C "$d/wt" merge-base --is-ancestor "$Y" HEAD; then
  pass_msg "check says skip, --onto still stacks (the stack decides)"
else
  fail_msg "S15 no-onto=[$NOONTO] rc=$RC out=[$(cat "$TMP/out")] err=[$(tr '\n' ' ' < "$TMP/err")]"
fi

scenario "S16: --from without --onto -> usage exit 2"
run --no-gh --from "$Y" "$TMP/s15/wt" 116
[ "$RC" -eq 2 ] && pass_msg "--from alone rc 2" || fail_msg "S16 rc=$RC"

# make_next_fixture <name> <next-edit>: a branch `next` cut from main, and
# feature/x cut from next (changes line 2 of f.txt). Then main changes line 9 of
# f.txt, and next gets <next-edit> on f.txt (empty: it changes g.txt).
# Sets d, H0 (feature tip), M (main's own commit), NX (next's tip).
make_next_fixture() {
  d="$TMP/$1"
  mkdir -p "$d/main"
  git init -q --bare "$d/origin.git"
  git_init_sandbox "$d/main"
  git -C "$d/main" checkout -q -b main
  seq 1 10 > "$d/main/f.txt"; printf 'g\n' > "$d/main/g.txt"
  git -C "$d/main" add f.txt g.txt
  git -C "$d/main" commit -q -m base
  git -C "$d/main" remote add origin "$d/origin.git"
  git -C "$d/main" branch next
  git -C "$d/main" worktree add -q -b feature/x "$d/wt" next 2>/dev/null
  sed -i 's/^2$/two/' "$d/wt/f.txt"
  git -C "$d/wt" commit -q -am feature
  sed -i 's/^9$/nine/' "$d/main/f.txt"
  git -C "$d/main" commit -q -am "main edit"
  git -C "$d/main" checkout -q next
  if [ -n "$2" ]; then sed -i "$2" "$d/main/f.txt"; else printf 'g2\n' >> "$d/main/g.txt"; fi
  git -C "$d/main" commit -q -am "next edit"
  git -C "$d/main" push -q origin main next feature/x 2>/dev/null
  mkdir -p "$d/wt/.claude"
  H0=$(git -C "$d/wt" rev-parse HEAD)
  M=$(git -C "$d/main" rev-parse main)
  NX=$(git -C "$d/main" rev-parse next)
}
has_commit() { git -C "$d/wt" merge-base --is-ancestor "$1" HEAD; }
remote_tip() { git -C "$d/wt" ls-remote origin refs/heads/feature/x | cut -f1; }
view_for() { printf '{"mergeable":"MERGEABLE","mergeStateStatus":"CLEAN","baseRefName":"%s"}' "$1"; }
state() { echo "rc=$RC out=[$(cat "$TMP/out")] err=[$(tr '\n' ' ' < "$TMP/err")]"; }

scenario "S17: PR into next, overlap with main only -> REBASE=skip"
make_next_fixture s17 ""
REBASE_CHECK_VIEW_JSON="$(view_for next)" run --no-gh "$d/wt" 117
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=skip" ] && grep -q 'OVERLAP=none' "$TMP/err" \
   && [ "$(git -C "$d/wt" rev-parse HEAD)" = "$H0" ] && [ "$(remote_tip)" = "$H0" ]; then
  pass_msg "main's change to the same file is not an overlap for a next PR"
else
  fail_msg "S17 $(state)"
fi

scenario "S18: PR into next, overlap with next -> rebased onto origin/next"
make_next_fixture s18 's/^6$/six/'
REBASE_CHECK_VIEW_JSON="$(view_for next)" run --no-gh "$d/wt" 118
if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=done" ] \
   && has_commit "$NX" && ! has_commit "$M" \
   && [ "$(remote_tip)" = "$(git -C "$d/wt" rev-parse HEAD)" ]; then
  pass_msg "next is in the history, main's own commit is not, pushed"
else
  fail_msg "S18 $(state)"
fi

scenario "S19: --no-gh and no baseRefName: .claude/base-branch gives the base"
make_next_fixture s19 's/^6$/six/'
echo next > "$d/wt/.claude/base-branch"
rm -f "$GH_CALLED_MARK"
run --no-gh "$d/wt" 119
if [ "$(cat "$TMP/out")" = "REBASE=done" ] && has_commit "$NX" && ! has_commit "$M"; then
  pass_msg "rebased onto origin/next"
else
  fail_msg "S19 $(state)"
fi
[ ! -e "$GH_CALLED_MARK" ] && pass_msg "gh never invoked" || fail_msg "S19 gh was invoked"
make_next_fixture s19b 's/^6$/six/'
echo integration > "$d/wt/.claude/base-branch"
git -C "$d/main" push -q origin next:integration 2>/dev/null
PIPELINE_NEXT_BRANCH=integration run --no-gh "$d/wt" 119
if [ "$(cat "$TMP/out")" = "REBASE=done" ] && has_commit "$NX" && ! has_commit "$M"; then
  pass_msg "PIPELINE_NEXT_BRANCH names the branch"
else
  fail_msg "S19 PIPELINE_NEXT_BRANCH $(state)"
fi

scenario "S20: any other base -> PIPELINE_BASE_BRANCH"
for c in live-main live-other file-other none; do
  make_next_fixture "s20-$c" ""
  case "$c" in
    live-main)  v=$(view_for main) ;;
    live-other) v=$(view_for feature/y) ;;
    *)          v="$REBASE_CHECK_VIEW_JSON" ;;
  esac
  [ "$c" = file-other ] && echo feature/y > "$d/wt/.claude/base-branch"
  REBASE_CHECK_VIEW_JSON="$v" run --no-gh "$d/wt" 120
  if [ "$RC" -eq 0 ] && [ "$(cat "$TMP/out")" = "REBASE=done" ] && has_commit "$M"; then
    pass_msg "$c: rebased onto origin/main"
  else
    fail_msg "S20 $c $(state)"
  fi
done

scenario "S21: origin/next missing -> nothing rebased"
make_next_fixture s21 's/^6$/six/'
git -C "$d/main" push -q origin :next 2>/dev/null
REBASE_CHECK_VIEW_JSON='{"mergeable":"CONFLICTING","mergeStateStatus":"DIRTY","baseRefName":"next"}' run --no-gh "$d/wt" 121
if [ "$RC" -eq 0 ] && grep -q '^REBASE=error REASON=.*origin/next' "$TMP/out" \
   && [ "$(git -C "$d/wt" rev-parse HEAD)" = "$H0" ] && [ "$(remote_tip)" = "$H0" ]; then
  pass_msg "REBASE=error, branch and remote unchanged"
else
  fail_msg "S21 $(state)"
fi

scenario "S22: the live PR base wins over .claude/base-branch"
make_next_fixture s22 's/^6$/six/'
echo main > "$d/wt/.claude/base-branch"
mkdir -p "$TMP/ghview"
printf '#!/bin/bash\necho "$*" >> "%s"\necho %s\n' "$TMP/ghview.log" "'$(view_for next)'" > "$TMP/ghview/gh"
chmod +x "$TMP/ghview/gh"
RC=0
env -u REBASE_CHECK_VIEW_JSON PATH="$TMP/ghview:$PATH" bash "$SCRIPT" "$d/wt" 122 > "$TMP/out" 2> "$TMP/err" || RC=$?
if [ "$(cat "$TMP/out")" = "REBASE=done" ] && has_commit "$NX" && ! has_commit "$M" \
   && [ "$(wc -l < "$TMP/ghview.log")" -eq 1 ]; then
  pass_msg "baseRefName=next used, one gh call"
else
  fail_msg "S22 $(state)"
fi

scenario "S23: the rebase check dies before it chose a base -> REBASE=error"
make_next_fixture s23 's/^6$/six/'
mkdir -p "$TMP/scripts"
cp "$SCRIPT" "$TMP/scripts/"
printf '#!/bin/bash\nexit 1\n' > "$TMP/scripts/evaluate-issue-pr-rebase-check.sh"
RC=0
bash "$TMP/scripts/fullsend-merge-rebase.sh" --no-gh "$d/wt" 123 > "$TMP/out" 2> "$TMP/err" || RC=$?
if [ "$RC" -eq 0 ] && grep -q '^REBASE=error REASON=' "$TMP/out" && [ "$(git -C "$d/wt" rev-parse HEAD)" = "$H0" ]; then
  pass_msg "no base named, nothing rebased"
else
  fail_msg "S23 $(state)"
fi

echo ""
echo "=============================="
echo "  PASS: $PASS   FAIL: $FAIL"
echo "=============================="
[ "$FAIL" -eq 0 ]
