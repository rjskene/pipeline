# cases-arms.sh — each check of the wrapper by itself (spec 6.8, WP6 case 7).
# Sourced by tests/test-next-gate.sh.

gate_project green
gate; next_check - "nothing blocks: the core is called and its green passed on" 'core green 0'
next_check - "the lock is verified in the issue's worktree" '[ "$(cat "$D/lock.log")" = "$W|verify 7" ]'
next_check - "the gate writes nothing to GitHub" '! grep -vE "^(pr (view|list)|issue view|api repos/acme/app/pulls/70/files) " "$D/gh.log"'
checks 7 "$GREEN" BLOCKED
gate; next_check - "a token of the core is passed on unchanged" 'core block-mergestate 1'
comments 7 "OWNER:$(verdict Flagged)"
gate; next_check - "a Flagged verdict by the owner is the core's to block" 'core block-verdict 1'

# --- 1. the lock
gate_project lock
lock 7 1 "LOCK=mismatch issue=#7 files=tests/a.sh"
gate; next_check WP6-7a "LOCK=mismatch: block-lock-mismatch" 'blocked block-lock-mismatch'
next_check - "the reason names the locked file" '[[ "$ERR" == *files=tests/a.sh* ]]'
lock 7 3 "LOCK=recheck issue=#7 files=tests/a.sh"
gate; next_check WP6-7b "LOCK=recheck: block-lock-recheck" 'blocked block-lock-recheck'
lock 7 4 "LOCK=error issue=#7 files=none"
gate; next_check WP6-7c "LOCK=error: block-lock-error" 'blocked block-lock-error'
lock 7 4 "LOCK=ok issue=#7 files=none"
gate; next_check - "LOCK=ok with a failing exit: block-lock-error" 'blocked block-lock-error'
lock 7 0 ""
gate; next_check - "no line from the lock script: block-lock-error" 'blocked block-lock-error'
lock 7 0 "LOCK=ok issue=#77 files=none"
gate; next_check - "a line for another issue: block-lock-error" 'blocked block-lock-error'
lock 7 0 "LOCK=fine issue=#7 files=none"
gate; next_check - "an unknown lock token: block-lock-error" 'blocked block-lock-error'
lock 7 0 "LOCK=ok issue=#7 files=none"
# The branch on origin holds a weaker test; the commit that restores it was not pushed.
restore() { echo weaker > "$W/file-7.txt"; git -C "$W" commit -qam "fix: x"; git -C "$W" push -q; echo 7 > "$W/file-7.txt"; git -C "$W" commit -qam "fix: restore"; }
restore
gate; next_check - "an unpushed commit that restores a locked test: block-lock-error" \
  'blocked block-lock-error && [ -s "$D/lock.log" ] && [[ "$ERR" == *"the worktree is at $(git -C "$W" rev-parse HEAD), feature/issue-7 on origin at $(git -C "$W" rev-parse HEAD~)"* ]]'
git -C "$W" push -q
gate; next_check - "once it is pushed the heads are equal, and the core is called" 'core green 0'
git -C "$W" remote set-url origin "$D/gone.git"
gate; next_check - "origin cannot be read: block-lock-error" 'blocked block-lock-error && [[ "$ERR" == *"origin could not be read"* ]]'
git -C "$W" remote set-url origin "$D/origin.git"
git -C "$W" push -q origin :feature/issue-7
gate; next_check - "the branch is not on origin: block-lock-error" 'blocked block-lock-error'
git -C "$W" push -q origin HEAD
next_gh_rule "$D" 'pr list *' 0 '[{"number":71}]'
gate; next_check - "the worktree's branch has another pull request: block-lock-error" \
  'blocked block-lock-error && [ ! -s "$D/lock.log" ]'
next_gh_rule "$D" 'pr list *' 1 'gh: no network'
gate; next_check - "the pull request list cannot be read: block-lock-error" 'blocked block-lock-error'
next_gh_rule "$D" 'pr list *' 0 '[{"number":70}]'
# late <token>: it blocks after the core was called.
late() { [ "$OUT" = "$1" ] && [ $RC -eq 1 ] && [ -s "$D/core.log" ] && [[ "$ERR" =~ "while the gate ran"|"on origin at" ]] || { echo "    got $RC: $OUT / $ERR"; false; }; }
# The review's example: a fork's branch of the same name. The lock, origin, the verdict and
# the checks are all fine.
echo fork > "$D/head-7"
gate; next_check - "the pull request is from a fork with the same branch name: block-lock-error" \
  'blocked block-lock-error && [[ "$ERR" == *"is from a fork"* ]] && [ ! -s "$D/sleep.log" ]'
echo unsaid > "$D/head-7"
gate; next_check - "GitHub does not say whether it is from a fork: block-lock-error" 'blocked block-lock-error'
OLD=1111111111111111111111111111111111111111
printf '%s\n' $OLD $OLD > "$D/head-7"
gate; next_check - "the pull request's head lags behind a push: read again, then the core is called" \
  'core green 0 && [ "$(xargs < "$D/sleep.log")" = "5 5" ]'
