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
  "issue create "*) echo "issue create" >> "$FIX/calls"
    [ ! -e "$FIX/issue-fails" ] || { echo "HTTP 502" >&2; exit 1; }
    shift 2
    while [ $# -gt 0 ]; do
      case "$1" in
        --title) printf '%s' "$2" > "$FIX/issue-title" ;;
        --label) printf '%s' "$2" > "$FIX/issue-label" ;;
        --body-file) if [ "$2" = - ]; then cat; else cat "$2"; fi > "$FIX/issue-body" ;;
        *) echo "fake gh: unexpected: $1" >&2; exit 9 ;;
      esac
      shift 2
    done
    echo "https://github.com/o/r/issues/99" ;;
  *) echo "fake gh: unexpected: $*" >&2; exit 9 ;;
esac
GH
chmod +x "$T/bin/gh"
export FIX="$T/fix" PATH="$T/bin:$PATH"

HEAD=0123456789012345678901234567890123456789
OLD=9999999999999999999999999999999999999999
LINK=https://github.com/o/r/pull/7#issuecomment-5
review() { # VERDICT HEAD [ASSOCIATION]
  jq -cn --arg b $'## Review\n\n**Verdict:** '"$1"$'\n**Head:** '"$2"$'\n\nfindings' --arg a "${3:-OWNER}" --arg u "$LINK" '{body:$b, author_association:$a, html_url:$u}'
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
reset; files .github/workflows/ci.yml .claude/settings.json dev/hooks/x.py dev/scripts/merge-pr.sh dev/briefs/review.md tests/a.allow tests/test-dev-x.sh \
  dev/scripts/merge-pr.sh.bak dev/scripts/dev-status.sh dev/briefs/review.md.bak dev/briefs/x.md tests/test-other.sh docs/a.md; run --merge
check "the output names the gate files" '[[ "$OUT" == *gate_files=.claude/settings.json,.github/workflows/ci.yml,dev/briefs/review.md,dev/hooks/x.py,dev/scripts/merge-pr.sh,tests/a.allow,tests/test-dev-x.sh\ merged=yes ]]'
check "one comment names them" '[ "$(grep -c "^pr comment 7" "$FIX/calls")" = 1 ] && [ "$(sed -n "s/^pr comment 7 .*Gate files changed: //p" "$FIX/calls")" = "\`.claude/settings.json\`, \`.github/workflows/ci.yml\`, \`dev/briefs/review.md\`, \`dev/hooks/x.py\`, \`dev/scripts/merge-pr.sh\`, \`tests/a.allow\`, \`tests/test-dev-x.sh\`" ] && ! grep -E "test-other|\.bak|dev-status|briefs/x" "$FIX/calls" >/dev/null'
reset; view '.statusCheckRollup = []'; run --merge; is "--merge re-checks the conditions" 3 "MERGE=wait reason=ci"
check "and merges nothing" '[ ! -e "$FIX/calls" ]'
reset; touch "$FIX/merge-fails"; run --merge; is "a merge GitHub rejects" 1 "MERGE=refused reason=merge-failed"
reset; OUT="$(cd "$MAIN" && CLAUDE_CODE_HOST_WORKTREE=/x bash "$SCRIPT" 7 --merge 2>&1)"; RC=$?; is "--merge from a worktree session" 1 "MERGE=refused reason=caller"
check "and merges nothing from there" '[ ! -e "$FIX/calls" ]'

# --- the follow-ups ---
listed() { # TEXT [VERDICT HEAD ASSOCIATION]: a review with TEXT under ### Follow-ups
  review "${2:-Approved}" "${3:-$HEAD}" "${4:-OWNER}" | jq -c --arg t "$1" \
    '.body += "\n\n### Blocking\n\nNone.\n\n### Follow-ups\n\($t)\n### What I ran\n\n1. a test\n2. another\n"'
}
with() { reset; listed "$1" | jq -s . > "$FIX/comments.json"; }
TWO=$'\n1. **One.** `a.sh:3` says $(touch '"$T/ran"$') and "x\\y".\n   - a detail\n\n2. Two, `$HOME` and a `#5`.\n'
NONE="MERGE=ok pr=7 head=$HEAD merged=yes followups=0"

with "$TWO"; run; check "a dry run counts the follow-ups" '[ $RC -eq 0 ] && [ "$OUT" = "MERGE=ok pr=7 head=$HEAD followups=2" ]'
check "and opens nothing" '[ ! -e "$FIX/calls" ]'
with "$TWO"; run --merge; check "a merge names the issue it opened" '[ $RC -eq 0 ] && [ "$OUT" = "MERGE=ok pr=7 head=$HEAD merged=yes followups=2 issue=https://github.com/o/r/issues/99" ]'
check "one issue, after the merge" '[ "$(cat "$FIX/calls")" = "pr merge 7 --merge --match-head-commit $HEAD"$'"'\\n'"'"issue create" ]'
check "with that title and label" '[ "$(cat "$FIX/issue-title")" = "Follow-ups of #7: feat(dev): x" ] && [ "$(cat "$FIX/issue-label")" = excluded ]'
check "the body is one line on the source, then the points word for word" '[ "$(sed 1,2d "$FIX/issue-body")" = "$(sed 1d <<<"$TWO" | sed "\$d")" ] && [[ "$(sed -n 1p "$FIX/issue-body")" == *"#7 at $HEAD"* ]] && [ -z "$(sed -n 2p "$FIX/issue-body")" ]'
check "the text of a point does not run" '[ ! -e "$T/ran" ]'
with "$TWO"; files tests/test-dev-x.sh; run --merge; check "gate files and follow-ups in one line" '[ "$OUT" = "MERGE=ok pr=7 head=$HEAD gate_files=tests/test-dev-x.sh merged=yes followups=2 issue=https://github.com/o/r/issues/99" ]'

for t in $'\nNone.\n' none $'\n' $'\n1. None.\n'; do
  with "$t"; run --merge; check "nothing to follow up opens no issue: $(tr '\n' ' ' <<<"$t")" '[ "$OUT" = "$NONE" ] && ! grep issue "$FIX/calls" >/dev/null'
done
with $'- a\n- b\n  - c\n- d'; run; check "bullets count, those below another do not" '[[ "$OUT" == *" followups=3" ]]'
with $'The note in a.sh is old.\n\nSo is b.sh.'; run --merge; check "text without a list is one point" '[[ "$OUT" == *" followups=1 issue=https://"* ]] && grep -x "So is b.sh." "$FIX/issue-body" >/dev/null'
with $'1. a\n\n   ```\n1. no point\n### no heading\n   ~~~\n   ```\n\n#### a small heading\n\n~~~~text\n~~~\n2. no point\n# no heading\n~~~~\n2. b'; run --merge
check "a heading and a number in a code block are text" '[[ "$OUT" == *" followups=2 issue=https://"* ]] && [ "$(tail -1 "$FIX/issue-body")" = "2. b" ] && grep -x "# no heading" "$FIX/issue-body" >/dev/null'
reset; review Approved "$HEAD" | jq -s '.[0].body += "\n\n```\n### Follow-ups\n1. a\n```\n" | .' > "$FIX/comments.json"; run --merge
check "nor does the heading count in one" '[ "$OUT" = "MERGE=ok pr=7 head=$HEAD merged=yes" ]'
reset; listed "$TWO" | jq -s '.[0].body |= (sub("### What I ran(.|\n)*"; "") | gsub("\n"; "\r\n"))' > "$FIX/comments.json"; run --merge
check "the last section of a review, with Windows line ends" '[[ "$OUT" == *" followups=2 issue=https://"* ]] && ! grep $'"'\\r'"' "$FIX/issue-body" >/dev/null'
with "$(for i in $(seq 1 1500); do echo "$i. ä point of forty characters or so ……"; done)"; run; check "a long list is read whole" '[[ "$OUT" == *" followups=1500" ]]'

reset; run --merge; check "a review without the section prints the line as before" '[ "$OUT" = "MERGE=ok pr=7 head=$HEAD merged=yes" ] && ! grep issue "$FIX/calls" >/dev/null'
reset; { listed "$TWO" Flagged "$OLD"; listed "1. last"; listed "$TWO" Approved "$HEAD" NONE; } | jq -s . > "$FIX/comments.json"; run --merge
check "only the list of the last review with write access counts" '[[ "$OUT" == *" followups=1 issue=https://"* ]] && [ "$(sed 1,2d "$FIX/issue-body")" = "1. last" ]'
reset; { listed "$TWO" Flagged "$OLD"; review Approved "$HEAD"; } | jq -s . > "$FIX/comments.json"; run --merge
check "nor does an earlier list stand in for a missing one" '[ "$OUT" = "MERGE=ok pr=7 head=$HEAD merged=yes" ]'
for h in '### Follow-ups (2)' '### Follow-ups:' '## Follow-ups' '### Follow-up' '### follow ups' '### Follow‑ups' '### Follow – ups'; do
  with "$TWO"; jq --arg h "$h" '.[0].body |= sub("### Follow-ups"; $h)' "$FIX/comments.json" > "$FIX/v" && mv "$FIX/v" "$FIX/comments.json"
  run; check "a heading in another form is unread: $h" '[ $RC -eq 0 ] && [ "$OUT" = "MERGE=ok pr=7 head=$HEAD followups=unread" ]'
done
run --merge; check "a merge opens an issue that links the review" '[ $RC -eq 0 ] && [ "$OUT" = "MERGE=ok pr=7 head=$HEAD merged=yes followups=unread issue=https://github.com/o/r/issues/99" ] && [ "$(cat "$FIX/issue-title")" = "Follow-ups of #7: feat(dev): x" ] && [ "$(cat "$FIX/issue-label")" = excluded ]'
check "and none of the points" '[ "$(tail -1 "$FIX/issue-body")" = "$LINK" ] && [[ "$(sed -n 1p "$FIX/issue-body")" == *"#7 at $HEAD"* ]] && [ "$(wc -l < "$FIX/issue-body")" = 3 ] && ! grep -E "a\.sh|a detail|Two" "$FIX/issue-body" >/dev/null'
reset; { LINK="$LINK-older" listed "$TWO" Flagged "$OLD"; LINK="$LINK-approving" listed "$TWO" | jq -c '.body |= sub("### Follow-ups"; "### Follow-ups (2)")'
  LINK="$LINK-outsider" listed "$TWO" Approved "$HEAD" NONE; } | jq -s . > "$FIX/comments.json"; run --merge
check "the issue links the approving review, not another one" '[[ "$OUT" == *" followups=unread issue=https://"* ]] && [ "$(tail -1 "$FIX/issue-body")" = "$LINK-approving" ]'
with "$TWO"; jq '.[0].body |= sub("### Blocking"; "#### Notes on the follow-ups\n\n### Blocking")' "$FIX/comments.json" > "$FIX/v" && mv "$FIX/v" "$FIX/comments.json"
run; check "another heading on follow-ups beside the exact one changes nothing" '[ "$OUT" = "MERGE=ok pr=7 head=$HEAD followups=2" ]'
with "$TWO"; touch "$FIX/merge-fails"; run --merge; is "a merge GitHub rejects, with follow-ups" 1 "MERGE=refused reason=merge-failed"
check "opens no issue" '! grep issue "$FIX/calls" >/dev/null'

ODD='fix(dev): `a` is not "$HOME" or '"it's"
with "$TWO"; view ".title = $(jq -n --arg t "$ODD" '$t')"; touch "$FIX/issue-fails"; run --merge
CMD="$(sed -n 's/^merge-pr: merged, but the follow-up issue was not opened: //p' <<<"$OUT")"
check "an issue that fails does not hide the merge" '[ $RC -eq 0 ] && [ "$(tail -1 <<<"$OUT")" = "MERGE=ok pr=7 head=$HEAD merged=yes followups=2 issue=failed" ]'
check "the text is kept, and the reason and the command are printed" '[ "$(sed 1,2d "$STATE/followups-7.md")" = "$(sed 1d <<<"$TWO" | sed "\$d")" ] && [[ "$OUT" == *"HTTP 502"* && "$CMD" == "gh issue create "* ]]'
rm "$FIX/issue-fails"; (cd "$T" && bash -c "$CMD") >/dev/null 2>&1
check "the command creates the issue as printed, under exactly that title" '[ "$(cat "$FIX/issue-title")" = "Follow-ups of #7: $ODD" ] && [ "$(cat "$FIX/issue-label")" = excluded ] && cmp -s "$FIX/issue-body" "$STATE/followups-7.md"'

OUT="$(cd "$MAIN" && bash "$SCRIPT" 2>&1)"; RC=$?; check "no PR number is a usage error" '[ $RC -eq 2 ]'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
