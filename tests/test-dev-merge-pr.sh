#!/bin/bash
# Tests for dev/scripts/merge-pr.sh: every condition of the session-lane merge
# decision, against a fake gh that serves fixture files and records merges.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$REPO_ROOT/dev/scripts/merge-pr.sh"
unset CLAUDE_CODE_HOST_WORKTREE
export MERGE_PR_RETRY_SECONDS=0

PASS=0; FAIL=0
check() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1 (rc=${RC:-} out=${OUT:-})"; FAIL=$((FAIL+1)); fi; }

T="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$T"' EXIT
MAIN="$T/main"; STATE="$MAIN/.claude/scratch/dev"; mkdir -p "$T/bin" "$STATE"
git init -q -b staging "$MAIN"
cat > "$T/bin/gh" <<'GH'
#!/bin/bash
case "$*" in
  "pr view "*) cat "$FIX/view.json" ;;
  "api --paginate "*/comments) cat "$FIX/comments.json" ;;
  "api --paginate "*/files) cat "$FIX/files.json" ;;
  "pr merge "*) echo "$*" >> "$FIX/calls"; [ ! -e "$FIX/merge-fails" ] || { echo "head moved" >&2; exit 1; } ;;
  "pr comment "*) echo "$*" >> "$FIX/calls" ;;
  *) echo "fake gh: unexpected: $*" >&2; exit 9 ;;
esac
GH
chmod +x "$T/bin/gh"
export FIX="$T/fix" PATH="$T/bin:$PATH"

HEAD=0123456789012345678901234567890123456789
OLD=9999999999999999999999999999999999999999
review() { # VERDICT HEAD [ASSOCIATION]
  jq -cn --arg b $'## Review\n\n**Verdict:** '"$1"$'\n**Head:** '"$2"$'\n\nfindings' --arg a "${3:-OWNER}" '{body:$b, author_association:$a}'
}
audit() { # OK MODEL [HEAD]
  jq -cn --argjson ok "$1" --arg m "$2" --arg h "${3:-$HEAD}" '{kind:"review", pr:7, head:$h, model:$m, effort:"high", ok:$ok}' >> "$STATE/agent-audit.jsonl"
}
files() { jq -n '[$ARGS.positional[] | {filename:.}]' --args "$@" > "$FIX/files.json"; }
view() { jq "$1" "$FIX/view.json" > "$FIX/v" && mv "$FIX/v" "$FIX/view.json"; }
reset() { # a PR that passes everything
  rm -rf "$FIX" "$STATE"; mkdir -p "$FIX" "$STATE"
  jq -n --arg h "$HEAD" '{state:"OPEN", isDraft:false, title:"feat(dev): x", baseRefName:"staging", headRefOid:$h,
    mergeable:"MERGEABLE", mergeStateStatus:"CLEAN",
    statusCheckRollup:[{__typename:"CheckRun", name:"guard", status:"COMPLETED", conclusion:"SUCCESS"},
                       {__typename:"StatusContext", context:"x", state:"SUCCESS"}]}' > "$FIX/view.json"
  review Approved "$HEAD" | jq -s . > "$FIX/comments.json"
  audit true claude-fable-5-2
  files docs/a.md dev/x.sh
}
run() { OUT="$(cd "$MAIN" && bash "$SCRIPT" 7 "$@" 2>&1)"; RC=$?; }
is() { check "$1" "[ \$RC -eq $2 ] && [[ \"\$OUT\" == '$3'* ]] && [ \"\$(wc -l <<<\"\$OUT\")\" = 1 ]"; }

reset; run; is "all good" 0 "MERGE=ok pr=7 head=$HEAD"
check "a dry run merges nothing" '[ ! -e "$FIX/calls" ]'

# --- CI ---
reset; view '.statusCheckRollup = []'; run; is "absent checks" 3 "MERGE=wait reason=ci pr=7 ci=absent"
reset; view '.statusCheckRollup = null'; run; is "no rollup at all" 3 "MERGE=wait reason=ci"
reset; view '.statusCheckRollup[0] |= (.status = "IN_PROGRESS" | .conclusion = "")'; run; is "a pending check" 3 "MERGE=wait reason=ci pr=7 ci=pending"
for c in FAILURE CANCELLED TIMED_OUT SKIPPED; do
  reset; view ".statusCheckRollup[0].conclusion = \"$c\""; run; is "a check that ended $c" 1 "MERGE=refused reason=ci pr=7 ci=red"
done
reset; view '.statusCheckRollup[1].state = "FAILURE"'; run; is "a red status context" 1 "MERGE=refused reason=ci"

# --- shape of the PR ---
reset; view '.baseRefName = "main"'; run; is "another base" 1 "MERGE=refused reason=base"
reset; view '.state = "MERGED"'; run; is "already merged" 1 "MERGE=refused reason=state"
reset; view '.isDraft = true'; run; is "a draft" 1 "MERGE=refused reason=state"
reset; view '.title = "Add things"'; run; is "a title that is not conventional" 1 "MERGE=refused reason=title"
reset; view '.mergeable = "CONFLICTING"'; run; is "a conflict" 1 "MERGE=refused reason=conflict"
reset; view '.mergeable = "UNKNOWN"'; run; is "mergeability not computed yet" 3 "MERGE=wait reason=mergeable"
reset; view '.mergeStateStatus = "BLOCKED"'; run; is "mergeable but not clean" 3 "MERGE=wait reason=mergeable"

