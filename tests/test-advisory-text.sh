#!/bin/bash
set -uo pipefail

# Tests for scripts/_advisory-text.sh — shared helper that maps pipeline-owned
# hook basenames to their capability-impact annotation strings. Also drift-
# checks the annotation table against .claude-plugin/plugin.json.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
HELPER="$REPO_ROOT/scripts/_advisory-text.sh"
MANIFEST="$REPO_ROOT/.claude-plugin/plugin.json"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

if [ ! -f "$HELPER" ]; then
  fail_msg "helper exists at scripts/_advisory-text.sh"
  echo "FAIL=$FAIL PASS=$PASS"
  exit 1
fi

# shellcheck source=/dev/null
. "$HELPER"

MANIFEST_HOOKS=(
  enforce-base-branch.py
  check-ci-skip-markers.py
  enforce-test-timeout.py
  enforce-headless-no-ask.py
  enforce-ci-wait.py
  log-tool-use.sh
  log_subagent.py
)
# Empty since #1616: the log hooks now ship (gated) in the plugin manifest.
DOGFOOD_HOOKS=()
# Retired (#1418, #1635): the plugin no longer ships these, but the table KEEPS
# their rows so advisory_for_hook answers rc=0 with delete-local guidance for the
# hooks a consumer is most likely to still carry locally.
RETIRED_HOOKS=(
  block_deletions.py
  restrict_paths.py
  enforce-path-c-delegation.py
)

# (a) advisory_for_hook returns non-empty for every known basename.
for b in "${MANIFEST_HOOKS[@]}" "${DOGFOOD_HOOKS[@]}" "${RETIRED_HOOKS[@]}"; do
  out="$(advisory_for_hook "$b" || true)"
  if [ -n "$out" ]; then
    pass_msg "advisory_for_hook $b returns non-empty"
  else
    fail_msg "advisory_for_hook $b returns non-empty"
  fi
done

# Manifest hooks must say "capability preserved"
for b in "${MANIFEST_HOOKS[@]}"; do
  out="$(advisory_for_hook "$b" || true)"
  if [[ "$out" == *"capability preserved"* ]]; then
    pass_msg "$b annotation mentions capability preserved"
  else
    fail_msg "$b annotation mentions capability preserved (got: $out)"
  fi
done

# Dogfood hooks must say "dogfood-only"
for b in "${DOGFOOD_HOOKS[@]}"; do
  out="$(advisory_for_hook "$b" || true)"
  if [[ "$out" == *"dogfood-only"* ]]; then
    pass_msg "$b annotation mentions dogfood-only"
  else
    fail_msg "$b annotation mentions dogfood-only (got: $out)"
  fi
done

# Retired hooks must say "retired"
for b in "${RETIRED_HOOKS[@]}"; do
  out="$(advisory_for_hook "$b" || true)"
  if [[ "$out" == *"retired"* ]]; then
    pass_msg "$b annotation mentions retired"
  else
    fail_msg "$b annotation mentions retired (got: $out)"
  fi
done

# Unknown basename returns empty with rc=1.
unk_out="$(advisory_for_hook "no-such-hook.py" 2>/dev/null || echo "__RC_NONZERO__")"
if [ "$unk_out" = "__RC_NONZERO__" ] || [ -z "$unk_out" ]; then
  # Confirm rc=1 specifically.
  if advisory_for_hook "no-such-hook.py" >/dev/null 2>&1; then
    fail_msg "advisory_for_hook unknown basename returns rc=1"
  else
    pass_msg "advisory_for_hook unknown basename returns rc=1"
  fi
else
  fail_msg "advisory_for_hook unknown basename returns empty"
fi

# list_pipeline_hook_basenames prints every known basename — the union of the
# manifest, dogfood and retired arrays.
listing="$(list_pipeline_hook_basenames | sort -u)"
expected="$(printf '%s\n' "${MANIFEST_HOOKS[@]}" "${DOGFOOD_HOOKS[@]}" "${RETIRED_HOOKS[@]}" | sort -u)"
if [ "$listing" = "$expected" ]; then
  pass_msg "list_pipeline_hook_basenames prints every known basename"
else
  fail_msg "list_pipeline_hook_basenames prints every known basename (diff follows)"
  diff <(echo "$listing") <(echo "$expected") || true
fi

# (b) drift detection against plugin.json — only if jq is installed.
if ! command -v jq >/dev/null 2>&1; then
  echo "# SKIP: jq not installed for drift-detection portion of test"
  echo "PASS=$PASS FAIL=$FAIL"
  [ "$FAIL" = "0" ]
  exit $?
fi

# Extract every manifest command across ALL hook sections, derive basename.
manifest_basenames="$(
  jq -r '.hooks | to_entries[] | .value[]? | .hooks[]? | .command' "$MANIFEST" \
    | awk '{print $NF}' \
    | awk -F/ '{print $NF}' \
    | sort -u
)"

# Every "capability preserved" basename must appear in the manifest.
for b in "${MANIFEST_HOOKS[@]}"; do
  if grep -qx "$b" <<<"$manifest_basenames"; then
    pass_msg "manifest contains $b (capability preserved)"
  else
    fail_msg "manifest contains $b (capability preserved)"
  fi
done

# Every "dogfood-only" basename must NOT appear in the manifest.
for b in "${DOGFOOD_HOOKS[@]}"; do
  if grep -qx "$b" <<<"$manifest_basenames"; then
    fail_msg "manifest does NOT contain $b (dogfood-only)"
  else
    pass_msg "manifest does NOT contain $b (dogfood-only)"
  fi
done

# Every "retired" basename must NOT appear in the manifest either (#1418).
for b in "${RETIRED_HOOKS[@]}"; do
  if grep -qx "$b" <<<"$manifest_basenames"; then
    fail_msg "manifest does NOT contain $b (retired)"
  else
    pass_msg "manifest does NOT contain $b (retired)"
  fi
done

# ---------------------------------------------------------------------------
# advisory_for_ref_source — six buckets emitted by scan-preservation-refs.sh.
# Every known bucket maps to a non-empty annotation string; unknown buckets
# return rc=1.
# ---------------------------------------------------------------------------
REF_BUCKETS=(
  active-wiring
  falls-away
  consumer-skill-ref
  self-only
  fork
  doc-ref
)
for b in "${REF_BUCKETS[@]}"; do
  out="$(advisory_for_ref_source "$b" 2>/dev/null || true)"
  if [ -n "$out" ]; then
    pass_msg "advisory_for_ref_source $b returns non-empty"
  else
    fail_msg "advisory_for_ref_source $b returns empty"
  fi
done

if advisory_for_ref_source "bogus-bucket" >/dev/null 2>&1; then
  fail_msg "advisory_for_ref_source bogus-bucket rc=1"
else
  pass_msg "advisory_for_ref_source bogus-bucket rc=1"
fi

echo "PASS=$PASS FAIL=$FAIL"
[ "$FAIL" = "0" ]
