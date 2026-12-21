#!/usr/bin/env bash
# merge-pr.sh — the whole merge decision for a session-lane PR into staging.
#
# Usage: merge-pr.sh <PR> [--merge]
#
# Prints one token line:
#   MERGE=ok      pr=N head=SHA [gate_files=a,b] [merged=yes]
#   MERGE=wait    reason=ci|review|mergeable|campaign ...
#   MERGE=refused reason=caller|state|base|title|ci|conflict|review|review-rounds|
#                 review-model|gh|merge-failed ...
#
# ok needs all of: open, not a draft, base staging, a conventional title; at least
# one check and every check successful; mergeable and clean; the last `## Review`
# comment by an author with write access is Approved for the current head; that
# review's audit record (guard rule G9) shows it ran at the dev/roles.json row;
# and no campaign lease while the diff touches the live plugin.
#
# --merge re-checks everything, merges with a merge commit pinned to the head it
# checked, and posts one comment naming any gate files. It is the lead's: it
# refuses in a worktree session.
#
# Exit: 0 ok, 1 refused, 2 usage, 3 wait.

set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=dev/scripts/_dev-lib.sh
source "$HERE/_dev-lib.sh"
# shellcheck source=scripts/check-conventional-title.sh
source "$HERE/../../scripts/check-conventional-title.sh"

LIVE_RE='^(skills|scripts|hooks|agents|shared|\.claude-plugin)/'
GATE_RE='^(\.github/|\.claude/settings\.json$|dev/hooks/|tests/[^/]*\.allow$|tests/test-dev-)'

PR="" DO_MERGE=0
for a in "$@"; do
  case "$a" in
    --merge) DO_MERGE=1 ;;
    *[!0-9]*|"") PR=""; break ;;
    *) PR="$a" ;;
  esac
done
[ -n "$PR" ] || { echo "usage: merge-pr.sh <PR> [--merge]" >&2; exit 2; }

refused() { echo "MERGE=refused reason=$1 pr=$PR${2:+ $2}"; exit 1; }
wait_for() { echo "MERGE=wait reason=$1 pr=$PR${2:+ $2}"; exit 3; }

if [ "$DO_MERGE" -eq 1 ] && [ -n "${CLAUDE_CODE_HOST_WORKTREE:-}" ]; then
  refused caller "(only the lead merges; this is a worktree session)"
fi
STATE_DIR="$(dev_state_dir)" || { echo "merge-pr: not inside a git repository" >&2; exit 2; }

# GitHub computes mergeability on demand and answers UNKNOWN the first time.
for try in 1 2 3; do
  VIEW="$(gh pr view "$PR" --json state,isDraft,title,baseRefName,headRefOid,mergeable,mergeStateStatus,statusCheckRollup)" \
    || refused gh "(gh pr view failed)"
  [ "$(jq -r .mergeable <<<"$VIEW")" = UNKNOWN ] || break
  [ "$try" -eq 3 ] || sleep "${MERGE_PR_RETRY_SECONDS:-3}"
done
field() { jq -r "$1" <<<"$VIEW"; }
HEAD="$(field .headRefOid)"

[ "$(field .state)" = OPEN ] || refused state "state=$(field .state)"
[ "$(field .isDraft)" = false ] || refused state "state=DRAFT"
[ "$(field .baseRefName)" = staging ] || refused base "base=$(field .baseRefName)"
check_conventional_title "$(field .title)" || refused title "(see scripts/check-conventional-title.sh)"

# --- CI: at least one check, every one successful ---------------------------
CI="$(field '
  [.statusCheckRollup[]? | if .__typename == "StatusContext" then .state
    elif .status != "COMPLETED" then "PENDING" else .conclusion end] |
  if length == 0 then "absent"
  elif any(. != "SUCCESS" and . != "PENDING" and . != "EXPECTED") then "red"
  elif any(. != "SUCCESS") then "pending"
  else "green" end')"
case "$CI" in
  green) ;;
  red) refused ci "ci=red" ;;
  *) wait_for ci "ci=${CI:-unreadable}" ;;
