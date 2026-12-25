#!/usr/bin/env bash
# merge-pr.sh — the whole merge decision for a session-lane PR into staging.
#
# Usage: merge-pr.sh <PR> [--merge]
#
# Prints one token line:
#   MERGE=ok      pr=N head=SHA [gate_files=a,b] [merged=yes] [followups=N|unread [issue=URL|failed]]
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
# followups=N is the number of points under `### Follow-ups` in that review; a review
# without the section prints none. After the merge they go word for word into one
# issue with the label `excluded`. When it cannot be opened the merge stands:
# issue=failed, the text is kept in the state folder, and stderr has the command.
#
# followups=unread: the review has no such section, but a heading that names
# follow-ups in another form, such as `### Follow-ups (2)`. It is no condition. The
# same issue is opened, with a link to the review in place of the points.
#
# Exit: 0 ok, 1 refused, 2 usage, 3 wait.

set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=dev/scripts/_dev-lib.sh
source "$HERE/_dev-lib.sh"
# shellcheck source=scripts/check-conventional-title.sh
source "$HERE/../../scripts/check-conventional-title.sh"

LIVE_RE='^(skills|scripts|hooks|agents|shared|\.claude-plugin)/'
GATE_RE='^(\.github/|\.claude/settings\.json$|dev/hooks/|dev/scripts/merge-pr\.sh$|dev/briefs/review\.md$|tests/[^/]*\.allow$|tests/test-dev-)'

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

# follow_ups: the review on stdin -> the number of points under `### Follow-ups`, then
# the section as it stands. It ends at the next heading of level 1 to 3; inside a
# code block nothing is a heading or a point. Without such a section it prints
# "unread" when another heading names follow-ups, and fails when none does.
follow_ups() {
  awk '
    function mark(line,   m) { # the fence a line opens or closes, or ""
      sub(/^[ \t]+/, "", line)
      if (match(line, /^(````*|~~~~*)/) == 0) return ""
      m = substr(line, 1, RLENGTH); rest = substr(line, RLENGTH + 1)
      return (m ~ /^`/ && rest ~ /`/) ? "" : m
    }
    {
      m = mark($0); code = (fence != "" || m != "")
      if (fence == "") fence = m
      else if (index(m, fence) == 1 && rest ~ /^[ \t]*$/) fence = ""
      if (!code && $0 ~ /^ ? ? ?##?#?#?#?#?[ \t]/ && tolower($0) ~ /follow[^a-z]*up/) other = 1
      if (!code && $0 ~ /^ ? ? ?##?#?([ \t]|$)/) {
        if (on) on = 2
        else if ($0 ~ /^ ? ? ?###[ \t]+Follow-ups[ \t]*$/) { on = 1; next }
      }
      if (on != 1) next
      if (!code && $0 ~ /^(-|[0-9]+\.)([ \t]|$)/) n++
      if (text != "" || $0 !~ /^[ \t]*$/) text = text $0 "\n"
    }
    END {
      if (!on) { if (other) print "unread"; exit !other }
      said = tolower(text); gsub(/^[ \t\n]*[0-9]+\.[ \t]|[-*_. \t\n]/, "", said)
      if (said == "" || said == "none") n = 0
      else if (!n) n = 1
      printf "%d\n%s", n, text
    }'
}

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
    | (.html_url // "") as $url | (.body // "" | gsub("\r"; "")) | select(test("^## Review[ \t]*(\n|$)"))
    | { body: ., url: $url, verdict: ((capture("(^|\n)\\*\\*Verdict:\\*\\* (?<v>Approved|Flagged)[ \t]*(\n|$)") | .v) // "none"),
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
FILES="$(jq -rs 'add[]? | .filename, (.previous_filename // empty)' <<<"$RAW" | LC_ALL=C sort -u)"
[ -n "$FILES" ] || refused gh "(empty file list)"
GATE="$(grep -E "$GATE_RE" <<<"$FILES" | paste -sd, - || true)"
if [ "$(jq -r '.role // empty' "$STATE_DIR/lease.json" 2>/dev/null || true)" = campaign ] \
    && grep -E "$LIVE_RE" <<<"$FILES" >/dev/null; then
  wait_for campaign "(the diff touches the live plugin while a campaign holds the lease)"
fi

COUNT="" POINTS=""
if POINTS="$(jq -r 'last.body' <<<"$REVIEWS" | follow_ups)"; then
  COUNT="${POINTS%%$'\n'*}" POINTS="${POINTS#*$'\n'}"
fi

OK="MERGE=ok pr=$PR head=$HEAD${GATE:+ gate_files=$GATE}"
if [ "$DO_MERGE" -eq 0 ]; then
  echo "$OK${COUNT:+ followups=$COUNT}"
  exit 0
fi

ERR="$(gh pr merge "$PR" --merge --match-head-commit "$HEAD" 2>&1 >/dev/null)" \
  || refused merge-failed "($(head -1 <<<"$ERR"))"
if [ -n "$GATE" ]; then
  gh pr comment "$PR" --body "Merged by \`dev/scripts/merge-pr.sh\`. Gate files changed: \`${GATE//,/\`, \`}\`" >/dev/null \
    || echo "merge-pr: merged, but the gate-file comment was not posted" >&2
fi
ISSUE="" BODY=""
if [ "$COUNT" = unread ]; then
  BODY="The review that approved #$PR at $HEAD names follow-ups under a heading that is not \`### Follow-ups\`. They are not copied here: read them in that review."$'\n\n'"$(jq -r last.url <<<"$REVIEWS")"
elif [ "${COUNT:-0}" -gt 0 ]; then
  BODY="From the review that approved #$PR at $HEAD, word for word."$'\n\n'"$POINTS"
fi
if [ -n "$BODY" ]; then
  TITLE="Follow-ups of #$PR: $(field .title)"
  if MADE="$(gh issue create --title "$TITLE" --label excluded --body-file - <<<"$BODY" 2>&1)" \
      && ISSUE="$(grep -oE 'https://[^ ]+/issues/[0-9]+' <<<"$MADE" | tail -1)" && [ -n "$ISSUE" ]; then
    :
  else
    ISSUE=failed KEPT="$STATE_DIR/followups-$PR.md"
    mkdir -p "$STATE_DIR"; printf '%s\n' "$BODY" > "$KEPT"
    [ -z "$MADE" ] || echo "merge-pr: gh: $(head -1 <<<"$MADE")" >&2
    printf 'merge-pr: merged, but the follow-up issue was not opened: gh issue create --title %q --label excluded --body-file %q\n' \
      "$TITLE" "$KEPT" >&2
  fi
fi
echo "$OK merged=yes${COUNT:+ followups=$COUNT}${ISSUE:+ issue=$ISSUE}"
