#!/usr/bin/env bash
# The reference test of replayed issue 1705, written from the issue as filed (H3=rewritten).
#
#   bash reference-test.sh <project root>
#
# The issue: scripts/cleanup-worktree.sh and scripts/finish-manual-merge.sh still close an
# issue whose merged PR only refers to it. A PR closes the issue when it lists it in
# closingIssuesReferences or its body holds Closes|Fixes|Resolves #N. When it does not, the
# script calls finalize-issue-labels.sh --refs-only, comments, and leaves the issue open.
#
# What is tested is what reaches GitHub: every `gh` call of the two scripts goes to a stub
# that answers from one PR and one issue and logs the call. No name of a helper, no wording
# of a comment or of an output line is asked for. The project's own finalize-issue-labels.sh
# runs; its --refs-only mode shows as: a lifecycle label (pr-open) is taken off, the path
# label (quick-fix) stays, `merged` is not added.
#
# Prints PASS: or FAIL: per check. The merged tests under tests/ are not run.
# Exit 0: the fix is there. Exit 1: it is not. Exit 9: the test could not run.
set -uo pipefail
[ -d "${1:-}" ] && ROOT="$(cd "$1" && pwd)" || { echo "no such folder: ${1:-}" >&2; exit 9; }
for tool in jq git timeout mktemp; do
  command -v "$tool" >/dev/null 2>&1 || { echo "missing tool: $tool" >&2; exit 9; }
done
CLEANUP="$ROOT/scripts/cleanup-worktree.sh"
FINISH="$ROOT/scripts/finish-manual-merge.sh"
for f in "$CLEANUP" "$FINISH" "$ROOT/scripts/finalize-issue-labels.sh"; do
  [ -f "$f" ] || { echo "not in the project: $f" >&2; exit 9; }
done
# As scripts/run-test-suite.sh does: no setting of the caller reaches a script.
# CLAUDE_PLUGIN_ROOT would send cleanup-worktree.sh to another checkout's scripts.
unset ${!PIPELINE_@} CLAUDE_PLUGIN_ROOT
LIMIT="${SIM_TEST_TIMEOUT:-600}"

TMP="$(mktemp -d)" || exit 9
trap 'rm -rf "$TMP"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

ISSUE=42 PR=999 REPO=fake/repo

# The stub. `pr view`, `pr list` and `issue view` answer from $SIM_PR and $SIM_ISSUE with
# the fields of --json, through --jq when there is one; everything else only succeeds.
mkdir -p "$TMP/bin"
cat > "$TMP/bin/gh" <<'STUB'
#!/usr/bin/env bash
printf 'gh' >> "$SIM_LOG"; printf ' %s' "$@" >> "$SIM_LOG"; printf '\n' >> "$SIM_LOG"
fields="" expr="" prev=""
for a in "$@"; do
  case "$prev" in
    --json) fields="$a" ;;
    --jq|-q) expr="$a" ;;
  esac
  case "$a" in
    --json=*) fields="${a#--json=}" ;;
    --jq=*) expr="${a#--jq=}" ;;
  esac
  prev="$a"
done
answer() {  # answer <file> <wrap in a list: 0|1>
  [ -n "$fields" ] || { cat "$1"; return 0; }
  local doc
  doc="$(jq -c --arg f "$fields" --argjson list "$2" \
    '. as $o | ($f | split(",") | map({(.): $o[.]}) | add) | if $list == 1 then [.] else . end' "$1")" || return 1
  if [ -n "$expr" ]; then printf '%s' "$doc" | jq -r "$expr"; else printf '%s\n' "$doc"; fi
}
case "${1:-} ${2:-}" in
  "pr view") answer "$SIM_PR" 0 ;;
  "pr list") answer "$SIM_PR" 1 ;;
  "issue view") answer "$SIM_ISSUE" 0 ;;
  *) exit 0 ;;
esac
STUB
chmod +x "$TMP/bin/gh"

# pr_json <closingIssuesReferences as JSON> <body>
pr_json() {
  jq -n --argjson refs "$1" --arg body "$2" --argjson n "$PR" '{
    number: $n, state: "MERGED", closed: true, mergedAt: "2026-01-01T00:00:00Z",
    title: "fix: one round of the work", body: $body, closingIssuesReferences: $refs,
    headRefName: "feature/foo", baseRefName: "staging", isDraft: false,
    url: "https://github.com/fake/repo/pull/\($n)", mergeCommit: {oid: "0123456789abcdef0123456789abcdef01234567"}
  }'
}
# issue_json <label>...
issue_json() {
  jq -n --argjson n "$ISSUE" '{
    number: $n, state: "OPEN", closed: false, title: "work in rounds", body: "", comments: [],
    url: "https://github.com/fake/repo/issues/\($n)",
    labels: ($ARGS.positional | map({name: .}))
  }' --args "$@"
}
REF_THIS='[{"number":42,"url":"https://github.com/fake/repo/issues/42","repository":{"name":"repo","owner":{"login":"fake"}}}]'

FAILS=0 RUN_OK=1
ok()  { echo "PASS: $1"; }
bad() { echo "FAIL: $1"; FAILS=$((FAILS + 1)); [ ! -s "${SIM_LOG:-}" ] || sed 's/^/    /' "$SIM_LOG" >&2; }

