#!/bin/bash
# scripts/cleanup-worktree.sh after a pull request that was closed without a merge:
# the issue is closed as "not planned" or left open, and never marked as merged,
# unless another pull request did the work. Stubs for git and gh on PATH, as in
# tests/test-cleanup-worktree-refs-only.sh. The gh stub runs the script's own --jq
# filters on its JSON, and fails `pr view` for a number that is no pull request.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/cleanup-worktree.sh"

T="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$T"' EXIT
export FIX="$T/fix" GH_LOG="$T/fix/gh.log"
mkdir -p "$T/bin"

cat > "$T/bin/git" <<'STUB'
#!/bin/bash
[ "$1" != -C ] || shift 2
case "$1 $2" in
  "worktree list") echo "$FIX/proj/wt-42-foo  abc123 [feature/foo]" ;;
  "worktree remove"|"push origin"|"branch -D") echo "git $*" >> "$GH_LOG" ;;
  "rev-parse "*) echo feature/foo ;;
esac
STUB
cat > "$T/bin/gh" <<'STUB'
#!/bin/bash
echo "gh $*" >> "$GH_LOG"
call="$1 $2 $3" json="" filter="" state=""
while [ $# -gt 0 ]; do
  case "$1" in --json) json="$2" ;; --jq) filter="$2" ;; --state) state="$2" ;; esac
  shift
done
case "$call" in
  "pr list "*)
    case "$state $json" in
      "merged number") jq -n --argjson n "$(cat "$FIX/merged-on-branch")" '[range($n)]' | jq -r "$filter" ;;
      "all number") echo 999 ;;
      "all state") cat "$FIX/state" ;;
      *) exit 9 ;;
    esac ;;
  "pr view "*) # a number without a file is no pull request
    [ -e "$FIX/pr-${call##* }" ] || { echo "no pull requests found" >&2; exit 1; }
    jq -n --rawfile b "$FIX/pr-${call##* }" '{closingIssuesReferences: [], body: $b}' | jq -r "$filter" ;;
  "issue view "*)
    case "$json" in
      state) echo OPEN ;;
      labels) printf '%s\n' pr-open quick-fix ;;
      comments) jq -r "$filter" "$FIX/comments" ;;
    esac ;;
  "api repos/fake/repo "*) echo '{"full_name": "new/name"}' | jq -r "$filter" ;; # renamed since the config was written
  "api repos/fake/repo/issues/42/timeline "*)
    [ ! -e "$FIX/timeline-fails" ] || { echo "HTTP 502" >&2; exit 1; }
    for page in "$FIX"/page-*; do jq -r "$filter" "$page" || exit 1; done ;;
  "issue close "*|"issue comment "*|"issue edit "*) ;;
  *) exit 9 ;;
esac
STUB
chmod +x "$T/bin/git" "$T/bin/gh"

source_of() { # NUMBER STATE MERGED_AT|issue [REPO]: a cross-reference event
  jq -n --argjson n "$1" --arg s "$2" --arg m "$3" --arg r "${4:-new/name}" '{event: "cross-referenced", source: {type: "issue", issue:
    ({number: $n, state: $s, repository: {full_name: $r}}
     + if $m == "issue" then {} else {pull_request: {merged_at: (if $m == "" then null else $m end)}} end)}}'
}
reset() { # PR 999 says "Closes #42" and was closed without a merge; nothing else closes the issue
  rm -rf "$FIX"; mkdir -p "$FIX/proj/wt-42-foo"
  printf 'PIPELINE_REPO="fake/repo"\nPIPELINE_BASE_BRANCH="staging"\nPIPELINE_WORKTREE_PREFIX="wt"\n' > "$FIX/proj/pipeline.config"
  echo CLOSED > "$FIX/state"; echo 0 > "$FIX/merged-on-branch"; echo "Closes #42" > "$FIX/pr-999"
  echo '{"comments": [{"body": "Closed without a merge: #9991. Another one."}]}' > "$FIX/comments"
  # The noise: no cross-reference, an issue, the pull request itself, another repository.
  { echo '{"event": "labeled", "label": {"name": "pr-open"}}'; source_of 50 open issue; source_of 999 closed ""
    source_of 61 closed 2026-01-01T00:00:00Z other/repo; } | jq -s . > "$FIX/page-1"
}
other() { # NUMBER STATE MERGED_AT BODY: another pull request that names the issue, on page 2
  source_of "$1" "$2" "$3" | jq -s . > "$FIX/page-2"; echo "$4" > "$FIX/pr-$1"
}
run() { : > "$GH_LOG"; OUT="$(cd "$FIX/proj" && env -u CLAUDE_PLUGIN_ROOT PATH="$T/bin:$PATH" PIPELINE_PROJECT_ROOT="$FIX/proj" PIPELINE_LOGS_ENABLED=false bash "$SCRIPT" 42 "$@" 2>&1)"; RC=$?; }

