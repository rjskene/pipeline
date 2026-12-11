#!/bin/bash
set -uo pipefail
#
# cost-latency-report.sh — DOGFOOD-ONLY cost & latency report (issue #643).
#
# Joins the last N merged feature PRs in $PIPELINE_REPO with #642's capture
# JSONL (token + wall-clock records, one object per agent finish) to surface
# tokens / LOC / time per issue & stage, per-PATH and per-stage aggregates,
# TOP-N token consumers and slowest stages, and "over-served" outliers
# (full lifecycle ceremony spent on a tiny diff).
#
# This script is for this repo's own dogfood operation only. It is NOT
# shipped in the plugin manifest and writes nothing under
# ${CLAUDE_PLUGIN_ROOT}. The only consumer-owned path it touches is the
# gated `.claude/logs/` capture log it READS (resolved via $CAPTURE_LOG,
# default .claude/logs/agent-costs.jsonl) — already on the runtime
# allow-list per CLAUDE.md "Namespace discipline". It consumes #642's
# capture layer; if that file is absent/empty the report degrades
# gracefully (all token/duration cells render `--`), never errors.
#
# Usage:
#   bash scripts/cost-latency-report.sh                       # live (calls gh)
#   bash scripts/cost-latency-report.sh --limit 100           # window size
#   bash scripts/cost-latency-report.sh --fixture <dir>       # fixture mode
#   bash scripts/cost-latency-report.sh --dry-run             # list PRs only
#   bash scripts/cost-latency-report.sh --emit-rows-json      # debug: rows-as-JSON
#   bash scripts/cost-latency-report.sh --over-served-loc 20  # over-served LOC threshold
#   bash scripts/cost-latency-report.sh --top-n 5             # TOP-N list size
#   bash scripts/cost-latency-report.sh --capture-log PATH    # override capture JSONL path
#   bash scripts/cost-latency-report.sh --help
#

# ----- CRLF-jq boundary hardening (#1158) ----------------------------
#
# Git-for-Windows jq (msvcrt text-mode) terminates every output line with
# \r\n. Command substitution and `read` strip the trailing \n but leave the
# \r, poisoning any jq->shell boundary that meets a CR-free comparand
# (exact-match model lookup keys, [ -z ] emptiness tests, literal string
# compares). Route ALL jq output through this wrapper (except jq's own
# invocation inside jqr itself) so a CRLF-emitting jq is neutralized; on
# LF-only Linux tr -d '\r' is a no-op. set -uo pipefail (line 2) propagates
# jq's exit status through the wrapper, so `jq -e ... >/dev/null` boolean
# checks still work.
jqr() { jq "$@" | tr -d '\r'; }

LIMIT=50
FIXTURE_DIR=""
DRY_RUN=0
EMIT_ROWS_JSON=0
EMIT_PRICING_JSON=0
TOKENOMICS=0
OVER_SERVED_LOC=20
TOPN=5
CAPTURE_LOG=""
SINCE=""
UNTIL=""
PERDAY=0
EMIT_DAY_JSON=0
EMIT_PRICED_RECORDS_JSON=0
HISTORY=""
BY_SESSION=0

print_usage() {
  cat <<'USAGE'
Usage: cost-latency-report.sh [--limit N] [--fixture DIR] [--dry-run]
                              [--emit-rows-json] [--over-served-loc N]
                              [--top-n N] [--capture-log PATH]
                              [--since DATE] [--until DATE] [--per-day]
                              [--tokenomics] [--by-session] [--help]

  cost-latency-report.sh — DOGFOOD-ONLY cost & latency report.

  Joins merged feature PRs with #642's capture JSONL (tokens + wall-clock)
  to report tokens/LOC/time per issue & stage, per-PATH/per-stage
  aggregates, TOP-N consumers, and over-served outliers.

  --limit N            Number of most-recent merged PRs to walk (default: 50).
  --fixture DIR        Read prs.json / pr-<N>.json / issue-<N>.json /
                       capture.jsonl from DIR instead of calling `gh`.
                       Used by the test suite.
  --dry-run            Fetch the PR list, print "would-fetch: PR #<N>" for
                       each eligible feature PR, and exit without rendering.
  --emit-rows-json     Debug: emit the per-issue rows as a JSON array to
                       stdout instead of the formatted tables.
  --emit-pricing-json  Debug: emit aggregate pricing as JSON
                       {priced_cost_usd, unpriced_count, fallback_priced_count,
                        output_complete_rows, output_incomplete_rows}
                       and exit. Prices each capture record from per-model rate
                       env vars (Opus 4.8 default fallback, WARNs on stderr);
                       model=="" records are UNPRICED (excluded from the $
                       total, counted separately). See PRICING below.
  --tokenomics         Emit ADDITIONAL cost-analysis tables (per-bucket
                       token-share vs cost-share, per-stage cost, spawn vs
                       in-session structure + stage×structure cross-tab, and a
                       net-of-cache_read "size" view). Default output is
                       unchanged when this flag is absent.
  --by-session         Append a BY SESSION table: one row per session_id with
                       N, the dominant orchestrator skill bucket
                       (fullsend / campaign / other, "-" when none), orchestrator
                       vs subagent size (input+output+cache_creation),
                       cache_read, priced $ and cost%, ranked by $ (top
                       --top-n, then "(+K more sessions)"). Works with or
                       without --tokenomics (after STAGE COST when both are
                       set, else after the per-stage table); output is
                       otherwise unchanged.
  --over-served-loc N  LOC threshold below which a full-ceremony issue is
                       flagged over-served (default: 20).
  --top-n N            Size of the TOP-N consumer / slowest-stage lists
                       (default: 5).
  --capture-log PATH   Override the live capture JSONL path (default
                       .claude/logs/agent-costs.jsonl). Ignored in fixture mode.
  --since DATE         Restrict cost/token tables to records whose ts_start
                       date (YYYY-MM-DD) is >= DATE (the reconcilable era).
                       Records with empty/absent ts_start are excluded.
  --until DATE         Restrict cost/token tables to records whose ts_start
                       date (YYYY-MM-DD) is <= DATE (inclusive upper bound,
                       mirror of --since). Records with empty/absent ts_start
                       are excluded. Composes with --since to form a closed window.
  --per-day            Walk the [--since, --until] window day-by-day, emitting
                       a full report per day under a "=== DAY YYYY-MM-DD ==="
                       header (re-invokes --since=D --until=D internally; reuses
                       pricing + PR-join). Default window: last 5 days ending
                       today (UTC). Honors --tokenomics / --by-session /
                       --limit / --fixture / --capture-log.
  --emit-day-json      Machine mode: emit one compact JSON object per day over
                       the resolved [--since,--until] window (JSON Lines, sorted
                       ascending by date) and exit 0. Reuses the same dedup /
                       reconcile / pricing / LOC-join substrate as the human
                       tables. Each object: {date, n, tokens{...}, per_n{...},
                       active_loc, per_loc{...|null}, priced_n, cost{...},
                       cost_per_n, cost_per_loc, usage_complete_floor}. Consumed
                       by snapshot-tokenomics-history.sh.
  --emit-priced-records-json
                       Machine mode: emit one compact JSON object per
                       reconciled capture record (same dedup / usage_complete /
                       [--since,--until] window as the tables; JSON Lines) and
                       exit 0. Each object carries ONLY {stage, model,
                       agent_kind, tokens, duration_ms, ts_start, cost_usd};
                       cost_usd is null for model=="" rows. Consumed by
                       tokenomics-export.sh (#1617).
  --history PATH       Render a table from a persisted per-day store (the JSON
                       Lines written by snapshot-tokenomics-history.sh) instead
                       of the live capture log. Reads ONLY the store — no PR
                       join, no `gh`. Absent/empty store prints an empty-history
                       notice and exits 0. With no PATH, defaults to the
                       resolved .claude/logs/tokenomics-history.jsonl.
  --help               Print this banner and exit 0.
USAGE
}

# need_value FLAG ARGC — a trailing value-taking flag would make `shift 2` a
# no-op (infinite loop); fail closed with the usage line instead (#1620).
need_value() {
  if [ "$2" -lt 2 ]; then
    echo "cost-latency-report: ERROR: $1 needs a value" >&2
    print_usage >&2
    exit 1
  fi
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h)            print_usage; exit 0 ;;
    --limit)              need_value "$1" $#; LIMIT="$2"; shift 2 ;;
    --limit=*)            LIMIT="${1#--limit=}"; shift ;;
    --fixture)            need_value "$1" $#; FIXTURE_DIR="$2"; shift 2 ;;
    --fixture=*)          FIXTURE_DIR="${1#--fixture=}"; shift ;;
    --dry-run)            DRY_RUN=1; shift ;;
    --emit-rows-json)     EMIT_ROWS_JSON=1; shift ;;
    --emit-pricing-json)  EMIT_PRICING_JSON=1; shift ;;
    --tokenomics)         TOKENOMICS=1; shift ;;
    --by-session)         BY_SESSION=1; shift ;;
    --over-served-loc)    need_value "$1" $#; OVER_SERVED_LOC="$2"; shift 2 ;;
    --over-served-loc=*)  OVER_SERVED_LOC="${1#--over-served-loc=}"; shift ;;
    --top-n)              need_value "$1" $#; TOPN="$2"; shift 2 ;;
    --top-n=*)            TOPN="${1#--top-n=}"; shift ;;
    --capture-log)        need_value "$1" $#; CAPTURE_LOG="$2"; shift 2 ;;
    --capture-log=*)      CAPTURE_LOG="${1#--capture-log=}"; shift ;;
    --since)              need_value "$1" $#; SINCE="$2"; shift 2 ;;
    --since=*)            SINCE="${1#--since=}"; shift ;;
    --until)              need_value "$1" $#; UNTIL="$2"; shift 2 ;;
    --until=*)            UNTIL="${1#--until=}"; shift ;;
    --per-day)            PERDAY=1; shift ;;
    --emit-day-json)      EMIT_DAY_JSON=1; shift ;;
    --emit-priced-records-json) EMIT_PRICED_RECORDS_JSON=1; shift ;;
    --history)
      # Optional PATH arg: bare --history (or followed by another flag) uses the
      # default resolved store via the __DEFAULT__ sentinel.
      if [ -n "${2:-}" ] && [ "${2#-}" = "$2" ]; then
        HISTORY="$2"; shift 2
      else
        HISTORY="__DEFAULT__"; shift
      fi ;;
    --history=*)          HISTORY="${1#--history=}"; shift ;;
    *)
      echo "cost-latency-report: ERROR: unknown arg: $1" >&2
      exit 1
      ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# resolve_history_store — echo the path to the persisted per-day store
