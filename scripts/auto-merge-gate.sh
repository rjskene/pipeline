# shellcheck shell=bash
# Auto-merge greenlight gate helper.
#
# Source this file; it exposes:
#   auto_merge_should_fire <issue> <pr>
#       - prints exactly one reason token, returns 0 only when token == green.
#       - Tokens: green, block-flag, block-labels-unread, block-label,
#         block-cage-tests-diff, block-verdict, no-verdict, block-capability-refused,
#         block-base-mismatch, block-ci, block-mergeable, block-mergestate.
#       - Order: env (MANUAL_MERGE=1) > labels-unread > label (manual-merge
#         on issue) > cage-tests-diff > verdict (block-verdict | no-verdict) >
#         block-capability-refused > base-mismatch > CI rollup > mergeable >
#         mergeStateStatus.
#       - The verdict source is the LAST PR comment with a line starting
#         `## Evaluation` or `## PR Evaluation` ($_AMG_EVAL_JQ; never
#         `## Plan Evaluation`). The verdict must be exactly one token
#         (`Approved`, `Flagged…`, `Revise`, `Reject`). No such comment, one
#         without such a `**Verdict:**` line, or a `|`-joined / unedited
#         template value (`Approved|Flagged`) => no-verdict (non-green,
#         fails closed); a non-Approved verdict => block-verdict.
#       - block-cage-tests-diff (#1304) fires when the PR touches a
#         tests/test-cage-invariant-*.sh file with any status other than
#         `added`: a PR that modifies, removes, or renames a
#         tests/test-cage-invariant-*.sh — in EITHER direction — is weakening
#         the loop's own cage and must not auto-merge. The file list comes
#         from `gh api .../pulls/<pr>/files`, and matching previous_filename
#         as well as filename is what closes the rename-away gap that
#         `gh pr view --json files` left open (it carries only the new path).
#         `added` cage tests never fire the token, because adding an
#         invariant strengthens the cage. A non-zero `gh api` exit (e.g. a
#         failed later page under --paginate, which still prints earlier
#         pages), an empty listing, or an unparseable listing all fail closed
#         with a WARN — a gh failure must not become an evasion vector for
#         exactly the change class the token exists to stop; the escape hatch
#         is the manual-merge label, which is evaluated first.
#       - block-capability-refused (#1233) fires when
#         $PIPELINE_CAPABILITY_REFUSAL_SOURCES is non-empty AND
#         scripts/check-capability-refusal.sh resolves CAPABILITY_REFUSAL=block
#         for this issue over those sources — a leaf emitted the
#         CAPABILITY-REFUSED: sentinel (#1225's contract) and the work is
#         incomplete. Unset/empty knob is byte-identical to the pre-#1233
#         gate (arm skipped entirely). An unproven clear (REASON=no-sources or
#         no-leaf-output) is deliberately NON-blocking but emits a stderr WARN
#         so the gate never silently claims teeth it does not have.
#       - The gate itself does NOT resolve $PIPELINE_CAPABILITY_REFUSAL_SOURCES
#         (#1246) — it only reads the knob. The call site MUST thread it via
#         the worktree-aware `check-capability-refusal.sh --resolve-sources`
#         mode (pr-eval always runs from a feature worktree, which has no
#         .claude/logs/ of its own), and export it ONLY on SOURCES=resolved.
#       - NO_VERDICT=1 skips ONLY the verdict step (for the /pipeline:hotfix
#         --auto-merge emergency lane, which never produces an evaluator
#         verdict — issue #659). Every other check is unchanged, and the
#         MANUAL_MERGE env + manual-merge label opt-outs still precede it.
#       - block-base-mismatch fires when the PR's baseRefName is not the
#         branch pr_base_for_issue prints — eval-time defense-in-depth for the
#         enforce-base-branch hook (see #295, dev/audits/295-root-cause.md).
#       - block-labels-unread fires when the issue's labels cannot be read in
#         three tries, PIPELINE_MERGEABILITY_POLL_SECS (default 5) apart. It
#         blocks every issue: neither the operator's manual-merge label nor a
#         routing to the next branch can be ruled out.
#       - An UNKNOWN mergeable (GitHub computes it lazily) is settled before
#         block-mergeable (#1545): re-read `--json mergeable,mergeStateStatus`
#         (never the rollup) every PIPELINE_MERGEABILITY_POLL_SECS (default 5)
#         up to PIPELINE_MERGEABILITY_POLL_MAX total reads (default 12, the
#         rollup read counting as #1); still UNKNOWN => block-mergeable.
#   pr_base_for_issue <issue>
#       - prints the branch the issue's PR must target: ${PIPELINE_NEXT_BRANCH:-next}
#         for an issue labelled ${PIPELINE_NEXT_LABEL:-next} or with the legacy alias
#         `next-major-release` (#1148), else $PIPELINE_BASE_BRANCH. Prints nothing and
#         returns 1 when the labels cannot be read in three tries,
#         PIPELINE_MERGEABILITY_POLL_SECS (default 5) apart.
#         pr-eval-preflight.sh has the same rule; change both.
#   parse_manual_merge_argv <args>...
#       - sets MANUAL_MERGE=1 when --manual-merge appears in argv at any
#         position; prints the remaining args (one per line) to stdout.
#
# Requires: gh (>= 2.0 for mergeStateStatus), jq, $PIPELINE_REPO and
#           $PIPELINE_BASE_BRANCH in env. When $PIPELINE_BASE_BRANCH is empty
#           the gate self-sources pipeline.config (resolved via
#           PIPELINE_PROJECT_ROOT / $(pwd) / git toplevel) to recover it; if it
#           is STILL empty after that, the gate `return 2`s with a diagnostic
#           rather than emitting a spurious block-base-mismatch (issue #801).

