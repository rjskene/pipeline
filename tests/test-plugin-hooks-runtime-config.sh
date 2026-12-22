#!/bin/bash
set -euo pipefail

# Asserts the renamed plugin-rooted hook (enforce-base-branch.py) and the
# shared _pipeline_config helper resolve their PIPELINE_* values from
# $CLAUDE_PROJECT_DIR/pipeline.config at fire time rather than via
# install-time envsubst substitution.

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0
FAIL_LINES=()

note_fail() { FAIL=$((FAIL + 1)); FAIL_LINES+=("FAIL: $1"); }
note_pass() { PASS=$((PASS + 1)); }

# --- Sandbox 1: enforce-base-branch.py reads PIPELINE_BASE_BRANCH ---
SANDBOX1=$(mktemp -d)
SANDBOX3="" SANDBOX4=""
trap 'rm -rf "$SANDBOX1" "$SANDBOX3" "$SANDBOX4"' EXIT
cat > "$SANDBOX1/pipeline.config" <<'EOF'
PIPELINE_BASE_BRANCH="custom-base"
PIPELINE_WORKTREE_PREFIX="alt"
PIPELINE_REPO="acme/widget"
EOF

input_good='{"tool_name":"Bash","tool_input":{"command":"gh pr create --base custom-base --title x"}}'
input_bad='{"tool_name":"Bash","tool_input":{"command":"gh pr create --base wrong --title x"}}'

export CLAUDE_PROJECT_DIR="$SANDBOX1"
if printf '%s' "$input_good" | python3 "$REPO_ROOT/hooks/enforce-base-branch.py" >/dev/null 2>&1; then
  note_pass
else
  note_fail "enforce-base-branch.py rejected --base custom-base when pipeline.config said custom-base"
fi

if printf '%s' "$input_bad" | python3 "$REPO_ROOT/hooks/enforce-base-branch.py" >/dev/null 2>err.$$; then
  note_fail "enforce-base-branch.py accepted --base wrong but pipeline.config said custom-base"
  rm -f err.$$
else
  note_pass
  err=$(cat err.$$ || true); rm -f err.$$
  if grep -q 'custom-base' <<<"$err"; then
    note_pass
  else
    note_fail "enforce-base-branch stderr missing 'custom-base' (got: $err)"
  fi
fi
unset CLAUDE_PROJECT_DIR

# Assert no literal ${PIPELINE_BASE_BRANCH} remains in the source.
if grep -q '${PIPELINE_BASE_BRANCH}' "$REPO_ROOT/hooks/enforce-base-branch.py"; then
  note_fail "enforce-base-branch.py still contains literal \${PIPELINE_BASE_BRANCH}"
else
  note_pass
fi

# --- Sandbox 3: _pipeline_config resolves PIPELINE_REPO ---
SANDBOX3=$(mktemp -d)
cat > "$SANDBOX3/pipeline.config" <<'EOF'
PIPELINE_REPO="acme/widget"
EOF

# Assert PIPELINE_REPO resolves to the sandbox value via
# the import-and-call path.
resolved=$(CLAUDE_PROJECT_DIR="$SANDBOX3" python3 -c "
import sys
sys.path.insert(0, '$REPO_ROOT/hooks')
from _pipeline_config import read
print(read('PIPELINE_REPO', 'MISS'))
")
if [ "$resolved" = "acme/widget" ]; then
  note_pass
else
  note_fail "_pipeline_config.read('PIPELINE_REPO') returned '$resolved', expected 'acme/widget'"
fi

# --- Sandbox 4: quoted values with an inline comment, and headless() (#1722) ---
# pipeline.config.example documents most knobs as `KEY="value"   # note`, so a
# config copied from it must yield the bare value, not the quotes and the note.
SANDBOX4=$(mktemp -d)
cat > "$SANDBOX4/pipeline.config" <<'EOF'
PIPELINE_LABELS_HUMAN="human"   # note
PIPELINE_LABELS_EXCLUDED="excluded|evolve"
PIPELINE_REPO="a#b"
PIPELINE_HEADLESS="true"  # note
EOF

cfg_call() {  # <python expression over _pipeline_config> [ENV=value...]
  local expr="$1"; shift
  env -u PIPELINE_HEADLESS CLAUDE_PROJECT_DIR="$SANDBOX4" "$@" python3 -c "
import sys
sys.path.insert(0, '$REPO_ROOT/hooks')
import _pipeline_config as c
print($expr)
" 2>&1 | tail -1 || true
}
expect_cfg() {  # <expected> <expression> [ENV=value...]
  local want="$1" got; shift
  got=$(cfg_call "$@")
  if [ "$got" = "$want" ]; then note_pass; else note_fail "$* returned '$got', expected '$want'"; fi
}

expect_cfg 'human' "c.read('PIPELINE_LABELS_HUMAN')"
expect_cfg 'excluded|evolve' "c.read('PIPELINE_LABELS_EXCLUDED')"
expect_cfg 'a#b' "c.read('PIPELINE_REPO')"
expect_cfg 'True' "c.headless()"
expect_cfg 'False' "c.headless()" PIPELINE_HEADLESS=false
sed -i '/^PIPELINE_HEADLESS=/d' "$SANDBOX4/pipeline.config"
expect_cfg 'True' "c.headless()" PIPELINE_HEADLESS=true
expect_cfg 'True' "c.headless()"                          # unset means on (#1785)
echo 'PIPELINE_HEADLESS="false"' >> "$SANDBOX4/pipeline.config"
expect_cfg 'False' "c.headless()"
# A project without a pipeline.config never set the pipeline up: off, unless the
# environment says otherwise.
rm "$SANDBOX4/pipeline.config"
expect_cfg 'False' "c.headless()"
expect_cfg 'True' "c.headless()" PIPELINE_HEADLESS=true

# --- Invariant: renamed plain .py files exist, old .template files do not ---
for f in enforce-base-branch.py; do
  if [ -f "$REPO_ROOT/hooks/$f" ]; then note_pass; else note_fail "hooks/$f missing"; fi
  if [ -f "$REPO_ROOT/hooks/$f.template" ]; then note_fail "hooks/$f.template should be removed"; else note_pass; fi
done

if [ "$FAIL" -gt 0 ]; then
  printf '%s\n' "${FAIL_LINES[@]}"
  echo "RESULT: $PASS passed, $FAIL failed"
  exit 1
fi
echo "RESULT: $PASS passed, $FAIL failed"
