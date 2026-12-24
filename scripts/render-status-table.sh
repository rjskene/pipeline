#!/bin/bash
# render-status-table.sh — deterministic, hermetic pipeline status table
# renderer.
#
# Usage:
#   render-status-table.sh --issues <issues.json> \
#                          [--trackers <trackers.json>] \
#                          [--release-prs <release-prs.txt>] \
#                          [--open-prs <open-prs.txt>] \
#                          [--today YYYY-MM-DD]
#
# Inputs are FILES (no live `gh` calls). All three input shapes are produced
# upstream by `/pipeline:status` step 0–1:
#   issues.json     — verbatim `gh issue list --json number,title,labels,body,updatedAt`
#   trackers.json   — JSON object {"<num>": "<body string>", ...} per tracker
#   release-prs.txt — one line per release PR in the format
#                       pr=<num> ci=<pass|fail|pending> title=<title>
#                     (already emitted by scripts/list-release-prs.sh).
#   open-prs.txt    — one line per OPEN PR in the format
#                       pr=<num> base=<base> draft=<t|f> ci=<..> review=<..> \
#                         issue=<N|--> title=<title>
#                     (already emitted by scripts/list-open-prs.sh).
#
# Writes the canonical status table to stdout. Exit codes:
#   0 — success (incl. empty input that yields a minimally-headered table)
#   2 — missing/unparseable input or usage error
#
# Sources pipeline.config when present so label-name knobs
# (PIPELINE_BASE_BRANCH, PIPELINE_LABELS_*) resolve correctly.

set -uo pipefail

# ----- argv parsing ---------------------------------------------------

usage() {
  cat >&2 <<USAGE
usage: render-status-table.sh --issues <issues.json>
                              [--trackers <trackers.json>]
                              [--release-prs <release-prs.txt>]
                              [--open-prs <open-prs.txt>]
                              [--today YYYY-MM-DD]
USAGE
}

ISSUES_FILE=""
TRACKERS_FILE=""
RELEASE_PRS_FILE=""
OPEN_PRS_FILE=""
TODAY=""

while [ $# -gt 0 ]; do
  case "$1" in
    --issues)      ISSUES_FILE="${2:-}"; shift 2 ;;
    --trackers)    TRACKERS_FILE="${2:-}"; shift 2 ;;
    --release-prs) RELEASE_PRS_FILE="${2:-}"; shift 2 ;;
    --open-prs)    OPEN_PRS_FILE="${2:-}"; shift 2 ;;
    --today)       TODAY="${2:-}"; shift 2 ;;
    -h|--help)     usage; exit 0 ;;
    *)             echo "render-status-table.sh: unknown argument: $1" >&2; usage; exit 2 ;;
  esac
done

if [ -z "$ISSUES_FILE" ]; then
  echo "render-status-table.sh: --issues is required" >&2
  usage
  exit 2
fi

# Accept regular files AND bash process substitutions (/dev/fd/N) — the
# canonical /pipeline:status invocation feeds --release-prs via <(printf ...).
# Use `-r` (readable) instead of `-f` (regular file) so /dev/fd entries pass.
if [ ! -r "$ISSUES_FILE" ]; then
  echo "render-status-table.sh: --issues file not found: $ISSUES_FILE" >&2
  exit 2
fi

if [ -n "$TRACKERS_FILE" ] && [ ! -r "$TRACKERS_FILE" ]; then
  echo "render-status-table.sh: --trackers file not found: $TRACKERS_FILE" >&2
  exit 2
fi

# ----- CRLF-jq boundary hardening (#1158) ----------------------------
#
# Git-for-Windows jq (msvcrt text-mode) terminates every output line with
# \r\n. Command substitution and `read` strip the trailing \n but leave the
# \r, poisoning every jq->shell boundary below (assoc-array keys, grep -qx
# exact matches, the --trackers shape check, etc.). Route ALL jq output
# through this wrapper (except jq's own invocation inside jqr itself) so a
# CRLF-emitting jq is neutralized; on LF-only Linux tr -d '\r' is a no-op.
jqr() { jq "$@" | tr -d '\r'; }

