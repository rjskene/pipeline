#!/bin/bash
# Test the auto-merge greenlight gate helper:
#   - 16-row truth matrix over (verdict, ci, mergeable, mergeStateStatus)
#   - 2 opt-out cases (MANUAL_MERGE env + manual-merge label)
#   - 3 argv-ordering cases for the loop-based --manual-merge parser
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HELPER="${ROOT}/scripts/auto-merge-gate.sh"

if [ ! -f "$HELPER" ]; then
  echo "FAIL: ${HELPER} does not exist"
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# --- gh shim ---
mkdir -p "$TMP/bin"
cat > "$TMP/bin/gh" <<'SHIM'
#!/bin/bash
# Args are scanned to pick which fixture env var to emit.
ALL_ARGS="$*"
echo "gh $ALL_ARGS" >> "${CALL_LOG:-/dev/null}"
case "$ALL_ARGS" in
  *"issue view"*"--json labels"*)
    jq -nc '$ARGS.positional' --args -- ${GH_LABELS:-}
    ;;
  *"pr view"*"--json baseRefName"*)
    printf '%s\n' "${GH_BASE_REF:-staging}"
    ;;
  *"pr view"*"--json comments"*"Evaluation"*)
    # GH_COMMENTS_JSON set => apply the gate's real --jq filter to it with jq
    # (exercises heading selection); else return GH_EVAL_BODY verbatim.
    if [ -n "${GH_COMMENTS_JSON:-}" ]; then
      q=""; prev=""
      for a in "$@"; do [ "$prev" = "--jq" ] && q="$a"; prev="$a"; done
      printf '%s' "$GH_COMMENTS_JSON" | jq -r "$q"
    else
      printf '%s' "${GH_EVAL_BODY:-}"
    fi
    ;;
  *"pr view"*"--json statusCheckRollup,mergeable,mergeStateStatus"*)
    printf '%s' "${GH_ROLLUP:-}"
    ;;
  *"pulls/"*"/files"*)
    printf '%s\n' "${GH_FILES:-modified:scripts/auto-merge-gate.sh:}"
    ;;
  *)
    echo "[gh shim] unhandled: $ALL_ARGS" >&2
    exit 1
    ;;
esac
SHIM
chmod +x "$TMP/bin/gh"
export PATH="$TMP/bin:$PATH"
export CALL_LOG="$TMP/calls.log"
export PIPELINE_REPO="test/repo"
export PIPELINE_BASE_BRANCH="staging"

# shellcheck disable=SC1090
source "$HELPER"

FAILED=0
check() {
  local name="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    echo "  PASS: $name -> $actual"
  else
    echo "  FAIL: $name expected=$expected actual=$actual"
    FAILED=$((FAILED+1))
  fi
}

run_gate() {
  # Captures helper output (the gate-reason token).
  auto_merge_should_fire 1 1 2>/dev/null
}

make_rollup() {
  local ci="$1" mergeable="$2" mergestate="$3"
  local checks="[]"
  case "$ci" in
    success) checks='[{"name":"x","conclusion":"SUCCESS"}]' ;;
    failure) checks='[{"name":"x","conclusion":"FAILURE"}]' ;;
  esac
  printf '{"statusCheckRollup":%s,"mergeable":"%s","mergeStateStatus":"%s"}' \
    "$checks" "$mergeable" "$mergestate"
}

make_eval() {
  local verdict="$1"
  printf '## Evaluation\n\n**Verdict:** %s\n' "$verdict"
}

