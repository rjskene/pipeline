#!/bin/bash
# next-status.sh — where the pipeline stands: the routing table, the runs, and the open
# issues by stage. Reads only: it changes nothing here or on GitHub.
#
# Usage: next-status.sh
# Prints the routing table, then one line for each run that is not done and for the newest
# one, then the open issues that carry one of the plugin's labels, in one of six groups:
#   IN PROGRESS, PR OPEN, PARKED (with the reason token of the last Parked comment),
#   READY, HELD (with the label that keeps it out of runs), MERGED (still open)
# An issue in two groups is in the first of: held, parked, pr-open, in-progress, ready.
# A title is printed only when its author has write access.
# Exit: 0; 1 GitHub could not be read or the project is not set up; 2 usage error.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ $# -eq 0 ] || { echo "Usage: next-status.sh" >&2; exit 2; }
die() { echo "next-status.sh: $1" >&2; exit 1; }

# --- The main checkout and its config, loaded as usage-gate.sh does ----------------
root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  root="$(dirname "$common")"
fi
root="$(cd "${root:-$PWD}" 2>/dev/null && pwd -P)" || die "no such folder: ${PIPELINE_PROJECT_ROOT:-}"
cfg="$root/pipeline.config"
if [ -f "$cfg" ]; then
  # `declare -px NAME` prints a re-runnable export of the caller's value.
  preset=""
  while IFS= read -r name; do
    preset+="$(declare -px "$name")"$'\n'
  done < <(compgen -e | grep '^PIPELINE_' || true)
  set +u -a
  # shellcheck disable=SC1090
  . "$cfg" >/dev/null 2>&1 </dev/null || true
  set -u +a
  eval "$preset"
fi
export PIPELINE_PROJECT_ROOT="$root"

bash "$SELF_DIR/next-resolve-role.sh" --table

# --- Runs -----------------------------------------------------------------------------
echo; echo "RUNS"
state="$root/.claude/scratch/pipeline-next"
newest=1; shown=0
while IFS= read -r file; do
  line="$(jq -r --argjson newest "$newest" 'select($newest == 1 or .status != "done")
    | "  \(.status) session=\(.session) updated=\(.updated) issues=\([.slate[]? | "#\(.)"] | join(",") | if . == "" then "none" else . end)"
      + (if .status | IN("paused", "stalled") then " resume: /pipeline-next:run --resume"
         elif .status == "halted" then .issues as $i | " resume: /pipeline-next:run "
           + ([.waves[]?.issues[] | select($i["\(.)"].state == "open") | tostring] | join(" ")) + (if .campaign then " --campaign" else "" end)
         else "" end)' \
    "$file" 2>/dev/null)" || line="  unreadable: $file"
  newest=0
  [ -z "$line" ] || { echo "$line"; shown=1; }
done < <(ls -t "$state"/run-*.json 2>/dev/null)
[ "$shown" -eq 1 ] || echo "  none"

# --- Issues ---------------------------------------------------------------------------
repo="${PIPELINE_REPO:-}"
[ -n "$repo" ] || die "PIPELINE_REPO is not set in $cfg"
tmp="$(mktemp -d)" || die "no temporary folder"
trap 'rm -rf "$tmp"' EXIT
gh api --paginate "repos/$repo/issues?state=open&per_page=100" --jq '.[] | select(has("pull_request") | not)
  | {number, title, trusted: (.author_association | IN("OWNER", "MEMBER", "COLLABORATOR")), labels: [.labels[].name | ascii_downcase]}' \
  > "$tmp/issues" 2>"$tmp/err" </dev/null || die "the issues could not be read: $(tail -n 1 "$tmp/err")"
gh pr list --repo "$repo" --state open --limit 1000 --json number,isCrossRepository,body,closingIssuesReferences \
  > "$tmp/prs" 2>"$tmp/err" </dev/null || die "the pull requests could not be read: $(tail -n 1 "$tmp/err")"

# shellcheck source=/dev/null
source "$SELF_DIR/lib/repo-contract-setup.sh"
held="$(while IFS='|' read -r key default _; do
  case "$key" in
    HUMAN|EXCLUDED|LATER|BRAINSTORM|needs-repro|needs-consolidation) resolve_label_name "$key" "$default" | tr '|' '\n'; echo ;;
  esac
done < "$SELF_DIR/../contract/labels.psv" | sed '/^$/d')"

# <group> TAB <priority> TAB <issue> TAB <the rest of the line>
jq -rs --arg held "$held" --slurpfile prs "$tmp/prs" '
  ($held | ascii_downcase | split("\n")) as $held
  | .[] | . as $i | .labels as $l | ([$held[] | select(IN($l[]))] | first) as $hold
  | (if $hold then "HELD" elif "block-failed" | IN($l[]) then "PARKED" elif "pr-open" | IN($l[]) then "PR OPEN"
     elif "in-progress" | IN($l[]) then "IN PROGRESS" elif "ready" | IN($l[]) then "READY"
     elif "merged" | IN($l[]) then "MERGED" else empty end) as $group
  # GitHub fills closingIssuesReferences only for a pull request into the default branch.
  | [$prs[0][] | select((.isCrossRepository | not) and (any(.closingIssuesReferences[]?; .number == $i.number)
      or ((.body // "") | test("\\b(close[sd]?|fix(e[sd])?|resolve[sd]?):?[ \t]+#\($i.number)\\b"; "i")))) | "PR #\(.number)"] as $pr
  | [$group, ([$l[] | select(startswith("priority/"))] | min // "priority/p9"), .number,
     ([if .trusted then (.title | gsub("[[:cntrl:]]"; " ")) else "(title not shown: its author has no write access)" end,
       (if $group == "HELD" then "label=\($hold)" else empty end)] + $pr | join("  "))] | @tsv' \
  "$tmp/issues" > "$tmp/rows" 2>"$tmp/err" || die "GitHub gave an answer that could not be read: $(tail -n 1 "$tmp/err")"

for group in "IN PROGRESS" "PR OPEN" PARKED READY HELD MERGED; do
  awk -F'\t' -v g="$group" '$1 == g' "$tmp/rows" | sort -t$'\t' -k2,2 -k3,3n > "$tmp/group"
  echo; echo "$group ($(wc -l < "$tmp/group" | tr -d ' '))"
  while IFS=$'\t' read -r _ _ n rest; do
    if [ "$group" = PARKED ]; then
      reason="$(bash "$SELF_DIR/filter-trusted-comments.sh" --json "$n" 2>/dev/null </dev/null \
        | jq -r '[.comments[].body | select(startswith("## Parked"))] | last // "" | capture("(?m)^Reason: `(?<r>[a-z0-9-]+)`").r' 2>/dev/null)"
      rest="reason=${reason:-unknown}  $rest"
    fi
    echo "  #$n  $rest"
  done < "$tmp/group"
done