# Fail loud on wrong trackers.json shape — the renderer expects
# {"<num>": "<body>", ...}. An array (gh issue list output) or any other
# top-level type silently fell through to "all children closed" for every
# tracker before #416.
if [ -n "$TRACKERS_FILE" ]; then
  _t_type=$(jqr -r 'type' "$TRACKERS_FILE" 2>/dev/null)
  if [ "$_t_type" != "object" ]; then
    echo "render-status-table.sh: --trackers must be a JSON object {\"<num>\": \"<body>\", ...}, got ${_t_type:-unparseable}" >&2
    exit 2
  fi
fi

if [ -n "$RELEASE_PRS_FILE" ] && [ ! -r "$RELEASE_PRS_FILE" ]; then
  echo "render-status-table.sh: --release-prs file not found: $RELEASE_PRS_FILE" >&2
  exit 2
fi

if [ -n "$OPEN_PRS_FILE" ] && [ ! -r "$OPEN_PRS_FILE" ]; then
  echo "render-status-table.sh: --open-prs file not found: $OPEN_PRS_FILE" >&2
  exit 2
fi

[ -n "$TODAY" ] || TODAY=$(date -u +%Y-%m-%d)

# ----- pipeline.config sourcing --------------------------------------

# Resolve consumer project root the same way list-release-prs.sh does: prefer
# explicit env, fall back to cwd. We don't fail if pipeline.config is absent —
# the renderer falls back to defaults baked into pipeline.config.example.
_PROJECT_ROOT="${PIPELINE_PROJECT_ROOT:-$(pwd)}"
if [ -f "$_PROJECT_ROOT/pipeline.config" ]; then
  # shellcheck disable=SC1091
  source "$_PROJECT_ROOT/pipeline.config"
fi

: "${PIPELINE_BASE_BRANCH:=staging}"
: "${PIPELINE_LABELS_EXCLUDED:=excluded}"
: "${PIPELINE_LABELS_LATER:=later}"
: "${PIPELINE_LABELS_HUMAN:=human}"
: "${PIPELINE_LABELS_BRAINSTORM:=brainstorm}"
# Next-branch routing (#1128): an issue carrying $PIPELINE_NEXT_LABEL (or the
# retained legacy `next-major-release` alias) targets $PIPELINE_NEXT_BRANCH
# instead of the base branch. Both default to `next`; override via env/config.
: "${PIPELINE_NEXT_LABEL:=next}"
: "${PIPELINE_NEXT_BRANCH:=next}"

