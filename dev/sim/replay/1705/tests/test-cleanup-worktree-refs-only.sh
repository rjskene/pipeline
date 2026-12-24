#!/bin/bash
set -uo pipefail

# tests/test-cleanup-worktree-refs-only.sh — scripts/cleanup-worktree.sh Step 2
# leaves the issue OPEN when the merged PR only `Refs` it (#1705), via the
# shared scripts/_pr-closes-issue.sh read; a Closes PR, an empty read, and a
# --force run with no PR keep the legacy close. Stubs git/gh on PATH (shape of
# tests/test-cleanup-worktree-log-gate.sh) so the script runs end-to-end in a
# tmpdir; every gh call is logged.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
SCRIPT_UNDER_TEST="$REPO_ROOT/scripts/cleanup-worktree.sh"

PASS=0; FAIL=0; TESTS=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc()      { TESTS=$((TESTS + 1)); }

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

setup_env() {
  local proj="$1" issue="$2"
  rm -rf "$proj"
  mkdir -p "$proj/.claude/logs"
  cat > "$proj/pipeline.config" <<'EOF'
PIPELINE_REPO="fake/repo"
PIPELINE_BASE_BRANCH="staging"
PIPELINE_WORKTREE_PREFIX="wt"
EOF
  local wt="$proj/wt-${issue}-foo"
  mkdir -p "$wt"

  local stub_dir="$proj/stub"
  mkdir -p "$stub_dir"
  cat > "$stub_dir/git" <<EOF
#!/bin/bash
if [ "\$1" = "-C" ]; then shift 2; fi
case "\$1" in
  worktree)
    case "\$2" in
      list) echo "$wt  abc123 [feature/foo]"; exit 0 ;;
      remove|prune) echo "git worktree \$2" >> "\$GH_LOG"; exit 0 ;;
    esac ;;
  rev-parse) echo "feature/foo"; exit 0 ;;
  push|branch) exit 0 ;;
esac
exit 0
EOF
  chmod +x "$stub_dir/git"
  cat > "$stub_dir/gh" <<'EOF'
#!/bin/bash
echo "gh $*" >> "$GH_LOG"
args=" $* "
json=""
prev=""
for a in "$@"; do [ "$prev" = "--json" ] && json="$a"; prev="$a"; done
case "$1 $2" in
  "pr list")
    [ -n "${NO_PR:-}" ] && { echo ""; exit 0; }
    case "$json" in
      number) echo "999" ;;
      state) echo "MERGED" ;;
    esac ;;
  "pr view")
    case "$json" in
      closingIssuesReferences,body)
        if [ -n "${PR_JSON:-}" ]; then
          jqx=${args#* --jq }; jqx=${jqx% }
          printf '%s' "$PR_JSON" | jq -r "$jqx"
        fi ;;
    esac ;;
  "issue view")
    case "$json" in
      state) echo "OPEN" ;;
      labels) printf '%s\n' pr-open quick-fix ;;
      comments) [ -n "${COMMENTS_FAIL:-}" ] && { echo "HTTP 502" >&2; exit 1; }; echo false ;;
    esac ;;
esac
exit 0
EOF
  chmod +x "$stub_dir/gh"
  echo "$stub_dir"
}

# run_cleanup <issue> [--force] [env...]
run_cleanup() {
  local issue="$1"; shift
  local force=""
  if [ "${1:-}" = "--force" ]; then force="--force"; shift; fi
  PROJ="$WORKDIR/p-$TESTS"
  STUB=$(setup_env "$PROJ" "$issue")
  export GH_LOG="$PROJ/gh.log"; : > "$GH_LOG"
  OUT=$(cd "$PROJ" && env -u CLAUDE_PLUGIN_ROOT PATH="$STUB:$PATH" PIPELINE_PROJECT_ROOT="$PROJ" \
    PIPELINE_LOGS_ENABLED=false "$@" bash "$SCRIPT_UNDER_TEST" "$issue" $force 2>&1); RC=$?
}