# --- the review ---
reset; echo '[]' > "$FIX/comments.json"; run; is "no review" 3 "MERGE=wait reason=review"
reset; review Approved "$OLD" | jq -s . > "$FIX/comments.json"; run; is "an Approved review of an older head" 3 "MERGE=wait reason=review"
reset; review Flagged "$HEAD" | jq -s . > "$FIX/comments.json"; run; is "a Flagged review" 1 "MERGE=refused reason=review pr=7 verdict=Flagged"
reset; { review Approved "$HEAD"; review Flagged "$HEAD"; } | jq -s . > "$FIX/comments.json"; run; is "the last review counts" 1 "MERGE=refused reason=review"
reset; { review Flagged "$HEAD"; review Approved "$HEAD" NONE; } | jq -s . > "$FIX/comments.json"; run; is "an outsider's approval does not count" 1 "MERGE=refused reason=review"
reset; jq -n --arg h "$HEAD" '[{author_association:"OWNER", body:"## Review\n\n**Verdict:** Approved|Flagged\n**Head:** \($h)"}]' > "$FIX/comments.json"; run; is "an unedited verdict line" 3 "MERGE=wait reason=review"
reset; { review Flagged "$OLD" | jq -s .; review Approved "$HEAD" | jq -s .; } > "$FIX/comments.json"; run; is "a fix approved in round two, across pages" 0 "MERGE=ok"
reset; { review Flagged "$OLD"; review Flagged "$HEAD"; } | jq -s . > "$FIX/comments.json"; run; is "two flagged rounds" 1 "MERGE=refused reason=review-rounds"
reset; { review Flagged "$OLD"; review Flagged "$OLD"; } | jq -s . > "$FIX/comments.json"; run; is "a third round before it starts" 1 "MERGE=refused reason=review-rounds"

# --- what the review ran at ---
reset; rm "$STATE/agent-audit.jsonl"; run; is "no audit record" 1 "MERGE=refused reason=review-model pr=7 ran=none"
reset; rm "$STATE/agent-audit.jsonl"; audit true claude-fable-5-2 "$OLD"; run; is "a record for an older head" 1 "MERGE=refused reason=review-model"
reset; audit false claude-opus-5-5; run; is "the last review ran at another model" 1 "MERGE=refused reason=review-model pr=7 ran=claude-opus-5-5/high"

# --- the campaign delay ---
lease() { jq -n --arg r "$1" '{role:$r, session_id:"t"}' > "$STATE/lease.json"; }
for p in skills/a scripts/a hooks/a agents/a shared/a .claude-plugin/plugin.json; do
  reset; lease campaign; files docs/a.md "$p"; run; is "a campaign delays $p" 3 "MERGE=wait reason=campaign"
done
reset; lease campaign; run; is "a campaign does not delay docs/ and dev/" 0 "MERGE=ok"
reset; lease release; files scripts/a; run; is "another lease delays nothing" 0 "MERGE=ok"
reset; lease campaign; jq -n '[{filename:"docs/a", previous_filename:"scripts/a"}]' > "$FIX/files.json"; run; is "a file moved out of a live path" 3 "MERGE=wait reason=campaign"

# --- --merge ---
reset; run --merge; is "merge" 0 "MERGE=ok pr=7 head=$HEAD merged=yes"
check "it is a merge commit pinned to the head, without a comment" '[ "$(cat "$FIX/calls")" = "pr merge 7 --merge --match-head-commit $HEAD" ]'
reset; files .github/workflows/ci.yml .claude/settings.json dev/hooks/x.py tests/a.allow tests/test-dev-x.sh tests/test-other.sh docs/a.md; run --merge
check "the output names the gate files" '[[ "$OUT" == *gate_files=.claude/settings.json,.github/workflows/ci.yml,dev/hooks/x.py,tests/a.allow,tests/test-dev-x.sh\ merged=yes ]]'
check "one comment names them" '[ "$(grep -c "^pr comment 7" "$FIX/calls")" = 1 ] && grep "^pr comment 7.*ci.yml.*dev/hooks/x.py" "$FIX/calls" >/dev/null && ! grep "test-other" "$FIX/calls" >/dev/null'
reset; view '.statusCheckRollup = []'; run --merge; is "--merge re-checks the conditions" 3 "MERGE=wait reason=ci"
check "and merges nothing" '[ ! -e "$FIX/calls" ]'
reset; touch "$FIX/merge-fails"; run --merge; is "a merge GitHub rejects" 1 "MERGE=refused reason=merge-failed"
reset; OUT="$(cd "$MAIN" && CLAUDE_CODE_HOST_WORKTREE=/x bash "$SCRIPT" 7 --merge 2>&1)"; RC=$?; is "--merge from a worktree session" 1 "MERGE=refused reason=caller"
check "and merges nothing from there" '[ ! -e "$FIX/calls" ]'
OUT="$(cd "$MAIN" && bash "$SCRIPT" 2>&1)"; RC=$?; check "no PR number is a usage error" '[ $RC -eq 2 ]'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