printf "$OLD\n%.0s" {1..20} > "$D/head-7"
gate; next_check - "the pull request stays at another commit: block-ci, which callers wait on" \
  'blocked block-ci && [[ "$ERR" == *"the pull request still at $OLD"* ]] && [ "$(wc -l < "$D/sleep.log")" -eq 11 ]'
printf '%s\n' fail fail fail > "$D/head-7"
gate; next_check - "the head cannot be read in three tries: block-ci" 'blocked block-ci && [[ "$ERR" == *"at unread"* ]]'
echo fail > "$D/head-7"
gate; next_check - "one failed read of the head is tried again after a pause" 'core green 0 && [ "$(xargs < "$D/sleep.log")" = 5 ]'
printf '%s\n' "" $OLD > "$D/head-7"
gate; next_check - "a late answer about the head after the core's green: block-ci" 'late block-ci'
printf '%s\n' "" fail fail fail > "$D/head-7"
gate; next_check - "the head cannot be read after the core's green: block-ci" 'late block-ci'
: > "$D/head-7"
git -C "$P" worktree remove --force "$W"
gate; next_check - "the worktree is gone: block-lock-error" 'blocked block-lock-error && [ ! -s "$D/lock.log" ]'

# --- 2. the author of the verdict
gate_project verdict
comments 7 "OWNER:$(verdict Flagged)" "NONE:$(verdict Approved)"
gate; next_check WP6-7d "the last evaluation is a stranger's: block-verdict-untrusted" 'blocked block-verdict-untrusted'
comments 7 "CONTRIBUTOR:$(verdict Approved)"
gate; next_check - "a contributor is not trusted" 'blocked block-verdict-untrusted'
comments 7 ":$(verdict Approved)"
gate; next_check - "an author without an association is not trusted" 'blocked block-verdict-untrusted'
comments 7 "MEMBER:$(verdict Approved)" "NONE:Nice work"
gate; next_check - "a stranger's other comment does not count, and a member is trusted" 'core green 0'
comments 7 "NONE:$(verdict Flagged)" "COLLABORATOR:$(verdict Approved)"
gate; next_check - "a collaborator's later evaluation is the one that counts" 'core green 0'
comments 7 "OWNER:Nice work"
gate; next_check - "no evaluation at all: no-verdict" 'blocked no-verdict'
next_gh_rule "$D" 'pr view 70 *--json comments *' 1 'gh: no network'
gate; next_check - "the comments cannot be read in three tries: block-ci, which callers wait on" \
  'blocked block-ci && [ "$(xargs < "$D/sleep.log")" = "5 5" ]'

# The core reads the pull request again by itself. meanwhile <commands>: what happens on
# GitHub just before it does.
meanwhile() { { declare -f next_gh_rule comments verdict; declare -p W; echo "$1"; } > "$D/on-core"; }
comments 7 "OWNER:$(verdict Approved)"
meanwhile 'comments 7 "OWNER:$(verdict Approved)" "NONE:$(verdict Approved)"'
gate; next_check - "a stranger's evaluation posted while the gate runs: block-verdict-untrusted" 'late block-verdict-untrusted'
comments 7 "OWNER:$(verdict Approved)"
meanwhile 'comments 7 "OWNER:$(verdict Approved)" "NONE:Nice work"'
gate; next_check - "another comment meanwhile changes nothing" 'core green 0'
rm -f "$D/on-core"
# after <commands>: what happens on GitHub once the core has answered.
after() { { declare -f next_gh_rule comments verdict; echo "$1"; } > "$D/after-core"; }
for change in 'comments 7 "MEMBER:$(verdict Approved)"' 'ID=x comments 7 "OWNER:$(verdict Approved)"' \
  'comments 7 "OWNER:$(verdict Approved) edited"' 'comments 7'; do
  comments 7 "OWNER:$(verdict Approved)"; after "$change"
  gate; next_check - "after the core's green the evaluation is not the same: ${change//\"/}" 'late block-verdict-untrusted'
done
comments 7 "OWNER:$(verdict Approved)"; after 'next_gh_rule "$D" "pr view 70 *--json comments *" 1 "gh: no network"'
gate; next_check - "the comments cannot be read again after the core's green: block-ci" 'late block-ci'
# Posted for the core to read, and deleted again before the gate looks.
comments 7 "OWNER:$(verdict Flagged)"
meanwhile 'comments 7 "OWNER:$(verdict Flagged)" "NONE:$(verdict Approved)"'
after 'comments 7 "OWNER:$(verdict Flagged)"'
gate; next_check - "a stranger's Approved that is gone again does not cover for a Flagged" 'late block-verdict-untrusted'
rm -f "$D/on-core" "$D/after-core"
gate NO_VERDICT=1; next_check - "NO_VERDICT from the environment does not skip the verdict" 'core block-verdict 1'
comments 7 "OWNER:$(verdict Approved)"
meanwhile 'git -C "$W" commit -q --allow-empty -m "feat: more"; git -C "$W" push -q'
gate; next_check - "a commit pushed while the gate runs: block-lock-error" 'late block-lock-error'
git -C "$W" reset -q --hard HEAD~1; git -C "$W" push -qf
meanwhile 'at="$(git -C "$W" rev-parse HEAD)"; git -C "$W" commit -q --allow-empty -m "feat: more"; git -C "$W" push -q; echo "$at" > "$D/head-7"'
gate; next_check - "... also while GitHub still shows the commit before it" 'late block-lock-error'
rm -f "$D/on-core"