assert_legacy_close() {
  local tag="$1" ok=1
  [ "$RC" -eq 0 ] || { ok=0; fail_msg "$tag: rc=$RC"; }
  grep -q '^gh issue close 42' "$GH_LOG" || { ok=0; fail_msg "$tag: no issue close 42"; }
  grep -qF -- '--add-label merged' "$GH_LOG" || { ok=0; fail_msg "$tag: no --add-label merged"; }
  grep -qF '(Refs' "$GH_LOG" && { ok=0; fail_msg "$tag: Refs comment posted"; }
  [ "$ok" = 1 ] && pass_msg "$tag: legacy close + merged label"
  [ "$ok" = 1 ] || { sed 's/^/    /' "$GH_LOG"; echo "$OUT" | sed 's/^/    /'; }
}

assert_refs_open() {
  local tag="$1" ok=1
  [ "$RC" -eq 0 ] || { ok=0; fail_msg "$tag: rc=$RC"; }
  grep -q '^gh issue close 42' "$GH_LOG" && { ok=0; fail_msg "$tag: issue 42 closed"; }
  grep -qF -- '--add-label merged' "$GH_LOG" && { ok=0; fail_msg "$tag: merged label added"; }
  grep -qF -- '--remove-label pr-open' "$GH_LOG" || { ok=0; fail_msg "$tag: pr-open not stripped (refs-only finalize)"; }
  grep -qF -- '--remove-label quick-fix' "$GH_LOG" && { ok=0; fail_msg "$tag: path label stripped (not refs-only)"; }
  grep -qF 'gh issue comment 42 --repo fake/repo --body Merged via #999 (Refs — issue left open)' "$GH_LOG" \
    || { ok=0; fail_msg "$tag: no Refs comment"; }
  case "$OUT" in *"left open"*) ;; *) ok=0; fail_msg "$tag: stdout lacks 'left open'" ;; esac
  grep -q '^git worktree remove' "$GH_LOG" || { ok=0; fail_msg "$tag: worktree not removed"; }
  case "$OUT" in *"CLEANUP-SUMMARY: issue=42 pr=999"*) ;; *) ok=0; fail_msg "$tag: no CLEANUP-SUMMARY" ;; esac
  [ "$ok" = 1 ] && pass_msg "$tag: issue left open, refs-only labels, Refs comment, worktree removed, summary emitted"
  [ "$ok" = 1 ] || { sed 's/^/    /' "$GH_LOG"; echo "$OUT" | sed 's/^/    /'; }
}

echo "Case a: Refs #42 body -> issue left open"
inc; run_cleanup 42 PR_JSON='{"closingIssuesReferences":[],"body":"Refs #42"}'
assert_refs_open "(a)"

echo "Case b: Closes #42 body -> legacy close"
inc; run_cleanup 42 PR_JSON='{"closingIssuesReferences":[],"body":"Closes #42"}'
assert_legacy_close "(b)"

echo "Case c: empty closing read -> legacy close"
inc; run_cleanup 42
assert_legacy_close "(c)"

echo "Case d: --force, no PR -> legacy close, no pr view"
inc; run_cleanup 42 --force NO_PR=1 PR_JSON='{"closingIssuesReferences":[],"body":"Refs #42"}'
assert_legacy_close "(d)"
grep -q '^gh pr view' "$GH_LOG" && fail_msg "(d) pr view called with PR_NUM=none" || pass_msg "(d) no pr view call"

echo "Case e: Refs #42 body, comment read fails -> still rc 0 + summary"
inc; run_cleanup 42 COMMENTS_FAIL=1 PR_JSON='{"closingIssuesReferences":[],"body":"Refs #42"}'
assert_refs_open "(e)"

echo ""
echo "================================"
echo "  $TESTS cases: PASS=$PASS FAIL=$FAIL"
echo "================================"
[ "$FAIL" -eq 0 ] || exit 1
