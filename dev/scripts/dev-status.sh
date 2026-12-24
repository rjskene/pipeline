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
#   FOLLOWUP: an open issue with the follow-ups of a merged pull request
#   SESSION:  a session branch in a worktree, with the age of its last commit
#   OVERRIDE: a session whose exception is in force: its values, who set them (app: by
#             hand in the session; lead: role-override.sh), since when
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

FOLLOWUPS="$(gh issue list --state open --label excluded --limit 500 --json number,title 2>/dev/null \
  | jq -r '.[] | select(.title | startswith("Follow-ups of #")) | "FOLLOWUP: #\(.number) \(.title)"' 2>/dev/null || true)"
if PRS="$(gh pr list --state open --base staging --limit 100 --json number,title,headRefName,files 2>/dev/null)"; then
  NPRS="$(jq length <<<"$PRS")"
  OVERLAPS="$(jq -r '[.[] | .number as $n | .files[]? | {n: $n, p: .path}] | group_by(.p)[]
    | select(length > 1) | "OVERLAP: \(.[0].p) \(map("#\(.n)") | join(" "))"' <<<"$PRS")"
else
  PRS='[]' NPRS=unknown OVERLAPS=""
fi
BAD="$(jq -r 'select(.ok == false) | "AUDIT: \(.ts) \(.kind)\(if .pr then " pr=#\(.pr)" else "" end) ran=\(.model)/\(.effort) want=\(.want_model)/\(.want_effort) session=\(.session_id)"' \
  "$DIR/agent-audit.jsonl" 2>/dev/null || true)"
# The guard's lookup (dev/hooks/session-guard.py): a session's records in order, on
# top of its brief's values and its row; a `reset` record starts over.
OVERRIDES="$(cat "$DIR"/sessions/*.json 2>/dev/null \
  | jq -Rr --slurpfile table "$MAIN/dev/roles.json" --rawfile records "$DIR/overrides.jsonl" '
    def norm: (. // "") | gsub("^\\s+|\\s+$"; "") | sub("\\[.*\\]$"; "") | sub("-[0-9]{8}$"; "");
    def given: if (. // "") == "" then null else . end;
    [$records | split("\n")[] | fromjson? | objects] as $all
    | fromjson? | objects | . as $s
    | ($table[0].roles[.role // ""] // empty) as $row
    | (if .role == "lead" then {} else .brief // {} end) as $brief
    | {model: (($brief.model | given) // $row.model | norm), effort: (($brief.effort | given) // $row.effort)} as $base
    | [$all[] | select(.session | . != null and . != "" and (. == $s.session or . == $s.host))]
    | select(length > 0 and last.source != "reset")
    | (reduce .[] as $r ($base; if $r.source == "reset" then $base
        else {model: (($r.model | given | norm | given) // .model), effort: (($r.effort | given) // .effort)} end)) as $now
    | select($now != $base)
    | "OVERRIDE: session=\($s.session) role=\($s.role) model=\($now.model) effort=\($now.effort) source=\(last.source // "lead") since=\(last.ts)"' \
    2>/dev/null || true)"

echo "DEV: guard=$GUARD lead=${LEAD:-none} lease=${LEASE:-free} trunk=$TRUNK level=$LEVEL prs=$NPRS overlaps=$(grep -c . <<<"$OVERLAPS") audit_bad=$(grep -c . <<<"$BAD")"
if [ -n "$LEASE" ]; then
  jq -r '"LEASE: \(.role) held by \(.session_id) since \(.acquired_at)\(if (.slate // "") != "" then " slate=\(.slate)" else "" end)"' "$DIR/lease.json" 2>/dev/null || true
fi
[ -z "$DIRTY" ] || sed 's/^/TRUNK: /' <<<"$DIRTY"
jq -r '.[] | "PR: #\(.number) \(.headRefName) \(.title)"' <<<"$PRS"
[ -z "$OVERLAPS" ] || echo "$OVERLAPS"
[ -z "$FOLLOWUPS" ] || echo "$FOLLOWUPS"
git -C "$MAIN" for-each-ref refs/heads/claude/ \
  --format='%(if)%(worktreepath)%(then)SESSION: %(refname:short) last-commit=%(committerdate:relative) %(objectname:short)%(end)' \
  | grep . || true
[ -z "$OVERRIDES" ] || echo "$OVERRIDES"
[ -z "$BAD" ] || tail -5 <<<"$BAD"
exit 0
