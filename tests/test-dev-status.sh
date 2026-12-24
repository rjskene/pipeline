#!/bin/bash
# Tests for dev/scripts/dev-status.sh: the token line and the detail lines.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$REPO_ROOT/dev/scripts/dev-status.sh"

PASS=0; FAIL=0
check() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1 (out=${OUT:-})"; FAIL=$((FAIL+1)); fi; }

T="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$T"' EXIT
MAIN="$T/main"; STATE="$MAIN/.claude/scratch/dev"; mkdir -p "$T/bin"
export GIT_AUTHOR_NAME=T GIT_AUTHOR_EMAIL=t@e.com GIT_COMMITTER_NAME=T GIT_COMMITTER_EMAIL=t@e.com
git init -q -b staging "$T/seed"; echo a > "$T/seed/f"; git -C "$T/seed" add f; git -C "$T/seed" commit -q -m init
git clone -q --bare "$T/seed" "$T/origin.git"; git clone -q -b staging "$T/origin.git" "$MAIN"
git -C "$MAIN" worktree add -q -b claude/live "$MAIN/.claude/worktrees/live"
git -C "$MAIN" branch claude/gone
printf '#!/bin/bash\n[ -e "$PRS" ] || exit 1\ncase "$*" in "issue list "*) [[ "$*" == *"--state open --label excluded"* ]] && cat "$ISSUES"; exit ;; esac\ncat "$PRS"\n' > "$T/bin/gh"; chmod +x "$T/bin/gh"
export ISSUES="$T/issues.json"; echo '[]' > "$ISSUES"
export PRS="$T/prs.json" PATH="$T/bin:$PATH"
pr() { jq -cn --argjson n "$1" '{number:$n, title:"feat: \($n)", headRefName:"claude/\($n)", files:[$ARGS.positional[] | {path:.}]}' --args "${@:2}"; }
run() { OUT="$(cd "$MAIN/.claude/worktrees/live" && bash "$SCRIPT" 2>&1)"; RC=$?; TOP="$(head -1 <<<"$OUT")"; }

echo '[]' > "$PRS"; run
check "a quiet repository" '[ $RC -eq 0 ] && [ "$TOP" = "DEV: guard=off lead=none lease=free trunk=clean level=yes prs=0 overlaps=0 audit_bad=0" ]'
check "a session branch in a worktree, with its age" 'grep -E "^SESSION: claude/live last-commit=.* ago " <<<"$OUT" >/dev/null'
check "no FOLLOWUP line without such an issue" '[[ "$OUT" != *FOLLOWUP* ]]'
check "not a branch without a worktree" '[[ "$OUT" != *claude/gone* ]]'

mkdir -p "$STATE"; touch "$STATE/guard.on"
echo '{"session_id":"L"}' > "$STATE/lead.json"
echo '{"session_id":"C","role":"campaign","acquired_at":"now","slate":"1 2"}' > "$STATE/lease.json"
{ echo '{"kind":"review","pr":7,"model":"claude-opus-5-5","effort":"high","want_model":"claude-fable-5-2","want_effort":"high","ok":false,"session_id":"L","ts":"t"}'
  echo '{"kind":"search","model":"claude-haiku-5-5","effort":"low","ok":true}'; } > "$STATE/agent-audit.jsonl"
{ pr 7 docs/a scripts/b; pr 8 scripts/b; pr 9 docs/c; } | jq -s . > "$PRS"
echo '[{"number":12,"title":"Follow-ups of #7: feat: 7"},{"number":13,"title":"Not Follow-ups of #7"}]' > "$ISSUES"
echo b >> "$MAIN/f"
git -C "$T/seed" commit -q --allow-empty -m next; git -C "$T/seed" push -q "$T/origin.git" staging
run
check "the token line" '[ "$TOP" = "DEV: guard=on lead=L lease=campaign trunk=dirty level=behind:1 prs=3 overlaps=1 audit_bad=1" ]'
check "the lease line" 'grep -x "LEASE: campaign held by C since now slate=1 2" <<<"$OUT" >/dev/null'
check "the changed file in the main checkout" 'grep -E "^TRUNK: .*f$" <<<"$OUT" >/dev/null'
check "one line per open PR" '[ "$(grep -c "^PR: " <<<"$OUT")" = 3 ]'
check "one OVERLAP line for the shared file" '[ "$(grep "^OVERLAP: " <<<"$OUT")" = "OVERLAP: scripts/b #7 #8" ]'
check "one FOLLOWUP line, after the overlaps, and none for another excluded issue" '[ "$(grep -A1 "^OVERLAP: " <<<"$OUT" | tail -1)" = "FOLLOWUP: #12 Follow-ups of #7: feat: 7" ] && [ "$(grep -c FOLLOWUP <<<"$OUT")" = 1 ]'
check "the audit mismatch" 'grep -F "AUDIT: t review pr=#7 ran=claude-opus-5-5/high want=claude-fable-5-2/high" <<<"$OUT" >/dev/null'