# Verdict-source filter (file scope so tests can run it with real jq). jq `^`
# anchors to string start only, hence `(^|\n)` for a line-anchored heading.
_AMG_EVAL_JQ='[.comments[] | select(.body | test("(^|\\n)## (PR )?Evaluation\\b"))] | last | .body'
# Verdict line, shared with fullsend-clear-block-label.sh.
_AMG_VERDICT_RE='\*\*Verdict:\*\* (Approved|Flagged[^[:space:]|]*|Revise|Reject)([[:space:]]|$)'

# _amg_labels <issue>: the names of its labels as a JSON array; three tries, then 1.
_amg_labels() {
  local labels try
  for try in 1 2 3; do
    [ "$try" = 1 ] || sleep "${PIPELINE_MERGEABILITY_POLL_SECS:-5}"
    labels=$(gh issue view "$1" --repo "$PIPELINE_REPO" --json labels \
      --jq '[.labels[].name]' 2>/dev/null) || continue
    jq -e 'type == "array"' <<<"$labels" >/dev/null 2>&1 || continue
    printf '%s\n' "$labels"
    return 0
  done
  return 1
}

# _amg_base_for_labels <JSON array>: the branch these labels route to.
_amg_base_for_labels() {
  if jq -e --arg l "${PIPELINE_NEXT_LABEL:-next}" \
       'index($l) != null or index("next-major-release") != null' <<<"$1" >/dev/null; then
    echo "${PIPELINE_NEXT_BRANCH:-next}"
  else
    echo "$PIPELINE_BASE_BRANCH"
  fi
}

pr_base_for_issue() {
  local labels
  labels=$(_amg_labels "$1") || return 1
  _amg_base_for_labels "$labels"
}

