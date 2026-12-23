#!/usr/bin/env bash
# Test: execute-issue-plan SKILL.md Step 9b mandates quoted --base + non-empty guard.
#
# Four assertions:
#  (a) Quoted form --base "$PIPELINE_BASE_BRANCH" appears in Step 9b; unquoted form does not.
#  (b) A non-empty guard `if [ -z "$PIPELINE_BASE_BRANCH" ]; then` precedes `gh pr create \`.
#  (c) Prose cross-references the eval-time defense and names the orchestrator-owned
#      merge procedure that fires it (#1444 relocated it out of evaluate-issue-pr Step 11
#      into skills/fullsend/references/auto-merge-gate.md).
#  (d) The step's first fence, run as it stands, prints the next branch for an issue with a
#      next label and the base branch for any other; the text says to use that name.

set -euo pipefail

F="skills/execute-issue-plan/SKILL.md"

if [ ! -f "$F" ]; then
  echo "FAIL: $F not found"
  exit 1
fi

# Extract Step 9b region (from "**9b." up to next top-level numbered step or section break).
# We use awk to bracket the section.
section=$(awk '
  /^[[:space:]]*\*\*9b\./ { capture=1 }
  capture { print }
  /^[[:space:]]*10\./ && capture { exit }
' "$F")

if [ -z "$section" ]; then
  echo "FAIL: could not extract Step 9b section from $F"
  exit 1
fi

# (a) Quoted form must appear; unquoted form must not.
if ! grep -qF -- '--base "$PIPELINE_BASE_BRANCH"' <<<"$section"; then
  echo "FAIL: Step 9b missing quoted form: --base \"\$PIPELINE_BASE_BRANCH\""
  exit 1
fi

# Reject the bare unquoted form. Match `--base $PIPELINE_BASE_BRANCH` NOT followed by `"` or `}`,
# and only on lines that don't already contain the quoted form.
# Capture (no early-exit consumer, so no SIGPIPE under pipefail; #1657).
unquoted="$(printf '%s\n' "$section" | grep -E '\-\-base[[:space:]]+\$PIPELINE_BASE_BRANCH([[:space:]]|$)' \
     | grep -v '"\$PIPELINE_BASE_BRANCH"' || true)"
if [ -n "$unquoted" ]; then
  echo "FAIL: Step 9b still contains unquoted --base \$PIPELINE_BASE_BRANCH"
  printf '%s\n' "$section" | grep -nE '\-\-base[[:space:]]+\$PIPELINE_BASE_BRANCH' >&2 || true
  exit 1
fi

# (b) Non-empty guard must appear on its own line immediately above `gh pr create \`
# Within 4 lines of context. Use grep -B 4 on the file (not the awk-extracted slice
# so we keep accurate line context for -B).
if ! { _gq="$(grep -B 4 -E '^[[:space:]]+gh pr create \\' "$F")" \
     && grep -qF 'if [ -z "$PIPELINE_BASE_BRANCH" ]; then' <<<"$_gq"; }; then
  echo "FAIL: Step 9b missing non-empty guard line preceding 'gh pr create \\'"
  echo "Expected (on its own line, within 4 lines above gh pr create):"
  echo '  if [ -z "$PIPELINE_BASE_BRANCH" ]; then echo "FATAL: ..." >&2; exit 1; fi'
  exit 1
fi

# (c) Prose cross-reference: the surrounding prose mentions enforce-base-branch.py absence
# AND references the orchestrator's auto-merge-gate reference in the same general
# paragraph block.
if ! grep -qF 'even when `enforce-base-branch.py` is absent' <<<"$section"; then
  if ! grep -qF 'even when enforce-base-branch.py is absent' <<<"$section"; then
    echo "FAIL: Step 9b prose missing 'even when enforce-base-branch.py is absent' rationale"
    exit 1
  fi
fi

if ! grep -qF 'auto-merge-gate.sh' <<<"$section"; then
  echo "FAIL: Step 9b prose missing cross-reference to 'auto-merge-gate.sh'"
  exit 1
fi

if ! grep -qF 'references/auto-merge-gate.md' <<<"$section"; then
  echo "FAIL: Step 9b prose missing cross-reference to 'references/auto-merge-gate.md'"
  exit 1
fi

# Both 'auto-merge-gate.sh' and 'references/auto-merge-gate.md' must appear in the same paragraph
# (i.e., within a contiguous non-empty block).
if ! printf '%s\n' "$section" | awk '
  BEGIN { para=""; found=0 }
  /^[[:space:]]*$/ {
    if (para ~ /auto-merge-gate\.sh/ && para ~ /references\/auto-merge-gate\.md/) { found=1 }
    para=""
    next
  }
  { para = para " " $0 }
  END {
    if (para ~ /auto-merge-gate\.sh/ && para ~ /references\/auto-merge-gate\.md/) { found=1 }
    exit (found ? 0 : 1)
  }
'; then
  echo "FAIL: 'auto-merge-gate.sh' and 'references/auto-merge-gate.md' must appear in the same paragraph"
  exit 1
fi

# (d) Run the fence that picks the base, with a gh that answers $LABELS.
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
printf '#!/bin/bash\n[ -n "$LABELS" ] || exit 1\ncase "$*" in "issue view 12 "*"--json labels"*) echo "$LABELS" ;; *) exit 1 ;; esac\n' > "$tmp/bin/gh"
chmod +x "$tmp/bin/gh"
fence="$(awk '/^[[:space:]]*```bash/ { on=1; next } /^[[:space:]]*```/ { if (on) exit } on' <<<"$section")"
picks() { # <labels, or empty when gh fails>: what the fence prints for issue 12
  LABELS="$1" PATH="$tmp/bin:$PATH" CLAUDE_PLUGIN_ROOT="$PWD" PIPELINE_REPO=o/r PIPELINE_BASE_BRANCH=staging \
    PIPELINE_NEXT_BRANCH=next PIPELINE_NEXT_LABEL=next PIPELINE_MERGEABILITY_POLL_SECS=0 bash -c "${fence//<N>/12}" 2>/dev/null || true
}
for row in '["next"]|next' '["bug","next-major-release"]|next' '["bug"]|staging' '[]|staging' '|'; do
  got="$(picks "${row%|*}")"
  if [ "$got" != "${row#*|}" ]; then
    echo "FAIL: Step 9b picks base '$got' for labels '${row%|*}', expected '${row#*|}'"
    exit 1
  fi
done
if ! grep -qE 'other than `\$PIPELINE_BASE_BRANCH`: write it as `--base`' <<<"$section"; then
  echo "FAIL: Step 9b does not say to open the PR against the branch the fence prints"
  exit 1
fi

echo "PASS: execute-issue-plan Step 9b routes by the issue's labels"
echo "PASS: execute-issue-plan Step 9b mandates quoted --base + non-empty guard + cross-ref"
