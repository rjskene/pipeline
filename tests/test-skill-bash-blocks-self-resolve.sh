#!/bin/bash
set -uo pipefail

# Contract test (refs #339): every consumer-facing SKILL.md that invokes a
# plugin-shipped script via `bash ${CLAUDE_PLUGIN_ROOT}/...` or
# `python3 ${CLAUDE_PLUGIN_ROOT}/...` inside ANY fenced ```bash``` block MUST
# self-resolve CLAUDE_PLUGIN_ROOT in its ## Boot block (first 30 lines).
#
# Rationale: CLAUDE_PLUGIN_ROOT lives only for the Bash tool's subshell; each
# subsequent Bash tool call is a fresh subshell with no inherited env. The
# orchestrator's boot-block source therefore does NOT propagate. Without an
# in-skill resolver, `bash ${CLAUDE_PLUGIN_ROOT}/scripts/foo.sh` collapses to
# `bash /scripts/foo.sh` (empty var) or `bash ./scripts/foo.sh` (the consumer
# project's empty `./scripts/`), 404'ing the plugin helper.
#
# This is a stronger/forward-looking sibling of test-skills-source-resolver.sh:
# - test-skills-source-resolver.sh enforces "every consumer-facing skill sources
#   the resolver in first 30 lines" — line-positional invariant.
# - this test enforces "if you invoke a plugin script via ${CLAUDE_PLUGIN_ROOT}
#   anywhere in the body, the Boot resolver MUST be present" — usage-anchored
#   invariant. Catches the regression class where a skill adds a new plugin
#   script invocation but forgets to also add the Boot resolver.
#
# Skills with no ${CLAUDE_PLUGIN_ROOT}-using bash blocks are exempt from this
# stricter check (defense-in-depth is still encouraged via the line-positional
# test, but not required here).

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$SCRIPT_DIR/.."

SKILLS=(
  "skills/status/SKILL.md"
  "skills/run/SKILL.md"
  "skills/fullsend/SKILL.md"
  "skills/create-issues/SKILL.md"
  "skills/execute-issue-plan/SKILL.md"
  "skills/evaluate-issue-pr/SKILL.md"
  "skills/plan-issue/SKILL.md"
  "skills/classify-issue/SKILL.md"
  "skills/evaluate-issue-plan/SKILL.md"
  "skills/doctor/SKILL.md"
)

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

# Walk fenced ```bash``` blocks. Within each block, check whether any line
# contains both ${CLAUDE_PLUGIN_ROOT} (literal, since it's a template var ref)
# AND an invocation verb (`bash ` or `python3 `). If so, assert the file's
# first 30 lines source _resolve-plugin-root.sh.
skill_invokes_plugin_script() {
  local file="$1"
  # Match indented fences too: SKILL.md numbered-list items embed ```bash blocks
  # under their list indent. A column-0-only match would silently exempt those.
  awk '
    /^[[:space:]]*```bash[[:space:]]*$/ { in_block = 1; next }
    /^[[:space:]]*```[[:space:]]*$/     { in_block = 0; next }
    in_block && /\$\{CLAUDE_PLUGIN_ROOT(:-[^}]*)?\}/ && /(bash |python3 )/ { found = 1; exit }
    END { exit (found ? 0 : 1) }
  ' "$file"
}

for rel in "${SKILLS[@]}"; do
  F="$REPO_ROOT/$rel"
  if [ ! -f "$F" ]; then
    fail_msg "$rel: file not found"
    continue
  fi
  if skill_invokes_plugin_script "$F"; then
    if _gq="$(head -n 30 "$F")" && grep -qE 'source [^ ]*_resolve-plugin-root\.sh' <<<"$_gq"; then
      pass_msg "$rel uses \${CLAUDE_PLUGIN_ROOT} and sources resolver in Boot"
    else
      fail_msg "$rel uses \${CLAUDE_PLUGIN_ROOT} in a bash block but does NOT source resolver in first 30 lines"
    fi
  else
    pass_msg "$rel does not invoke plugin scripts via \${CLAUDE_PLUGIN_ROOT} (exempt)"
  fi
done

# S2: usage-anchored per-call rerun rule. The Boot fence exports
# CLAUDE_PLUGIN_ROOT into ONE shell; every later Bash tool call starts fresh.
# A dispatched stage skill that references ${CLAUDE_PLUGIN_ROOT} after Boot
# must say, in its Boot section, to rerun the fence in each such call.
RERUN_RULE='Rerun this fence in every Bash call using `${CLAUDE_PLUGIN_ROOT}`'

boot_has_rerun_rule() {
  _gq="$(awk '/^## Boot/{f=1;next} f&&/^## /{f=0} f' "$1")" && grep -qF -- "$RERUN_RULE" <<<"$_gq"
}

uses_root_outside_boot() {
  _gq="$(awk '/^## Boot/{f=1;next} f&&/^## /{f=0} !f' "$1")" && grep -qE '\$\{CLAUDE_PLUGIN_ROOT' <<<"$_gq"
}

# Prints the failure line (if any) for one file; caller decides pass/fail.
check_rerun_rule() {
  local file="$1" rel="$2"
  if uses_root_outside_boot "$file" && ! boot_has_rerun_rule "$file"; then
    echo "$rel uses \${CLAUDE_PLUGIN_ROOT} after Boot but Boot lacks the per-call rerun rule"
  fi
}

STAGE_SKILLS=(
  "skills/plan-issue/SKILL.md"
  "skills/evaluate-issue-plan/SKILL.md"
  "skills/execute-issue-plan/SKILL.md"
  "skills/evaluate-issue-pr/SKILL.md"
)

for rel in "${STAGE_SKILLS[@]}"; do
  msg="$(check_rerun_rule "$REPO_ROOT/$rel" "$rel")"
  if [ -n "$msg" ]; then
    fail_msg "$msg"
  else
    pass_msg "$rel Boot carries the per-call rerun rule (or never uses the var after Boot)"
  fi
done

# S2 negative fixture: a Boot fence plus a later CLAUDE_PLUGIN_ROOT fence and no
# rule must be reported (non-vacuous).
FIXTURE_DIR_1736="$(mktemp -d)"
trap 'rm -rf "$FIXTURE_DIR_1736"' EXIT
cat > "$FIXTURE_DIR_1736/SKILL.md" <<'FIXTURE'
## Boot

Source the config first:

```bash
source "${_cpr_dir}scripts/_resolve-plugin-root.sh" 2>&1 || true
```

## Steps

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/x.sh"
```
FIXTURE
msg="$(check_rerun_rule "$FIXTURE_DIR_1736/SKILL.md" "fixture")"
if [ -n "$msg" ]; then
  pass_msg "negative fixture without the rerun rule is reported"
else
  fail_msg "negative fixture without the rerun rule was NOT reported (vacuous check)"
fi

# S4: regression lock on the execute dispatch contract's Boot-fence rule.
DISPATCH_ROUTING="$REPO_ROOT/skills/fullsend/references/dispatch-routing.md"
if grep -qF -- 'is valid only in a Bash call that ran the Boot fence first' "$DISPATCH_ROUTING"; then
  pass_msg "dispatch-routing.md carries the Boot-fence CLAUDE_PLUGIN_ROOT rule"
else
  fail_msg "dispatch-routing.md lost the Boot-fence CLAUDE_PLUGIN_ROOT rule"
fi

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
