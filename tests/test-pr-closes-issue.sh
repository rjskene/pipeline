#!/bin/bash
set -uo pipefail
#
# tests/test-pr-closes-issue.sh — unit test for scripts/_pr-closes-issue.sh
# (#1705), the shared closing read + Refs-only finalize used by the three
# merge-completion sites (fullsend-merge-green.sh, cleanup-worktree.sh,
# finish-manual-merge.sh).
#
# Substrate: a PATH-shim `gh` that logs every call. `pr view ... --json
# closingIssuesReferences,body` evaluates the lib's REAL --jq over $GH_PR_JSON
# (shim arm shape from tests/test-fullsend-multi-round.sh); `issue view ...
# comments` serves $GH_COMMENTS_ANY (or exits 1 under $GH_COMMENTS_FAIL). The
# lib is copied into a fixture dir next to a fake finalize-issue-labels.sh that
# logs its argv, so the refs-only finalize call is asserted exactly.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LIB_SRC="$ROOT/scripts/_pr-closes-issue.sh"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo ""; echo "-- $1 --"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if [ ! -f "$LIB_SRC" ]; then
  echo "FAIL: $LIB_SRC missing"
  exit 1
fi

mkdir -p "$TMP/bin" "$TMP/s"
cp "$LIB_SRC" "$TMP/s/_pr-closes-issue.sh"
cat > "$TMP/s/finalize-issue-labels.sh" <<'FAKE'
#!/bin/bash
echo "finalize $*" >> "$GH_LOG"
exit "${FINALIZE_RC:-0}"
FAKE
chmod +x "$TMP/s/finalize-issue-labels.sh"

cat > "$TMP/bin/gh" <<'STUB'
#!/bin/bash
echo "gh $*" >> "$GH_LOG"
args=" $* "
case "$1 $2" in
  "pr view")
    [ -n "${GH_PR_FAIL:-}" ] && { echo "HTTP 502" >&2; exit 1; }
    case "$args" in
      *closingIssuesReferences*)
        jqx=${args#* --jq }; jqx=${jqx% }
        printf '%s' "${GH_PR_JSON:-}" | jq -r "$jqx" ;;
    esac ;;
  "issue view")
    case "$args" in
      *comments*)
        [ -n "${GH_COMMENTS_FAIL:-}" ] && { echo "HTTP 502" >&2; exit 1; }
        echo "${GH_COMMENTS_ANY:-false}" ;;
    esac ;;
  "issue comment")
    [ -n "${GH_COMMENT_FAIL:-}" ] && { echo "HTTP 502" >&2; exit 1; }
    ;;
esac
exit 0
STUB
chmod +x "$TMP/bin/gh"
export GH_LOG="$TMP/gh.log" PATH="$TMP/bin:$PATH"

# closes <issue> <pr> [env...] — run pr_closes_issue in a strict subshell.
closes() {
  local issue="$1" pr="$2"; shift 2
  : > "$GH_LOG"
  OUT="$(env "$@" bash -c 'set -euo pipefail; source "$1"; pr_closes_issue "$2" "$3" o/r; echo "rc=$?"' _ \
    "$TMP/s/_pr-closes-issue.sh" "$pr" "$issue" 2>"$TMP/err")"; RC=$?
}

scenario "pr_closes_issue: closingIssuesReferences arm"
closes 7 45 GH_PR_JSON='{"closingIssuesReferences":[{"number":7}],"body":"Refs #7"}'
[ "$OUT" = "$(printf 'true\nrc=0')" ] && pass_msg "refs [{number:7}] => true" || fail_msg "out=[$OUT] rc=$RC"
grep -q 'closingIssuesReferences,body' "$GH_LOG" \
  && pass_msg "reads --json closingIssuesReferences,body" || fail_msg "gh calls: $(cat "$GH_LOG")"

scenario "pr_closes_issue: body keyword arm (empty refs, non-default base)"
for body in 'Closes #7' 'fixes: #7' 'Resolves #7'; do
  closes 7 45 GH_PR_JSON="{\"closingIssuesReferences\":[],\"body\":\"$body\"}"
  [ "$OUT" = "$(printf 'true\nrc=0')" ] && pass_msg "body '$body' => true" || fail_msg "body '$body' out=[$OUT]"
done
for body in 'Refs #7' 'Closes #70'; do
  closes 7 45 GH_PR_JSON="{\"closingIssuesReferences\":[],\"body\":\"$body\"}"
  [ "$OUT" = "$(printf 'false\nrc=0')" ] && pass_msg "body '$body' => false" || fail_msg "body '$body' out=[$OUT]"