auto_merge_should_fire() {
  local issue="$1" pr="$2"

  if ! command -v jq >/dev/null 2>&1; then
    echo "[auto-merge-gate] ERROR: jq is required but not on PATH" >&2
    return 2
  fi

  if [ "${MANUAL_MERGE:-0}" = "1" ]; then
    echo block-flag
    return 1
  fi

  # One read for the opt-out here and the routing below.
  local labels
  if ! labels=$(_amg_labels "$issue"); then
    echo "[auto-merge-gate] ERROR: the labels of issue $issue could not be read in three tries, so its manual-merge label and the base of PR $pr are unproven" >&2
    echo block-labels-unread
    return 1
  fi
  if jq -e 'index("manual-merge") != null' <<<"$labels" >/dev/null; then
    echo block-label
    return 1
  fi

  # --- block-cage-tests-diff (#1304) ---
  # A PR that modifies, removes, or renames a tests/test-cage-invariant-*.sh —
  # in EITHER direction — is weakening the evolve loop's own cage and must not
  # auto-merge. `added` cage tests never fire the token, because adding an
  # invariant strengthens the cage (so the founding PR does not self-block).
  # Matching previous_filename as well as filename is what closes the
  # rename-away gap that `gh pr view --json files` left open (it carries only
  # the new path of a rename). A NON-ZERO `gh api` exit, an empty listing, or an
  # unparseable listing all fail CLOSED with a WARN — under --paginate gh can
  # print a well-formed first page and THEN fail on a later one, so a listing
  # that merely parses is not proof it is complete; the escape hatch is the
  # manual-merge label, evaluated above. (`local` is declared on its own line so
  # it cannot mask the command substitution's exit status.)
  local _amg_files
  if ! _amg_files=$(gh api "repos/${PIPELINE_REPO}/pulls/${pr}/files" --paginate \
    --jq '.[] | "\(.status):\(.filename):\(.previous_filename // "")"' 2>/dev/null) \
     || [ -z "$_amg_files" ] || printf '%s\n' "$_amg_files" | grep -qvE '^[a-z]+:[^:]*:[^:]*$'; then
    echo "[auto-merge-gate] WARN: cage-tests diff check unproven (no usable file list for PR $pr)" >&2
    echo block-cage-tests-diff
    return 1
  fi
  if printf '%s\n' "$_amg_files" | grep -v '^added:' \
     | grep -qE ':tests/test-cage-invariant-[^:]*\.sh(:|$)'; then
    echo block-cage-tests-diff
    return 1
  fi

  if [ "${NO_VERDICT:-0}" != "1" ]; then
    local verdict
    verdict=$(gh pr view "$pr" --repo "$PIPELINE_REPO" --json comments \
      --jq "$_AMG_EVAL_JQ" \
      2>/dev/null \
      | grep -oE "$_AMG_VERDICT_RE" \
      | head -1 | awk '{print $2}' | tr -d '\r')
    if [ -z "$verdict" ]; then
      echo no-verdict
      return 1
    fi
    if [ "$verdict" != "Approved" ]; then
      echo block-verdict
      return 1
    fi
  fi

  # Capability-refusal sentinel (issue #1233): a leaf that emitted the
  # CAPABILITY-REFUSED: sentinel (#1225's contract) means the WORK is
  # incomplete — more fundamental than a base/CI/merge-state property, but
  # still after the two operator opt-outs and the human evaluator verdict
  # above (which is what makes the within-issue-history block self-clearing
  # via Step 11.4's manual-merge auto-apply). Runs ONLY when the caller
  # threaded $PIPELINE_CAPABILITY_REFUSAL_SOURCES — unset/empty is
  # byte-identical to the pre-#1233 gate.
  if [ -n "${PIPELINE_CAPABILITY_REFUSAL_SOURCES:-}" ]; then
    local _amg_cr_dir _amg_cr_line _amg_cr_verdict _amg_cr_reason _amg_cr_scanned _amg_cr_with_output
    _amg_cr_dir="$(dirname "${BASH_SOURCE[0]}")"
    _amg_cr_line=$(bash "$_amg_cr_dir/check-capability-refusal.sh" "$issue" 2>/dev/null)
    _amg_cr_verdict=$(printf '%s\n' "$_amg_cr_line" | grep -oE 'CAPABILITY_REFUSAL=[a-z]+' | cut -d= -f2)
    _amg_cr_reason=$(printf '%s\n' "$_amg_cr_line" | grep -oE 'REASON=[a-z-]+' | cut -d= -f2)
    if [ "$_amg_cr_verdict" = "block" ]; then
      echo block-capability-refused
      return 1
    fi
    if [ "$_amg_cr_reason" = "no-sources" ] || [ "$_amg_cr_reason" = "no-leaf-output" ]; then
      _amg_cr_scanned=$(printf '%s\n' "$_amg_cr_line" | grep -oE 'SCANNED=[0-9]+' | cut -d= -f2)
      _amg_cr_with_output=$(printf '%s\n' "$_amg_cr_line" | grep -oE 'WITH_OUTPUT=[0-9]+' | cut -d= -f2)
      echo "[auto-merge-gate] WARN: capability-refusal check unproven (REASON=${_amg_cr_reason} SCANNED=${_amg_cr_scanned} WITH_OUTPUT=${_amg_cr_with_output}) SOURCES=${PIPELINE_CAPABILITY_REFUSAL_SOURCES}" >&2
    elif [ "$_amg_cr_reason" = "async-dispatch" ]; then
      _amg_cr_scanned=$(printf '%s\n' "$_amg_cr_line" | grep -oE 'SCANNED=[0-9]+' | cut -d= -f2)
      echo "[auto-merge-gate] NOTE: capability-refusal arm skipped (REASON=async-dispatch SCANNED=${_amg_cr_scanned} — background dispatch records carry no leaf text) SOURCES=${PIPELINE_CAPABILITY_REFUSAL_SOURCES}" >&2
    fi
  fi

  # Defense-in-depth (issue #295): refuse to merge when the PR's baseRefName
  # diverges from the branch its issue is routed to. The enforce-base-branch PreToolUse
  # hook covers gh pr create + gh pr edit --base at write time, but it has
  # bypassed in production (a stale rendered spawn script, removed in #1636;
  # consumer settings.json shadowing) — see dev/audits/295-root-cause.md. This
  # eval-time check is the load-bearing zero-data-loss gate.
  # Self-source pipeline.config when the base branch is not in env (issue #801).
  # Callers source config in one bash step and run the gate in a separate
  # subshell; a non-exported PIPELINE_BASE_BRANCH is then empty here and made
  # the base check spuriously emit block-base-mismatch. Resolve the project
  # root (NOT this script's dir — it is sourced from the plugin cache, whose
  # parent is not the consumer root) and source the config to recover it.
  if [ -z "${PIPELINE_BASE_BRANCH:-}" ]; then
    local _amg_root _amg_cfg
    _amg_root="${PIPELINE_PROJECT_ROOT:-$(pwd)}"
    _amg_cfg="$_amg_root/pipeline.config"
    if [ ! -f "$_amg_cfg" ]; then
      _amg_root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
      [ -n "$_amg_root" ] && _amg_cfg="$_amg_root/pipeline.config"
    fi
    # shellcheck disable=SC1090
    [ -f "$_amg_cfg" ] && source "$_amg_cfg"
  fi
  # Fail-safe (issue #801): an empty base after the recovery attempt is a hard
  # config error, NOT a real base divergence — never let it masquerade as
  # block-base-mismatch. Diagnosable, fail-closed (mirrors the missing-jq path).
  if [ -z "${PIPELINE_BASE_BRANCH:-}" ]; then
    echo "[auto-merge-gate] ERROR: PIPELINE_BASE_BRANCH is empty (pipeline.config not found/sourced); cannot evaluate base — set PIPELINE_BASE_BRANCH or run from the project root" >&2
    return 2
  fi

  local base
  base=$(gh pr view "$pr" --repo "$PIPELINE_REPO" --json baseRefName \
    --jq .baseRefName 2>/dev/null)
  if [ -z "$base" ]; then
    echo block-base-mismatch
    return 1
  fi
  # The branch is the one the issue's labels route to (#1128, #1148): a next-routed
  # PR blocks on $PIPELINE_BASE_BRANCH as any other PR does on $PIPELINE_NEXT_BRANCH.
  if [ "$base" != "$(_amg_base_for_labels "$labels")" ]; then
    echo block-base-mismatch
    return 1
  fi

  local rollup mergeable mergestate
  rollup=$(gh pr view "$pr" --repo "$PIPELINE_REPO" \
    --json statusCheckRollup,mergeable,mergeStateStatus 2>/dev/null)
  if ! echo "$rollup" | jq -e '.statusCheckRollup | length == 0 or (group_by(.name) | all(last.conclusion == "SUCCESS"))' >/dev/null 2>&1; then
    echo block-ci
    return 1
  fi
  mergeable=$(echo "$rollup" | jq -r '.mergeable' 2>/dev/null | tr -d '\r')
  mergestate=$(echo "$rollup" | jq -r '.mergeStateStatus' 2>/dev/null | tr -d '\r')
  # Settle a lazily-computed UNKNOWN (#1545): re-read mergeability only (never
  # the rollup), the rollup read counting as read 1.
  local _amg_reads=1 _amg_view
  while [ "$mergeable" = "UNKNOWN" ] && [ "$_amg_reads" -lt "${PIPELINE_MERGEABILITY_POLL_MAX:-12}" ]; do
    sleep "${PIPELINE_MERGEABILITY_POLL_SECS:-5}"
    _amg_view=$(gh pr view "$pr" --repo "$PIPELINE_REPO" --json mergeable,mergeStateStatus 2>/dev/null)
    mergeable=$(echo "$_amg_view" | jq -r '.mergeable' 2>/dev/null | tr -d '\r')
    mergestate=$(echo "$_amg_view" | jq -r '.mergeStateStatus' 2>/dev/null | tr -d '\r')
    _amg_reads=$((_amg_reads + 1))
  done
  if [ "$mergeable" != "MERGEABLE" ]; then
    echo block-mergeable
    return 1
  fi
  if [ "$mergestate" != "CLEAN" ]; then
    echo block-mergestate
    return 1
  fi

  echo green
  return 0
}

parse_manual_merge_argv() {
  # Loop-based parser: --manual-merge may appear anywhere in argv.
  # Cannot collide with issue numbers because those are bare integers.
  MANUAL_MERGE="${MANUAL_MERGE:-0}"
  local arg
  for arg in "$@"; do
    case "$arg" in
      --manual-merge) MANUAL_MERGE=1 ;;
      *) printf '%s\n' "$arg" ;;
    esac
  done
}