mkdir -p "$STATE/sessions" "$MAIN/dev"
echo '{"roles":{"lead":{"model":"claude-sonnet-5-6","effort":"medium"},"build":{"model":"claude-opus-5-6","effort":"high"}}}' > "$MAIN/dev/roles.json"
seen() { jq -cn --arg s "$1" --arg r "$2" --arg m "${3:-}" --arg e "${4:-}" '{session:$s, host:"local_\($s)", role:$r, brief:{role:$r, model:$m, effort:$e}, last:null}' > "$STATE/sessions/$1.json"; }
seen picked build; seen lead lead claude-haiku-5-5 low; seen reset build; seen based build; seen briefed build claude-fable-5-2 xhigh; seen gone ""
{ echo '{"ts":"t1","session":"picked","model":"claude-opus-5-6","effort":"low","reason":"r","source":"app"}'
  echo '{"ts":"t2","session":"local_lead","model":"claude-opus-5-6[1m]","effort":"high","reason":"owner: yes"}'
  echo '{"ts":"t3","session":"reset","model":"claude-opus-5-6","effort":"low","reason":"r","source":"app"}'
  echo 'not json'
  echo '{"ts":"t4","session":"reset","reason":"r","source":"reset"}'
  echo '{"ts":"t5","session":"based","model":"claude-opus-5-6","effort":"low","reason":"owner: yes"}'
  echo '{"ts":"t6","session":"based","model":"claude-opus-5-6-20260101","effort":"high","reason":"owner: back"}'
  echo '{"ts":"t7","session":"briefed","model":"claude-fable-5-2","effort":"xhigh","reason":"r"}'
  echo '{"ts":"t8","session":"gone","model":"claude-fable-5-2","effort":"xhigh","reason":"r"}'
  echo '{"ts":"t9","session":"unseen","model":"claude-fable-5-2","effort":"xhigh","reason":"r"}'; } > "$STATE/overrides.jsonl"
run
check "an accepted change prints an OVERRIDE line" 'grep -x "OVERRIDE: session=picked role=build model=claude-opus-5-6 effort=low source=app since=t1" <<<"$OUT" >/dev/null'
check "a record written by role-override.sh prints one with source=lead" 'grep -x "OVERRIDE: session=lead role=lead model=claude-opus-5-6 effort=high source=lead since=t2" <<<"$OUT" >/dev/null'
check "a session back at its base values prints none" '! grep -E "^OVERRIDE: session=(reset|based|briefed) " <<<"$OUT" >/dev/null'
check "nor does a session without a role, or one the guard does not remember" '[ "$(grep -c "^OVERRIDE: " <<<"$OUT")" = 2 ]'

git -C "$MAIN" checkout -q -- f; git -C "$MAIN" commit -q --allow-empty -m local; run
check "a diverged main checkout" '[[ "$TOP" == *"trunk=clean level=diverged"* ]]'
rm "$PRS"; run
check "an unreachable GitHub is said, not hidden" '[ $RC -eq 0 ] && [[ "$TOP" == *prs=unknown* ]]'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
