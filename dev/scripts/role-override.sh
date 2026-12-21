#!/usr/bin/env bash
# role-override.sh — a deliberate exception to the model and effort table.
#
# Usage: role-override.sh --session ID --model MODEL --effort EFFORT --reason TEXT
#
# Run by the pinned lead, only on the owner's quoted instruction (put the quote
# in --reason). ID is the session's local_... id or its CLI session id. The guard
# reads the last record for a session; to end an exception, record the table's
# own values.
#
# Exit: 0 recorded, 1 refused, 2 usage.

set -uo pipefail
# shellcheck source=dev/scripts/_dev-lib.sh
source "$(cd "$(dirname "$0")" && pwd)/_dev-lib.sh"

SESSION="" MODEL="" EFFORT="" REASON=""
while [ $# -gt 0 ]; do
  case "$1" in
    --session) SESSION="${2:-}" ;;
    --model) MODEL="${2:-}" ;;
    --effort) EFFORT="${2:-}" ;;
    --reason) REASON="${2:-}" ;;
    *) SESSION=""; break ;;
  esac
  shift 2 || break
done
if [ -z "$SESSION" ] || [ -z "$MODEL" ] || [ -z "$EFFORT" ] || [ -z "$REASON" ]; then
  sed -n '4p' "$0" | sed 's/^# //' >&2
  exit 2
fi

DIR="$(dev_state_dir)" || { echo "role-override: not inside a git repository" >&2; exit 2; }
LEAD="$(jq -r '.session_id // empty' "$DIR/lead.json" 2>/dev/null || true)"
if [ -z "$LEAD" ] || [ "$LEAD" != "${CLAUDE_CODE_SESSION_ID:-}" ]; then
  echo "OVERRIDE=refused reason=not-lead"
  exit 1
fi
jq -cn --arg ts "$(dev_now)" --arg s "$SESSION" --arg m "$MODEL" --arg e "$EFFORT" --arg r "$REASON" \
  '{ts:$ts, session:$s, model:$m, effort:$e, reason:$r}' >> "$DIR/overrides.jsonl"
dev_log role-override "session=$SESSION model=$MODEL effort=$EFFORT reason=$REASON"
echo "OVERRIDE=recorded session=$SESSION model=$MODEL effort=$EFFORT"
