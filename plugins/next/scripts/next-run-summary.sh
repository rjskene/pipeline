#!/bin/bash
# next-run-summary.sh — after a run: which of its dispatches did not run on the model and
# effort they were given.
#
# Usage: next-run-summary.sh <session id>
# Reads .claude/scratch/pipeline-next/dispatches.jsonl under the main checkout, also when
# called from a worktree. next-on-agent-stop.py writes one JSON object per line there.
#
# Prints a first line with the counts, then one line for each dispatch of that session
# whose `match` is not true:
#   MISMATCH ...   match is false
#   UNKNOWN ...    anything else: an actual value could not be read
# A line of the record that cannot be read could belong to any session, so its number is
# always printed.
#
# Exit: 0 a summary was printed, also when there is no record or nothing for the session;
# 1 the record is there but cannot be read; 2 usage error.
set -uo pipefail

[ $# -eq 1 ] && [ -n "$1" ] || { echo "Usage: next-run-summary.sh <session id>" >&2; exit 2; }
case "$1" in
  --help|-h) echo "Usage: next-run-summary.sh <session id>"; exit 0 ;;
  -*) echo "Usage: next-run-summary.sh <session id>" >&2; exit 2 ;;
esac

root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  root="$(dirname "$common")"
fi
record="${root:-$PWD}/.claude/scratch/pipeline-next/dispatches.jsonl"

if [ ! -e "$record" ]; then
  echo "Dispatches of session $1: no record at $record, so nothing was compared."
  exit 0
fi

# Raw lines, so that one bad line does not end the reading. Printed only when jq read the
# whole file: after a read error it still summarizes what it got.
summary="$(jq -nRr --arg session "$1" --arg record "$record" '
  def text($none): if . == null or . == "" then $none else tostring | gsub("[[:cntrl:]]+"; " ") end;
  def pair($model; $effort; $none): "\($model | text($none))/\($effort | text($none))";
  [inputs] | to_entries
  | map(select(.value | test("[^[:space:]]"))
      | {line: (.key + 1), row: (.value | try fromjson catch null)}
      | .ok = ((.row | type) == "object" and (.row.session | type) == "string"))
  | map(select(.ok | not) | .line) as $bad
  | map(select(.ok and .row.session == $session) | .row) as $mine
  | ($mine | map(select(.match != true and .match != "true"))) as $off
  | "Dispatches of session \($session): " +
      (if ($mine | length) == 0 then "none in \($record), so nothing was compared."
       elif ($off | length) == 0 then "\($mine | length) recorded, all on the model and effort requested."
       else "\($mine | length) recorded, \($off | length) not confirmed on the model and effort requested:" end),
    ($off[]
      | "  \(if .match == false or .match == "false" then "MISMATCH" else "UNKNOWN" end)"
        + " \(.role | text("?")) issue=\(.issue | text("?")) attempt=\(.attempt | text("?")) task=\(.task | text("?")):"
        + " requested \(pair(.requested_model; .requested_effort; "?")),"
        + " ran on \(pair(.actual_model; .actual_effort; "unread"))"
        + " (agent \(.agent_id | text("?")), \(.ts | text("?")))"),
    (if ($bad | length) == 0 then empty
     else "Not readable, so not counted: line \($bad | map(tostring) | join(", ")) of \($record)" end)
' "$record")" || { echo "next-run-summary: $record could not be read" >&2; exit 1; }
printf '%s\n' "$summary"