# ----- per-row metadata projection (issues.json → flat rows) ---------
#
# jq emits one record per issue with the fields the renderer needs:
#   number, title, scope, priority_tier, priority_badge, stage
# Stage label precedence mirrors the prose spec in skills/status/SKILL.md
# (merged > pr-open > in-progress > plan-approved > plan-reviewed >
#  plan-pending > tracker > later > human > brainstorm > ready).
# cc_type comes from the conventional-commit `type(scope)?:` prefix and
# drives the within-bucket flat orphan tiebreak (chore→docs→fix→feat→other).
# orphan_stage_rank is the PRIMARY orphan sort key — a stage ordinal:
# in-flight(-1) → ready(0) → human(1) → brainstorm(2) → later(3). It
# replaces the older binary ready_rank (ready=0 else 1) as the first-level
# key so the parked buckets read in a deliberate order (#883); ready_rank is
# retained for the within-tracker child re-sort and back-compat. The legacy
# `scope` def is retained for compatibility but no longer drives orphan
# grouping.
ROWS_JSON=$(jqr -c \
  --arg excluded  "$PIPELINE_LABELS_EXCLUDED" \
  --arg later     "$PIPELINE_LABELS_LATER" \
  --arg human     "$PIPELINE_LABELS_HUMAN" \
  --arg brainst   "$PIPELINE_LABELS_BRAINSTORM" \
  --arg base      "$PIPELINE_BASE_BRANCH" \
  --arg nextlabel "$PIPELINE_NEXT_LABEL" \
  --arg nextbranch "$PIPELINE_NEXT_BRANCH" '
  def labelnames: [(.labels // [])[].name];
  def has_label(n): labelnames | any(. == n);
  # The settings for later, human and brainstorm may each be a list a|b. Any
  # of the names puts an issue in that stage, and the first one is shown.
  def names($setting): $setting | split("|") | map(select(. != ""));
  def has_any($setting): labelnames | any(IN(names($setting)[]));
  def shown($setting): names($setting) | first;
  # Issues carrying any PIPELINE_LABELS_EXCLUDED label (an anchored regex
  # alternation, as in SKIP_LABELS) are dropped from every section. The
  # empty-value guard is defensive only: `:=` above defaults an empty value.
  def is_excluded:
    ($excluded != "") and (labelnames | any(test("^(" + $excluded + ")$")));
  def priority_tier:
    ([labelnames[] | capture("^priority/P(?<n>[0-3])$").n] | first)
    | if . == null then "9" else . end;
  def priority_badge:
    priority_tier | if . == "9" then "[--]" else "[P\(.)]" end;
  def stage:
    if has_label("merged") then "merged"
    elif has_label("pr-open") then "pr-open"
    elif has_label("in-progress") then "in-progress"
    elif has_label("plan-approved") then "plan-approved"
    elif has_label("plan-reviewed") then "plan-reviewed"
    elif has_label("plan-pending") then "plan-pending"
    elif has_label("tracker") then "tracker"
    elif has_any($later)   then shown($later)
    elif has_any($human)   then shown($human)
    elif has_any($brainst) then shown($brainst)
    else "ready"
    end;
  def stage_rank:
    if (stage | IN(shown($later), shown($human), shown($brainst))) then 1 else 0 end;
  def ready_rank:
    if stage == "ready" then 0 else 1 end;
  # Primary orphan flat-list sort key (#883). Stage ordinal so the parked
  # buckets read ready → human → brainstorm → later; in-flight stages
  # (plan-pending…pr-open, merged, tracker) are out of the four named
  # buckets and sort ahead (-1) as active work.
  def orphan_stage_rank:
    stage as $s
    | if   $s == "ready"         then 0
      elif $s == shown($human)   then 1
      elif $s == shown($brainst) then 2
      elif $s == shown($later)   then 3
      else -1 end;
  def scope:
    ([.title
        | capture("^(?<t>feat|fix|chore|refactor|docs|test|perf|build|ci|style|revert|bug|brainstorm)\\((?<s>[^)]+)\\):").s
      ] | first)
    | if . == null then "" else . end;
  def cc_type:
    ([.title
        | capture("^(?<t>feat|fix|chore|refactor|docs|test|perf|build|ci|style|revert|bug|brainstorm)(\\([^)]+\\))?:").t
      ] | first)
    | if . == null then "" else . end;
  def cc_type_rank:
    cc_type as $t
    | if   $t == "chore" then 0
      elif $t == "docs"  then 1
      elif $t == "fix"   then 2
      elif $t == "feat"  then 3
      else 9 end;
  def target_base:
    if (has_label($nextlabel) or has_label("next-major-release")) then $nextbranch else $base end;
  def path_letter:
    ([has_label("docs-only"), has_label("quick-fix"), has_label("multi-task")]) as $p |
    ($p | map(if . then 1 else 0 end) | add) as $count |
    (if $p[0] then "A"
     elif $p[1] then "D"
     elif $p[2] then "C"
     else "B" end) as $letter |
    if $count > 1 then "\($letter)!" else $letter end;
  def blocked_by:
    ([.body // "" | scan("(?i)(?:blocked by|depends on) +#([0-9]+)")] | flatten | map("#" + .) | join(", "));
  [ .[] | select(is_excluded | not) | {
      number,
      title,
      body: (.body // ""),
      scope: scope,
      priority_tier: priority_tier,
      priority_badge: priority_badge,
      stage: stage,
      is_tracker: has_label("tracker"),
      needs_debug: has_label("needs-debug"),
      target_base: target_base,
      path_letter: path_letter,
      blocked_by: blocked_by,
      stage_rank: stage_rank,
      ready_rank: ready_rank,
      orphan_stage_rank: orphan_stage_rank,
      cc_type: cc_type,
      cc_type_rank: cc_type_rank
    }
  ]
' "$ISSUES_FILE")

if [ -z "$ROWS_JSON" ]; then
  echo "render-status-table.sh: failed to parse $ISSUES_FILE" >&2
  exit 2
fi

# ----- tracker child extraction --------------------------------------
#
# For each tracker body in --trackers, pipe through the shared parser to
# get its child issue numbers, then intersect with the open-issue set to
# get OPEN children. A child referenced under multiple trackers is
# collected into MULTI_TRACKER_CHILDREN for the WARN line (Task 5).

# Resolve parse-tracker-children.sh — prefer ${CLAUDE_PLUGIN_ROOT} when set
# (consumer install), fall back to the dogfood checkout sibling path.
_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PARSE_CHILDREN="${CLAUDE_PLUGIN_ROOT:-$_SCRIPT_DIR/..}/scripts/parse-tracker-children.sh"
[ -x "$PARSE_CHILDREN" ] || PARSE_CHILDREN="$_SCRIPT_DIR/parse-tracker-children.sh"

declare -A CHILDREN_BY_TRACKER=()
declare -A TRACKER_COUNT_FOR_CHILD=()
declare -A FIRST_TRACKER_FOR_CHILD=()
declare -A SECOND_TRACKER_FOR_CHILD=()
declare -A IS_CHILD=()
MULTI_TRACKER_LINES=()

OPEN_NUMBERS=$(printf '%s' "$ROWS_JSON" | jqr -r '.[].number' | sort -u)

if [ -n "$TRACKERS_FILE" ]; then
  # Iterate tracker keys in the JSON map.
  while IFS= read -r tracker_num; do
    [ -n "$tracker_num" ] || continue
    # A tracker absent from the open rows (e.g. excluded) contributes no
    # children; they fall back to orphans.
    grep -qx "$tracker_num" <<<"$OPEN_NUMBERS" || continue
    body=$(jqr -r --arg k "$tracker_num" '.[$k] // ""' "$TRACKERS_FILE")
    [ -n "$body" ] || continue
    raw_children=$(printf '%s\n' "$body" | bash "$PARSE_CHILDREN" -)
    open_children=""
    for c in $raw_children; do
      if grep -qx "$c" <<<"$OPEN_NUMBERS"; then
        open_children="$open_children $c"
        # Track multi-tracker membership.
        TRACKER_COUNT_FOR_CHILD["$c"]=$(( ${TRACKER_COUNT_FOR_CHILD["$c"]:-0} + 1 ))
        if [ -z "${FIRST_TRACKER_FOR_CHILD["$c"]:-}" ]; then
          FIRST_TRACKER_FOR_CHILD["$c"]="$tracker_num"
        elif [ -z "${SECOND_TRACKER_FOR_CHILD["$c"]:-}" ]; then
          SECOND_TRACKER_FOR_CHILD["$c"]="$tracker_num"
        fi
        IS_CHILD["$c"]=1
      fi
    done
    # shellcheck disable=SC2086
    CHILDREN_BY_TRACKER["$tracker_num"]=$(echo $open_children | tr ' ' '\n' | awk 'NF' | paste -sd ' ' -)
  done < <(jqr -r 'keys[]' "$TRACKERS_FILE")
fi

# Build WARN lines (one per duplicated child) — emitted by Task 5.
for c in "${!TRACKER_COUNT_FOR_CHILD[@]}"; do
  if [ "${TRACKER_COUNT_FOR_CHILD[$c]}" -gt 1 ]; then
    MULTI_TRACKER_LINES+=("WARN: #$c listed under multiple trackers: #${FIRST_TRACKER_FOR_CHILD[$c]}, #${SECOND_TRACKER_FOR_CHILD[$c]}")
  fi
done

# Build a JSON array of child numbers (for jq exclusion below).
CHILD_NUMBERS_JSON='[]'
if [ "${#IS_CHILD[@]}" -gt 0 ]; then
  CHILD_NUMBERS_JSON=$(printf '%s\n' "${!IS_CHILD[@]}" \
    | jqr -R 'tonumber' | jqr -s '.')
fi

# ----- ORPHANS section -----------------------------------------------
#
# Orphans = non-tracker issues NOT referenced as a child under any tracker.
# Rendered as a single flat list sorted by
# (orphan_stage_rank, cc_type_rank, priority_tier, number): the first-level
# key is a stage ordinal (in-flight → ready → human → brainstorm → later),
# then the #871 within-bucket tiebreak — conventional-commit type
# (chore→docs→fix→feat→other), then tier, then number. No scope bucketing.
ORPHAN_ROWS_JSON=$(printf '%s' "$ROWS_JSON" \
  | jqr -c --argjson children "$CHILD_NUMBERS_JSON" \
      '[.[] | select((.is_tracker | not) and ((.number as $n | $children | index($n)) == null))]')

# ----- RELEASE PRs section (rendered ABOVE PIPELINE STATUS) ----------
#
# Parse one line at a time from --release-prs (already in the format emitted
# by scripts/list-release-prs.sh: `pr=<num> ci=<status> title=<title>`).
# Title may contain `=` or spaces, so capture everything after `title=`.
#
# Slurp the file contents first so we can detect non-empty input even when
# --release-prs is a process substitution (/dev/fd/N), where `[ -s file ]`
# always returns false regardless of payload.
RELEASE_PRS_DATA=""
if [ -n "$RELEASE_PRS_FILE" ]; then
  RELEASE_PRS_DATA=$(cat "$RELEASE_PRS_FILE")
fi
if [ -n "$RELEASE_PRS_DATA" ]; then
  echo "RELEASE PRs"
  echo "================================================================"
  echo " PR     Title                              Stage             CI"
  echo "----------------------------------------------------------------"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    pr_num=$(printf '%s' "$line" | sed -n 's/^pr=\([0-9][0-9]*\).*/\1/p')
    ci_status=$(printf '%s' "$line" | sed -n 's/.*ci=\([^ ]*\).*/\1/p')
    title=$(printf '%s' "$line" | sed -n 's/.*title=\(.*\)$/\1/p')
    printf ' #%-5s %-34s %-17s %s\n' "$pr_num" "$title" "release-pending" "$ci_status"
  done <<< "$RELEASE_PRS_DATA"
  echo "================================================================"
fi

# ----- UNMERGED PRs section (rendered ABOVE PIPELINE STATUS) ----------
#
# Advisory, read-only ledger of ALL open PRs (fed by scripts/list-open-prs.sh
# via --open-prs). Parallel to the RELEASE PRs block above and placed in the
# same family (above PIPELINE STATUS). Each line is:
#   pr=<num> base=<base> draft=<t|f> ci=<..> review=<..> issue=<N|--> title=<..>
# Fields before title are single space-free tokens in fixed order; a bash regex
# splits them so a `title` containing `base=`/`ci=` etc. cannot mis-parse.
#
# CRLF discipline (#1165): strip \r from the slurped feed (a native
# Windows/MSYS jq emitting the feed appends \r\n) so PR numbers / key tokens
# are not poisoned. Slurp first (like RELEASE_PRS_DATA) so non-empty input is
# detected even when --open-prs is a process substitution (/dev/fd/N).
OPEN_PRS_DATA=""
if [ -n "$OPEN_PRS_FILE" ]; then
  OPEN_PRS_DATA=$(cat "$OPEN_PRS_FILE" | tr -d '\r')
fi
if [ -n "$OPEN_PRS_DATA" ]; then
  echo "UNMERGED PRs"
  echo "================================================================"
  echo " PR     Title                          Base         Draft CI      Issue  Review"
  echo "----------------------------------------------------------------"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    if [[ "$line" =~ ^pr=([^ ]+)\ base=([^ ]+)\ draft=([^ ]+)\ ci=([^ ]+)\ review=([^ ]+)\ issue=([^ ]+)\ title=(.*)$ ]]; then
      pr_num="${BASH_REMATCH[1]}"
      base="${BASH_REMATCH[2]}"
      draft="${BASH_REMATCH[3]}"
      ci="${BASH_REMATCH[4]}"
      review="${BASH_REMATCH[5]}"
      issue="${BASH_REMATCH[6]}"
      title="${BASH_REMATCH[7]}"
    else
      continue
    fi
    # Numeric linked issue renders as #N; the `--` sentinel renders verbatim.
    if [[ "$issue" =~ ^[0-9]+$ ]]; then
      issue_disp="#$issue"
    else
      issue_disp="$issue"
    fi
    printf ' #%-5s %-30s %-12s %-5s %-7s %-6s %s\n' \
      "$pr_num" "$title" "$base" "$draft" "$ci" "$issue_disp" "$review"
  done <<< "$OPEN_PRS_DATA"
  echo "================================================================"
fi

# Emit table header
echo "PIPELINE STATUS — $TODAY"
echo "================================================================"

# ----- EPICS section -------------------------------------------------
#
# Tracker rows render with the [Pn] #N — title format (no stage suffix).
# Each open child appears indented 8 spaces with the stage right-padded
# in parens. A tracker whose checklist children are ALL closed collapses
# to a single "(all children closed — pending auto-close)" placeholder.
TRACKER_ROWS_JSON=$(printf '%s' "$ROWS_JSON" | jqr -c '[.[] | select(.is_tracker)] | sort_by(.priority_tier, .number)')
TRACKER_COUNT=$(printf '%s' "$TRACKER_ROWS_JSON" | jqr 'length')
if [ "$TRACKER_COUNT" -gt 0 ]; then
  echo "EPICS"
  echo "================================================================"
  # Iterate tracker rows in priority order.
  while IFS= read -r row_json; do
    [ -n "$row_json" ] || continue
    t_num=$(printf '%s' "$row_json" | jqr -r '.number')
    t_badge=$(printf '%s' "$row_json" | jqr -r '.priority_badge')
    t_title=$(printf '%s' "$row_json" | jqr -r '.title')
    printf '    %s #%s — %s\n' "$t_badge" "$t_num" "$t_title"
    open_children="${CHILDREN_BY_TRACKER[$t_num]:-}"
    if [ -z "$open_children" ]; then
      echo "        (all children closed — pending auto-close)"
      continue
    fi
    # Re-sort the open_children list by (stage_rank, priority_tier, number)
    # using the projection already in ROWS_JSON. open_children is guaranteed
    # non-empty here (short-circuited above), so $ns is always a valid JSON
    # array of integers.
    sorted_children=$(printf '%s' "$ROWS_JSON" \
      | jqr -r --argjson ns "[$(echo $open_children | tr ' ' ',' | sed 's/^,//;s/,$//')]" '
          [.[] | select(.number as $n | $ns | index($n))]
          | sort_by(.stage_rank, .priority_tier, .number)
          | .[].number')
    for c in $sorted_children; do
      child_row=$(printf '%s' "$ROWS_JSON" \
        | jqr -c --argjson n "$c" '.[] | select(.number == $n)')
      if [ -z "$child_row" ]; then
        continue
      fi
      c_title=$(printf '%s' "$child_row" | jqr -r '.title')
      c_stage=$(printf '%s' "$child_row" | jqr -r '.stage')
      printf '        #%s — %s  (%s)\n' "$c" "$c_title" "$c_stage"
    done
  done < <(printf '%s' "$TRACKER_ROWS_JSON" | jqr -c '.[]')
  echo "================================================================"
fi

ORPHAN_COUNT=$(printf '%s' "$ORPHAN_ROWS_JSON" | jqr 'length')
if [ "$ORPHAN_COUNT" -gt 0 ]; then
  echo "ORPHANS"
  echo "================================================================"

  # Flat list sorted by (orphan_stage_rank, cc_type_rank, priority_tier, number).
  # orphan_stage_rank is the stage ordinal (in-flight → ready → human →
  # brainstorm → later, #883); priority_tier is the string "0".."9", so
  # tonumber keeps the tiebreak numeric.
  printf '%s' "$ORPHAN_ROWS_JSON" \
    | jqr -r '
        sort_by(.orphan_stage_rank, .cc_type_rank, (.priority_tier | tonumber), .number)
        | .[] | "    \(.priority_badge) #\(.number) — \(.title)  (\(.stage))"
      '
  echo "================================================================"
fi

# ----- NOTES footer (non-default metadata only) ----------------------
#
# Per-issue overrides surface here: Target Base != $PIPELINE_BASE_BRANCH,
# Path != B, Blocked by != "" (parsed from body), att = count of files in
# $PIPELINE_PROJECT_ROOT/.claude/scratch/issue-<N>/.
#
# A row appears only when at least one field is non-default. The `att`
# column is suppressed entirely when no row has att>0.
NOTES_PROJECT_ROOT="${PIPELINE_PROJECT_ROOT:-$_PROJECT_ROOT}"

# Augment every row with att count (computed on-disk, not from JSON).
NOTES_ROWS_TMP=$(mktemp)
trap 'rm -f "$NOTES_ROWS_TMP"' EXIT INT TERM
printf '%s' "$ROWS_JSON" | jqr -c '.[]' | while IFS= read -r row; do
  n=$(printf '%s' "$row" | jqr -r '.number')
  att=0
  if [ -d "$NOTES_PROJECT_ROOT/.claude/scratch/issue-$n" ]; then
    att=$(find "$NOTES_PROJECT_ROOT/.claude/scratch/issue-$n" -maxdepth 1 -type f 2>/dev/null | wc -l)
  fi
  printf '%s\n' "$row" | jqr -c --argjson a "$att" '. + {att: $a}'
done > "$NOTES_ROWS_TMP"

NOTES_ROWS_JSON=$(jqr -s '.' < "$NOTES_ROWS_TMP")

# Decide whether NOTES block + att column render.
HAS_NONDEFAULT=$(printf '%s' "$NOTES_ROWS_JSON" | jqr --arg base "$PIPELINE_BASE_BRANCH" '
  any(.[];
    (.target_base != $base)
    or (.path_letter != "B")
    or (.blocked_by != "")
    or (.needs_debug)
    or (.att > 0)
  )
')
HAS_ATT=$(printf '%s' "$NOTES_ROWS_JSON" | jqr 'any(.[]; .att > 0)')

if [ "$HAS_NONDEFAULT" = "true" ]; then
  echo "NOTES (non-default)"
  echo "================================================================"
  if [ "$HAS_ATT" = "true" ]; then
    echo " Issue  | Target Base | Path | Blocked by | Dbg | att"
  else
    echo " Issue  | Target Base | Path | Blocked by | Dbg"
  fi
  echo "----------------------------------------------------------------"
  # Sort by issue number for stable output.
  if [ "$HAS_ATT" = "true" ]; then
    printf '%s' "$NOTES_ROWS_JSON" | jqr -r --arg base "$PIPELINE_BASE_BRANCH" '
      [.[] | select(
        (.target_base != $base) or (.path_letter != "B")
        or (.blocked_by != "") or (.needs_debug) or (.att > 0)
      )]
      | sort_by(.number)
      | .[] | " #\(.number) | \(.target_base) | \(.path_letter) | \(if .blocked_by == "" then "--" else .blocked_by end) | \(if .needs_debug then "yes" else "--" end) | \(.att)"
    '
  else
    printf '%s' "$NOTES_ROWS_JSON" | jqr -r --arg base "$PIPELINE_BASE_BRANCH" '
      [.[] | select(
        (.target_base != $base) or (.path_letter != "B") or (.blocked_by != "") or (.needs_debug)
      )]
      | sort_by(.number)
      | .[] | " #\(.number) | \(.target_base) | \(.path_letter) | \(if .blocked_by == "" then "--" else .blocked_by end) | \(if .needs_debug then "yes" else "--" end)"
    '
  fi
  echo "================================================================"
fi

# ----- WARN lines + counts footer ------------------------------------
#
# WARN: emitted ABOVE the counts footer, one per child referenced under
# multiple trackers.
for line in "${MULTI_TRACKER_LINES[@]:-}"; do
  [ -n "$line" ] && printf '%s\n' "$line"
done

# Counts: epics = unique trackers; children = unique child numbers (deduped
# across trackers); orphans = non-tracker, non-child rows. open = sum.
EPICS_N=$(printf '%s' "$ROWS_JSON" | jqr '[.[] | select(.is_tracker)] | length')
CHILDREN_N="${#IS_CHILD[@]}"
ORPHANS_N=$(printf '%s' "$ORPHAN_ROWS_JSON" | jqr 'length')
OPEN_N=$((EPICS_N + CHILDREN_N + ORPHANS_N))
printf '%s\n' "${EPICS_N} epics + ${CHILDREN_N} children + ${ORPHANS_N} orphans = ${OPEN_N} open"