PASS=0; FAIL=0
check() {
  if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); return; fi
  echo "  FAIL: $1"; FAIL=$((FAIL+1)); { echo "rc=$RC"; cat "$GH_LOG"; echo "$OUT"; } | sed 's/^/      /'
}
called() { grep -F -- "$1" "$GH_LOG" >/dev/null; }
gone() { [ "$RC" -eq 0 ] && called "git worktree remove" && [[ "$OUT" == *"CLEANUP-SUMMARY: issue=42 pr=999 branch=feature/foo"* ]]; }
not_planned() { gone && called "gh issue close 42 --repo fake/repo --reason not planned" && ! called "--reason completed" && ! called "--add-label merged"; }
completed() { gone && called "gh issue close 42 --repo fake/repo --reason completed" && called "--add-label merged" && ! called "gh issue comment"; }
stays_open() { gone && ! called "gh issue close" && ! called "--add-label merged"; }
untouched() { stays_open && ! called "gh issue edit" && ! called "gh issue comment"; }
stage_labels_off() { called "--remove-label pr-open" && ! called "--remove-label quick-fix"; }
SAID="gh issue comment 42 --repo fake/repo --body Closed without a merge: #999"

reset; run
check "no other pull request: closed as not planned" 'not_planned && stage_labels_off && called "$SAID." && [ "$(grep -c "^gh issue comment" "$GH_LOG")" = 1 ]'
check "no other pull request: no label merged" '! called "--add-label merged" && ! called "Merged via"'
check "no other pull request: the worktree goes" gone
reset; jq '.comments += [{"body": "Closed without a merge: #999. As before."}]' "$FIX/comments" > "$FIX/c" && mv "$FIX/c" "$FIX/comments"; run
check "the comment is there already: not written again" 'not_planned && ! called "gh issue comment"'
reset; run --keep-issue
check "--keep-issue: the issue stays open" 'stays_open && stage_labels_off && called "$SAID."'
reset; run --force --keep-issue
check "--keep-issue behind --force" 'stays_open && stage_labels_off && called "$SAID."'
reset; run --force
check "--force: a close is told from a merge" not_planned
reset; other 60 closed 2026-01-01T00:00:00Z "Fixes #42"; run
check "another one has merged: completed, label merged" completed
reset; other 60 open "" "Fixes #42"; run
check "another one is open: left as it is" 'untouched && [[ "$OUT" == *"#60"* && "$OUT" != *WARNING* ]]'
reset; other 60 closed 2026-01-01T00:00:00Z "Refs #42"; run
check "one that only refers does not count" not_planned
reset; other 60 closed "" "Fixes #42"; run
check "one closed without a merge does not count" not_planned
reset; echo "Refs #42" > "$FIX/pr-999"; run
check "it only refers: left open, no word of a merge" 'stays_open && stage_labels_off && called "$SAID (Refs — issue left open)" && ! called "Merged via"'
reset; touch "$FIX/timeline-fails"; run
check "the others cannot be read: left as it is" 'untouched && [[ "$OUT" == *WARNING* ]]'
reset; rm "$FIX/pr-999"; run
check "what it closes cannot be read: left as it is" 'untouched && [[ "$OUT" == *WARNING* ]]'
reset; echo 1 > "$FIX/merged-on-branch"; run
check "the branch also has a merged pull request: as before" 'completed && ! called timeline'
reset; echo MERGED > "$FIX/state"; run
check "merged: as before" 'completed && ! called timeline'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