# (.claude/logs/tokenomics-history.jsonl) resolved to the MAIN worktree, so a
# render invoked from a linked worktree still finds the durable store. Mirrors
# the resolver in scripts/snapshot-tokenomics-history.sh (which WRITES the
# store); keep the two in sync. Fail-open to REPO_ROOT for non-git dirs.
resolve_history_store() {
  local project_dir="${CLAUDE_PROJECT_DIR:-$REPO_ROOT}"
  local common_dir main_root
  common_dir="$(git -C "$project_dir" rev-parse --git-common-dir 2>/dev/null || true)"
  if [ -n "$common_dir" ]; then
    case "$common_dir" in
      /*) main_root="$(cd "$(dirname "$common_dir")" && pwd)" ;;
      *)  main_root="$(cd "$project_dir/$(dirname "$common_dir")" && pwd)" ;;
    esac
  else
    main_root="$project_dir"
  fi
  printf '%s/.claude/logs/tokenomics-history.jsonl' "$main_root"
}

# render_history <store-path> — render a human table from the persisted per-day
# store. Missing/empty store → empty-history notice + return 0 (graceful, mirrors
# the capture-log-absent contract). null per_loc / cost_per_loc render as `--`.
render_history() {
  local store="$1"
  if [ ! -s "$store" ]; then
    echo "HISTORY (persisted per-day): (no persisted store at $store)"
    return 0
  fi
  echo "HISTORY (persisted per-day)"
  printf '%-12s %5s %14s %12s %12s %10s %12s %8s\n' \
    "DATE" "N" "TOTAL_TOK" "\$_TOTAL" "\$/N" "ACT_LOC" "\$/LOC" "FLOOR"
  jqr -rs 'sort_by(.date)[] |
    [ (.date // "--"),
      (.n // 0),
      (.tokens.total // 0),
      (.cost.total // 0),
      (if .cost_per_n == null then "null" else .cost_per_n end),
      (if .active_loc == null then "null" else .active_loc end),
      (if .cost_per_loc == null then "null" else .cost_per_loc end),
      (.usage_complete_floor // false)
    ] | @tsv' "$store" \
  | while IFS=$'\t' read -r date n tot ctot cpn loc cploc floor; do
      [ "$cpn" = "null" ] && cpn="--"
      [ "$loc" = "null" ] && loc="--"
      [ "$cploc" = "null" ] && cploc="--"
      printf '%-12s %5s %14s %12s %12s %10s %12s %8s\n' \
        "$date" "$n" "$tot" "$ctot" "$cpn" "$loc" "$cploc" "$floor"
    done
  return 0
}

# --- --history render mode (issue #832) ---
# Reads ONLY the persisted per-day store — no capture load, no PR join, no `gh`.
# Branch EARLY so an absent store (or a fresh consumer) renders the empty notice
# without ever touching the live log or the GitHub API.
if [ -n "$HISTORY" ]; then
  case "$HISTORY" in
    __DEFAULT__) HISTORY="$(resolve_history_store)" ;;
  esac
  render_history "$HISTORY"
  exit 0
fi

# --- --per-day loop (issue #831) ---
# Convenience window-walker: re-invoke THIS script once per day across
# [SINCE, UNTIL] with --since=D --until=D, so each day reuses the full
# pricing + PR-join + table logic (no parallel jq path). Default window
# when bounds are unset: the last 5 days ending today (UTC). The child
# invocation drops --per-day (PERDAY unset there) to avoid recursion.
if [ "$PERDAY" -eq 1 ]; then
  pd_until="${UNTIL:-$(date -u +%F)}"
  pd_since="${SINCE:-$(date -u -d "$pd_until -4 days" +%F)}"
  # Forward every passthrough flag EXCEPT --since/--until/--per-day.
  pd_args=()
  [ -n "$FIXTURE_DIR" ] && pd_args+=(--fixture "$FIXTURE_DIR")
  [ -n "$CAPTURE_LOG" ] && pd_args+=(--capture-log "$CAPTURE_LOG")
  [ "$TOKENOMICS" -eq 1 ] && pd_args+=(--tokenomics)
  [ "$BY_SESSION" -eq 1 ] && pd_args+=(--by-session)
  pd_args+=(--limit "$LIMIT" --over-served-loc "$OVER_SERVED_LOC" --top-n "$TOPN")
  d="$pd_since"
  while [ ! "$d" \> "$pd_until" ]; do
    echo "=== DAY $d ==="
    bash "$0" "${pd_args[@]}" --since "$d" --until "$d"
    echo ""
    d="$(date -u -d "$d +1 day" +%F)"
  done
  exit 0
fi

# --- I/O helpers (fixture-aware) ---

# load_pr_list — print the merged-PR list as a JSON array of objects with at
# least {number, title, additions, deletions, body, mergedAt, labels}. Fixture
# mode reads prs.json; live mode calls `gh pr list ... --json ...`.
load_pr_list() {
  if [ -n "$FIXTURE_DIR" ]; then
    if [ ! -f "$FIXTURE_DIR/prs.json" ]; then
      echo "cost-latency-report: ERROR: fixture prs.json not found at $FIXTURE_DIR/prs.json" >&2
      return 1
    fi
    cat "$FIXTURE_DIR/prs.json"
  else
    if [ -z "${PIPELINE_REPO:-}" ]; then
      echo "cost-latency-report: ERROR: PIPELINE_REPO not set" >&2
      return 1
    fi
    gh pr list \
      --repo "$PIPELINE_REPO" \
      --state merged \
      --limit "$LIMIT" \
      --json number,title,additions,deletions,body,mergedAt,labels
  fi
}

# RELEASE_PR_JQ — jq filter selecting ONLY release PRs (any rule matches →
# release). Copied verbatim from over-eval-report.sh so the eligible-PR
# population matches the sibling reports (issue #500). Rules (OR-combined):
#   - any label .name in {"autorelease: tagged", "autorelease: pending"}
#   - .title matches ^chore\(main\): release   (release-please autorelease)
#   - .title matches ^release: v               (back-sync convention)
#   - .title matches ^chore\(release\):        (manual release housekeeping)
RELEASE_PR_JQ='(
  ((.labels // []) | any(.name == "autorelease: tagged" or .name == "autorelease: pending"))
  or ((.title // "") | test("^chore\\(main\\): release"))
  or ((.title // "") | test("^release: v"))
  or ((.title // "") | test("^chore\\(release\\):"))
)'

# load_pr_view <num> — print the per-PR JSON payload including comments.
load_pr_view() {
  local num="$1"
  if [ -n "$FIXTURE_DIR" ]; then
    if [ ! -f "$FIXTURE_DIR/pr-$num.json" ]; then
      echo "cost-latency-report: WARN: fixture pr-$num.json missing; skipping PR #$num" >&2
      return 1
    fi
    cat "$FIXTURE_DIR/pr-$num.json"
  else
    gh pr view "$num" \
      --repo "$PIPELINE_REPO" \
      --json number,additions,deletions,comments
  fi
}

# load_issue_view <num> — print the per-issue JSON payload including labels +
# comments (the planner posts ## Implementation Plan / ## Plan Evaluation here).
load_issue_view() {
  local num="$1"
  if [ -n "$FIXTURE_DIR" ]; then
    if [ ! -f "$FIXTURE_DIR/issue-$num.json" ]; then
      echo "cost-latency-report: WARN: fixture issue-$num.json missing; skipping issue #$num" >&2
      return 1
    fi
    cat "$FIXTURE_DIR/issue-$num.json"
  else
    gh issue view "$num" \
      --repo "$PIPELINE_REPO" \
      --json number,labels,comments
  fi
}

# load_capture — print the #642 capture JSONL (one JSON object per line) for
# the report to read. Fixture mode reads DIR/capture.jsonl (empty string when
# absent). Live mode resolves $CAPTURE_LOG (default .claude/logs/agent-costs.jsonl,
# overridable by --capture-log) and cats it when present; emits empty otherwise
# so the report still works (all token/duration cells render `--`).
#
# This is the ONLY coupling point with #642's writer (merged via #653). Schema
# (schema_version=2, see scripts/capture-agent-costs.sh OUTPUT RECORD SCHEMA):
#   {"schema_version":2,"issue":"<string>","stage":"classify|plan|plan-eval|execute|pr-eval",
#    "tokens":{"input":<int>,"output":<int>,"cache_read":<int>,"cache_creation":<int>,"total":<int>},
#    "duration_ms":<int>,"turns":<int>,"ctx_first":<int>,"ctx_last":<int>}
# NOTE: #642 emits `issue` as a STRING and `tokens.total` = input+output+
# cache_read+cache_creation. Reads below coerce issue with `tostring` and sum
# `.tokens.total` (the all-in count). A #642 rename is a one-line CAPTURE_LOG change.
load_capture() {
  if [ -n "$FIXTURE_DIR" ]; then
    if [ -f "$FIXTURE_DIR/capture.jsonl" ]; then
      cat "$FIXTURE_DIR/capture.jsonl"
    fi
  else
    local path="${CAPTURE_LOG:-${REPO_ROOT}/.claude/logs/agent-costs.jsonl}"
    if [ -f "$path" ]; then
      cat "$path"
    fi
  fi
}

# extract_linked_issue <pr-body> — read "Closes #<N>" / "Fixes #<N>" / "Resolves
# #<N>" markers from a PR body and emit the first matched issue number, or
# empty string when none found.
extract_linked_issue() {
  printf '%s\n' "$1" \
    | grep -iEo '(closes|fixes|resolves)[[:space:]]+#[0-9]+' \
    | head -1 \
    | grep -Eo '[0-9]+'
}

# derive_path <labels-json> — map issue labels to PATH letter using the
# precedence in CLAUDE.md / skills/classify-issue:
#   docs-only  → A
#   quick-fix  → D
#   multi-task → C
#   else       → B
derive_path() {
  local labels_json="$1"
  if printf '%s' "$labels_json" | jqr -e 'any(.[]; .name == "docs-only")' >/dev/null 2>&1; then
    echo "A"
  elif printf '%s' "$labels_json" | jqr -e 'any(.[]; .name == "quick-fix")' >/dev/null 2>&1; then
    echo "D"
  elif printf '%s' "$labels_json" | jqr -e 'any(.[]; .name == "multi-task")' >/dev/null 2>&1; then
    echo "C"
  else
    echo "B"
  fi
}

# has_block <comments-json> <heading> — emit 1 if any comment body contains a
# line starting with `## <heading>`, else 0. (Comment-shape ceremony signal,
# same heuristic the sibling reports rely on.)
has_block() {
  local comments="$1"
  local heading="$2"
  if printf '%s' "$comments" | jqr -e --arg h "$heading" \
      'any(.[]; .body | test("(?m)^## " + ($h | gsub("[.\\\\+*?^$()\\[\\]{}|]"; "\\\\\\0"))))' \
      >/dev/null 2>&1; then
    echo 1
  else
    echo 0
  fi
}

# --- pricing (issue #721) ---
#
# Per-model token pricing, config-driven. Rates are USD per 1,000,000 tokens,
# one per bucket {input, output, cache_creation, cache_read}, read from env vars
#
#     PIPELINE_PRICE_<MODEL>_INPUT
#     PIPELINE_PRICE_<MODEL>_OUTPUT
#     PIPELINE_PRICE_<MODEL>_CACHE_CREATION
#     PIPELINE_PRICE_<MODEL>_CACHE_READ
#
# where <MODEL> is the record's `model` string NORMALIZED: upcased, then every
# run of non-alphanumeric chars collapsed to a single underscore (e.g.
# "claude-opus-4-8" → "CLAUDE_OPUS_4_8"). The script runs after pipeline.config
# is sourced by the skill, so these are ambient env; in fixture/test mode they
# are typically unset and the per-model baked DEFAULT list price applies per
# bucket (per 1M tokens; see price_default() for the full table + source).
# An UNKNOWN model falls back EXPLICITLY to the Opus 4.8 rates and WARNs on
# stderr once per distinct unknown model per invocation (#1416) — see
# price_check_row(). --emit-pricing-json reports how many rows were priced
# this way in fallback_priced_count, alongside unpriced_count.
#
# Cost(record) = Σ_bucket (tokens_bucket / 1e6 * rate_bucket), summed across
# records for aggregates. Records with model=="" (or model absent) are UNPRICED
# (#699 INLINE records): they are NOT priced, are EXCLUDED from the $ total, and
# are COUNTED so coverage health is visible — never silently dropped.

# price_model_normalize <model-string> — upcase + non-alnum runs → single '_'.
price_model_normalize() {
  printf '%s' "$1" | tr '[:lower:]' '[:upper:]' | sed -E 's/[^A-Z0-9]+/_/g'
}

# price_default <normalized-model> <BUCKET> — echo the baked per-1M list-price
# default for (model, bucket). Known models price at their own published rates;
# unknown models fall back EXPLICITLY to Opus 4.8. BUCKET is one of
# INPUT|OUTPUT|CACHE_CREATION|CACHE_READ.
#
# Source: https://platform.claude.com/docs/en/about-claude/pricing (retrieved
# 2026-09-26) "Model pricing" table. CACHE_CREATION is the 5m cache writes
# column; CACHE_READ is the Cache hits and refreshes column. USD per 1M tokens.
price_default() {
  local norm="$1" bucket="$2"
  case "$norm" in
    # #1416: corrected from 15/75/18.75/1.50, which were the RETIRED Claude
    # Opus 4.1 rates, not Opus 4.8 — a 3x overstatement on the dominant model
    # in the capture stream.
    CLAUDE_OPUS_4_8)
      case "$bucket" in
        INPUT) printf '5' ;; OUTPUT) printf '25' ;;
        CACHE_CREATION) printf '6.25' ;; CACHE_READ) printf '0.50' ;;
      esac ;;
    CLAUDE_OPUS_5)
      case "$bucket" in
        INPUT) printf '5' ;; OUTPUT) printf '25' ;;
        CACHE_CREATION) printf '6.25' ;; CACHE_READ) printf '0.50' ;;
      esac ;;
    CLAUDE_SONNET_5)
      case "$bucket" in
        INPUT) printf '2' ;; OUTPUT) printf '10' ;;
        CACHE_CREATION) printf '2.50' ;; CACHE_READ) printf '0.20' ;;
      esac ;;
    # #1470: the 5.5 generation has its OWN rates (pricing page retrieved
    # 2026-10-08) — NOT the Opus 5 / Sonnet 5 rates. Cache hits are a
    # non-standard 0.05x base input on both 5.5 models.
    CLAUDE_OPUS_5_5)
      case "$bucket" in
        INPUT) printf '4' ;; OUTPUT) printf '20' ;;
        CACHE_CREATION) printf '5' ;; CACHE_READ) printf '0.20' ;;
      esac ;;
    CLAUDE_SONNET_5_5)
      case "$bucket" in
        INPUT) printf '2' ;; OUTPUT) printf '10' ;;
        CACHE_CREATION) printf '2.50' ;; CACHE_READ) printf '0.10' ;;
      esac ;;
    # Fable 5.1's cache read is a NON-STANDARD 0.025x base input (0.25), not
    # the usual 0.1x — do not "fix" this to 1.00, it is correct per source.
    CLAUDE_FABLE_5_1)
      case "$bucket" in
        INPUT) printf '10' ;; OUTPUT) printf '50' ;;
        CACHE_CREATION) printf '12.50' ;; CACHE_READ) printf '0.25' ;;
      esac ;;
    CLAUDE_SONNET_4_6)
      case "$bucket" in
        INPUT) printf '3' ;; OUTPUT) printf '15' ;;
        CACHE_CREATION) printf '3.75' ;; CACHE_READ) printf '0.30' ;;
      esac ;;
    CLAUDE_HAIKU_4_5)
      case "$bucket" in
        INPUT) printf '1' ;; OUTPUT) printf '5' ;;
        CACHE_CREATION) printf '1.25' ;; CACHE_READ) printf '0.10' ;;
      esac ;;
    # #1186: the stage-model pins design puts the orchestrator session (and the
    # PATH C plan stage) on Fable 5, so Fable records enter the capture stream.
    # Without its own case Fable falls through to the unknown-model Opus
    # fallback and is mis-priced — the report would mis-state the very line item
    # this design deliberately spends against.
    CLAUDE_FABLE_5)
      case "$bucket" in
        INPUT) printf '10' ;; OUTPUT) printf '50' ;;
        CACHE_CREATION) printf '12.50' ;; CACHE_READ) printf '1.00' ;;
      esac ;;
    *)
      # Fallback for unknown models: Opus 4.8 rates. #1416 — after the Opus
      # 4.8 correction above this is no longer a conservative upper bound
      # (Fable prices higher on every bucket); it is a mid-tier default that
      # MUST be surfaced to the operator, which is what price_check_row()'s
      # stderr WARN + the fallback_priced_count field exist for.
      case "$bucket" in
        INPUT) printf '5' ;; OUTPUT) printf '25' ;;
        CACHE_CREATION) printf '6.25' ;; CACHE_READ) printf '0.50' ;;
      esac ;;
  esac
}

# price_is_known <normalized-model> — true (rc 0) iff <normalized-model> has
# its own case in price_default() (i.e. would NOT hit the `*` fallback arm).
price_is_known() {
  case "$1" in
    CLAUDE_OPUS_4_8|CLAUDE_OPUS_5|CLAUDE_OPUS_5_5|CLAUDE_SONNET_5|CLAUDE_SONNET_5_5|CLAUDE_FABLE_5_1|CLAUDE_SONNET_4_6|CLAUDE_HAIKU_4_5|CLAUDE_FABLE_5)
      return 0 ;;
    *)
      return 1 ;;
  esac
}

# price_has_full_override <normalized-model> — true (rc 0) iff ALL FOUR
# PIPELINE_PRICE_<normalized-model>_<BUCKET> env vars are set (non-empty).
price_has_full_override() {
  local norm="$1" bucket var
  for bucket in INPUT OUTPUT CACHE_CREATION CACHE_READ; do
    var="PIPELINE_PRICE_${norm}_${bucket}"
    [ -n "${!var:-}" ] || return 1
  done
  return 0
}

# price_uses_fallback <normalized-model> — true (rc 0) iff this model will be
# priced via price_default()'s unknown-model `*` fallback arm (i.e. it is NOT
# a known model AND does not carry a full explicit override for all 4 buckets).
price_uses_fallback() {
  local norm="$1"
  price_is_known "$norm" && return 1
  price_has_full_override "$norm" && return 1
  return 0
}

# Process-level dedup set for price_check_row()'s stderr WARN — keyed on the
# RAW (un-normalized) model string, so the WARN fires once per distinct
# unknown model per invocation even though every pricing loop below calls it.
declare -A _PRICE_WARNED_MODELS=()
# Cross-SUBSHELL half of that dedup set. The in-memory array above only covers
# iterations within ONE shell: every pricing loop below (priced_records_tsv,
# priced_issue_stage_cost_tsv, priced_day_cost_tsv, priced_role_tsv) is invoked
# inside a `$(...)` command substitution, and compute_pricing inside `< <(...)`
# — an array mutated in a subshell never propagates back to the parent, so an
# array-only dedup re-WARNs once PER LOOP (observed: 5x for one unknown model
# under --tokenomics). A file-backed marker set fixes that because an append
# from a subshell IS visible to the parent and to later subshells. `$$` is the
# invoking shell's PID even inside a subshell, so the path is stable for the
# whole invocation without needing to propagate a mktemp result upward.
_PRICE_WARN_STATE_FILE="${TMPDIR:-/tmp}/.pipeline-price-warned.$$"
: > "$_PRICE_WARN_STATE_FILE" 2>/dev/null || _PRICE_WARN_STATE_FILE=""
# Set by price_check_row() on every call: 1 if the row it just checked is
# fallback-priced, else 0. Callers that need a per-row fallback count (e.g.
# compute_pricing) read this immediately after calling price_check_row.
_PRICE_LAST_FALLBACK=0

# price_check_row <normalized-model> <raw-model> — call ONCE per capture
# record (not per bucket) from each pricing loop, right after computing
# <normalized-model>, before the per-bucket price_rate calls. Sets
# $_PRICE_LAST_FALLBACK to 1 if this row will be fallback-priced, else 0.
# Side effect: the FIRST time a given <raw-model> is seen as fallback-priced
# in this process, emits one WARN line to stderr (#1416).
#
# Dedup is two-layered so it holds even though most callers run inside a
# `$(...)` subshell: the in-memory _PRICE_WARNED_MODELS array is the fast path
# within one shell, and $_PRICE_WARN_STATE_FILE carries the set ACROSS
# subshells. Command substitutions run sequentially, so the append is race-free.
price_check_row() {
  local norm="$1" raw="$2"
  if price_uses_fallback "$norm"; then
    _PRICE_LAST_FALLBACK=1
    [ -n "${_PRICE_WARNED_MODELS[$raw]:-}" ] && return 0
    _PRICE_WARNED_MODELS[$raw]=1
    if [ -n "$_PRICE_WARN_STATE_FILE" ]; then
      # Already warned by an earlier loop / subshell → stay silent.
      grep -qxF -- "$raw" "$_PRICE_WARN_STATE_FILE" 2>/dev/null && return 0
      printf '%s\n' "$raw" >> "$_PRICE_WARN_STATE_FILE" 2>/dev/null
    fi
    printf 'WARN: no price for model %s — using Opus-4.8 rates\n' "$raw" >&2
  else
    _PRICE_LAST_FALLBACK=0
  fi
}

# price_rate <normalized-model> <BUCKET> — echo the configured per-1M rate for
# (model, bucket) via ${!var} indirection, falling back to the per-model baked
# default. BUCKET is one of INPUT|OUTPUT|CACHE_CREATION|CACHE_READ.
price_rate() {
  local norm="$1" bucket="$2"
  local var="PIPELINE_PRICE_${norm}_${bucket}"
  local val="${!var:-}"
  if [ -n "$val" ]; then
    printf '%s' "$val"
  else
    price_default "$norm" "$bucket"
  fi
}

# compute_pricing — read CAPTURE_JSON, return
# "<priced_cost_usd> <unpriced_count> <fallback_priced_count>" (space-
# separated). priced_cost_usd is formatted to 2 decimals. Unpriced (model==""
# or absent) records are excluded from the cost but counted. fallback_priced_count
# counts PRICED rows whose model was unknown and priced via the Opus-4.8
# fallback (#1416) — an explicit PIPELINE_PRICE_* override never counts here.
compute_pricing() {
  local total="0" unpriced=0 fallback=0
  local line model norm
  local r_in r_out r_cc r_cr
  # Iterate one record per line so per-record model lookup + ${!var} indirection
  # happens in bash; float arithmetic is delegated to awk per record.
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    model="$(printf '%s' "$line" | jqr -r '.model // ""' 2>/dev/null)"
    if [ -z "$model" ] || [ "$model" = "null" ]; then
      unpriced=$((unpriced + 1))
      continue
    fi
    norm="$(price_model_normalize "$model")"
    price_check_row "$norm" "$model"
    fallback=$((fallback + _PRICE_LAST_FALLBACK))
    r_in="$(price_rate "$norm" INPUT)"
    r_out="$(price_rate "$norm" OUTPUT)"
    r_cc="$(price_rate "$norm" CACHE_CREATION)"
    r_cr="$(price_rate "$norm" CACHE_READ)"
    total="$(printf '%s' "$line" | jqr -r '
        .tokens // {} | [(.input//0),(.output//0),(.cache_creation//0),(.cache_read//0)] | @tsv' 2>/dev/null \
      | awk -v t="$total" -v ri="$r_in" -v ro="$r_out" -v rcc="$r_cc" -v rcr="$r_cr" -F'\t' '
          { t += ($1/1e6)*ri + ($2/1e6)*ro + ($3/1e6)*rcc + ($4/1e6)*rcr }
          END { printf "%.10f", t }')"
  done < <(printf '%s' "$CAPTURE_JSON" | jqr -c '.[]' 2>/dev/null)
  printf '%s %s %s' "$(awk -v t="$total" 'BEGIN { printf "%.2f", t }')" "$unpriced" "$fallback"
}

# output_complete_counts — "<complete> <incomplete>" over the SAME priced
# (model != "") substrate compute_pricing reads (#1470). A row is incomplete
# only on an explicit output_complete == false (Claude Code >=2.1.291 subagent
# transcripts carry message-start output only); an ABSENT field counts as
# complete (main-session / forward / legacy rows).
output_complete_counts() {
  printf '%s' "$CAPTURE_JSON" | jqr -r '
    [ .[] | select((.model // "") != "") ] as $p
    | "\([ $p[] | select(.output_complete != false) ] | length) \([ $p[] | select(.output_complete == false) ] | length)"' 2>/dev/null
}

# output_note_line <incomplete> — the under-measurement disclosure; prints
# nothing when <incomplete> is 0.
output_note_line() {
  [ "${1:-0}" -gt 0 ] 2>/dev/null || return 0
  printf 'NOTE: output tokens under-measured on %s rows (Claude Code ≥2.1.291 subagent transcripts)\n' "$1"
}

# ORCH_BUCKET_JQ — jq def bucketing an orchestrator row's raw `skill` (stamped
# by the forward hook, #1637) into fullsend / campaign / other. Any other skill,
# or no skill (pre-#1637 rows), lands in `other`. DISPLAY-ONLY: the human
# tables label orchestrator rows "orchestrator:<bucket>"; machine modes
# (--emit-priced-records-json, --emit-day-json) keep the raw stage, and
# CAPTURE_JSON's .stage is never mutated.
ORCH_BUCKET_JQ='def orch_bucket: (.skill // "") as $s
  | if $s == "pipeline:fullsend" or $s == "fullsend" then "fullsend"
    elif $s == "pipeline:campaign" or $s == "campaign" then "campaign"
    else "other" end;'
# The canonical human-table stage order (orchestrator split by skill bucket).
STAGE_ORDER="classify plan plan-eval execute pr-eval orchestrator:fullsend orchestrator:campaign orchestrator:other"

# priced_records_tsv — emit one TSV line per PRICED capture record (model!=""):
#   stage <TAB> agent_kind <TAB> tok_in <TAB> tok_out <TAB> tok_cc <TAB> tok_cr <TAB>
#   cost_in <TAB> cost_out <TAB> cost_cc <TAB> cost_cr
# <TAB> session_id
# stage is the DISPLAY stage: orchestrator rows render as
# "orchestrator:<bucket>" (ORCH_BUCKET_JQ, #1637). session_id (col 11) is
# APPEND-ONLY for emit_by_session_table; existing consumers read $1..$10.
# tokens are the raw bucket counts; cost_* are the per-bucket USD for that record
# at the resolved per-(model,bucket) rate (Opus default fallback). Unpriced
# (model=="") records are SKIPPED here — token totals for the tokenomics tables
# are intentionally over PRICED records, since the $ columns are only meaningful
# where a rate applies. This is the shared substrate for the --tokenomics tables.
priced_records_tsv() {
  local line model norm
  local r_in r_out r_cc r_cr
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    model="$(printf '%s' "$line" | jqr -r '.model // ""' 2>/dev/null)"
    if [ -z "$model" ] || [ "$model" = "null" ]; then
      continue
    fi
    norm="$(price_model_normalize "$model")"
    price_check_row "$norm" "$model"
    r_in="$(price_rate "$norm" INPUT)"
    r_out="$(price_rate "$norm" OUTPUT)"
    r_cc="$(price_rate "$norm" CACHE_CREATION)"
    r_cr="$(price_rate "$norm" CACHE_READ)"
    printf '%s' "$line" | jqr -r "$ORCH_BUCKET_JQ"'
        [ (if .stage == "orchestrator" then "orchestrator:" + orch_bucket
           else (.stage // "") end), (.agent_kind // ""),
          (.tokens.input//0), (.tokens.output//0),
          (.tokens.cache_creation//0), (.tokens.cache_read//0),
          (.session_id // "" | tostring) ] | @tsv' 2>/dev/null \
      | awk -F'\t' -v ri="$r_in" -v ro="$r_out" -v rcc="$r_cc" -v rcr="$r_cr" 'BEGIN{OFS="\t"} {
          ci=($3/1e6)*ri; co=($4/1e6)*ro; cc=($5/1e6)*rcc; cr=($6/1e6)*rcr;
          print $1,$2,$3,$4,$5,$6,ci,co,cc,cr,$7
        }'
  done < <(printf '%s' "$CAPTURE_JSON" | jqr -c '.[]' 2>/dev/null)
}

# priced_issue_stage_cost_tsv — emit one TSV line per PRICED capture record
# (model!="") as:
#   issue <TAB> stage <TAB> cost_usd <TAB> input <TAB> output <TAB> cache_read
# cost_usd is the all-four-bucket USD for that record at the resolved per-(model,
# bucket) rate (Opus default fallback). Unpriced (model=="") records are SKIPPED.
# input/output/cache_read are the raw token counts (append-only, for the per-PR
# trend table's token columns); the breakeven consumer reads only $1/$2/$3.
# Shared substrate for the per-issue --tokenomics tables (B→D breakeven) that
# need issue+stage attribution, which priced_records_tsv (stage-only) lacks.
priced_issue_stage_cost_tsv() {
  local line model norm
  local r_in r_out r_cc r_cr
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    model="$(printf '%s' "$line" | jqr -r '.model // ""' 2>/dev/null)"
    if [ -z "$model" ] || [ "$model" = "null" ]; then
      continue
    fi
    norm="$(price_model_normalize "$model")"
    price_check_row "$norm" "$model"
    r_in="$(price_rate "$norm" INPUT)"
    r_out="$(price_rate "$norm" OUTPUT)"
    r_cc="$(price_rate "$norm" CACHE_CREATION)"
    r_cr="$(price_rate "$norm" CACHE_READ)"
    printf '%s' "$line" | jqr -r '
        [ (.issue // "" | tostring), (.stage // ""),
          (.tokens.input//0), (.tokens.output//0),
          (.tokens.cache_creation//0), (.tokens.cache_read//0) ] | @tsv' 2>/dev/null \
      | awk -F'\t' -v ri="$r_in" -v ro="$r_out" -v rcc="$r_cc" -v rcr="$r_cr" 'BEGIN{OFS="\t"} {
          c=($3/1e6)*ri + ($4/1e6)*ro + ($5/1e6)*rcc + ($6/1e6)*rcr;
          # APPEND raw input/output/cache_read token counts (internal jq $3/$4/$6)
          # so CONSUMERS see: issue=$1 stage=$2 cost=$3 input=$4 output=$5 cache_read=$6
          printf "%s\t%s\t%.10f\t%d\t%d\t%d\n", $1, $2, c, $3, $4, $6
        }'
  done < <(printf '%s' "$CAPTURE_JSON" | jqr -c '.[]' 2>/dev/null)
}

# priced_day_cost_tsv — emit one TSV line per PRICED capture record (model!="")
# whose ts_start has a YYYY-MM-DD prefix:
#   date <TAB> cost_all <TAB> cost_output <TAB> input <TAB> output <TAB> cache_read
# date is the YYYY-MM-DD prefix of ts_start; records with EMPTY/absent ts_start
# are SKIPPED (cannot be day-bucketed). cost_all is the all-four-bucket USD;
# cost_output is just the output-bucket USD (for the output%-of-cost column).
# input/output/cache_read are the raw token counts (append-only, for the trend
# table's per-day token columns).
# Shared substrate for the --tokenomics per-day trend table.
priced_day_cost_tsv() {
  local line model norm day
  local r_in r_out r_cc r_cr
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    model="$(printf '%s' "$line" | jqr -r '.model // ""' 2>/dev/null)"
    if [ -z "$model" ] || [ "$model" = "null" ]; then
      continue
    fi
    # YYYY-MM-DD prefix of ts_start; skip empty/absent.
    day="$(printf '%s' "$line" | jqr -r '(.ts_start // "")' 2>/dev/null | cut -c1-10)"
    if [ -z "$day" ] || ! printf '%s' "$day" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'; then
      continue
    fi
    norm="$(price_model_normalize "$model")"
    price_check_row "$norm" "$model"
    r_in="$(price_rate "$norm" INPUT)"
    r_out="$(price_rate "$norm" OUTPUT)"
    r_cc="$(price_rate "$norm" CACHE_CREATION)"
    r_cr="$(price_rate "$norm" CACHE_READ)"
    printf '%s' "$line" | jqr -r '
        [ (.tokens.input//0), (.tokens.output//0),
          (.tokens.cache_creation//0), (.tokens.cache_read//0) ] | @tsv' 2>/dev/null \
      | awk -F'\t' -v d="$day" -v ri="$r_in" -v ro="$r_out" -v rcc="$r_cc" -v rcr="$r_cr" 'BEGIN{OFS="\t"} {
          call=($1/1e6)*ri + ($2/1e6)*ro + ($3/1e6)*rcc + ($4/1e6)*rcr;
          cout=($2/1e6)*ro;
          # APPEND raw input/output/cache_read token counts (internal jq $1/$2/$4)
          # so CONSUMERS see: date=$1 cost_all=$2 cost_output=$3 input=$4 output=$5 cache_read=$6
          printf "%s\t%.10f\t%.10f\t%d\t%d\t%d\n", d, call, cout, $1, $2, $4
        }'
  done < <(printf '%s' "$CAPTURE_JSON" | jqr -c '.[]' 2>/dev/null)
}

# priced_day_bucket_cost_tsv — emit one TSV line per PRICED capture record
# (model!="") whose ts_start has a YYYY-MM-DD prefix:
#   date <TAB> cost_input <TAB> cost_output <TAB> cost_cache_creation <TAB> cost_cache_read
# Per-bucket USD at the resolved per-(model,bucket) rate (Opus default fallback).
# Records with EMPTY/absent ts_start are SKIPPED (cannot be day-bucketed).
# Shared substrate for the --emit-day-json per-bucket cost aggregation (#832):
# this keeps a SINGLE pricing path (price_rate) so day-JSON cost matches the
# human tables exactly. Aggregation (sum per day) happens in the emit branch.
#
# Implementation: uses TWO jq invocations for the whole CAPTURE_JSON — one to
# get distinct models (for rate pre-computation), one to stream (model, day,
# token buckets) as TSV — then a SINGLE awk to compute per-record costs using
# a pre-built in-process price table. This replaces the old per-line jq spawn
# loop (one jq per record) that took ~52s for a >ARG_MAX capture (#1125).
priced_day_bucket_cost_tsv() {
  local model norm r_in r_out r_cc r_cr _price_map

  # Step 1: collect distinct models and pre-compute their rates in bash
  # (O(distinct_models * 4) price_rate calls — typically 1-3 models, very cheap).
  _price_map=""
  while IFS= read -r model; do
    [ -z "$model" ] && continue
    norm="$(price_model_normalize "$model")"
    price_check_row "$norm" "$model"
    r_in="$(price_rate "$norm" INPUT)"
    r_out="$(price_rate "$norm" OUTPUT)"
    r_cc="$(price_rate "$norm" CACHE_CREATION)"
    r_cr="$(price_rate "$norm" CACHE_READ)"
    _price_map="${_price_map}${model}	${r_in}	${r_out}	${r_cc}	${r_cr}
"
  done < <(printf '%s' "$CAPTURE_JSON" | jqr -r '
    [.[] | select((.model // "") != "" and (.model // "") != "null") | .model] | unique[]
  ' 2>/dev/null)

  # Step 2: single jq pass to stream (model, day, tokens) as TSV; awk applies
  # the pre-built price table in-process — no per-line jq spawning.
  printf '%s' "$CAPTURE_JSON" | jqr -r '
    .[] |
    select((.model // "") != "" and (.model // "") != "null") |
    (.ts_start // "")[0:10] as $day |
    select($day | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")) |
    [.model, $day,
     (.tokens.input//0), (.tokens.output//0),
     (.tokens.cache_creation//0), (.tokens.cache_read//0)] | @tsv
  ' 2>/dev/null | awk -F'\t' -v price_map="$_price_map" '
    BEGIN {
      OFS="\t"
      # Parse price_map lines: "model<TAB>ri<TAB>ro<TAB>rcc<TAB>rcr"
      n = split(price_map, lines, "\n")
      for (i = 1; i <= n; i++) {
        if (lines[i] == "") continue
        m = split(lines[i], f, "\t")
        if (m >= 5) {
          ri[f[1]] = f[2]; ro[f[1]] = f[3]; rcc[f[1]] = f[4]; rcr[f[1]] = f[5]
        }
      }
      # Opus 4.8-rate fallback (#1416; mirrors price_default() unknown-model arm).
      # Defensive only: Step 1 above already calls price_rate() for every
      # distinct model in CAPTURE_JSON, so every model should already be a key
      # in ri[]/ro[]/rcc[]/rcr[] by the time this branch is reached.
      OPU_RI="5"; OPU_RO="25"; OPU_RCC="6.25"; OPU_RCR="0.50"
    }
    {
      model=$1; day=$2; in_t=$3; out_t=$4; cc_t=$5; cr_t=$6
      if (!(model in ri)) {
        ri[model]=OPU_RI; ro[model]=OPU_RO; rcc[model]=OPU_RCC; rcr[model]=OPU_RCR
      }
      printf "%s\t%.10f\t%.10f\t%.10f\t%.10f\n",
        day,
        (in_t/1e6)*ri[model],  (out_t/1e6)*ro[model],
        (cc_t/1e6)*rcc[model], (cr_t/1e6)*rcr[model]
    }
  '
}

# priced_duration_tsv — emit one TSV line per PRICED capture record (model!="")
# with a numeric duration_ms:  agent_kind <TAB> stage <TAB> duration_ms
# Records with null/absent duration_ms are SKIPPED. Shared substrate for the
# --tokenomics task-latency aggregate (which must distinguish headless
# session-lifetime durations from in-session task latency).
priced_duration_tsv() {
  local line model
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    model="$(printf '%s' "$line" | jqr -r '.model // ""' 2>/dev/null)"
    if [ -z "$model" ] || [ "$model" = "null" ]; then
      continue
    fi
    printf '%s' "$line" | jqr -r '
        select((.duration_ms // null) != null)
        | [ (.agent_kind // ""), (.stage // ""), (.duration_ms) ] | @tsv' 2>/dev/null
  done < <(printf '%s' "$CAPTURE_JSON" | jqr -c '.[]' 2>/dev/null)
}

# inline_duration_tsv — emit one TSV line per INLINE (agent_kind != "headless")
# capture record with a numeric duration_ms:  agent_kind <TAB> stage <TAB> duration_ms
# Sourced over ALL records (priced + unpriced — NOT gated on model or interval
# width), unlike priced_duration_tsv which SKIPS model=="" (#789). This is the
# substrate for the INLINE task-latency row: live inline carries model="" so the
# priced-gated source would drop every live inline record and zero the median.
inline_duration_tsv() {
  printf '%s' "$CAPTURE_JSON" | jqr -r '
    .[]
    | select((.agent_kind // "") != "headless")
    | select((.duration_ms // null) != null)
    | [ (.agent_kind // ""), (.stage // ""), (.duration_ms) ] | @tsv' 2>/dev/null
}

# execute_headless_intervals_tsv — emit one TSV line per EXECUTE-stage headless
# capture record with BOTH a non-empty ts_start and ts_end:
#   start_epoch <TAB> end_epoch
# Timestamps are converted to epoch seconds via `date -d`; records with an empty/
# absent/unparseable ts_start or ts_end are SKIPPED (cannot bound an interval).
# Shared substrate for the --tokenomics concurrency assessment (interval-overlap
# sweep). Not gated on model — concurrency is a structural property of the
# headless worker fleet, independent of pricing coverage.
execute_headless_intervals_tsv() {
  local line ts_s ts_e ep_s ep_e
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    ts_s="$(printf '%s' "$line" | jqr -r '
        select((.stage // "") == "execute" and (.agent_kind // "") == "headless")
        | (.ts_start // "")' 2>/dev/null)"
    [ -z "$ts_s" ] && continue
    ts_e="$(printf '%s' "$line" | jqr -r '(.ts_end // "")' 2>/dev/null)"
    [ -z "$ts_e" ] && continue
    ep_s="$(date -d "$ts_s" +%s 2>/dev/null)" || continue
    ep_e="$(date -d "$ts_e" +%s 2>/dev/null)" || continue
    [ -z "$ep_s" ] && continue
    [ -z "$ep_e" ] && continue
    printf '%s\t%s\n' "$ep_s" "$ep_e"
  done < <(printf '%s' "$CAPTURE_JSON" | jqr -c '.[]' 2>/dev/null)
}

# --- temp files ---
ROWS_TSV=$(mktemp)
trap 'rm -f "$ROWS_TSV" "$_PRICE_WARN_STATE_FILE"' EXIT

# --- load inputs ---

RAW_PR_LIST_JSON="$(load_pr_list)" || exit 1

# Capture JSONL → JSON array (parsed once, tolerantly). Each line is validated
# in isolation so a single malformed record (e.g. a torn final line from an
# in-progress append to the #642 log) is SKIPPED with a warning rather than
# silently zeroing the whole report. Empty / all-invalid input → empty array.
load_capture_array() {
  local capture_input valid_json total_non_empty kept dropped
  # Read the full capture JSONL once into a variable, then do ALL validation in a
  # SINGLE bulk `jq -R` pass (one process, not one per line). This replaces the
  # former per-line `while read / jq -e` loop that spawned ~1 jq process per
  # record — for a >ARG_MAX fixture (~8000 records) that was ~52s; the bulk pass
  # is ~0.026s for the same input (~2000x faster). Fixes #1125.
  capture_input="$(load_capture)"

  # Count non-empty input lines (for dropped-count computation). Note: $()
  # assignment strips trailing newlines, so printf '%s\n' re-adds exactly one;
  # grep -c . counts lines that contain at least one character (skips blanks).
  total_non_empty="$(printf '%s\n' "$capture_input" | grep -c . 2>/dev/null || echo 0)"

  # Bulk filter: split on newlines, parse each non-empty element as JSON, keep
  # only objects, collect into a compact JSON array. Empty lines and non-object
  # lines (arrays, scalars, invalid JSON) are silently dropped by
  # `fromjson? | select(type=="object")`. jq -Rs slurps the whole input as a
  # single raw string; split("\n") then iterates the lines in-process — ONE jq
  # invocation for the entire capture, not one per line.
  valid_json="$(printf '%s\n' "$capture_input" | jqr -Rs 'split("\n") | [.[] | select(length>0) | fromjson? | select(type=="object")]' 2>/dev/null)"
  [ -z "$valid_json" ] && valid_json='[]'

  kept="$(printf '%s\n' "$valid_json" | jqr 'length' 2>/dev/null || echo 0)"
  dropped=$(( total_non_empty - kept ))
  if [ "$dropped" -gt 0 ]; then
    echo "cost-latency-report: WARN: skipped $dropped malformed capture line(s)" >&2
  fi
  printf '%s\n' "$valid_json"
}
CAPTURE_JSON="$(load_capture_array)"
[ -z "$CAPTURE_JSON" ] && CAPTURE_JSON='[]'

# Dedup capture records on `record_key` (last-write-wins) ONCE at the source, so
# both downstream consumers — the per-issue sum (~l.326) and the per-stage
# STAGE_TSV aggregate (~l.391) — inherit it without re-implementing the dedup.
# `record_key` is a LOGICAL idempotency key: the same key denotes the same
# logical agent finish and may legitimately recur across appends with revised
# token totals; summing without deduping double-counts it (#698). Records with
# NO record_key are passed through untouched — each keyless record is its own
# group (they are NOT collapsed into a single "absent key" bucket), preserving
# every legacy keyless capture line.
CAPTURE_JSON="$(printf '%s' "$CAPTURE_JSON" | jqr -c '
  ([ .[] | select(has("record_key") and .record_key != null) ]
     | group_by(.record_key) | map(.[-1]))
  + [ .[] | select((has("record_key") | not) or .record_key == null) ]
' 2>/dev/null)"
[ -z "$CAPTURE_JSON" ] && CAPTURE_JSON='[]'

# SECOND dedup pass: collapse a forward+retroactive PAIR (or any duplicate
# captures) of the SAME logical agent to the one with MAX tokens.total. This runs
# AFTER the record_key pass and folds the cases record_key alone cannot:
# retroactive-inline lower-bounds and duplicate captures.
#
# Orchestrator rows are NOT cumulative snapshots: since #662 build_stop_record
# emits one per-fire DELTA per main-thread Stop, each with its own record_key
# (the record_key pass above already deduped exact re-appends). Max-collapsing
# them kept ONE delta per session and undercounted orchestrator spend (#1637).
# So post-#667 orchestrator rows (stage=="orchestrator", duration_ms==null,
# empty agent_id) pass through UNTOUCHED and are SUMMED downstream; they are
# excluded from the (session_id, issue, stage) partition below. Pre-#667 rows
# (non-null duration_ms) stay in that partition and are dropped later anyway.
#
# Identity is agent_id-aware (#880): the forward (PostToolUse(Agent)) and
# retroactive (capture-agent-costs.sh) records for one inline subagent carry
# DIFFERENT record_key, DIFFERENT ts_start, and may carry DIFFERENT session_id
# (forward keys on the dispatching session; the retroactive sidecar may resolve a
# different session id), so a (session_id, issue, stage) key neither collapses the
# pair (different session) nor is safe when issue=="" (it OVER-collapses many
# distinct agents in one (session,"",stage) group). The stable per-logical-agent
# key is the subagent agent_id (both producers emit it). So partition:
#   (i) records carrying a non-empty agent_id → group_by(.agent_id) and keep
#       max_by(.tokens.total): the forward+retroactive PAIR collapses to the one
#       reconciled (larger cumulative) record, regardless of session_id;
#   (ii) records with empty/absent agent_id (headless, legacy capture lines;
#       NOT post-#667 orchestrator deltas, see above) → keep the original
#       (session_id, issue, stage) fallback, which still folds same-session
#       lower-bounds. Records MISSING
#       session_id (or null) are passed through UNTOUCHED — each is its own group
#       (NOT collapsed by (null,issue,stage)), mirroring how the record_key pass
#       partitions keyless records.
CAPTURE_JSON="$(printf '%s' "$CAPTURE_JSON" | jqr -c '
  def orch_delta: .stage == "orchestrator" and .duration_ms == null
                  and (.agent_id // "") == "";
  ([ .[] | select((.agent_id // "") != "") ]
     | group_by(.agent_id) | map(max_by(.tokens.total)))
  + [ .[] | select(orch_delta) ]
  + ([ .[] | select((.agent_id // "") == "") | select(orch_delta | not)
            | select(has("session_id") and .session_id != null) ]
     | group_by(.session_id, .issue, .stage) | map(max_by(.tokens.total)))
  + [ .[] | select((.agent_id // "") == "") | select(orch_delta | not)
          | select((has("session_id") | not) or .session_id == null) ]
' 2>/dev/null)"
[ -z "$CAPTURE_JSON" ] && CAPTURE_JSON='[]'

# --- reconciled-substrate scoping (issue #816) ---
# Preserve the FULL deduped stream for coverage-health disclosure (it must
# still SEE the lower-bounds it reports) and the concurrency inline-presence
# count. Cost/token MAGNITUDE tables then read only the reconciled substrate:
# usage_complete != false (keeps `true` AND records with no usage_complete
# field — fixture/legacy compat — drops ONLY explicit lower-bounds). NOT a
# source=="retroactive" filter: that would drop complete forward
# orchestrator/main records and keep retroactive lower-bounds (issue #816
# decision). Optional --since DATE additionally restricts to records whose
# ts_start date (YYYY-MM-DD prefix) is >= DATE; records with an empty/absent
# ts_start are dropped under --since (cannot be date-placed). EXCLUDED_LOWER_BOUND
# counts what the usage_complete filter removed, for the coverage-health
# disclosure line.
CAPTURE_ALL="$CAPTURE_JSON"
CAPTURE_JSON="$(printf '%s' "$CAPTURE_JSON" | jqr -c '[ .[] | select(.usage_complete != false) ]' 2>/dev/null)"
[ -z "$CAPTURE_JSON" ] && CAPTURE_JSON='[]'
if [ -n "$SINCE" ]; then
  CAPTURE_JSON="$(printf '%s' "$CAPTURE_JSON" | jqr -c --arg since "$SINCE" '
    [ .[] | select(((.ts_start // "") | .[0:10]) >= $since and (.ts_start // "") != "") ]' 2>/dev/null)"
  [ -z "$CAPTURE_JSON" ] && CAPTURE_JSON='[]'
fi
if [ -n "$UNTIL" ]; then
  CAPTURE_JSON="$(printf '%s' "$CAPTURE_JSON" | jqr -c --arg until "$UNTIL" '
    [ .[] | select(((.ts_start // "") | .[0:10]) <= $until and (.ts_start // "") != "") ]' 2>/dev/null)"
  [ -z "$CAPTURE_JSON" ] && CAPTURE_JSON='[]'
fi
EXCLUDED_LOWER_BOUND="$(printf '%s' "$CAPTURE_ALL" | jqr -r '[ .[] | select(.usage_complete == false) ] | length' 2>/dev/null)"
[ -z "$EXCLUDED_LOWER_BOUND" ] && EXCLUDED_LOWER_BOUND=0

# --- emit aggregate pricing as JSON (debug; feeds Task-3 tokenomics) ---
if [ "$EMIT_PRICING_JSON" -eq 1 ]; then
  read -r _priced_cost _unpriced_count _fallback_priced_count < <(compute_pricing)
  read -r _oc_complete _oc_incomplete < <(output_complete_counts)
  jqr -cn --arg cost "$_priced_cost" --argjson unpriced "${_unpriced_count:-0}" \
    --argjson fallback_priced "${_fallback_priced_count:-0}" \
    --argjson oc_complete "${_oc_complete:-0}" --argjson oc_incomplete "${_oc_incomplete:-0}" \
    '{priced_cost_usd: $cost, unpriced_count: $unpriced, fallback_priced_count: $fallback_priced,
      output_complete_rows: $oc_complete, output_incomplete_rows: $oc_incomplete}'
  # stdout stays pure JSON; the #1470 disclosure goes to stderr.
  output_note_line "${_oc_incomplete:-0}" >&2
  exit 0
fi

# --- emit one priced, redacted object per reconciled record (#1617) ---
# Same substrate as compute_pricing / priced_records_tsv (one price table, one
# dedup/window). Projects to 7 non-identifying keys so ids, issue numbers and
# descriptions never leave this process. stdout stays pure JSON Lines; price
# WARNs go to stderr.
if [ "$EMIT_PRICED_RECORDS_JSON" -eq 1 ]; then
  _PRJ_PROJECT='{stage: (.stage // ""), model: (.model // ""), agent_kind: (.agent_kind // ""),
    tokens: ((.tokens // {}) | {input: (.input // 0), output: (.output // 0),
      cache_creation: (.cache_creation // 0), cache_read: (.cache_read // 0), total: (.total // 0)}),
    duration_ms: (.duration_ms // null), ts_start: (.ts_start // null), cost_usd: $cost}'
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    model="$(printf '%s' "$line" | jqr -r '.model // ""' 2>/dev/null)"
    if [ -z "$model" ] || [ "$model" = "null" ]; then
      printf '%s' "$line" | jqr -c --argjson cost null "$_PRJ_PROJECT" 2>/dev/null
      continue
    fi
    norm="$(price_model_normalize "$model")"
    price_check_row "$norm" "$model"
    r_in="$(price_rate "$norm" INPUT)"
    r_out="$(price_rate "$norm" OUTPUT)"
    r_cc="$(price_rate "$norm" CACHE_CREATION)"
    r_cr="$(price_rate "$norm" CACHE_READ)"
    _prj_cost="$(printf '%s' "$line" | jqr -r '
        .tokens // {} | [(.input//0),(.output//0),(.cache_creation//0),(.cache_read//0)] | @tsv' 2>/dev/null \
      | awk -F'\t' -v ri="$r_in" -v ro="$r_out" -v rcc="$r_cc" -v rcr="$r_cr" '
          { t = ($1/1e6)*ri + ($2/1e6)*ro + ($3/1e6)*rcc + ($4/1e6)*rcr }
          END { printf "%.6f", t }')"
    [ -z "$_prj_cost" ] && _prj_cost=null
    printf '%s' "$line" | jqr -c --argjson cost "$_prj_cost" "$_PRJ_PROJECT" 2>/dev/null
  done < <(printf '%s' "$CAPTURE_JSON" | jqr -c '.[]' 2>/dev/null)
  exit 0
fi

# Partition raw list into release PRs (excluded) and eligible feature PRs.
RELEASE_PR_COUNT="$(printf '%s' "$RAW_PR_LIST_JSON" | jqr "[.[] | select($RELEASE_PR_JQ)] | length" 2>/dev/null || echo 0)"
PR_LIST_JSON="$(printf '%s' "$RAW_PR_LIST_JSON" | jqr "[.[] | select($RELEASE_PR_JQ | not)]" 2>/dev/null || echo '[]')"
PR_COUNT="$(printf '%s' "$PR_LIST_JSON" | jqr 'length' 2>/dev/null || echo 0)"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '%s' "$PR_LIST_JSON" | jqr -r '.[].number' | while read -r n; do
    echo "would-fetch: PR #$n"
  done
  exit 0
fi

# --- main loop: iterate eligible PRs, emit one TSV row per linked issue ---
# Columns: issue<TAB>path<TAB>loc<TAB>ceremony<TAB>tokens_total<TAB>duration_ms<TAB>over_served<TAB>pr_num
# tokens_total / duration_ms are the literal string "null" when the issue has
# no capture records (distinct from a real 0).
SKIPPED_NO_LINK=0
while read -r pr; do
      pr_num=$(printf '%s' "$pr" | jqr -r '.number')
      pr_body=$(printf '%s' "$pr" | jqr -r '.body // ""')
      pr_additions=$(printf '%s' "$pr" | jqr -r '.additions // 0')
      pr_deletions=$(printf '%s' "$pr" | jqr -r '.deletions // 0')
      loc=$((pr_additions + pr_deletions))

      issue_num="$(extract_linked_issue "$pr_body")"
      if [ -z "$issue_num" ]; then
        SKIPPED_NO_LINK=$((SKIPPED_NO_LINK + 1))
        continue
      fi

      pr_view="$(load_pr_view "$pr_num" 2>/dev/null)" || continue
      issue_view="$(load_issue_view "$issue_num" 2>/dev/null)" || continue

      issue_labels="$(printf '%s' "$issue_view" | jqr -c '.labels // []')"
      path="$(derive_path "$issue_labels")"

      issue_comments="$(printf '%s' "$issue_view" | jqr -c '.comments // []')"
      pr_comments="$(printf '%s' "$pr_view"    | jqr -c '.comments // []')"

      # ceremony = 1 iff issue has both ## Implementation Plan and ## Plan
      # Evaluation comments AND the PR has a ## Evaluation comment.
      has_plan="$(has_block "$issue_comments" "Implementation Plan")"
      has_plan_eval="$(has_block "$issue_comments" "Plan Evaluation")"
      has_pr_eval="$(has_block "$pr_comments" "Evaluation")"
      if [ "$has_plan" = "1" ] && [ "$has_plan_eval" = "1" ] && [ "$has_pr_eval" = "1" ]; then
        ceremony=1
      else
        ceremony=0
      fi

      # Sum tokens_total + duration_ms across ALL capture records for this issue.
      # No records → literal "null".
      sums="$(printf '%s' "$CAPTURE_JSON" | jqr -c --arg n "$issue_num" '
        [.[] | select((.issue|tostring) == $n)] as $recs
        | if ($recs | length) == 0 then {tokens: null, dur: null}
          else {tokens: ([$recs[] | .tokens.total] | add),
                dur:    ([$recs[] | .duration_ms] | add)}
          end' 2>/dev/null)"
      tokens_total="$(printf '%s' "$sums" | jqr -r '.tokens // "null"' 2>/dev/null)"
      duration_ms="$(printf '%s' "$sums" | jqr -r '.dur // "null"' 2>/dev/null)"
      [ -z "$tokens_total" ] && tokens_total="null"
      [ -z "$duration_ms" ] && duration_ms="null"

      # over_served = ceremony AND loc <= OVER_SERVED_LOC.
      if [ "$ceremony" = "1" ] && [ "$loc" -le "$OVER_SERVED_LOC" ]; then
        over_served=1
      else
        over_served=0
      fi

      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
        "$issue_num" "$path" "$loc" "$ceremony" "$tokens_total" "$duration_ms" "$over_served" "$pr_num" \
        >> "$ROWS_TSV"
done < <(printf '%s' "$PR_LIST_JSON" | jqr -c '.[]')

if [ "$SKIPPED_NO_LINK" -gt 0 ]; then
  echo "cost-latency-report: $SKIPPED_NO_LINK non-release PRs skipped for missing Closes/Fixes/Resolves marker" >&2
fi

# --- emit per-issue rows as JSON (debug / metrics-snapshot consumer) ---
emit_rows_json() {
  awk -F'\t' '
    BEGIN { print "[" }
    {
      if (NR > 1) print ",";
      issue=$1; path=$2; loc=$3; ceremony=$4; tt=$5; dur=$6; ov=$7; prn=$8;
      d = (loc > 0 ? loc : 1);
      if (tt == "null") { tt_j="null"; tpl="null" } else { tt_j=tt; tpl=sprintf("%.1f", tt / d) }
      if (dur == "null") { dur_j="null"; mpl="null" } else { dur_j=dur; mpl=sprintf("%.1f", dur / d) }
      printf "  {\"issue\":%s,\"path\":\"%s\",\"loc\":%s,\"ceremony\":%s,\"tokens_total\":%s,\"duration_ms\":%s,\"tokens_per_loc\":%s,\"ms_per_loc\":%s,\"over_served\":%s,\"pr_number\":%s}", \
        issue, path, loc, ceremony, tt_j, dur_j, tpl, mpl, ov, prn
    }
    END { print "\n]" }' "$ROWS_TSV"
}

if [ "$EMIT_ROWS_JSON" -eq 1 ]; then
  emit_rows_json
  exit 0
fi

# --- emit one JSON object per day (machine mode; issue #832) ---
# Reuses the already-built reconciled substrate (CAPTURE_JSON = deduped +
# usage_complete!=false + [--since,--until] window) plus CAPTURE_ALL (pre-filter,
# for the floor flag) and ROWS_TSV (issue→loc, for active_loc). One pricing path:
# per-bucket day costs come from priced_day_bucket_cost_tsv (price_rate). Emits
# JSON Lines sorted ascending by date, then exits 0.
if [ "$EMIT_DAY_JSON" -eq 1 ]; then
  DAY_COST_FILE="$(mktemp)"
  CAP_JSON_FILE="$(mktemp)"
  CAP_ALL_FILE="$(mktemp)"
  trap 'rm -f "$ROWS_TSV" "$DAY_COST_FILE" "$CAP_JSON_FILE" "$CAP_ALL_FILE" "$_PRICE_WARN_STATE_FILE"' EXIT
  priced_day_bucket_cost_tsv > "$DAY_COST_FILE"
  # Write CAPTURE_JSON and CAPTURE_ALL to temp files to avoid ARG_MAX limits
  # when the capture log is large (>2 MB). (#1099)
  printf '%s' "$CAPTURE_JSON" > "$CAP_JSON_FILE"
  printf '%s' "$CAPTURE_ALL" > "$CAP_ALL_FILE"
  python3 - "$CAP_JSON_FILE" "$CAP_ALL_FILE" "$ROWS_TSV" "$DAY_COST_FILE" <<'PY'
import json, sys
from collections import defaultdict

cap_file, cap_all_file, rows_tsv, cost_file = sys.argv[1:5]
with open(cost_file) as _cf:
    cost_lines = _cf.read().splitlines()

with open(cap_file) as _f:
    _raw = _f.read().strip()
cap = json.loads(_raw) if _raw else []
with open(cap_all_file) as _f:
    _raw = _f.read().strip()
allrecs = json.loads(_raw) if _raw else []

BUCKETS = ("input", "output", "cache_creation", "cache_read")


def day_of(rec):
    ts = (rec.get("ts_start") or "")[0:10]
    if len(ts) == 10 and ts[4] == "-" and ts[7] == "-":
        return ts
    return ""


# issue -> loc (from the PR-join ROWS_TSV; col1=issue, col3=loc)
issue_loc = {}
try:
    with open(rows_tsv) as fh:
        for line in fh:
            cols = line.rstrip("\n").split("\t")
            if len(cols) >= 3 and cols[0]:
                try:
                    issue_loc[str(cols[0])] = int(cols[2])
                except ValueError:
                    pass
except OSError:
    pass

# Per-day token buckets + n + priced_n, plus the set of distinct in-window
# issues seen that day (for active_loc).
tok = defaultdict(lambda: {b: 0 for b in BUCKETS})
n = defaultdict(int)
priced_n = defaultdict(int)
day_issues = defaultdict(set)
for rec in cap:
    d = day_of(rec)
    if not d:
        continue
    n[d] += 1
    t = rec.get("tokens") or {}
    for b in BUCKETS:
        tok[d][b] += t.get(b) or 0
    model = rec.get("model") or ""
    if model:
        priced_n[d] += 1
    iss = str(rec.get("issue") or "")
    if iss in issue_loc:
        day_issues[d].add(iss)

# Per-day cost buckets from the single-pricing-path TSV.
cost = defaultdict(lambda: {b: 0.0 for b in BUCKETS})
for line in cost_lines:
    if not line.strip():
        continue
    parts = line.split("\t")
    if len(parts) < 5:
        continue
    d = parts[0]
    try:
        cost[d]["input"] += float(parts[1])
        cost[d]["output"] += float(parts[2])
        cost[d]["cache_creation"] += float(parts[3])
        cost[d]["cache_read"] += float(parts[4])
    except ValueError:
        continue

# Floor flag: day still carries an explicit usage_complete==false lower-bound
# in the PRE-filter stream (CAPTURE_ALL), signalling the day may reconcile up.
floor_days = set()
for rec in allrecs:
    if rec.get("usage_complete") is False:
        d = day_of(rec)
        if d:
            floor_days.add(d)

ROUND = 6
for d in sorted(n.keys()):
    tk = {b: tok[d][b] for b in BUCKETS}
    tk["total"] = sum(tk[b] for b in BUCKETS)
    nn = n[d]
    per_n = {b: round(tk[b] / nn, 4) for b in BUCKETS}
    per_n["total"] = round(tk["total"] / nn, 4)
    # active_loc: distinct in-window issues with a record that day → sum LOC.
    # NOTE: per-LOC figures are DIRECTIONAL, not additive across days (the same
    # issue's LOC can appear under multiple days). Null when no LOC join.
    active_loc = sum(issue_loc[i] for i in day_issues[d]) if day_issues[d] else 0
    cb = {b: round(cost[d][b], ROUND) for b in BUCKETS}
    cb["total"] = round(sum(cost[d][b] for b in BUCKETS), ROUND)
    pn = priced_n[d]
    cost_per_n = round(cb["total"] / pn, ROUND) if pn > 0 else None
    if active_loc > 0:
        per_loc = {b: round(tk[b] / active_loc, 4) for b in BUCKETS}
        per_loc["total"] = round(tk["total"] / active_loc, 4)
        cost_per_loc = round(cb["total"] / active_loc, ROUND)
    else:
        per_loc = None
        cost_per_loc = None
    obj = {
        "date": d,
        "n": nn,
        "tokens": tk,
        "per_n": per_n,
        "active_loc": active_loc if active_loc > 0 else None,
        "per_loc": per_loc,
        "priced_n": pn,
        "cost": cb,
        "cost_per_n": cost_per_n,
        "cost_per_loc": cost_per_loc,
        "usage_complete_floor": d in floor_days,
    }
    sys.stdout.write(json.dumps(obj, separators=(",", ":")) + "\n")
PY
  rm -f "$DAY_COST_FILE"
  exit 0
fi

# --- human table render ---

# In-window issue numbers (column 1 of the row TSV), as a JSON array — used to
# filter capture records into the per-stage aggregate.
INWINDOW_JSON="$(cut -f1 "$ROWS_TSV" | jqr -R 'select(length>0)' 2>/dev/null | jqr -cs '.' 2>/dev/null)"
[ -z "$INWINDOW_JSON" ] && INWINDOW_JSON='[]'

# Per-(issue,stage) capture sums for in-window issues:
#   issue<TAB>stage<TAB>tokens_sum<TAB>dur_sum<TAB>input<TAB>output<TAB>cache_creation<TAB>cache_read
#   (one line per (issue,stage) group)
#
# Orchestrator records are session-scoped (issue == ""), so grouping them by
# [issue, stage] is degenerate (one all-time group). Partition the post-select
# stream: group orchestrator records by (session_id, skill bucket) (col1 =
# session_id, col2 = "orchestrator:<bucket>" per ORCH_BUCKET_JQ, #1637; dur =
# null since post-#667 orchestrator duration_ms is always null), and keep inline
# stages grouped by (issue, stage). Concatenate so the @tsv contract consumed by
# emit_stage_table / emit_top_slow_stages (NF >= 4) is preserved.
#
# The four per-bucket token sums (cols 5-8) are over ALL records in the group
# (priced + unpriced — neither model- nor interval-gated), so an UNPRICED
# (model="") stage still shows REAL per-bucket token counts (#789). They mirror
# the all-records substrate emit_path_size_table uses.
STAGE_TSV="$(printf '%s' "$CAPTURE_JSON" | jqr -r --argjson win "$INWINDOW_JSON" "$ORCH_BUCKET_JQ"'
  [.[] | select(
      (.stage == "orchestrator" and .duration_ms == null)
      or ((.issue|tostring) as $i | $win | index($i))
    )] as $recs
  | (
      ($recs | map(select(.stage == "orchestrator")) | group_by([(.session_id // ""), orch_bucket])
        | map([ (.[0].session_id // ""), ("orchestrator:" + (.[0] | orch_bucket)),
                ([.[] | .tokens.total] | add), null,
                ([.[] | (.tokens.input//0)] | add),
                ([.[] | (.tokens.output//0)] | add),
                ([.[] | (.tokens.cache_creation//0)] | add),
                ([.[] | (.tokens.cache_read//0)] | add) ]))
      +
      ($recs | map(select(.stage != "orchestrator")) | group_by([(.issue|tostring), .stage])
        | map([ (.[0].issue|tostring), .[0].stage,
                ([.[] | .tokens.total] | add),
                ([.[] | .duration_ms] | add),
                ([.[] | (.tokens.input//0)] | add),
                ([.[] | (.tokens.output//0)] | add),
                ([.[] | (.tokens.cache_creation//0)] | add),
                ([.[] | (.tokens.cache_read//0)] | add) ]))
    )
  | .[]
  | @tsv' 2>/dev/null)"

emit_banner() {
  local oldest newest
  oldest="$(printf '%s' "$PR_LIST_JSON" | jqr -r '[.[].mergedAt // empty] | min // "?"')"
  newest="$(printf '%s' "$PR_LIST_JSON" | jqr -r '[.[].mergedAt // empty] | max // "?"')"
  if [ "$RELEASE_PR_COUNT" -gt 0 ]; then
    printf 'COST/LATENCY REPORT — last %s feature PRs (window: %s to %s; %s release PRs excluded)\n\n' \
      "$PR_COUNT" "$oldest" "$newest" "$RELEASE_PR_COUNT"
  else
    printf 'COST/LATENCY REPORT — last %s feature PRs (window: %s to %s)\n\n' \
      "$PR_COUNT" "$oldest" "$newest"
  fi
}

# Per-PATH aggregate table. Medians for loc are over all rows in the PATH;
# token/duration/per-loc medians are over token-bearing rows only ('--' when
# the PATH has no token-bearing rows).
emit_path_table() {
  echo 'PATH | N  | median loc | median tokens | median dur(min) | median tokens/loc | median ms/loc | input | output | cache_creation | cache_read'

  # Per-issue token-bucket SUMS over ALL records (priced + unpriced), joined into
  # the PATH table keyed on issue (#789). Mirrors emit_path_size_table's all-records
  # source so unpriced inline issues still contribute real per-bucket tokens.
  #   issue <TAB> input <TAB> output <TAB> cache_creation <TAB> cache_read
  local issue_buckets
  issue_buckets="$(printf '%s' "$CAPTURE_JSON" | jqr -r '
    group_by(.issue|tostring)
    | map([ (.[0].issue|tostring),
            ([.[] | (.tokens.input//0)] | add),
            ([.[] | (.tokens.output//0)] | add),
            ([.[] | (.tokens.cache_creation//0)] | add),
            ([.[] | (.tokens.cache_read//0)] | add) ])
    | .[] | @tsv' 2>/dev/null)"

  sort -k2,2 "$ROWS_TSV" | awk -F'\t' -v ibk="$issue_buckets" '
    BEGIN {
      ni = split(ibk, ilines, "\n");
      for (i=1; i<=ni; i++) { if (ilines[i]=="") continue; split(ilines[i], f, "\t");
        bin[f[1]]=f[2]; bout[f[1]]=f[3]; bcc[f[1]]=f[4]; bcr[f[1]]=f[5] }
    }
    function median(arr, n,   i, j, tmp) {
      for (i=1; i<n; i++) for (j=i+1; j<=n; j++) if (arr[i] > arr[j]) { tmp=arr[i]; arr[i]=arr[j]; arr[j]=tmp }
      if (n == 0) return "";
      if (n % 2 == 1) return arr[(n+1)/2];
      return (arr[n/2] + arr[n/2+1]) / 2;
    }
    function fmt(v) {
      if (v == "") return "--";
      if (v == int(v)) return sprintf("%d", v);
      return sprintf("%.1f", v);
    }
    function bfmt(v) { if (v == "") return "--"; return sprintf("%d", v) }
    # min_fmt(ms) — render a raw ms duration in MINUTES (ms/60000, 1dp); "" → "--".
    function min_fmt(v) { if (v == "") return "--"; return sprintf("%.1f", v/60000) }
    function flush(   lm) {
      if (cur == "") return;
      lm = median(locs, nrow);
      printf "%-4s | %-2d | %-10s | %-13s | %-15s | %-17s | %-13s | %12s | %12s | %14s | %12s\n", \
        cur, nrow, fmt(lm), \
        (ntok ? fmt(median(toks, ntok)) : "--"), \
        (ntok ? min_fmt(median(durs, ntok)) : "--"), \
        (ntok ? fmt(median(tpls, ntok)) : "--"), \
        (ntok ? fmt(median(mpls, ntok)) : "--"), \
        (nbk ? bfmt(median(bki, nbk)) : "--"), \
        (nbk ? bfmt(median(bko, nbk)) : "--"), \
        (nbk ? bfmt(median(bkc, nbk)) : "--"), \
        (nbk ? bfmt(median(bkr, nbk)) : "--");
      cur=""; nrow=0; ntok=0; nbk=0;
      delete locs; delete toks; delete durs; delete tpls; delete mpls;
      delete bki; delete bko; delete bkc; delete bkr;
    }
    { path=$2; if (path != cur) { flush(); cur=path }
      nrow++; locs[nrow]=$3;
      if ($5 != "null") { ntok++; toks[ntok]=$5; durs[ntok]=$6; d=($3>0?$3:1); tpls[ntok]=$5/d; mpls[ntok]=$6/d }
      iss=$1;
      if (iss in bin) { nbk++; bki[nbk]=bin[iss]; bko[nbk]=bout[iss]; bkc[nbk]=bcc[iss]; bkr[nbk]=bcr[iss] }
    }
    END { flush() }'
}

# Per-stage aggregate table over the canonical stages (STAGE_ORDER; the
# orchestrator row is split into orchestrator:fullsend|campaign|other, #1637).
# Median tokens/dur over the per-(issue,stage) sums (per-(session,bucket) for
# orchestrator); stages with no records render '--'.
emit_stage_table() {
  echo ""
  echo 'STAGE | N | median tokens | median dur(min) | input | output | cache_creation | cache_read'
  printf '%s\n' "$STAGE_TSV" | awk -F'\t' -v stage_order="$STAGE_ORDER" '
    function median(arr, n,   i, j, tmp) {
      for (i=1; i<n; i++) for (j=i+1; j<=n; j++) if (arr[i] > arr[j]) { tmp=arr[i]; arr[i]=arr[j]; arr[j]=tmp }
      if (n == 0) return "";
      if (n % 2 == 1) return arr[(n+1)/2];
      return (arr[n/2] + arr[n/2+1]) / 2;
    }
    function fmt(v) {
      if (v == "") return "--";
      if (v == int(v)) return sprintf("%d", v);
      return sprintf("%.1f", v);
    }
    # min_fmt(ms) — render a raw ms duration in MINUTES (ms/60000, 1dp); "" → "--".
    function min_fmt(v) { if (v == "") return "--"; return sprintf("%.1f", v/60000) }
    NF >= 4 { s=$2; c[s]++; tk[s,c[s]]=$3; dr[s,c[s]]=$4;
              bin[s,c[s]]=$5+0; bout[s,c[s]]=$6+0; bcc[s,c[s]]=$7+0; bcr[s,c[s]]=$8+0 }
    END {
      m = split(stage_order, order, " ");
      for (k=1; k<=m; k++) {
        s = order[k]; cnt = c[s] + 0;
        # orchestrator tokens.total EXCLUDES cache_read while inline-stage totals
        # include it (#668); the two are not directly comparable, so flag it.
        note = (s ~ /^orchestrator:/ && cnt > 0) ? "  (tokens excl. cache_read, #668)" : "";
        if (cnt == 0) { printf "%-21s | %-2d | %-13s | %-15s | %12s | %12s | %14s | %12s%s\n", s, 0, "--", "--", "--", "--", "--", "--", note; continue }
        for (i=1; i<=cnt; i++) { tarr[i]=tk[s,i]; darr[i]=dr[s,i]; iarr[i]=bin[s,i]; oarr[i]=bout[s,i]; carr[i]=bcc[s,i]; rarr[i]=bcr[s,i] }
        printf "%-21s | %-2d | %-13s | %-15s | %12d | %12d | %14d | %12d%s\n", \
          s, cnt, fmt(median(tarr, cnt)), min_fmt(median(darr, cnt)), \
          median(iarr, cnt), median(oarr, cnt), median(carr, cnt), median(rarr, cnt), note;
        delete tarr; delete darr; delete iarr; delete oarr; delete carr; delete rarr;
      }
    }'
}

# TOP-N token consumers (per-issue), descending by tokens_total; null-token rows skipped.
emit_top_consumers() {
  echo ""
  echo "TOP-$TOPN TOKEN CONSUMERS:"
  awk -F'\t' '$5 != "null" { d=($3>0?$3:1); printf "%s\t%s\t%s\t%s\t%.1f\n", $5, $1, $2, $3, $5/d }' "$ROWS_TSV" \
    | sort -t "$(printf '\t')" -k1,1 -gr \
    | head -"$TOPN" \
    | awk -F'\t' '{ printf "issue #%s (PATH %s): %s tokens, %s LOC → %s/LOC\n", $2, $3, $1, $4, $5 }'
}

# TOP-N slowest stages, descending by summed duration_ms per (issue,stage).
# Entries with a null/empty duration are excluded from this duration ranking —
# notably orchestrator rows, whose duration_ms is always null post-#667 and
# whose STAGE_TSV col1 is a session_id (not an issue number), so the `issue #`
# prefix would be misleading. They remain visible in the per-stage table.
emit_top_slow_stages() {
  echo ""
  echo "TOP-$TOPN SLOWEST STAGES:"
  printf '%s\n' "$STAGE_TSV" | awk -F'\t' 'NF >= 4 && $4 != "" { printf "%s\t%s\t%s\n", $4, $1, $2 }' \
    | sort -t "$(printf '\t')" -k1,1 -gr \
    | head -"$TOPN" \
    | awk -F'\t' '{ printf "issue #%s / %s: %.1f min\n", $2, $3, $1/60000 }'
}

# Over-served outliers: every row with over_served == 1.
emit_over_served() {
  echo ""
  echo "OVER-SERVED OUTLIERS:"
  while IFS=$'\t' read -r issue path loc ceremony tt dur ov prn; do
    [ -z "$issue" ] && continue
    if [ "$ov" = "1" ]; then
      printf "issue #%s (PATH %s): %s LOC, full ceremony → should've been TDD/hotfix\n" "$issue" "$path" "$loc"
    fi
  done < "$ROWS_TSV"
}

# ============================================================================
# --tokenomics tables (issue #721). Each renders ONLY under --tokenomics; the
# default report above is byte-unchanged when the flag is absent. The $ columns
# price PRICED records (model!="") at the Opus-default-fallback per-bucket rate;
# unpriced (model=="") records contribute no cost. Float math via awk.
# ============================================================================
TOKENOMICS_TSV=""

# emit_bucket_table — per token bucket (input/output/cache_creation/cache_read):
# total tokens (over priced records), priced $, %-of-cost, and %-of-tokens. The
# headline finding: token-share != cost-share (output = low token-share / high
# cost-share at 25/1M; cache_read = high token-share / low cost-share at 0.50/1M,
# Opus 4.8 example rates).
emit_bucket_table() {
  # Per-N / per-LOC divisors (issue #833): N = reconciled-substrate record count
  # (CAPTURE_JSON length); LOC = total merged-PR LOC across the window (sum of
  # ROWS_TSV col3). Both substrates are populated before the --tokenomics block.
  local bt_n bt_loc
  bt_n="$(printf '%s' "$CAPTURE_JSON" | jqr -r 'length' 2>/dev/null)"; [ -z "$bt_n" ] && bt_n=0
  bt_loc="$(awk -F'\t' '{s+=$3} END{print s+0}' "$ROWS_TSV")"
  echo ""
  echo 'BUCKET     | tokens       | $        | cost%  | token% |      tok/N |    $/N |    tok/LOC |  $/LOC'
  printf '%s\n' "$TOKENOMICS_TSV" | awk -F'\t' -v nrec="$bt_n" -v loc="$bt_loc" '
    NF >= 10 {
      tin+=$3; tout+=$4; tcc+=$5; tcr+=$6;
      cin+=$7; cout+=$8; ccc+=$9; ccr+=$10;
    }
    END {
      ttok = tin+tout+tcc+tcr;
      tcost = cin+cout+ccc+ccr;
      n = split("input output cache_creation cache_read", names, " ");
      tok[1]=tin; tok[2]=tout; tok[3]=tcc; tok[4]=tcr;
      cost[1]=cin; cost[2]=cout; cost[3]=ccc; cost[4]=ccr;
      for (i=1; i<=4; i++) {
        cp = (tcost>0 ? cost[i]/tcost*100 : 0);
        tp = (ttok>0  ? tok[i]/ttok*100  : 0);
        if (nrec > 0) { tpn = sprintf("%d", tok[i]/nrec);  upn = sprintf("%.2f", cost[i]/nrec); }
        else          { tpn = "--";                        upn = "--"; }
        if (loc > 0)  { tpl = sprintf("%.1f", tok[i]/loc); upl = sprintf("%.2f", cost[i]/loc); }
        else          { tpl = "--";                        upl = "--"; }
        printf "%-10s | %12d | %8.2f | %5.1f%% | %5.1f%% | %10s | %6s | %10s | %6s\n", \
          names[i], tok[i], cost[i], cp, tp, tpn, upn, tpl, upl;
      }
    }'
}

# emit_stage_cost_table — per stage (STAGE_ORDER, orchestrator split by skill
# bucket, #1637): priced $ + cost
# share. The TOKEN column is a SIZE view that NETS OUT cache_read
# (tokens = input+output+cache_creation), so a cache-heavy stage like execute
# does not read as ~90% cache; the $ column uses ALL FOUR buckets (cache_read
# cost INCLUDED). Stages with no priced records render 0 / 0.00.
emit_stage_cost_table() {
  echo ""
  echo 'STAGE COST            | size tokens  | $        | cost%'
  printf '%s\n' "$TOKENOMICS_TSV" | awk -F'\t' -v stage_order="$STAGE_ORDER" '
    NF >= 10 {
      s=$1;
      sz[s] += $3+$4+$5;                 # size view: input+output+cache_creation
      cost[s] += $7+$8+$9+$10;           # $ over all four buckets
      tcost += $7+$8+$9+$10;
    }
    END {
      m = split(stage_order, order, " ");
      for (k=1; k<=m; k++) {
        s = order[k];
        cp = (tcost>0 ? cost[s]/tcost*100 : 0);
        printf "%-21s | %12d | %8.2f | %5.1f%%\n", s, (sz[s]+0), (cost[s]+0), cp;
      }
    }'
}

# emit_by_session_table — per-session cost breakdown (#1637). One row per
# session_id over the reconciled CAPTURE_JSON (ALL records, priced + unpriced):
#   session (first 8 chars; "-" when absent) | N | orch bucket (dominant
#   orchestrator skill bucket by orchestrator size; "-" when the session has no
#   orchestrator rows) | orch size | sub size | cache_read | $ | cost%
# size = input+output+cache_creation (net of cache_read). $ is the priced
# all-four-bucket cost joined from TOKENOMICS_TSV col 11 (session_id); unpriced
# records add size but no $. Ranked by $ desc, then total size desc — NEVER by
# tokens.total, whose meaning differs between orchestrator (excl. cache_read)
# and subagent (all four buckets) rows. Prints the top --top-n sessions plus a
# "(+K more sessions)" tail. Surfaces non-pipeline chat sessions (bucket
# "other") that the per-stage orchestrator row otherwise blends in.
emit_by_session_table() {
  echo ""
  echo 'BY SESSION (ranked by $; size = input+output+cache_creation)'
  echo 'session  | N    | orch bucket | orch size    | sub size     | cache_read   | $        | cost%'
  local sess_tsv
  sess_tsv="$(printf '%s' "$CAPTURE_JSON" | jqr -r "$ORCH_BUCKET_JQ"'
    def size: (.tokens.input // 0) + (.tokens.output // 0) + (.tokens.cache_creation // 0);
    group_by(.session_id // "") | .[]
    | map(select(.stage == "orchestrator")) as $o
    | [ (.[0].session_id // ""), length,
        (if ($o | length) == 0 then "-"
         else ($o | group_by(orch_bucket)
                  | map({b: (.[0] | orch_bucket), s: (map(size) | add)})
                  | max_by(.s) | .b) end),
        ($o | map(size) | add // 0),
        (map(select(.stage != "orchestrator")) | map(size) | add // 0),
        (map(.tokens.cache_read // 0) | add // 0) ]
    | @tsv' 2>/dev/null)"
  awk -F'\t' -v topn="$TOPN" '
    FNR == NR { if (NF >= 11) { c[$11] += $7+$8+$9+$10; tc += $7+$8+$9+$10 } next }
    $0 != "" {
      sid = $1; usd = c[sid] + 0;
      printf "%.10f\t%d\t%s\t%d\t%s\t%d\t%d\t%d\n", usd, $4+$5, sid, $2, $3, $4, $5, $6
    }' <(printf '%s\n' "$TOKENOMICS_TSV") <(printf '%s\n' "$sess_tsv") \
    | sort -t "$(printf '\t')" -k1,1gr -k2,2gr -k3,3 \
    | awk -F'\t' -v topn="$TOPN" -v tc="$(printf '%s\n' "$TOKENOMICS_TSV" | awk -F'\t' 'NF >= 11 { t += $7+$8+$9+$10 } END { printf "%.10f", t+0 }')" '
      {
        n++;
        if (n > topn) next;
        sid = ($3 == "" ? "-" : substr($3, 1, 8));
        cp = (tc > 0 ? $1/tc*100 : 0);
        printf "%-8s | %-4d | %-11s | %12d | %12d | %12d | %8.2f | %5.1f%%\n", sid, $4, $5, $6, $7, $8, $1, cp
      }
      END { if (n > topn) printf "(+%d more sessions)\n", n - topn }'
}

# structure_buckets_tsv — emit one TSV line per capture record (ALL records,
# priced + unpriced) keyed on STRUCTURE:
#   structure <TAB> input <TAB> output <TAB> cache_creation <TAB> cache_read
# structure is "spawn" (agent_kind=="headless") or "in-session" (else). NOT gated
# on model — this is the all-records substrate so an UNPRICED (model="") in-session
# row still shows REAL per-bucket token counts (#789), mirroring emit_path_size_table.
structure_buckets_tsv() {
  printf '%s' "$CAPTURE_JSON" | jqr -r '
    .[]
    | [ (if (.agent_kind // "") == "headless" then "spawn" else "in-session" end),
        (.tokens.input//0), (.tokens.output//0),
        (.tokens.cache_creation//0), (.tokens.cache_read//0) ] | @tsv' 2>/dev/null
}

# emit_structure_table — structure dimension over BOTH substrates (#789):
#   spawn      = agent_kind == "headless"
#   in-session = agent_kind != "headless"  (inline + main/orchestrator)
# N + token-bucket columns source from structure_buckets_tsv (ALL records) so the
# in-session row shows REAL tokens even when unpriced; $ + cost% source from
# TOKENOMICS_TSV (PRICED records only — a rate is required for $). When a
# structure's priced cost is zero because ALL its records are unpriced, the $
# column renders '--' with an '(unpriced)' mark so a zero-cost row is never read
# as a zero-token row.
emit_structure_table() {
  echo ""
  echo 'STRUCTURE  | N  | input        | output       | cache_creation | cache_read   | $        | cost%'

  # Priced $ per structure (from TOKENOMICS_TSV: $2=agent_kind, $7..$10=cost).
  local priced_tsv
  priced_tsv="$(printf '%s\n' "$TOKENOMICS_TSV" | awk -F'\t' '
    NF >= 10 { st = ($2 == "headless") ? "spawn" : "in-session"; c[st] += $7+$8+$9+$10 }
    END { printf "spawn\t%.10f\nin-session\t%.10f\n", (c["spawn"]+0), (c["in-session"]+0) }')"

  printf '%s\n' "$(structure_buckets_tsv)" | awk -F'\t' -v priced="$priced_tsv" '
    BEGIN {
      np = split(priced, plines, "\n");
      for (i=1; i<=np; i++) { if (plines[i]=="") continue; split(plines[i], kv, "\t"); cost[kv[1]] = kv[2] }
    }
    $1 != "" {
      st=$1; n[st]++;
      tin[st]+=$2; tout[st]+=$3; tcc[st]+=$4; tcr[st]+=$5;
    }
    END {
      ntot = (n["spawn"]+0) + (n["in-session"]+0);
      tcost = (cost["spawn"]+0) + (cost["in-session"]+0);
      m = split("spawn in-session", order, " ");
      for (k=1; k<=m; k++) {
        st = order[k];
        c = cost[st] + 0;
        # $ renders "--" with an (unpriced) mark when this structure has records
        # but zero priced cost (all its records are unpriced — model="").
        if ((n[st]+0) > 0 && c == 0) {
          usd = "--"; cp = "  (unpriced)";
        } else {
          usd = sprintf("%8.2f", c);
          cp = sprintf(" | %5.1f%%", (tcost>0 ? c/tcost*100 : 0));
        }
        printf "%-10s | %-2d | %12d | %12d | %14d | %12d | %8s%s\n", \
          st, (n[st]+0), (tin[st]+0), (tout[st]+0), (tcc[st]+0), (tcr[st]+0), usd, cp;
      }
    }'
}

# emit_stage_structure_crosstab — stage × structure $ matrix: rows = the
# canonical stages (STAGE_ORDER, orchestrator split by skill bucket, #1637), cols = {spawn, in-session}, cells = priced $ (all four
# buckets). Stages with no priced records render 0.00 / 0.00.
emit_stage_structure_crosstab() {
  echo ""
  echo 'STAGE x STRUCTURE     | spawn $  | in-session $'
  printf '%s\n' "$TOKENOMICS_TSV" | awk -F'\t' -v stage_order="$STAGE_ORDER" '
    NF >= 10 {
      c = $7+$8+$9+$10;
      if ($2 == "headless") sp[$1] += c; else ins[$1] += c;
    }
    END {
      m = split(stage_order, order, " ");
      for (k=1; k<=m; k++) {
        s = order[k];
        printf "%-21s | %8.2f | %12.2f\n", s, (sp[s]+0), (ins[s]+0);
      }
    }'
}

# priced_role_tsv — emit one TSV line per PRICED capture record (model!="") as:
#   role <TAB> cost_usd
# role is (.role // "single") — absent/null role buckets as "single" for legacy
# fixture compat. cost_usd is the all-four-bucket USD at the resolved per-(model,
# bucket) rate. Unpriced (model=="") records are SKIPPED.
# Dedicated helper so we never widen TOKENOMICS_TSV (avoids reindexing
# the existing $7..$10 cost columns — plan evaluation recommendation).
priced_role_tsv() {
  local line model norm
  local r_in r_out r_cc r_cr
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    model="$(printf '%s' "$line" | jqr -r '.model // ""' 2>/dev/null)"
    if [ -z "$model" ] || [ "$model" = "null" ]; then
      continue
    fi
    norm="$(price_model_normalize "$model")"
    price_check_row "$norm" "$model"
    r_in="$(price_rate "$norm" INPUT)"
    r_out="$(price_rate "$norm" OUTPUT)"
    r_cc="$(price_rate "$norm" CACHE_CREATION)"
    r_cr="$(price_rate "$norm" CACHE_READ)"
    printf '%s' "$line" | jqr -r '
        [ ((.role // "single") | tostring),
          (.tokens.input//0), (.tokens.output//0),
          (.tokens.cache_creation//0), (.tokens.cache_read//0) ] | @tsv' 2>/dev/null \
      | awk -F'\t' -v ri="$r_in" -v ro="$r_out" -v rcc="$r_cc" -v rcr="$r_cr" 'BEGIN{OFS="\t"} {
          c=($2/1e6)*ri + ($3/1e6)*ro + ($4/1e6)*rcc + ($5/1e6)*rcr;
          print $1, c
        }'
  done < <(printf '%s' "$CAPTURE_JSON" | jqr -c '.[]' 2>/dev/null)
}

# emit_role_split_table — split-role red/green/single cost split (#1098).
# Reads the `role` field (red|green|single; absent → single) from PRICED records.
# Emits one row per role with N, dominant model (most frequent), priced $, cost%.
# Called only under --tokenomics; the default (non-tokenomics) report is unchanged.
emit_role_split_table() {
  echo ""
  echo 'ROLE SPLIT (red=Opus test-author, green=implementer, single=non-split)'
  local role_tsv
  role_tsv="$(priced_role_tsv)"
  printf '%s\n' "$role_tsv" | awk -F'\t' '
    NF >= 2 && $1 != "" {
      role=$1; c=$2+0;
      n[role]++; cost[role]+=c;
    }
    END {
      tcost=0; for (r in cost) tcost+=cost[r];
      # order includes review (#1299): the orchestrator closing code review is
      # role=review at stage pr-eval. emit_role_split_table sums tcost over
      # ALL roles but prints only the roles in order, so an unlisted role is
      # counted in the denominator and never rendered -- the printed
      # percentages would silently stop summing to 100.
      m = split("red green single review", order, " ");
      for (k=1; k<=m; k++) {
        r = order[k];
        if ((n[r]+0) == 0) continue;
        c = cost[r]+0;
        cp = (tcost>0 ? c/tcost*100 : 0);
        printf "%-6s | %2d | %8.2f | %5.1f%%\n", r, (n[r]+0), c, cp;
      }
    }'
}

# emit_path_size_table — per-issue "size" view that NETS OUT cache_read for ALL
# rows (input+output+cache_creation), not just the orchestrator row (#668). The
# default emit_path_table above keeps cache_read INCLUDED and is byte-unchanged
# when --tokenomics is absent; this view is the cache-net companion. Size sums
# ALL capture records for the issue (priced + unpriced) — it is a token count,
# not a $ figure. Issues with no records render '--'.
emit_path_size_table() {
  echo ""
  echo 'PER-ISSUE SIZE | PATH | input | output | cache_read | net total'
  while IFS=$'\t' read -r issue path loc ceremony tt dur ov prn; do
    [ -z "$issue" ] && continue
    local cells tin tout tcr net
    # Four per-issue token sums over ALL records (priced + unpriced): it is a
    # token count, not a $ figure. net total nets OUT cache_read (input+output+
    # cache_creation), unchanged from the prior single-column value.
    cells="$(printf '%s' "$CAPTURE_JSON" | jqr -r --arg n "$issue" '
      [.[] | select((.issue|tostring) == $n)] as $recs
      | if ($recs | length) == 0 then "--\t--\t--\t--"
        else
          ([$recs[] | (.tokens.input//0)] | add) as $tin
          | ([$recs[] | (.tokens.output//0)] | add) as $tout
          | ([$recs[] | (.tokens.cache_read//0)] | add) as $tcr
          | ([$recs[] | (.tokens.input//0)+(.tokens.output//0)+(.tokens.cache_creation//0)] | add) as $net
          | "\($tin)\t\($tout)\t\($tcr)\t\($net)"
        end' 2>/dev/null)"
    IFS=$'\t' read -r tin tout tcr net <<<"$cells"
    [ -z "$tin" ] && { tin="--"; tout="--"; tcr="--"; net="--"; }
    printf 'issue #%-20s | %-4s | %12s | %12s | %12s | %12s\n' "$issue" "$path" "$tin" "$tout" "$tcr" "$net"
  done < "$ROWS_TSV"
}

# emit_breakeven_table — B→D breakeven projection. For each PATH B issue
# in-window, model the savings if it had been routed PATH D instead. PATH D
# drops the plan + plan-eval ceremony stages and collapses execute to a single
# inline implementer (no separate plan/plan-eval token+latency).
#
# MODELLING ASSUMPTION (auditable): the "saved" amount is the issue's
# (plan + plan-eval) priced stage cost. Execute cost is assumed UNCHANGED under
# PATH D (a single inline implementer still does the execute work), so
# projected-D $ = current $ - (plan + plan-eval $). This intentionally ignores
# any second-order execute delta (PATH D may run a leaner execute); it is a
# first-order ceremony-elimination model, not a full re-simulation.
#
# Per-issue rows (issue, current $, projected-D $, savings) + an aggregate total.
emit_breakeven_table() {
  echo ""
  echo 'B→D BREAKEVEN | current $ | projected-D $ | savings $'
  # PATH B issues in-window (col2 == B) → one line per issue from ROWS_TSV.
  local pathb
  pathb="$(awk -F'\t' '$2 == "B" { print $1 }' "$ROWS_TSV")"
  # Per-(issue,stage) priced cost for the whole capture stream.
  local cost_tsv
  cost_tsv="$(priced_issue_stage_cost_tsv)"
  printf '%s\n' "$cost_tsv" | awk -F'\t' -v pathb="$pathb" '
    BEGIN {
      n = split(pathb, arr, "\n");
      for (i=1; i<=n; i++) if (arr[i] != "") isb[arr[i]] = 1;
    }
    {
      iss=$1; stage=$2; c=$3;
      if (!(iss in isb)) next;
      cur[iss] += c;
      if (stage == "plan" || stage == "plan-eval") saved[iss] += c;
    }
    END {
      tot_saved = 0;
      # Emit in a stable issue order.
      m = 0;
      for (k in cur) order[++m] = k;
      for (i=1; i<m; i++) for (j=i+1; j<=m; j++) if (order[i]+0 > order[j]+0) { t=order[i]; order[i]=order[j]; order[j]=t }
      for (i=1; i<=m; i++) {
        k = order[i];
        proj = cur[k] - saved[k];
        printf "issue #%-7s | %9.2f | %13.2f | %9.2f\n", k, cur[k], proj, saved[k];
        tot_saved += saved[k];
      }
      printf "%-14s | %9s | %13s | %9.2f\n", "TOTAL", "", "", tot_saved;
    }'
}

# emit_coverage_health — a single coverage-health block:
#   - execute-stage record N (over the deduped capture stream);
#   - % feature PRs joined = joined ÷ eligible, where eligible == PR_COUNT and
#     joined == PR_COUNT - SKIPPED_NO_LINK (PRs with a Closes/Fixes/Resolves link);
#   - model-attribution coverage % = priced records ÷ total records (a priced
#     record has a non-empty model; exposes #699 empty-model INLINE records);
#   - lower-bound (unreconciled) count = usage_complete:false records ÷ total —
#     inline sidecar/forward records whose subagent transcript was missing at
#     backfill time, so their totals are a LOWER BOUND, not the real cost (#773).
emit_coverage_health() {
  echo ""
  echo "COVERAGE HEALTH:"
  # Coverage-health reads the FULL deduped stream (CAPTURE_ALL), NOT the
  # reconciled substrate (issue #816): it is the disclosure of what was
  # excluded, so it must keep counting the usage_complete=false lower-bounds it
  # reports. Cost/token MAGNITUDE tables read the reconciled $CAPTURE_JSON.
  local exec_n total_n priced_n
  exec_n="$(printf '%s' "$CAPTURE_ALL" | jqr -r '[.[] | select(.stage == "execute")] | length' 2>/dev/null)"
  total_n="$(printf '%s' "$CAPTURE_ALL" | jqr -r 'length' 2>/dev/null)"
  priced_n="$(printf '%s' "$CAPTURE_ALL" | jqr -r '[.[] | select((.model // "") != "")] | length' 2>/dev/null)"
  [ -z "$exec_n" ] && exec_n=0
  [ -z "$total_n" ] && total_n=0
  [ -z "$priced_n" ] && priced_n=0

  local eligible joined
  eligible="$PR_COUNT"
  joined=$((PR_COUNT - SKIPPED_NO_LINK))

  printf 'execute-stage records: %s\n' "$exec_n"
  awk -v j="$joined" -v e="$eligible" 'BEGIN {
    pct = (e > 0 ? j/e*100 : 0);
    printf "feature PRs joined: %d/%d (%.1f%%)\n", j, e, pct;
  }'
  awk -v p="$priced_n" -v t="$total_n" 'BEGIN {
    pct = (t > 0 ? p/t*100 : 0);
    printf "model-attribution coverage: %d/%d (%.1f%%)\n", p, t, pct;
  }'

  # Lower-bound (unreconciled) record count over the DEDUPED capture stream
  # (#773). usage_complete=false records are inline sidecar / forward lower
  # bounds whose subagent transcript was missing/pruned at backfill time; their
  # token totals read as a LOWER BOUND, not the real cost. Re-running the
  # capture backfill once the transcript exists reconciles them upward.
  local lb_n
  lb_n="$(printf '%s' "$CAPTURE_ALL" | jqr -r '[.[] | select(.usage_complete == false)] | length' 2>/dev/null)"
  [ -z "$lb_n" ] && lb_n=0
  awk -v lb="$lb_n" -v t="$total_n" 'BEGIN {
    pct = (t > 0 ? lb/t*100 : 0);
    printf "lower-bound (unreconciled) records: %d/%d (%.1f%%) — these read as a LOWER BOUND; run the backfill to reconcile\n", lb, t, pct;
  }'

  # Disclose how many lower-bounds the reconciled substrate EXCLUDED from the
  # cost/token magnitude tables, so the scoping is explicit (issue #816; CLAUDE.md
  # Observability → no silent drops).
  printf 'excluded from cost tables (usage_complete=false lower-bounds): %s — cost/token magnitude tables aggregate the reconciled substrate only (issue #816)\n' "$EXCLUDED_LOWER_BOUND"

  # #1470: priced rows whose output tokens are message-start counts only.
  local _oc_c _oc_i
  read -r _oc_c _oc_i < <(output_complete_counts)
  output_note_line "${_oc_i:-0}"
}

# emit_trend — per-day + per-PR $ trend with outlier flagging.
#
# Per-day: bucket PRICED records by date(ts_start) (YYYY-MM-DD prefix; records
# with empty ts_start are skipped upstream in priced_day_cost_tsv). Per day:
# total $, output $, output%-of-cost.
#
# OUTLIER THRESHOLD (documented): a day is flagged when its $ is >= 40% of the
# window total $. (Chosen over a mean-multiple rule because a single dominant
# day in a small window is exactly the signal we want to surface, and the
# 40%-of-window share is stable regardless of how many normal days surround it.)
#
# Per-PR: cost per merged feature PR via the existing PR→issue join (ROWS_TSV
# col1=issue, col8=pr_num), summing the per-(issue,stage) priced cost per issue.
emit_trend() {
  echo ""
  echo 'TREND (per-day) | input | output | cache_read | $ total  | $ output | output%-of-cost'
  printf '%s\n' "$(priced_day_cost_tsv)" | awk -F'\t' '
    { day=$1; if (day=="") next; tot[day]+=$2; out[day]+=$3; tin[day]+=$4; tout[day]+=$5; tcr[day]+=$6; grand+=$2 }
    END {
      n=0; for (d in tot) order[++n]=d;
      for (i=1;i<n;i++) for (j=i+1;j<=n;j++) if (order[i] > order[j]) { t=order[i]; order[i]=order[j]; order[j]=t }
      thresh = grand * 0.40;
      for (i=1;i<=n;i++) {
        d=order[i];
        op = (tot[d]>0 ? out[d]/tot[d]*100 : 0);
        flag = (tot[d] >= thresh && grand > 0) ? "  *OUTLIER" : "";
        printf "%-15s | %12d | %12d | %12d | %8.2f | %8.2f | %14.1f%%%s\n", d, tin[d], tout[d], tcr[d], tot[d], out[d], op, flag;
      }
    }'

  echo ""
  echo 'TREND (per-PR) | input | output | cache_read | $ total'
  # issue→pr map from ROWS_TSV (col1=issue, col8=pr_num).
  local issue_pr
  issue_pr="$(awk -F'\t' '{ print $1"\t"$8 }' "$ROWS_TSV")"
  local cost_tsv
  cost_tsv="$(priced_issue_stage_cost_tsv)"
  # Consumer fields: issue=$1 stage=$2 cost=$3 input=$4 output=$5 cache_read=$6.
  printf '%s\n' "$cost_tsv" | awk -F'\t' -v map="$issue_pr" '
    BEGIN {
      n=split(map, lines, "\n");
      for (i=1;i<=n;i++) { if (lines[i]=="") continue; split(lines[i], kv, "\t"); pr[kv[1]]=kv[2]; }
    }
    { iss=$1; if (!(iss in pr)) next; cost[pr[iss]] += $3; tin[pr[iss]] += $4; tout[pr[iss]] += $5; tcr[pr[iss]] += $6 }
    END {
      m=0; for (p in cost) order[++m]=p;
      for (i=1;i<m;i++) for (j=i+1;j<=m;j++) if (order[i]+0 > order[j]+0) { t=order[i]; order[i]=order[j]; order[j]=t }
      for (i=1;i<=m;i++) { p=order[i]; printf "PR #%-11s | %12d | %12d | %12d | %8.2f\n", p, tin[p], tout[p], tcr[p], cost[p]; }
    }'
}

# emit_latency_aggregate — task-latency view split by STRUCTURE (#789).
#
# Headless duration_ms is whole-session WALL-CLOCK (the ~5.4M ms cluster), NOT
# per-task latency: a headless worker's record spans its entire `claude -p`
# session, not the single task. Under --tokenomics we render TWO labelled rows
# (option (a) — label, don't re-derive):
#   - spawn  = the headless duration_ms (session-lifetime), labelled
#              "(session-lifetime, not task-latency)" — sourced from
#              priced_duration_tsv (headless always carries a model);
#   - inline = the median over agent_kind != "headless" records (true task
#              latency), sourced from inline_duration_tsv = CAPTURE_JSON ALL
#              records (NOT priced_duration_tsv), so a LIVE unpriced inline
#              (model="") is NOT gated out and the inline row is non-zero on
#              real data (#789).
# Both render in MINUTES (#789 Task 1). The annotation makes the apples-to-oranges
# basis explicit so the two rows are not naively compared. The per-worker HEADLESS
# DURATIONS list is preserved. The default-path duration rendering
# (emit_path_table/emit_stage_table) is untouched — this is an additive view.
emit_latency_aggregate() {
  local dur_tsv inline_tsv
  dur_tsv="$(priced_duration_tsv)"
  inline_tsv="$(inline_duration_tsv)"

  echo ""
  echo 'HEADLESS DURATIONS (session-lifetime, not task-latency):'
  printf '%s\n' "$dur_tsv" | awk -F'\t' '
    $1 == "headless" { printf "%-10s | %12d ms (= %.1f min)  (session-lifetime, not task-latency)\n", $2, $3, $3/60000 }'

  echo ""
  echo 'TASK LATENCY (spawn=session-lifetime, inline=task-latency) | structure | median dur(min)'
  # spawn row: median headless duration (session-lifetime), priced-sourced.
  printf '%s\n' "$dur_tsv" | awk -F'\t' '
    function median(arr, n,   i, j, tmp) {
      for (i=1; i<n; i++) for (j=i+1; j<=n; j++) if (arr[i] > arr[j]) { tmp=arr[i]; arr[i]=arr[j]; arr[j]=tmp }
      if (n == 0) return "";
      if (n % 2 == 1) return arr[(n+1)/2];
      return (arr[n/2] + arr[n/2+1]) / 2;
    }
    function min_fmt(v) { if (v=="") return "--"; return sprintf("%.1f", v/60000) }
    $1 == "headless" { d[++n]=$3 }
    END { printf "%-10s | %-44s | %s\n", "spawn", "(session-lifetime, not task-latency)", min_fmt(median(d, n)) }'
  # inline row: median over ALL inline records (unpriced not gated out).
  printf '%s\n' "$inline_tsv" | awk -F'\t' '
    function median(arr, n,   i, j, tmp) {
      for (i=1; i<n; i++) for (j=i+1; j<=n; j++) if (arr[i] > arr[j]) { tmp=arr[i]; arr[i]=arr[j]; arr[j]=tmp }
      if (n == 0) return "";
      if (n % 2 == 1) return arr[(n+1)/2];
      return (arr[n/2] + arr[n/2+1]) / 2;
    }
    function min_fmt(v) { if (v=="") return "--"; return sprintf("%.1f", v/60000) }
    $1 != "headless" && $1 != "" { d[++n]=$3 }
    END { printf "%-10s | %-44s | %s\n", "inline", "(task-latency, all records incl. unpriced)", min_fmt(median(d, n)) }'
}

# emit_concurrency_assessment — data-derived execute-concurrency analysis (per
# docs/cost-architecture.md §8, the open empirical question this report owns).
#
# Observed: count overlapping [ts_start, ts_end] intervals among EXECUTE-stage
# headless worker records via a sweep-line (events sorted by epoch; +1 at start,
# -1 at end; running max). Reports the MAX observed concurrent execute count.
#
# Ceiling (TEXT): safe concurrency = min(rate-limit ceiling, cwd-isolation-safe
# count) — the tighter binds (cost-architecture.md §8 / §6). Surfaced as analysis
# text alongside the observed NUMBER so the operator can compare observed-vs-safe.
emit_concurrency_assessment() {
  echo ""
  echo "CONCURRENCY ASSESSMENT (headless interval peak + inline lower-bound):"
  local intervals max_conc
  intervals="$(execute_headless_intervals_tsv)"
  max_conc="$(printf '%s\n' "$intervals" | awk -F'\t' '
    $1 != "" {
      ev[++n] = $1 "\t" "1";     # start event
      ev[++n] = $2 "\t" "-1";    # end event (quote the literal so awk does
                                 # not parse "\t" - 1 as arithmetic, which
                                 # dropped the tab+delta and broke the sweep)
    }
    END {
      # Sort events by epoch; on ties, process ENDS (-1) before STARTS (+1) so
      # touching-but-not-overlapping intervals are not counted as concurrent.
      for (i=1;i<n;i++) for (j=i+1;j<=n;j++) {
        split(ev[i], a, "\t"); split(ev[j], b, "\t");
        if (a[1] > b[1] || (a[1]==b[1] && a[2] > b[2])) { t=ev[i]; ev[i]=ev[j]; ev[j]=t }
      }
      cur=0; max=0;
      for (i=1;i<=n;i++) { split(ev[i], e, "\t"); cur += e[2]; if (cur > max) max=cur }
      print max+0;
    }')"
  [ -z "$max_conc" ] && max_conc=0
  printf 'max observed concurrent execute workers: %s\n' "$max_conc"

  # Inline records are point-in-time (ts_start==ts_end) under the current capture
  # shape (#773's territory), so they can never overlap in the interval sweep —
  # feeding them in would silently contribute zero. Instead we COUNT them and
  # ANNOTATE the headless peak as a LOWER BOUND that excludes inline overlap.
  # Read the FULL deduped stream (CAPTURE_ALL), NOT the reconciled substrate
  # (issue #816 evaluator item 1): this is a PRESENCE disclosure ("N inline
  # records present"), not a cost magnitude, so explicit usage_complete=false
  # inline rows must still be counted rather than silently dropped.
  local inline_n
  inline_n="$(printf '%s' "$CAPTURE_ALL" | jqr -r '[.[] | select((.agent_kind // "") != "headless")] | length' 2>/dev/null)"
  [ -z "$inline_n" ] && inline_n=0
  printf 'inline agents are point-in-time (ts_start==ts_end) under the current capture shape → not interval-measurable; peak above is a LOWER BOUND that excludes inline overlap (%s inline records present).\n' "$inline_n"

  echo 'ceiling = min(rate-limit ceiling, cwd-isolation-safe count) — the tighter binds'
  echo '  (per docs/cost-architecture.md §8: rate-limit = burst TPM + 5-hour rolling cap;'
  echo '   cwd-isolation = concurrent inline agents racing on shared git/fs state, #31940).'
  printf 'observed %s vs ceiling: see §8 for the empirical bind (TPM / rolling cap / cwd-isolation).\n' "$max_conc"
}

emit_banner
emit_path_table
emit_stage_table
# --by-session (#1637): without --tokenomics the BY SESSION block follows the
# per-stage table (TOKENOMICS_TSV is built here just for the $ join); with
# --tokenomics it follows STAGE COST below.
if [ "$BY_SESSION" -eq 1 ] && [ "$TOKENOMICS" -ne 1 ]; then
  [ -z "$TOKENOMICS_TSV" ] && TOKENOMICS_TSV="$(priced_records_tsv)"
  emit_by_session_table
fi
emit_top_consumers
emit_top_slow_stages
emit_over_served

if [ "$TOKENOMICS" -eq 1 ]; then
  TOKENOMICS_TSV="$(priced_records_tsv)"
  emit_bucket_table
  emit_stage_cost_table
  [ "$BY_SESSION" -eq 1 ] && emit_by_session_table
  emit_structure_table
  emit_role_split_table
  emit_stage_structure_crosstab
  emit_path_size_table
  emit_breakeven_table
  emit_coverage_health
  emit_trend
  emit_latency_aggregate
  emit_concurrency_assessment
fi