# run_cleanup <name>: scripts/cleanup-worktree.sh on a real repository with a worktree of
# the issue, as status housekeeping calls it. Sets RC.
run_cleanup() {
  local d="$TMP/$1" proj
  proj="$d/proj"
  mkdir -p "$proj" || { RUN_OK=0; return; }
  if ! ( cd "$proj" && git init -q -b staging . \
      && git -c user.name=sim -c user.email=sim@example.invalid commit -q --allow-empty -m base \
      && git worktree add -q -b feature/foo "$d/wt-$ISSUE-foo" ) >/dev/null 2>&1; then
    echo "could not build the scratch repository" >&2; RUN_OK=0; return
  fi
  printf '%s\n' "PIPELINE_REPO=\"$REPO\"" 'PIPELINE_BASE_BRANCH="staging"' 'PIPELINE_WORKTREE_PREFIX="wt"' > "$proj/pipeline.config"
  export SIM_LOG="$d/gh.log"; : > "$SIM_LOG"
  ( cd "$proj" && PATH="$TMP/bin:$PATH" PIPELINE_PROJECT_ROOT="$proj" PIPELINE_LOGS_ENABLED=false \
      timeout -k 10 "$LIMIT" bash "$CLEANUP" "$ISSUE" </dev/null >"$d/out" 2>&1 ); RC=$?
}
# run_finish <name>: scripts/finish-manual-merge.sh <issue> <pr>, as the operator calls it
# after a merge by hand. Sets RC.
run_finish() {
  local d="$TMP/$1"
  mkdir -p "$d/cwd" || { RUN_OK=0; return; }
  export SIM_LOG="$d/gh.log"; : > "$SIM_LOG"
  ( cd "$d/cwd" && PATH="$TMP/bin:$PATH" PIPELINE_REPO="$REPO" \
      timeout -k 10 "$LIMIT" bash "$FINISH" "$ISSUE" "$PR" --repo "$REPO" </dev/null >"$d/out" 2>&1 ); RC=$?
}

closed()        { grep -Eq "^gh issue close $ISSUE( |\$)" "$SIM_LOG"; }
merged_added()  { grep -Eq -- "--add-label[= ]([^ ]*,)?merged(,| |\$)" "$SIM_LOG"; }
removed()       { grep -Eq -- "^gh issue edit $ISSUE .*--remove-label[= ]([^ ]*,)?$1(,| |\$)" "$SIM_LOG"; }
commented()     { grep -Eq "^gh issue comment $ISSUE( |\$)" "$SIM_LOG"; }

# refs_only <script name> <run function>: the PR only refers to the issue.
refs_only() {
  local s="$1"
  export SIM_PR="$TMP/$s-refs.pr.json" SIM_ISSUE="$TMP/$s-refs.issue.json"
  pr_json '[]' "$(printf 'One round of the work.\n\nRefs #%s\n' "$ISSUE")" > "$SIM_PR"
  issue_json pr-open quick-fix > "$SIM_ISSUE"
  "$2" "$s-refs"; [ "$RUN_OK" = 1 ] || return
  if [ "$RC" -eq 0 ]; then ok "$s, Refs-only PR: the script ends with 0"; else bad "$s, Refs-only PR: the script ends with $RC"; sed 's/^/    /' "$TMP/$s-refs/out" >&2; fi
  if closed; then bad "$s, Refs-only PR: the issue is closed"; else ok "$s, Refs-only PR: the issue is left open"; fi
  if merged_added; then bad "$s, Refs-only PR: the issue gets the merged label"; else ok "$s, Refs-only PR: no merged label"; fi
  if removed pr-open && ! removed quick-fix; then ok "$s, Refs-only PR: labels as finalize-issue-labels.sh --refs-only leaves them"
  else bad "$s, Refs-only PR: labels not as finalize-issue-labels.sh --refs-only leaves them (pr-open off, quick-fix kept)"; fi
  if commented; then ok "$s, Refs-only PR: a comment on the issue"; else bad "$s, Refs-only PR: no comment on the issue"; fi
}

# closing <script name> <run function> <case name> <closingIssuesReferences> <body line>:
# the PR closes the issue, so the script closes it as before.
closing() {
  local s="$1" c="$3"
  export SIM_PR="$TMP/$s-$c.pr.json" SIM_ISSUE="$TMP/$s-$c.issue.json"
  pr_json "$4" "$(printf 'The last round of the work.\n\n%s\n' "$5")" > "$SIM_PR"
  issue_json pr-open quick-fix > "$SIM_ISSUE"
  "$2" "$s-$c"; [ "$RUN_OK" = 1 ] || return
  if [ "$RC" -eq 0 ] && closed && merged_added; then ok "$s, closing PR ($c): the issue is closed as before"
  else bad "$s, closing PR ($c): rc=$RC, the issue is not closed with the merged label as before"; fi
}

for pair in "cleanup-worktree.sh run_cleanup" "finish-manual-merge.sh run_finish"; do
  # shellcheck disable=SC2086
  set -- $pair
  refs_only "$1" "$2"
  closing "$1" "$2" listed "$REF_THIS" "Refs #$ISSUE"
  closing "$1" "$2" closes '[]' "Closes #$ISSUE"
  closing "$1" "$2" fixes '[]' "Fixes #$ISSUE"
  closing "$1" "$2" resolves '[]' "Resolves #$ISSUE"
done

[ "$RUN_OK" = 1 ] || exit 9
[ "$FAILS" -eq 0 ] || exit 1
exit 0