esac

[ "$(field .mergeable)" != CONFLICTING ] || refused conflict
if [ "$(field .mergeable)" != MERGEABLE ] || [ "$(field .mergeStateStatus)" != CLEAN ]; then
  wait_for mergeable "state=$(field .mergeStateStatus)"
fi

# --- the review -------------------------------------------------------------
# The repository is public: only a comment by an author with write access counts.
RAW="$(gh api --paginate "repos/{owner}/{repo}/issues/$PR/comments")" || refused gh "(reading comments failed)"
REVIEWS="$(jq -cs '
  [ add[]? | select(.author_association | IN("OWNER","MEMBER","COLLABORATOR"))
    | (.body // "" | gsub("\r"; "")) | select(test("^## Review[ \t]*(\n|$)"))
    | { verdict: ((capture("(^|\n)\\*\\*Verdict:\\*\\* (?<v>Approved|Flagged)[ \t]*(\n|$)") | .v) // "none"),
        head: ((capture("(^|\n)\\*\\*Head:\\*\\* `?(?<h>[0-9a-f]{40})`?[ \t]*(\n|$)") | .h) // "") } ]' <<<"$RAW")" \
  || refused gh "(unreadable comments)"
VERDICT="$(jq -r 'last.verdict // "none"' <<<"$REVIEWS")"
REVIEWED="$(jq -r 'last.head // ""' <<<"$REVIEWS")"
FLAGGED="$(jq '[.[] | select(.verdict == "Flagged")] | length' <<<"$REVIEWS")"
if [ "$VERDICT" != Approved ] || [ "$REVIEWED" != "$HEAD" ]; then
  # Two flagged rounds are the limit: a third needs the owner's word.
  [ "$FLAGGED" -lt 2 ] || refused review-rounds "flagged=$FLAGGED"
  if [ "$VERDICT" = Flagged ] && [ "$REVIEWED" = "$HEAD" ]; then refused review "verdict=Flagged"; fi
  wait_for review "verdict=$VERDICT head=$HEAD"
fi

RAN="$(jq -sr --argjson pr "$PR" --arg head "$HEAD" '
  [.[] | select(.kind == "review" and .pr == $pr and .head == $head)] | last
  | if . == null then "none" elif .ok == true then "ok" else "\(.model)/\(.effort)" end' \
  "$STATE_DIR/agent-audit.jsonl" 2>/dev/null || true)"
[ "$RAN" = ok ] || refused review-model "ran=${RAN:-none}"

# --- the diff ----------------------------------------------------------------
RAW="$(gh api --paginate "repos/{owner}/{repo}/pulls/$PR/files")" || refused gh "(reading files failed)"
FILES="$(jq -rs 'add[]? | .filename, (.previous_filename // empty)' <<<"$RAW" | sort -u)"
[ -n "$FILES" ] || refused gh "(empty file list)"
GATE="$(grep -E "$GATE_RE" <<<"$FILES" | paste -sd, - || true)"
if [ "$(jq -r '.role // empty' "$STATE_DIR/lease.json" 2>/dev/null || true)" = campaign ] \
    && grep -E "$LIVE_RE" <<<"$FILES" >/dev/null; then
  wait_for campaign "(the diff touches the live plugin while a campaign holds the lease)"
fi

OK="MERGE=ok pr=$PR head=$HEAD${GATE:+ gate_files=$GATE}"
if [ "$DO_MERGE" -eq 0 ]; then
  echo "$OK"
  exit 0
fi

ERR="$(gh pr merge "$PR" --merge --match-head-commit "$HEAD" 2>&1 >/dev/null)" \
  || refused merge-failed "($(head -1 <<<"$ERR"))"
if [ -n "$GATE" ]; then
  gh pr comment "$PR" --body "Merged by \`dev/scripts/merge-pr.sh\`. Gate files changed: \`${GATE//,/\`, \`}\`" >/dev/null \
    || echo "merge-pr: merged, but the gate-file comment was not posted" >&2
fi
echo "$OK merged=yes"
