#!/usr/bin/env bash
# trunk-lease.sh — the trunk lease and the lead pin (docs/dev-structure.md).
#
# Usage:
#   trunk-lease.sh acquire --role campaign|release|hotfix [--slate TEXT]
#   trunk-lease.sh release [--force]
#   trunk-lease.sh status
#   trunk-lease.sh claim-lead
#   trunk-lease.sh release-lead [--force]
#
# The lease names the one session that may operate on the main checkout; the pin
# names the lead. Both are one JSON file in the MAIN checkout's
# .claude/scratch/dev/, whatever the caller's cwd. The caller is identified by
# CLAUDE_CODE_SESSION_ID. --force takes them from a dead session; it is logged.
#
# Exit: 0 done, 1 refused (one LEASE=/LEAD= token line says why), 2 usage.

set -uo pipefail
# shellcheck source=dev/scripts/_dev-lib.sh
source "$(cd "$(dirname "$0")" && pwd)/_dev-lib.sh"

usage() { sed -n '4,9p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

CMD="${1:-}"
[ -n "$CMD" ] || usage
shift
ROLE="" SLATE="" FORCE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --role) ROLE="${2:-}"; shift 2 || usage ;;
    --slate) SLATE="${2:-}"; shift 2 || usage ;;
    --force) FORCE=1; shift ;;
    *) usage ;;
  esac
done

DIR="$(dev_state_dir)" || { echo "trunk-lease: not inside a git repository" >&2; exit 2; }
LEASE="$DIR/lease.json"
LEAD="$DIR/lead.json"
ME="${CLAUDE_CODE_SESSION_ID:-}"

holder() { jq -r '.session_id // empty' "$1" 2>/dev/null || true; }

need_id() {
  [ -n "$ME" ] || { echo "trunk-lease: CLAUDE_CODE_SESSION_ID is not set; run this from a Claude Code session" >&2; exit 2; }
}

# Create FILE from stdin only if it does not exist. ln is atomic, so of two
# sessions racing for the lease exactly one wins.
create_once() {
  local tmp rc=0
  mkdir -p "$DIR"
  tmp="$(mktemp "$DIR/.new.XXXXXX")" || return 1
  cat > "$tmp"
  ln "$tmp" "$1" 2>/dev/null || rc=1
  rm -f "$tmp"
  return "$rc"
}

# drop TOKEN FILE — remove FILE when the caller holds it, or with --force.
drop() {
  local token="$1" file="$2" have
  [ -e "$file" ] || { echo "$token=free"; exit 0; }
  have="$(holder "$file")"
  if [ "$have" != "$ME" ] && [ "$FORCE" -ne 1 ]; then
    echo "$token=refused reason=not-holder holder=${have:-unreadable}"
    exit 1
  fi
  rm -f "$file"
  dev_log "$CMD" "holder=$have force=$FORCE"
  echo "$token=free"
}

in_worktree_session() { [ -n "${CLAUDE_CODE_HOST_WORKTREE:-}" ]; }

case "$CMD" in
  acquire)
    case "$ROLE" in campaign|release|hotfix) ;; *) usage ;; esac
    need_id
    if [ "$(holder "$LEAD")" = "$ME" ]; then
      echo "LEASE=refused reason=lead (the lead starts a trunk session instead)"; exit 1
    fi
    if in_worktree_session; then
      echo "LEASE=refused reason=worktree-session (trunk work runs in the main checkout)"; exit 1
    fi
    if ! jq -n --arg r "$ROLE" --arg s "$ME" --arg t "$(dev_now)" --arg l "$SLATE" \
        '{role:$r, session_id:$s, acquired_at:$t, slate:$l}' | create_once "$LEASE"; then
      echo "LEASE=refused reason=held role=$(jq -r '.role // "?"' "$LEASE" 2>/dev/null) holder=$(holder "$LEASE")"; exit 1
    fi
    dev_log acquire "role=$ROLE slate=$SLATE"
    echo "LEASE=held role=$ROLE holder=$ME"
    ;;
  release)
    need_id
    drop LEASE "$LEASE"
    ;;
  status)
    if [ -e "$LEASE" ]; then
      jq -r '"LEASE=held role=\(.role) holder=\(.session_id) since=\(.acquired_at)"' "$LEASE" 2>/dev/null \
        || echo "LEASE=held role=? holder=unreadable"
    else
      echo "LEASE=free"
    fi
    if [ -e "$LEAD" ]; then echo "LEAD=$(holder "$LEAD")"; else echo "LEAD=none"; fi
    ;;
  claim-lead)
    need_id
    if in_worktree_session; then
      echo "LEAD=refused reason=worktree-session (the lead runs in the main checkout)"; exit 1
    fi
    if [ "$(holder "$LEASE")" = "$ME" ]; then
      echo "LEAD=refused reason=holds-lease"; exit 1
    fi
    if ! jq -n --arg s "$ME" --arg t "$(dev_now)" '{session_id:$s, claimed_at:$t}' | create_once "$LEAD"; then
      have="$(holder "$LEAD")"
      if [ "$have" != "$ME" ]; then
        echo "LEAD=refused reason=held holder=${have:-unreadable}"; exit 1
      fi
    else
      dev_log claim-lead
    fi
    echo "LEAD=$ME"
    ;;
  release-lead)
    need_id
    drop LEAD "$LEAD"
    ;;
  *) usage ;;
esac