echo "=== 16-row greenlight matrix ==="
for verdict in Approved Flagged; do
  for ci in success failure; do
    for mergeable in MERGEABLE CONFLICTING; do
      for mergestate in CLEAN BLOCKED; do
        unset MANUAL_MERGE
        export GH_LABELS=""
        export GH_EVAL_BODY="$(make_eval "$verdict")"
        export GH_ROLLUP="$(make_rollup "$ci" "$mergeable" "$mergestate")"
        actual="$(run_gate)"

        if [ "$verdict" = "Approved" ] && [ "$ci" = "success" ] \
           && [ "$mergeable" = "MERGEABLE" ] && [ "$mergestate" = "CLEAN" ]; then
          expected="green"
        elif [ "$verdict" != "Approved" ]; then
          expected="block-verdict"
        elif [ "$ci" != "success" ]; then
          expected="block-ci"
        elif [ "$mergeable" != "MERGEABLE" ]; then
          expected="block-mergeable"
        else
          expected="block-mergestate"
        fi
        check "$verdict/$ci/$mergeable/$mergestate" "$expected" "$actual"
      done
    done
  done
done

echo "=== Opt-out: MANUAL_MERGE env ==="
export GH_LABELS=""
export GH_EVAL_BODY="$(make_eval Approved)"
export GH_ROLLUP="$(make_rollup success MERGEABLE CLEAN)"
export MANUAL_MERGE=1
check "MANUAL_MERGE=1 short-circuits" "block-flag" "$(run_gate)"
unset MANUAL_MERGE

echo "=== Opt-out: manual-merge label ==="
export GH_LABELS="manual-merge"
check "manual-merge label short-circuits" "block-label" "$(run_gate)"
export GH_LABELS=""

echo "=== argv ordering: --manual-merge consumed from any position ==="
# parse_manual_merge_argv args... -> sets MANUAL_MERGE=1 and prints remaining
# args (one per line) to stdout.
for argv in "--manual-merge 122 123" "122 123 --manual-merge" "122 --manual-merge 123"; do
  unset MANUAL_MERGE
  REMAINING_FILE="$TMP/remaining.txt"
  # Run in current shell (no subshell) so MANUAL_MERGE assignment persists.
  # shellcheck disable=SC2086
  parse_manual_merge_argv $argv > "$REMAINING_FILE"
  REMAINING=$(cat "$REMAINING_FILE")
  check "parser MANUAL_MERGE for [$argv]" "1" "${MANUAL_MERGE:-0}"
  check "parser remaining for [$argv]" "122
123" "$REMAINING"
done

echo "=== NO_VERDICT mode (hotfix --auto-merge: CI-only, verdict skipped) ==="
# (a) NO_VERDICT=1 + Flagged verdict + green rollup => green (verdict ignored).
unset MANUAL_MERGE
export GH_LABELS=""
export GH_BASE_REF="staging"
export GH_EVAL_BODY="$(make_eval Flagged)"
export GH_ROLLUP="$(make_rollup success MERGEABLE CLEAN)"
export NO_VERDICT=1
check "NO_VERDICT skips Flagged verdict" "green" "$(run_gate)"

# (b) NO_VERDICT=1 + no eval comment at all + green => green.
export GH_EVAL_BODY=""
check "NO_VERDICT skips missing eval comment" "green" "$(run_gate)"

# (c) NO_VERDICT=1 + CI failure => block-ci (CI still enforced).
export GH_EVAL_BODY="$(make_eval Flagged)"
export GH_ROLLUP="$(make_rollup failure MERGEABLE CLEAN)"
check "NO_VERDICT still enforces CI" "block-ci" "$(run_gate)"

# (d) NO_VERDICT=1 + CONFLICTING => block-mergeable.
export GH_ROLLUP="$(make_rollup success CONFLICTING CLEAN)"
check "NO_VERDICT still enforces mergeable" "block-mergeable" "$(run_gate)"

# (e) NO_VERDICT=1 + BLOCKED mergestate => block-mergestate.
export GH_ROLLUP="$(make_rollup success MERGEABLE BLOCKED)"
check "NO_VERDICT still enforces mergeStateStatus" "block-mergestate" "$(run_gate)"

# (f) NO_VERDICT=1 + base mismatch => block-base-mismatch.
export GH_ROLLUP="$(make_rollup success MERGEABLE CLEAN)"
export GH_BASE_REF="main"
check "NO_VERDICT still enforces base" "block-base-mismatch" "$(run_gate)"
export GH_BASE_REF="staging"

