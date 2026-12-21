#!/bin/bash
# Tests for dev/scripts/trunk-lease.sh and role-override.sh (docs/dev-structure.md):
# one lease, one lead pin, state only in the main checkout.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LEASE="$REPO_ROOT/dev/scripts/trunk-lease.sh"
OVERRIDE="$REPO_ROOT/dev/scripts/role-override.sh"
unset CLAUDE_CODE_HOST_WORKTREE CLAUDE_CODE_SESSION_ID

PASS=0; FAIL=0
check() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1 (out=${OUT:-} rc=${RC:-})"; FAIL=$((FAIL+1)); fi; }

T="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$T"' EXIT
MAIN="$T/main"
git init -q -b staging "$MAIN"
git -C "$MAIN" -c user.email=t@e.com -c user.name=T commit -q --allow-empty -m init
git -C "$MAIN" worktree add -q -b child "$MAIN/.claude/worktrees/child" 2>/dev/null
STATE="$MAIN/.claude/scratch/dev"

as() { # SESSION CWD SCRIPT ARGS...
  local id="$1" dir="$2"; shift 2
  OUT="$(cd "$dir" && CLAUDE_CODE_SESSION_ID="$id" bash "$@" 2>&1)"; RC=$?
}

as t1 "$MAIN" "$LEASE" status
check "status: free, no lead" '[ "$OUT" = "LEASE=free
LEAD=none" ]'

as lead "$MAIN" "$LEASE" claim-lead
check "claim-lead pins the caller" '[ $RC -eq 0 ] && [ "$(jq -r .session_id "$STATE/lead.json")" = lead ]'
as lead "$MAIN" "$LEASE" claim-lead
check "claim-lead is idempotent for the holder" '[ $RC -eq 0 ]'
as other "$MAIN" "$LEASE" claim-lead
check "claim-lead refuses a second session" '[ $RC -eq 1 ] && [[ "$OUT" == *reason=held* ]]'

as lead "$MAIN" "$LEASE" acquire --role campaign
check "acquire by the pinned lead fails" '[ $RC -eq 1 ] && [[ "$OUT" == *reason=lead* ]] && [ ! -e "$STATE/lease.json" ]'
as t1 "$MAIN" "$LEASE" acquire --role party
check "acquire refuses an unknown role" '[ $RC -eq 2 ] && [ ! -e "$STATE/lease.json" ]'

as t1 "$MAIN/.claude/worktrees/child" "$LEASE" acquire --role campaign --slate "1 2"
check "acquire from a worktree cwd succeeds" '[ $RC -eq 0 ]'
check "state lands in the main checkout" '[ "$(jq -r .role "$STATE/lease.json")" = campaign ] && [ "$(jq -r .slate "$STATE/lease.json")" = "1 2" ]'
check "no state lands in the worktree" '[ ! -e "$MAIN/.claude/worktrees/child/.claude" ]'
as t2 "$MAIN" "$LEASE" acquire --role release
check "a second acquire fails while one is held" '[ $RC -eq 1 ] && [[ "$OUT" == *reason=held*holder=t1* ]] && [ "$(jq -r .session_id "$STATE/lease.json")" = t1 ]'
as t1 "$MAIN" "$LEASE" claim-lead
check "claim-lead refuses the lease holder" '[ $RC -eq 1 ]'
as t2 "$MAIN" "$LEASE" release
check "release by a non-holder fails" '[ $RC -eq 1 ] && [ -e "$STATE/lease.json" ]'
as t2 "$MAIN" "$LEASE" release --force
check "release --force works and is logged" '[ $RC -eq 0 ] && [ ! -e "$STATE/lease.json" ] && [ "$(jq -r "select(.event == \"release\") | .detail" "$STATE/log.jsonl")" = "holder=t1 force=1" ]'
as t1 "$MAIN" "$LEASE" acquire --role hotfix
as t1 "$MAIN" "$LEASE" release
check "the holder releases without --force" '[ $RC -eq 0 ] && [ ! -e "$STATE/lease.json" ]'

for n in 1 2 3 4 5 6; do
  ( cd "$MAIN" && CLAUDE_CODE_SESSION_ID="r$n" bash "$LEASE" acquire --role campaign >"$T/race.$n" 2>&1 ) &
done
wait
check "a race has exactly one winner" '[ "$(cat "$T"/race.* | grep -c ^LEASE=held)" = 1 ]'
check "no temporary file is left" '[ -z "$(find "$STATE" -name ".new.*")" ]'
rm -f "$STATE/lease.json"

for c in "acquire --role campaign" claim-lead; do
  # shellcheck disable=SC2086
  OUT="$(cd "$MAIN" && CLAUDE_CODE_HOST_WORKTREE="$MAIN/.claude/worktrees/child" CLAUDE_CODE_SESSION_ID=w bash "$LEASE" $c 2>&1)"; RC=$?
  check "a worktree session cannot ${c%% *}" '[ $RC -eq 1 ] && [[ "$OUT" == *reason=worktree-session* ]]'
done
OUT="$(cd "$MAIN" && bash "$LEASE" acquire --role campaign 2>&1)"; RC=$?
check "acquire without a session id fails" '[ $RC -eq 2 ] && [ ! -e "$STATE/lease.json" ]'

as other "$MAIN" "$OVERRIDE" --session s --model claude-fable-5-2 --effort high --reason x
check "role-override refuses anyone but the lead" '[ $RC -eq 1 ] && [ ! -e "$STATE/overrides.jsonl" ]'
as lead "$MAIN" "$OVERRIDE" --session s --model claude-fable-5-2 --effort high
check "role-override needs a reason" '[ $RC -eq 2 ] && [ ! -e "$STATE/overrides.jsonl" ]'
as lead "$MAIN" "$OVERRIDE" --session s --model claude-fable-5-2 --effort high --reason "owner: yes"
check "role-override records the lead's exception" '[ $RC -eq 0 ] && [ "$(jq -r .reason "$STATE/overrides.jsonl")" = "owner: yes" ]'

as lead "$MAIN" "$LEASE" release-lead
check "release-lead unpins" '[ $RC -eq 0 ] && [ ! -e "$STATE/lead.json" ]'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