done

scenario "pr_closes_issue: non-numeric issue/PR => empty, no gh call"
closes 7 none GH_PR_JSON='{"closingIssuesReferences":[],"body":"Refs #7"}'
[ "$OUT" = "rc=0" ] && pass_msg "pr=none => empty" || fail_msg "pr=none out=[$OUT]"
[ ! -s "$GH_LOG" ] && pass_msg "pr=none => no gh call" || fail_msg "gh calls: $(cat "$GH_LOG")"
closes abc 45 GH_PR_JSON='{"closingIssuesReferences":[],"body":"Refs #7"}'
[ "$OUT" = "rc=0" ] && pass_msg "issue=abc => empty" || fail_msg "issue=abc out=[$OUT]"
[ ! -s "$GH_LOG" ] && pass_msg "issue=abc => no gh call" || fail_msg "gh calls: $(cat "$GH_LOG")"

scenario "pr_closes_issue: gh failure => empty, rc 0 under set -euo pipefail"
closes 7 45 GH_PR_FAIL=1
[ "$OUT" = "rc=0" ] && [ "$RC" -eq 0 ] && pass_msg "gh failure => empty, rc 0" || fail_msg "out=[$OUT] rc=$RC"

# finalize <env...> — run refs_only_finalize 7 45 o/r in a strict subshell.
finalize() {
  : > "$GH_LOG"
  OUT="$(env "$@" bash -c 'set -euo pipefail; source "$1"; refs_only_finalize 7 45 o/r; echo "rc=$?"' _ \
    "$TMP/s/_pr-closes-issue.sh" 2>"$TMP/err")"; RC=$?
}

scenario "refs_only_finalize: refs-only labels + Refs comment"
finalize GH_COMMENTS_ANY=false
[ "$RC" -eq 0 ] && printf '%s\n' "$OUT" | grep -q '^rc=0$' && pass_msg "rc 0" || fail_msg "rc=$RC out=[$OUT] err=$(cat "$TMP/err")"
grep -qxF 'finalize 7 --repo o/r --refs-only' "$GH_LOG" \
  && pass_msg "finalize-issue-labels.sh 7 --repo o/r --refs-only" || fail_msg "calls: $(cat "$GH_LOG")"
grep -qxF 'gh issue comment 7 --repo o/r --body Merged via #45 (Refs — issue left open)' "$GH_LOG" \
  && pass_msg "Refs comment posted" || fail_msg "calls: $(cat "$GH_LOG")"
printf '%s\n' "$OUT" | grep -qF 'Issue #7 left open: PR #45 only references it.' \
  && pass_msg "left-open line" || fail_msg "out=[$OUT]"
grep -q 'issue close' "$GH_LOG" && fail_msg "issue closed" || pass_msg "no issue close"

scenario "refs_only_finalize: idempotent comment"
finalize GH_COMMENTS_ANY=true
c=$(grep -c '^gh issue comment' "$GH_LOG")
[ "$c" -eq 0 ] && pass_msg "existing Refs comment => no second comment" || fail_msg "calls: $(cat "$GH_LOG")"
grep -qF 'startswith("Merged via #45 (Refs")' "$GH_LOG" \
  && pass_msg "comment check keyed on 'Merged via #45 (Refs'" || fail_msg "calls: $(cat "$GH_LOG")"

scenario "refs_only_finalize: comment read fails under set -euo pipefail"
finalize GH_COMMENTS_FAIL=1
[ "$RC" -eq 0 ] && printf '%s\n' "$OUT" | grep -q '^rc=0$' && pass_msg "rc 0 on failed comment read" || fail_msg "rc=$RC out=[$OUT]"
grep -q '^gh issue comment 7' "$GH_LOG" && pass_msg "comment still posted" || fail_msg "calls: $(cat "$GH_LOG")"

scenario "refs_only_finalize: finalize + comment failures are WARNs, never fatal"
finalize FINALIZE_RC=1 GH_COMMENT_FAIL=1
[ "$RC" -eq 0 ] && printf '%s\n' "$OUT" | grep -q '^rc=0$' && pass_msg "rc 0" || fail_msg "rc=$RC out=[$OUT]"
ALL="$(cat "$TMP/err"; printf '%s\n' "$OUT")"
case "$ALL" in *WARN:*) true ;; *) false ;; esac \
  && pass_msg "WARN emitted" || fail_msg "no WARN; err=$(cat "$TMP/err") out=[$OUT]"

echo ""
echo "================================"
echo "  PASS=$PASS FAIL=$FAIL"
echo "================================"
[ "$FAIL" -eq 0 ] || exit 1