# (g) NO_VERDICT=1 + manual-merge label => block-label.
export GH_LABELS="manual-merge"
check "NO_VERDICT still honors manual-merge label" "block-label" "$(run_gate)"
export GH_LABELS=""

# (h) MANUAL_MERGE=1 NO_VERDICT=1 => block-flag (env opt-out precedes).
export MANUAL_MERGE=1
check "NO_VERDICT still honors MANUAL_MERGE env" "block-flag" "$(run_gate)"
unset MANUAL_MERGE
unset NO_VERDICT

# (i) Regression: default mode (NO_VERDICT unset) + Flagged => block-verdict.
export GH_EVAL_BODY="$(make_eval Flagged)"
export GH_ROLLUP="$(make_rollup success MERGEABLE CLEAN)"
check "default mode still blocks on Flagged verdict" "block-verdict" "$(run_gate)"

echo "=== Superseded check run (issue #962: stale FAILURE + fresh SUCCESS same name) ==="
# Simulates: PR title was wrong → lint-pr-title:FAILURE. Title corrected →
# lint-pr-title:SUCCESS re-run. Both runs are attached to the same SHA.
# The gate must dedupe by check name (take latest = SUCCESS) and return green,
# not block-ci.
unset MANUAL_MERGE
unset NO_VERDICT
export GH_LABELS=""
export GH_BASE_REF="staging"
export GH_EVAL_BODY="$(make_eval Approved)"
# Two entries with the same name: stale FAILURE first, then fresh SUCCESS.
export GH_ROLLUP='{"statusCheckRollup":[{"name":"lint-pr-title","conclusion":"FAILURE"},{"name":"lint-pr-title","conclusion":"SUCCESS"}],"mergeable":"MERGEABLE","mergeStateStatus":"CLEAN"}'
check "superseded FAILURE + fresh SUCCESS → green (dedupe by name)" "green" "$(run_gate)"

# Sanity: two entries, same name, latest is FAILURE => block-ci.
export GH_ROLLUP='{"statusCheckRollup":[{"name":"lint-pr-title","conclusion":"SUCCESS"},{"name":"lint-pr-title","conclusion":"FAILURE"}],"mergeable":"MERGEABLE","mergeStateStatus":"CLEAN"}'
check "superseded SUCCESS + fresh FAILURE → block-ci" "block-ci" "$(run_gate)"

# Mixed: two distinct checks, one has stale FAILURE superseded by SUCCESS,
# other is a single SUCCESS => green overall.
export GH_ROLLUP='{"statusCheckRollup":[{"name":"lint-pr-title","conclusion":"FAILURE"},{"name":"lint-pr-title","conclusion":"SUCCESS"},{"name":"ci","conclusion":"SUCCESS"}],"mergeable":"MERGEABLE","mergeStateStatus":"CLEAN"}'
check "superseded FAILURE + SUCCESS + other SUCCESS → green" "green" "$(run_gate)"