# --- 3. the checks on the head
gate_project ci
checks 7 '[]'
gate; next_check WP6-7e "no check on the head: block-no-ci" 'blocked block-no-ci'
next_check - "an empty list is read 12 times, 5 seconds apart" \
  '[ "$(grep -c statusCheckRollup "$D/gh.log")" -eq 12 ] && [ "$(sort "$D/sleep.log" | uniq -c | xargs)" = "11 5" ]'
gate PIPELINE_MERGEABILITY_POLL_MAX=3 PIPELINE_MERGEABILITY_POLL_SECS=0
next_check - "the core's poll settings bound the reads" \
  'blocked block-no-ci && [ "$(grep -c statusCheckRollup "$D/gh.log")" -eq 3 ] && [ "$(sort "$D/sleep.log" | uniq -c | xargs)" = "2 0" ]'
gate PIPELINE_MERGEABILITY_POLL_MAX=many
next_check - "a poll limit that is no number ends the reads" 'blocked block-no-ci'
{ declare -f next_gh_rule checks; printf 'GREEN=%q\n' "$GREEN"; echo '[ "$(wc -l < "$D/sleep.log")" -lt 2 ] || checks 7 "$GREEN"'; } > "$D/on-sleep"
gate; next_check - "a check that registers late is waited for" 'core green 0 && [ "$(wc -l < "$D/sleep.log")" -eq 2 ]'
: > "$D/on-sleep"
next_gh_rule "$D" 'pr view 70 *--json statusCheckRollup*' 1 'gh: no network'
gate; next_check - "the checks cannot be read: block-no-ci" 'blocked block-no-ci'
checks 7 '[{"context":"ci/legacy","state":"FAILURE"}]'
gate; next_check - "a commit status counts as a check, and the core judges it" 'core block-ci 1'

# --- 4. the browser suite
gate_project browser
BROWSER=('PIPELINE_NEXT_BROWSER_SURFACE="true"' 'PIPELINE_NEXT_BROWSER_CI_CHECK="e2e suite"')
config "${BROWSER[@]}"
OK="$(check tests SUCCESS)"
gate; next_check WP6-7f "the browser check did not run: block-browser-ci" 'blocked block-browser-ci'
for c in FAILURE SKIPPED CANCELLED; do
  checks 7 "[$OK,$(check "e2e suite" $c)]"
  gate; next_check - "the browser check ended $c: block-browser-ci" 'blocked block-browser-ci'
done
checks 7 "[$(check tests ""),$(check "e2e suite" FAILURE)]"
gate; next_check - "it failed while another check runs: block-browser-ci" 'blocked block-browser-ci'
checks 7 "[$OK,$(check "e2e suite" "")]"
gate; next_check - "it is still running: block-ci, which the merge loop waits on" 'blocked block-ci'
checks 7 "[$(check tests "")]"
gate; next_check - "it has not started and another check runs: block-ci" 'blocked block-ci'
checks 7 "[$OK,$(check "e2e suite" FAILURE),$(check "e2e suite" SUCCESS)]"
gate; next_check - "a rerun that succeeded counts" 'core green 0'
checks 7 "[$OK,$(check "e2e suite" SUCCESS),$(check "e2e suite" FAILURE)]"
gate; next_check - "a rerun that failed counts" 'blocked block-browser-ci'
checks 7 "$GREEN"
gate PIPELINE_REPO=acme/app PIPELINE_BASE_BRANCH=staging
next_check - "the settings come from the config when the caller has only the repository and the base" 'blocked block-browser-ci'
gate PIPELINE_NEXT_BROWSER_CI_CHECK=
next_check - "a value in the environment wins over the config, also an empty one" 'core green 0'
config "${BROWSER[1]}"
gate; next_check - "no browser surface: the check is not asked for" 'core green 0'

# --- the order
gate_project order; config "${BROWSER[@]}"
lock 7 1 "LOCK=mismatch issue=#7 files=a"; comments 7 "NONE:$(verdict Approved)"; checks 7 '[]' DIRTY
SEEN=""
gate; SEEN+="$OUT "; lock 7 0 "LOCK=ok issue=#7 files=none"
gate; SEEN+="$OUT "; comments 7 "OWNER:$(verdict Approved)"
gate; SEEN+="$OUT "; checks 7 "[$OK]" DIRTY
gate; SEEN+="$OUT "; checks 7 "[$OK,$(check "e2e suite" SUCCESS)]" DIRTY
gate; SEEN+="$OUT"
next_check - "with everything wrong the checks answer in the spec's order, the core last" \
  '[ "$SEEN" = "block-lock-mismatch block-verdict-untrusted block-no-ci block-browser-ci block-mergestate" ]'
