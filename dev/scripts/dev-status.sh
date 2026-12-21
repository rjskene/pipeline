#!/usr/bin/env bash
# dev-status.sh — one-look state of the development structure, for the lead.
#
# Usage: dev-status.sh
#
# First line, tokens only:
#   DEV: guard=on|off lead=ID|none lease=free|ROLE trunk=clean|dirty|off-staging
#        level=yes|behind:N|ahead:N|diverged|unknown prs=N overlaps=N audit_bad=N
# Then one line each:
#   LEASE:    who holds it, since when
#   TRUNK:    a tracked change in the main checkout (nobody edits it by hand)
#   PR:       an open pull request into staging
#   OVERLAP:  a file that more than one of them changes
#   SESSION:  a session branch in a worktree, with the age of its last commit
#   AUDIT:    a subagent that ran at another model or effort than its row (last 5)
#
# Read-only apart from fetching origin/staging. Always exits 0 inside a repository.

set -uo pipefail
# shellcheck source=dev/scripts/_dev-lib.sh
source "$(cd "$(dirname "$0")" && pwd)/_dev-lib.sh"

MAIN="$(dev_main_checkout)" || { echo "dev-status: not inside a git repository" >&2; exit 2; }
DIR="$MAIN/.claude/scratch/dev"

GUARD=off; [ -e "$DIR/guard.on" ] && GUARD=on
LEAD="$(jq -r '.session_id // empty' "$DIR/lead.json" 2>/dev/null || true)"
LEASE="$(jq -r '.role // empty' "$DIR/lease.json" 2>/dev/null || true)"
[ -n "$LEASE" ] || { [ -e "$DIR/lease.json" ] && LEASE=unreadable; }

DIRTY="$(git -C "$MAIN" status --porcelain --untracked-files=no 2>/dev/null)"
TRUNK=clean
[ -z "$DIRTY" ] || TRUNK=dirty
[ "$(git -C "$MAIN" symbolic-ref --short HEAD 2>/dev/null)" = staging ] || TRUNK=off-staging

LEVEL=unknown
if git -C "$MAIN" fetch -q origin '+refs/heads/staging:refs/remotes/origin/staging' 2>/dev/null \
    && COUNTS="$(git -C "$MAIN" rev-list --left-right --count HEAD...origin/staging 2>/dev/null)"; then
  read -r AHEAD BEHIND <<<"$COUNTS"
  case "$AHEAD:$BEHIND" in
    0:0) LEVEL=yes ;;
    0:*) LEVEL="behind:$BEHIND" ;;
    *:0) LEVEL="ahead:$AHEAD" ;;
    *) LEVEL=diverged ;;
  esac
fi

if PRS="$(gh pr list --state open --base staging --limit 100 --json number,title,headRefName,files 2>/dev/null)"; then
  NPRS="$(jq length <<<"$PRS")"
  OVERLAPS="$(jq -r '[.[] | .number as $n | .files[]? | {n: $n, p: .path}] | group_by(.p)[]
    | select(length > 1) | "OVERLAP: \(.[0].p) \(map("#\(.n)") | join(" "))"' <<<"$PRS")"
else
  PRS='[]' NPRS=unknown OVERLAPS=""
fi
BAD="$(jq -r 'select(.ok == false) | "AUDIT: \(.ts) \(.kind)\(if .pr then " pr=#\(.pr)" else "" end) ran=\(.model)/\(.effort) want=\(.want_model)/\(.want_effort) session=\(.session_id)"' \
  "$DIR/agent-audit.jsonl" 2>/dev/null || true)"

echo "DEV: guard=$GUARD lead=${LEAD:-none} lease=${LEASE:-free} trunk=$TRUNK level=$LEVEL prs=$NPRS overlaps=$(grep -c . <<<"$OVERLAPS") audit_bad=$(grep -c . <<<"$BAD")"
if [ -n "$LEASE" ]; then
  jq -r '"LEASE: \(.role) held by \(.session_id) since \(.acquired_at)\(if (.slate // "") != "" then " slate=\(.slate)" else "" end)"' "$DIR/lease.json" 2>/dev/null || true
fi
[ -z "$DIRTY" ] || sed 's/^/TRUNK: /' <<<"$DIRTY"
jq -r '.[] | "PR: #\(.number) \(.headRefName) \(.title)"' <<<"$PRS"
[ -z "$OVERLAPS" ] || echo "$OVERLAPS"
git -C "$MAIN" for-each-ref refs/heads/claude/ \
  --format='%(if)%(worktreepath)%(then)SESSION: %(refname:short) last-commit=%(committerdate:relative) %(objectname:short)%(end)' \
  | grep . || true
[ -z "$BAD" ] || tail -5 <<<"$BAD"
exit 0