echo "=== Verdict source (no-verdict when no ## Evaluation verdict is found) ==="
unset MANUAL_MERGE NO_VERDICT GH_COMMENTS_JSON
export GH_LABELS="" GH_BASE_REF="staging"
export GH_ROLLUP="$(make_rollup success MERGEABLE CLEAN)"
# (a) no eval comment at all => no-verdict.
export GH_EVAL_BODY=""
check "(a) no eval comment" "no-verdict" "$(run_gate)"
# (b) ## Evaluation heading with no **Verdict:** line => no-verdict.
export GH_EVAL_BODY="$(printf '## Evaluation\n\nLooks fine.\n')"
check "(b) eval comment without Verdict line" "no-verdict" "$(run_gate)"
# (b2) unrecognized verdict token => no-verdict.
export GH_EVAL_BODY="$(make_eval Approve)"
check "(b2) unrecognized verdict token" "no-verdict" "$(run_gate)"
# (b3) unedited template line 'Approved|Flagged' => no-verdict (#1706).
export GH_EVAL_BODY="$(make_eval 'Approved|Flagged')"
check "(b3) unedited template 'Approved|Flagged'" "no-verdict" "$(run_gate)"
# (b4) reversed template 'Flagged|Approved' => no-verdict (#1706).
export GH_EVAL_BODY="$(make_eval 'Flagged|Approved')"
check "(b4) 'Flagged|Approved'" "no-verdict" "$(run_gate)"
# (b5) no token boundary 'Approvedx' => no-verdict (#1706).
export GH_EVAL_BODY="$(make_eval Approvedx)"
check "(b5) 'Approvedx' (no token boundary)" "no-verdict" "$(run_gate)"
# (b6) CRLF body with a bare Approved => green (regression guard for the anchor).
export GH_EVAL_BODY="$(printf '## Evaluation\r\n\r\n**Verdict:** Approved\r\n')"
check "(b6) CRLF 'Approved'" "green" "$(run_gate)"
# (c) ## PR Evaluation + Approved => green.
export GH_EVAL_BODY="$(printf '## PR Evaluation\n\n**Verdict:** Approved\n')"
check "(c) ## PR Evaluation Approved" "green" "$(run_gate)"
# (e) control: Flagged => block-verdict (unchanged).
export GH_EVAL_BODY="$(make_eval 'Flagged for user review')"
check "(e) Flagged stays block-verdict" "block-verdict" "$(run_gate)"
# (e2) control: Revise => block-verdict (unchanged).
export GH_EVAL_BODY="$(make_eval Revise)"
check "(e2) Revise stays block-verdict" "block-verdict" "$(run_gate)"
# (f) hotfix lane: NO_VERDICT=1 + empty body => green.
export GH_EVAL_BODY="" NO_VERDICT=1
check "(f) NO_VERDICT=1 + no eval comment" "green" "$(run_gate)"
unset NO_VERDICT

# (d) jq-applying fake gh: the gate's real --jq filter selects the heading.
export GH_COMMENTS_JSON='{"comments":[{"body":"## Plan Evaluation\n\n**Verdict:** Approved"}]}'
check "(d) ## Plan Evaluation only" "no-verdict" "$(run_gate)"
export GH_COMMENTS_JSON='{"comments":[{"body":"## PR Evaluation\n\n**Verdict:** Approved"},{"body":"## Plan Evaluation\n\n**Verdict:** Revise"}]}'
check "(d2) PR Evaluation beats a later Plan Evaluation" "green" "$(run_gate)"
export GH_COMMENTS_JSON='{"comments":[{"body":"## Evaluations\n\n**Verdict:** Approved"}]}'
check "(d3) ## Evaluations is not matched" "no-verdict" "$(run_gate)"
unset GH_COMMENTS_JSON

echo "=== _AMG_EVAL_JQ filter (real jq) ==="
jq_sel() { printf '%s' "$1" | jq -r "${_AMG_EVAL_JQ:-.__unset__}" 2>/dev/null; }
check "filter defined at file scope" "set" "${_AMG_EVAL_JQ:+set}"
check "PR Evaluation selected over Plan Evaluation" "## PR Evaluation
**Verdict:** Approved" "$(jq_sel '{"comments":[{"body":"## PR Evaluation\n**Verdict:** Approved"},{"body":"## Plan Evaluation\n**Verdict:** Revise"}]}')"
check "plan-only selects null" "null" "$(jq_sel '{"comments":[{"body":"## Plan Evaluation\n**Verdict:** Revise"}]}')"
check "## Evaluations not matched" "null" "$(jq_sel '{"comments":[{"body":"## Evaluations\n**Verdict:** Approved"}]}')"
check "CRLF ## Evaluation matched" "yes" "$(jq_sel '{"comments":[{"body":"## Evaluation\r\n**Verdict:** Approved"}]}' | grep -q Approved && echo yes)"
check "mid-body heading matched" "yes" "$(jq_sel '{"comments":[{"body":"note\n## Evaluation\n**Verdict:** Approved"}]}' | grep -q Approved && echo yes)"

if [ "$FAILED" -ne 0 ]; then
  echo "FAILED: $FAILED check(s)"
  exit 1
fi
echo "OK: all checks passed"
