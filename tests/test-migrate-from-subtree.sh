#!/bin/bash
set -euo pipefail

# Tests for scripts/migrate-from-subtree.sh — the consumer-facing migration
# script that removes pipeline-managed files installed via the legacy subtree
# + install.sh path.
#
# Each test builds an isolated $PROJ fixture under a per-test mktemp dir,
# invokes the migration script from that dir, and asserts on filesystem
# state, stdout, and stderr.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MIGRATE_SH="$SCRIPT_DIR/../scripts/migrate-from-subtree.sh"

PASS=0
FAIL=0
TESTS=0

pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc() { TESTS=$((TESTS + 1)); }

if [ ! -f "$MIGRATE_SH" ]; then
  echo "ERROR: migrate-from-subtree.sh not found at $MIGRATE_SH" >&2
  exit 1
fi
chmod +x "$MIGRATE_SH"

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

# ---------------------------------------------------------------------------
# Test "absent": no .claude-pipeline/, no markers, no .claude/agents — script
# is a no-op. Snapshot fs state, run, snapshot again, require identical.
# ---------------------------------------------------------------------------
echo "Test 'absent': no-op when nothing pipeline-managed exists"

PROJ_ABSENT="$WORKDIR/proj-absent"
mkdir -p "$PROJ_ABSENT"
# Some user content so the dir isn't trivially empty
echo "hello" > "$PROJ_ABSENT/README.md"
mkdir -p "$PROJ_ABSENT/.claude"
echo '{"hooks": []}' > "$PROJ_ABSENT/.claude/settings.json"

BEFORE=$(cd "$PROJ_ABSENT" && find . -type f -o -type d | sort)
STDERR_LOG="$WORKDIR/absent.stderr"
STDOUT_LOG="$WORKDIR/absent.stdout"
(cd "$PROJ_ABSENT" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?
AFTER=$(cd "$PROJ_ABSENT" && find . -type f -o -type d | sort)

inc
if [ "$EXIT" -eq 0 ]; then
  pass_msg "absent: exit 0"
else
  fail_msg "absent: exit $EXIT"
fi

inc
if [ "$BEFORE" = "$AFTER" ]; then
  pass_msg "absent: filesystem unchanged"
else
  fail_msg "absent: filesystem changed"
  diff <(echo "$BEFORE") <(echo "$AFTER") | sed 's/^/    /'
fi

inc
if grep -qi 'nothing to migrate' "$STDERR_LOG"; then
  pass_msg "absent: stderr mentions 'nothing to migrate'"
else
  fail_msg "absent: stderr missing 'nothing to migrate'"
  echo "    stderr:"
  sed 's/^/      /' "$STDERR_LOG"
fi

# ---------------------------------------------------------------------------
# Test "clean": every pipeline-managed surface present — script removes the
# managed files end-to-end, leaves user-authored siblings untouched, prints
# the post-migration instructions.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'clean': end-to-end removal of pipeline-managed surfaces"

PROJ_CLEAN="$WORKDIR/proj-clean"
mkdir -p "$PROJ_CLEAN/.claude-pipeline/scripts" "$PROJ_CLEAN/.claude-pipeline/hooks"
touch "$PROJ_CLEAN/.claude-pipeline/install.sh"
touch "$PROJ_CLEAN/.claude-pipeline/pipeline.config.example"

# Pipeline manifest under .claude-pipeline/ — names the migration script
# enumerates to identify managed scripts/hooks.
touch "$PROJ_CLEAN/.claude-pipeline/scripts/spawn-claude.sh.template"
touch "$PROJ_CLEAN/.claude-pipeline/hooks/log-tool-use.sh"

# Installed surfaces
mkdir -p "$PROJ_CLEAN/.claude/skills/run" \
         "$PROJ_CLEAN/.claude/skills/userwritten" \
         "$PROJ_CLEAN/.claude/agents" \
         "$PROJ_CLEAN/.claude/scripts" \
         "$PROJ_CLEAN/.claude/hooks"

# Skills: one managed (marker), one user-authored
echo "managed skill" > "$PROJ_CLEAN/.claude/skills/run/SKILL.md"
touch "$PROJ_CLEAN/.claude/skills/run/.pipeline-managed"
echo "user skill" > "$PROJ_CLEAN/.claude/skills/userwritten/SKILL.md"

# Agents: one managed (per-file marker), one user-authored
echo "managed agent" > "$PROJ_CLEAN/.claude/agents/tdd-implementer.md"
touch "$PROJ_CLEAN/.claude/agents/.tdd-implementer.pipeline-managed"
echo "user agent" > "$PROJ_CLEAN/.claude/agents/handwritten.md"

# Scripts: one matches pipeline manifest (managed), one does not (user)
echo "managed" > "$PROJ_CLEAN/.claude/scripts/spawn-claude.sh"
echo "user" > "$PROJ_CLEAN/.claude/scripts/custom.sh"

# Hooks: one matches manifest, one does not
echo "managed" > "$PROJ_CLEAN/.claude/hooks/log-tool-use.sh"
echo "user" > "$PROJ_CLEAN/.claude/hooks/custom-hook.sh"

STDERR_LOG="$WORKDIR/clean.stderr"
STDOUT_LOG="$WORKDIR/clean.stdout"
(cd "$PROJ_CLEAN" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "clean: exit 0"; else fail_msg "clean: exit $EXIT"; fi

inc
if [ ! -d "$PROJ_CLEAN/.claude-pipeline" ]; then
  pass_msg "clean: .claude-pipeline/ removed"
else
  fail_msg "clean: .claude-pipeline/ still present"
fi

inc
if [ ! -d "$PROJ_CLEAN/.claude/skills/run" ]; then
  pass_msg "clean: managed skill dir removed"
else
  fail_msg "clean: managed skill dir still present"
fi

inc
if [ -f "$PROJ_CLEAN/.claude/skills/userwritten/SKILL.md" ]; then
  pass_msg "clean: user-authored skill preserved"
else
  fail_msg "clean: user-authored skill was deleted"
fi

inc
if [ ! -f "$PROJ_CLEAN/.claude/agents/tdd-implementer.md" ] && \
   [ ! -f "$PROJ_CLEAN/.claude/agents/.tdd-implementer.pipeline-managed" ]; then
  pass_msg "clean: managed agent + marker removed"
else
  fail_msg "clean: managed agent or marker still present"
  ls -la "$PROJ_CLEAN/.claude/agents/" | sed 's/^/    /'
fi

inc
if [ -f "$PROJ_CLEAN/.claude/agents/handwritten.md" ]; then
  pass_msg "clean: user-authored agent preserved"
else
  fail_msg "clean: user-authored agent was deleted"
fi

inc
if [ ! -f "$PROJ_CLEAN/.claude/scripts/spawn-claude.sh" ]; then
  pass_msg "clean: managed script removed"
else
  fail_msg "clean: managed script still present"
fi

inc
if [ -f "$PROJ_CLEAN/.claude/scripts/custom.sh" ]; then
  pass_msg "clean: user-authored script preserved"
else
  fail_msg "clean: user-authored script was deleted"
fi

inc
if [ ! -f "$PROJ_CLEAN/.claude/hooks/log-tool-use.sh" ]; then
  pass_msg "clean: managed hook removed"
else
  fail_msg "clean: managed hook still present"
fi

inc
if [ -f "$PROJ_CLEAN/.claude/hooks/custom-hook.sh" ]; then
  pass_msg "clean: user-authored hook preserved"
else
  fail_msg "clean: user-authored hook was deleted"
fi

inc
if grep -qF 'Install the plugin: claude plugin install hts-collab-org/claude-pipeline' "$STDOUT_LOG"; then
  pass_msg "clean: install instructions printed to stdout"
else
  fail_msg "clean: install instructions missing from stdout"
  echo "    stdout:"
  sed 's/^/      /' "$STDOUT_LOG"
fi

# ---------------------------------------------------------------------------
# Test "partial": marker present but no .claude-pipeline/. Migration should
# still remove the marker + its agent and exit 0.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'partial': managed marker without .claude-pipeline/"

PROJ_PARTIAL="$WORKDIR/proj-partial"
mkdir -p "$PROJ_PARTIAL/.claude/agents"
echo "managed agent" > "$PROJ_PARTIAL/.claude/agents/tdd-implementer.md"
touch "$PROJ_PARTIAL/.claude/agents/.tdd-implementer.pipeline-managed"

STDERR_LOG="$WORKDIR/partial.stderr"
STDOUT_LOG="$WORKDIR/partial.stdout"
(cd "$PROJ_PARTIAL" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "partial: exit 0"; else fail_msg "partial: exit $EXIT"; fi

inc
if [ ! -f "$PROJ_PARTIAL/.claude/agents/tdd-implementer.md" ] && \
   [ ! -f "$PROJ_PARTIAL/.claude/agents/.tdd-implementer.pipeline-managed" ]; then
  pass_msg "partial: managed agent + marker removed"
else
  fail_msg "partial: managed agent or marker still present"
  ls -la "$PROJ_PARTIAL/.claude/agents/" | sed 's/^/    /'
fi

inc
if grep -qF 'Install the plugin: claude plugin install hts-collab-org/claude-pipeline' "$STDOUT_LOG"; then
  pass_msg "partial: install instructions printed"
else
  fail_msg "partial: install instructions missing"
fi

# ---------------------------------------------------------------------------
# Test "idempotent": after the "clean" run, re-running on the same $PROJ is
# a no-op (exit 0, stderr 'nothing to migrate', filesystem identical).
# ---------------------------------------------------------------------------
echo ""
echo "Test 'idempotent': second run on already-migrated project is a no-op"

BEFORE=$(cd "$PROJ_CLEAN" && find . -type f -o -type d | sort)
STDERR_LOG="$WORKDIR/idem.stderr"
STDOUT_LOG="$WORKDIR/idem.stdout"
(cd "$PROJ_CLEAN" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?
AFTER=$(cd "$PROJ_CLEAN" && find . -type f -o -type d | sort)

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "idempotent: exit 0"; else fail_msg "idempotent: exit $EXIT"; fi

inc
if [ "$BEFORE" = "$AFTER" ]; then
  pass_msg "idempotent: filesystem unchanged on second run"
else
  fail_msg "idempotent: filesystem changed on second run"
  diff <(echo "$BEFORE") <(echo "$AFTER") | sed 's/^/    /'
fi

inc
if grep -qi 'nothing to migrate' "$STDERR_LOG"; then
  pass_msg "idempotent: stderr mentions 'nothing to migrate'"
else
  fail_msg "idempotent: stderr missing 'nothing to migrate'"
  sed 's/^/      /' "$STDERR_LOG"
fi

# ---------------------------------------------------------------------------
# Test "settings injection": settings.json references pipeline hook basenames
# → report file written, settings.json untouched, stdout warning printed.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'settings injection': pipeline hook refs in settings.json reported"

PROJ_INJ="$WORKDIR/proj-inj"
mkdir -p "$PROJ_INJ/.claude-pipeline/hooks" "$PROJ_INJ/.claude"
touch "$PROJ_INJ/.claude-pipeline/hooks/log-tool-use.sh"
touch "$PROJ_INJ/.claude-pipeline/hooks/enforce-base-branch.sh"
cat > "$PROJ_INJ/.claude/settings.json" <<'EOF'
{
  "hooks": {
    "PostToolUse": [
      {"hooks": [{"type": "command", "command": ".claude/hooks/log-tool-use.sh"}]}
    ],
    "PreToolUse": [
      {"hooks": [{"type": "command", "command": ".claude/hooks/enforce-base-branch.sh"}]}
    ]
  }
}
EOF

SETTINGS_SHA_BEFORE=$(sha256sum "$PROJ_INJ/.claude/settings.json" | awk '{print $1}')

STDERR_LOG="$WORKDIR/inj.stderr"
STDOUT_LOG="$WORKDIR/inj.stdout"
(cd "$PROJ_INJ" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

SETTINGS_SHA_AFTER=$(sha256sum "$PROJ_INJ/.claude/settings.json" | awk '{print $1}')

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "inj: exit 0"; else fail_msg "inj: exit $EXIT"; fi

inc
if [ "$SETTINGS_SHA_BEFORE" = "$SETTINGS_SHA_AFTER" ]; then
  pass_msg "inj: settings.json byte-identical"
else
  fail_msg "inj: settings.json was modified"
fi

REPORT="$PROJ_INJ/.claude/settings.json.pipeline-migration-report.txt"
inc
if [ -f "$REPORT" ]; then
  pass_msg "inj: report file created"
else
  fail_msg "inj: report file missing"
fi

inc
if [ -f "$REPORT" ] && grep -qF 'log-tool-use.sh' "$REPORT" && grep -qF 'enforce-base-branch.sh' "$REPORT"; then
  pass_msg "inj: report mentions both hook basenames"
else
  fail_msg "inj: report missing one or both hook basenames"
  [ -f "$REPORT" ] && sed 's/^/      /' "$REPORT"
fi

inc
if [ -f "$REPORT" ] && grep -qF 'git apply .claude/migration-cleanup-settings.patch' "$REPORT"; then
  pass_msg "inj: report includes patch-apply guidance"
else
  fail_msg "inj: report missing patch-apply guidance"
fi

inc
if grep -qF 'Pipeline-injected entries detected in settings.json — see report.' "$STDOUT_LOG"; then
  pass_msg "inj: stdout warning printed"
else
  fail_msg "inj: stdout warning missing"
  sed 's/^/      /' "$STDOUT_LOG"
fi

# ---------------------------------------------------------------------------
# Test "settings clean": settings.json has no pipeline hook refs → no report,
# no warning. Mutation phase still runs (because .claude-pipeline/ exists).
# ---------------------------------------------------------------------------
echo ""
echo "Test 'settings clean': benign settings.json produces no report"

PROJ_CLEAN_S="$WORKDIR/proj-clean-s"
mkdir -p "$PROJ_CLEAN_S/.claude-pipeline/hooks" "$PROJ_CLEAN_S/.claude"
touch "$PROJ_CLEAN_S/.claude-pipeline/hooks/log-tool-use.sh"
echo '{"hooks": []}' > "$PROJ_CLEAN_S/.claude/settings.json"

STDERR_LOG="$WORKDIR/clean-s.stderr"
STDOUT_LOG="$WORKDIR/clean-s.stdout"
(cd "$PROJ_CLEAN_S" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "clean-s: exit 0"; else fail_msg "clean-s: exit $EXIT"; fi

inc
if [ ! -f "$PROJ_CLEAN_S/.claude/settings.json.pipeline-migration-report.txt" ]; then
  pass_msg "clean-s: no report file created"
else
  fail_msg "clean-s: spurious report file created"
fi

inc
if ! grep -qF 'Pipeline-injected entries detected in settings.json' "$STDOUT_LOG"; then
  pass_msg "clean-s: no spurious warning in stdout"
else
  fail_msg "clean-s: warning incorrectly emitted"
fi

# ---------------------------------------------------------------------------
# Test "settings injection w/o manifest": consumer manually removed
# .claude-pipeline/ but still has .claude/hooks/* references in settings.json.
# Path-fragment matching (".claude/hooks/") must still flag these so the user
# gets the advisory report.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'settings injection no-manifest': path-fragment detection without .claude-pipeline/"

PROJ_NOMAN="$WORKDIR/proj-noman"
mkdir -p "$PROJ_NOMAN/.claude"
cat > "$PROJ_NOMAN/.claude/settings.json" <<'EOF'
{
  "hooks": {
    "PostToolUse": [
      {"hooks": [{"type": "command", "command": ".claude/hooks/log-tool-use.sh"}]}
    ]
  }
}
EOF

STDERR_LOG="$WORKDIR/noman.stderr"
STDOUT_LOG="$WORKDIR/noman.stdout"
(cd "$PROJ_NOMAN" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG") || true

REPORT="$PROJ_NOMAN/.claude/settings.json.pipeline-migration-report.txt"
inc
if [ -f "$REPORT" ]; then
  pass_msg "noman: report file created via path-fragment detection"
else
  fail_msg "noman: no report despite .claude/hooks/ reference in settings.json"
fi

inc
if grep -qF 'Pipeline-injected entries detected in settings.json — see report.' "$STDOUT_LOG"; then
  pass_msg "noman: stdout warning printed"
else
  fail_msg "noman: stdout warning missing"
fi

# ---------------------------------------------------------------------------
# Test "claudemd integration": migrate-from-subtree.sh invokes the CLAUDE.md
# scanner and the resulting advisory report appears.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'claudemd integration': scanner is invoked from migrate-from-subtree.sh"

PROJ_INTG="$WORKDIR/proj-intg"
mkdir -p "$PROJ_INTG/.claude-pipeline/hooks"
touch "$PROJ_INTG/.claude-pipeline/install.sh"
touch "$PROJ_INTG/.claude-pipeline/hooks/log-tool-use.sh"
printf 'Run `bash .claude-pipeline/install.sh` to begin.\n' > "$PROJ_INTG/CLAUDE.md"

STDERR_LOG="$WORKDIR/intg.stderr"
STDOUT_LOG="$WORKDIR/intg.stdout"
(cd "$PROJ_INTG" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "intg: exit 0"; else fail_msg "intg: exit $EXIT"; fi

REPORT_INTG="$PROJ_INTG/.claude/migration-cleanup-report-claudemd.txt"
inc
if [ -f "$REPORT_INTG" ]; then
  pass_msg "intg: claudemd report exists"
else
  fail_msg "intg: claudemd report missing"
fi

inc
if [ -f "$REPORT_INTG" ] && grep -qF 'CLAUDE.md:' "$REPORT_INTG" \
   && grep -qF 'install.sh' "$REPORT_INTG"; then
  pass_msg "intg: report mentions CLAUDE.md path and install.sh"
else
  fail_msg "intg: report missing expected content"
  [ -f "$REPORT_INTG" ] && sed 's/^/    /' "$REPORT_INTG"
fi

# ---------------------------------------------------------------------------
# Test "settings patch: pipeline-only" — settings.json carries only pipeline
# hook entries. Script must emit .claude/migration-cleanup-settings.patch
# alongside the report. Patch must apply cleanly via `git apply` and yield
# valid JSON (empty hooks block) or remove the file entirely (with loud
# warning in the report). Source settings.json must remain byte-identical.
# Patch must be byte-stable across re-runs (idempotency).
# ---------------------------------------------------------------------------
echo ""
echo "Test 'settings patch: pipeline-only settings.json'"

PROJ_PATCH_PO="$WORKDIR/proj-patch-po"
mkdir -p "$PROJ_PATCH_PO/.claude-pipeline/hooks" "$PROJ_PATCH_PO/.claude"
touch "$PROJ_PATCH_PO/.claude-pipeline/hooks/log-tool-use.sh"
touch "$PROJ_PATCH_PO/.claude-pipeline/hooks/enforce-base-branch.sh"
cat > "$PROJ_PATCH_PO/.claude/settings.json" <<'EOF'
{
  "hooks": {
    "PostToolUse": [
      {"hooks": [{"type": "command", "command": ".claude/hooks/log-tool-use.sh"}]}
    ],
    "PreToolUse": [
      {"hooks": [{"type": "command", "command": ".claude/hooks/enforce-base-branch.sh"}]}
    ]
  }
}
EOF
(cd "$PROJ_PATCH_PO" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -q -m init)

PO_SETTINGS_SHA_BEFORE=$(sha256sum "$PROJ_PATCH_PO/.claude/settings.json" | awk '{print $1}')

STDERR_LOG="$WORKDIR/patch-po.stderr"
STDOUT_LOG="$WORKDIR/patch-po.stdout"
(cd "$PROJ_PATCH_PO" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG") || true

PATCH_PO="$PROJ_PATCH_PO/.claude/migration-cleanup-settings.patch"
REPORT_PO="$PROJ_PATCH_PO/.claude/settings.json.pipeline-migration-report.txt"

inc
if [ -f "$PATCH_PO" ]; then
  pass_msg "patch-po: patch file created"
else
  fail_msg "patch-po: patch file missing"
fi

inc
if [ -f "$PATCH_PO" ] && (cd "$PROJ_PATCH_PO" && git apply --check .claude/migration-cleanup-settings.patch) 2>/dev/null; then
  pass_msg "patch-po: git apply --check clean"
else
  fail_msg "patch-po: git apply --check failed"
fi

inc
PO_SETTINGS_SHA_AFTER=$(sha256sum "$PROJ_PATCH_PO/.claude/settings.json" 2>/dev/null | awk '{print $1}')
if [ "$PO_SETTINGS_SHA_BEFORE" = "$PO_SETTINGS_SHA_AFTER" ]; then
  pass_msg "patch-po: source settings.json byte-identical pre/post"
else
  fail_msg "patch-po: source settings.json was modified"
fi

inc
if [ -f "$PATCH_PO" ]; then
  PO_COPY="$WORKDIR/po-copy"
  cp -r "$PROJ_PATCH_PO" "$PO_COPY"
  if (cd "$PO_COPY" && git apply .claude/migration-cleanup-settings.patch) 2>/dev/null; then
    if [ ! -f "$PO_COPY/.claude/settings.json" ]; then
      if grep -qF '+++ /dev/null' "$PATCH_PO" && grep -qiF 'functionally empty' "$REPORT_PO"; then
        pass_msg "patch-po: deletion-form patch + loud warning"
      else
        fail_msg "patch-po: file removed but missing /dev/null marker or warning"
      fi
    elif jq -e '(.hooks // {}) | to_entries | all(.value | length == 0)' "$PO_COPY/.claude/settings.json" >/dev/null 2>&1; then
      pass_msg "patch-po: post-patch JSON valid with empty hooks"
    else
      fail_msg "patch-po: post-patch JSON invalid or hooks not empty"
    fi
  else
    fail_msg "patch-po: post-patch apply failed in copy"
  fi
else
  fail_msg "patch-po: cannot validate post-patch state (no patch)"
fi

inc
if [ -f "$REPORT_PO" ] && grep -qF 'migration-cleanup-settings.patch' "$REPORT_PO"; then
  pass_msg "patch-po: report references the patch file"
else
  fail_msg "patch-po: report missing patch reference"
fi

inc
if [ -f "$PATCH_PO" ]; then
  PO_PATCH_SHA_1=$(sha256sum "$PATCH_PO" | awk '{print $1}')
  (cd "$PROJ_PATCH_PO" && bash "$MIGRATE_SH" >/dev/null 2>&1) || true
  PO_PATCH_SHA_2=$(sha256sum "$PATCH_PO" 2>/dev/null | awk '{print $1}')
  if [ "$PO_PATCH_SHA_1" = "$PO_PATCH_SHA_2" ]; then
    pass_msg "patch-po: patch byte-stable across re-runs"
  else
    fail_msg "patch-po: patch differs across re-runs"
  fi
else
  fail_msg "patch-po: cannot test idempotency (no patch)"
fi

# ---------------------------------------------------------------------------
# Test "settings patch: mixed" — settings.json mixes pipeline + consumer hooks
# plus a top-level env block. Patch must preserve consumer entries and the
# env block; only the pipeline hook reference is removed.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'settings patch: mixed pipeline + consumer hooks preserved'"

PROJ_PATCH_MX="$WORKDIR/proj-patch-mx"
mkdir -p "$PROJ_PATCH_MX/.claude-pipeline/hooks" "$PROJ_PATCH_MX/.claude"
touch "$PROJ_PATCH_MX/.claude-pipeline/hooks/log-tool-use.sh"
cat > "$PROJ_PATCH_MX/.claude/settings.json" <<'EOF'
{
  "hooks": {
    "PostToolUse": [
      {"hooks": [{"type": "command", "command": ".claude/hooks/log-tool-use.sh"}]},
      {"hooks": [{"type": "command", "command": ".claude/hooks/my-custom-hook.sh"}]}
    ]
  },
  "env": {"MY_VAR": "foo"}
}
EOF
(cd "$PROJ_PATCH_MX" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -q -m init)

MX_SHA_BEFORE=$(sha256sum "$PROJ_PATCH_MX/.claude/settings.json" | awk '{print $1}')
STDERR_LOG="$WORKDIR/patch-mx.stderr"
STDOUT_LOG="$WORKDIR/patch-mx.stdout"
(cd "$PROJ_PATCH_MX" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG") || true

PATCH_MX="$PROJ_PATCH_MX/.claude/migration-cleanup-settings.patch"
REPORT_MX="$PROJ_PATCH_MX/.claude/settings.json.pipeline-migration-report.txt"

inc
if [ -f "$PATCH_MX" ]; then pass_msg "patch-mx: patch file created"; else fail_msg "patch-mx: patch file missing"; fi

inc
if [ -f "$PATCH_MX" ] && (cd "$PROJ_PATCH_MX" && git apply --check .claude/migration-cleanup-settings.patch) 2>/dev/null; then
  pass_msg "patch-mx: git apply --check clean"
else
  fail_msg "patch-mx: git apply --check failed"
fi

inc
MX_SHA_AFTER=$(sha256sum "$PROJ_PATCH_MX/.claude/settings.json" 2>/dev/null | awk '{print $1}')
if [ "$MX_SHA_BEFORE" = "$MX_SHA_AFTER" ]; then
  pass_msg "patch-mx: source settings.json byte-identical pre/post"
else
  fail_msg "patch-mx: source settings.json was modified"
fi

inc
if [ -f "$PATCH_MX" ]; then
  MX_COPY="$WORKDIR/mx-copy"
  cp -r "$PROJ_PATCH_MX" "$MX_COPY"
  if (cd "$MX_COPY" && git apply .claude/migration-cleanup-settings.patch) 2>/dev/null \
     && jq -e . "$MX_COPY/.claude/settings.json" >/dev/null 2>&1 \
     && jq -e '.env.MY_VAR == "foo"' "$MX_COPY/.claude/settings.json" >/dev/null \
     && jq -e '[..|.command? // empty] | any(. == ".claude/hooks/my-custom-hook.sh")' "$MX_COPY/.claude/settings.json" >/dev/null \
     && ! grep -qF 'log-tool-use.sh' "$MX_COPY/.claude/settings.json"; then
    pass_msg "patch-mx: post-patch JSON valid, consumer hook + env preserved, pipeline hook removed"
  else
    fail_msg "patch-mx: post-patch JSON did not match expected shape"
    [ -f "$MX_COPY/.claude/settings.json" ] && sed 's/^/      /' "$MX_COPY/.claude/settings.json"
  fi
else
  fail_msg "patch-mx: cannot validate post-patch (no patch)"
fi

inc
if [ -f "$REPORT_MX" ] && ! grep -qiF 'functionally empty' "$REPORT_MX"; then
  pass_msg "patch-mx: no spurious functionally-empty warning"
else
  fail_msg "patch-mx: spurious functionally-empty warning OR report missing"
fi

# ---------------------------------------------------------------------------
# Test "settings patch: no-manifest" — consumer removed .claude-pipeline/ but
# settings.json still has path-fragment refs. Patch must still be emitted.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'settings patch: no-manifest, path-fragment-only injection traces still produces patch'"

PROJ_PATCH_NM="$WORKDIR/proj-patch-nm"
mkdir -p "$PROJ_PATCH_NM/.claude"
cat > "$PROJ_PATCH_NM/.claude/settings.json" <<'EOF'
{
  "hooks": {
    "PostToolUse": [
      {"hooks": [{"type": "command", "command": ".claude/hooks/log-tool-use.sh"}]}
    ]
  }
}
EOF
(cd "$PROJ_PATCH_NM" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -q -m init)

NM_SHA_BEFORE=$(sha256sum "$PROJ_PATCH_NM/.claude/settings.json" | awk '{print $1}')
STDERR_LOG="$WORKDIR/patch-nm.stderr"
STDOUT_LOG="$WORKDIR/patch-nm.stdout"
(cd "$PROJ_PATCH_NM" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG") || true

PATCH_NM="$PROJ_PATCH_NM/.claude/migration-cleanup-settings.patch"

inc
if [ -f "$PATCH_NM" ]; then pass_msg "patch-nm: patch file created"; else fail_msg "patch-nm: patch file missing"; fi

inc
if [ -f "$PATCH_NM" ] && (cd "$PROJ_PATCH_NM" && git apply --check .claude/migration-cleanup-settings.patch) 2>/dev/null; then
  pass_msg "patch-nm: git apply --check clean"
else
  fail_msg "patch-nm: git apply --check failed"
fi

inc
if [ -f "$PATCH_NM" ]; then
  NM_COPY="$WORKDIR/nm-copy"
  cp -r "$PROJ_PATCH_NM" "$NM_COPY"
  if (cd "$NM_COPY" && git apply .claude/migration-cleanup-settings.patch) 2>/dev/null; then
    if [ ! -f "$NM_COPY/.claude/settings.json" ]; then
      pass_msg "patch-nm: post-patch file removed (functionally empty)"
    elif jq -e . "$NM_COPY/.claude/settings.json" >/dev/null 2>&1; then
      pass_msg "patch-nm: post-patch JSON valid"
    else
      fail_msg "patch-nm: post-patch JSON invalid"
    fi
  else
    fail_msg "patch-nm: post-patch apply failed in copy"
  fi
else
  fail_msg "patch-nm: cannot validate post-patch (no patch)"
fi

inc
NM_SHA_AFTER=$(sha256sum "$PROJ_PATCH_NM/.claude/settings.json" 2>/dev/null | awk '{print $1}')
if [ "$NM_SHA_BEFORE" = "$NM_SHA_AFTER" ]; then
  pass_msg "patch-nm: source settings.json byte-identical pre/post"
else
  fail_msg "patch-nm: source settings.json was modified"
fi

# ---------------------------------------------------------------------------
# Test "settings patch: clean" — settings.json has no pipeline refs and the
# .claude-pipeline/ manifest exists (mutation phase still runs). Patch must
# NOT be emitted; report must NOT be emitted.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'settings patch: clean settings.json produces no patch'"

PROJ_PATCH_CL="$WORKDIR/proj-patch-cl"
mkdir -p "$PROJ_PATCH_CL/.claude-pipeline/hooks" "$PROJ_PATCH_CL/.claude"
touch "$PROJ_PATCH_CL/.claude-pipeline/hooks/log-tool-use.sh"
cat > "$PROJ_PATCH_CL/.claude/settings.json" <<'EOF'
{"hooks": {"PostToolUse": [{"hooks": [{"type": "command", "command": "scripts/my-custom-hook.sh"}]}]}}
EOF

STDERR_LOG="$WORKDIR/patch-cl.stderr"
STDOUT_LOG="$WORKDIR/patch-cl.stdout"
(cd "$PROJ_PATCH_CL" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG")
CL_EXIT=$?

inc
if [ "$CL_EXIT" -eq 0 ]; then pass_msg "patch-cl: exit 0"; else fail_msg "patch-cl: exit $CL_EXIT"; fi

inc
if [ ! -f "$PROJ_PATCH_CL/.claude/migration-cleanup-settings.patch" ]; then
  pass_msg "patch-cl: no patch file (clean settings)"
else
  fail_msg "patch-cl: spurious patch emitted"
fi

inc
if [ ! -f "$PROJ_PATCH_CL/.claude/settings.json.pipeline-migration-report.txt" ]; then
  pass_msg "patch-cl: no advisory report (clean settings)"
else
  fail_msg "patch-cl: spurious report emitted"
fi

# ---------------------------------------------------------------------------
# Test "settings patch: functionally-empty" — settings.json contains ONLY the
# pipeline hook entry. After patch, the file becomes functionally empty so
# the script must emit a loud WARNING in the report and on stdout.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'settings patch: functionally-empty result emits loud warning'"

PROJ_PATCH_FE="$WORKDIR/proj-patch-fe"
mkdir -p "$PROJ_PATCH_FE/.claude-pipeline/hooks" "$PROJ_PATCH_FE/.claude"
touch "$PROJ_PATCH_FE/.claude-pipeline/hooks/log-tool-use.sh"
cat > "$PROJ_PATCH_FE/.claude/settings.json" <<'EOF'
{
  "hooks": {
    "PostToolUse": [
      {"hooks": [{"type": "command", "command": ".claude/hooks/log-tool-use.sh"}]}
    ]
  }
}
EOF
(cd "$PROJ_PATCH_FE" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -q -m init)

STDERR_LOG="$WORKDIR/patch-fe.stderr"
STDOUT_LOG="$WORKDIR/patch-fe.stdout"
(cd "$PROJ_PATCH_FE" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG") || true

PATCH_FE="$PROJ_PATCH_FE/.claude/migration-cleanup-settings.patch"
REPORT_FE="$PROJ_PATCH_FE/.claude/settings.json.pipeline-migration-report.txt"

inc
if [ -f "$PATCH_FE" ]; then pass_msg "patch-fe: patch file created"; else fail_msg "patch-fe: patch file missing"; fi

inc
if [ -f "$REPORT_FE" ] && grep -qF 'WARNING: applying this patch will leave .claude/settings.json functionally empty' "$REPORT_FE"; then
  pass_msg "patch-fe: report contains loud functionally-empty warning"
else
  fail_msg "patch-fe: loud warning missing from report"
fi

inc
if grep -qE '^WARNING:.*functionally empty' "$STDOUT_LOG"; then
  pass_msg "patch-fe: stdout warning printed"
else
  fail_msg "patch-fe: loud warning missing from stdout"
fi

inc
if [ -f "$PATCH_FE" ]; then
  FE_COPY="$WORKDIR/fe-copy"
  cp -r "$PROJ_PATCH_FE" "$FE_COPY"
  if (cd "$FE_COPY" && git apply .claude/migration-cleanup-settings.patch) 2>/dev/null; then
    if [ ! -f "$FE_COPY/.claude/settings.json" ]; then
      pass_msg "patch-fe: post-patch removes file (deletion form)"
    elif jq -e '. == {}' "$FE_COPY/.claude/settings.json" >/dev/null 2>&1; then
      pass_msg "patch-fe: post-patch leaves empty object"
    else
      fail_msg "patch-fe: post-patch unexpected shape"
    fi
  else
    fail_msg "patch-fe: post-patch apply failed"
  fi
else
  fail_msg "patch-fe: cannot validate post-patch (no patch)"
fi

# ---------------------------------------------------------------------------
# Doc-smoke: migration-from-subtree.md and README.md must mention the patch.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'doc smoke: migration guide + README reference the settings patch'"

DOC_GUIDE="$SCRIPT_DIR/../docs/migration-from-subtree.md"
DOC_README="$SCRIPT_DIR/../README.md"

inc
if grep -qF 'migration-cleanup-settings.patch' "$DOC_GUIDE"; then
  pass_msg "doc: migration guide mentions migration-cleanup-settings.patch"
else
  fail_msg "doc: migration guide missing migration-cleanup-settings.patch"
fi

inc
if grep -qF 'git apply .claude/migration-cleanup-settings.patch' "$DOC_GUIDE"; then
  pass_msg "doc: migration guide shows the git apply command"
else
  fail_msg "doc: migration guide missing git apply command"
fi

# README no longer references the settings.json patch directly — the
# subtree-migration tail was retired from README.md by #397 in favour of a
# "Where to look" mini-index pointing readers at docs/migration-from-subtree.md
# (which retains the patch instructions).

# ---------------------------------------------------------------------------
# Test "plugin-root self-resolve": when CLAUDE_PLUGIN_ROOT is unset, the
# script must self-resolve to the highest-version dir under
# $HOME/.claude/plugins/cache/claude-pipeline/pipeline/ and log the resolution
# to stderr. Project has only an unmarkered .claude/skills/run/SKILL.md so no
# removal happens; we are validating resolution + preservation only.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'plugin-root self-resolve': resolves from fake HOME cache when env var unset"

PROJ_RESOLVE="$WORKDIR/proj-resolve"
mkdir -p "$PROJ_RESOLVE/.claude/skills/run"
echo "consumer skill" > "$PROJ_RESOLVE/.claude/skills/run/SKILL.md"

FAKE_HOME="$WORKDIR/fake-home"
FAKE_CACHE="$FAKE_HOME/.claude/plugins/cache/claude-pipeline/pipeline/0.4.0"
mkdir -p "$FAKE_CACHE/skills/run" "$FAKE_CACHE/agents"
echo "plugin skill" > "$FAKE_CACHE/skills/run/SKILL.md"
echo "plugin agent" > "$FAKE_CACHE/agents/tdd-implementer.md"

STDERR_LOG="$WORKDIR/resolve.stderr"
STDOUT_LOG="$WORKDIR/resolve.stdout"
(cd "$PROJ_RESOLVE" && env -u CLAUDE_PLUGIN_ROOT HOME="$FAKE_HOME" bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG") || true

inc
if grep -qF '[migrate] resolved CLAUDE_PLUGIN_ROOT=' "$STDERR_LOG"; then
  pass_msg "resolve: stderr logs resolved CLAUDE_PLUGIN_ROOT path"
else
  fail_msg "resolve: stderr missing [migrate] resolved CLAUDE_PLUGIN_ROOT= line"
  sed 's/^/      /' "$STDERR_LOG"
fi

inc
if [ -f "$PROJ_RESOLVE/.claude/skills/run/SKILL.md" ]; then
  pass_msg "resolve: consumer skill preserved (no mutation in resolve-only test)"
else
  fail_msg "resolve: consumer skill was deleted"
fi

# ---------------------------------------------------------------------------
# Test "argv flags": --dry-run / --assume-yes / --assume-no are accepted and
# do not error out the script. --dry-run must not delete anything that a
# normal run would delete.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'argv flags: --dry-run / --assume-yes / --assume-no accepted'"

PROJ_FLAGS="$WORKDIR/proj-flags"
mkdir -p "$PROJ_FLAGS/.claude/agents"
echo "managed agent" > "$PROJ_FLAGS/.claude/agents/tdd-implementer.md"
touch "$PROJ_FLAGS/.claude/agents/.tdd-implementer.pipeline-managed"

# Snapshot for --dry-run preservation assertion
cp -r "$PROJ_FLAGS" "$WORKDIR/proj-flags-snap"

STDERR_LOG="$WORKDIR/flags.stderr"
STDOUT_LOG="$WORKDIR/flags.stdout"
(cd "$PROJ_FLAGS" && bash "$MIGRATE_SH" --dry-run >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "flags: --dry-run exit 0"; else fail_msg "flags: --dry-run exit $EXIT"; fi

inc
if [ -f "$PROJ_FLAGS/.claude/agents/tdd-implementer.md" ] && \
   [ -f "$PROJ_FLAGS/.claude/agents/.tdd-implementer.pipeline-managed" ]; then
  pass_msg "flags: --dry-run did not mutate filesystem"
else
  fail_msg "flags: --dry-run unexpectedly deleted managed agent or marker"
fi

# --assume-yes (no basename-match candidates here; just argv acceptance)
PROJ_AY_NOOP="$WORKDIR/proj-ay-noop"
mkdir -p "$PROJ_AY_NOOP"
(cd "$PROJ_AY_NOOP" && bash "$MIGRATE_SH" --assume-yes >/dev/null 2>"$WORKDIR/ay-noop.stderr")
EXIT=$?
inc
if [ "$EXIT" -eq 0 ]; then pass_msg "flags: --assume-yes exit 0"; else fail_msg "flags: --assume-yes exit $EXIT"; fi

# --assume-no
PROJ_AN_NOOP="$WORKDIR/proj-an-noop"
mkdir -p "$PROJ_AN_NOOP"
(cd "$PROJ_AN_NOOP" && bash "$MIGRATE_SH" --assume-no >/dev/null 2>"$WORKDIR/an-noop.stderr")
EXIT=$?
inc
if [ "$EXIT" -eq 0 ]; then pass_msg "flags: --assume-no exit 0"; else fail_msg "flags: --assume-no exit $EXIT"; fi

# Unknown flag should exit non-zero
PROJ_BAD="$WORKDIR/proj-bad"
mkdir -p "$PROJ_BAD"
(cd "$PROJ_BAD" && bash "$MIGRATE_SH" --no-such-flag >/dev/null 2>"$WORKDIR/bad.stderr") && EXIT=0 || EXIT=$?
inc
if [ "$EXIT" -ne 0 ]; then pass_msg "flags: unknown flag rejected (exit $EXIT)"; else fail_msg "flags: unknown flag accepted"; fi

# ---------------------------------------------------------------------------
# Test "basename-match: skills" — consumer .claude/skills/<name>/SKILL.md
# whose <name> matches a plugin-shipped skill is flagged as a basename-match
# candidate in --dry-run. Skills NOT in the plugin manifest are preserved
# (never flagged).
# ---------------------------------------------------------------------------
echo ""
echo "Test 'basename-match: skill duplicates flagged, consumer-authored preserved'"

PROJ_BNM_SKILLS="$WORKDIR/proj-bnm-skills"
mkdir -p "$PROJ_BNM_SKILLS/.claude/skills/run" \
         "$PROJ_BNM_SKILLS/.claude/skills/plan-issue" \
         "$PROJ_BNM_SKILLS/.claude/skills/myteam-helper" \
         "$PROJ_BNM_SKILLS/.claude/skills/userwritten"
echo "x" > "$PROJ_BNM_SKILLS/.claude/skills/run/SKILL.md"
echo "x" > "$PROJ_BNM_SKILLS/.claude/skills/plan-issue/SKILL.md"
echo "x" > "$PROJ_BNM_SKILLS/.claude/skills/myteam-helper/SKILL.md"
echo "x" > "$PROJ_BNM_SKILLS/.claude/skills/userwritten/SKILL.md"

# Stage a plugin cache with skills "run" and "plan-issue" (and "classify-issue"
# as an unused plugin skill to prove we don't false-positive on it).
BNM_CACHE="$WORKDIR/bnm-home/.claude/plugins/cache/claude-pipeline/pipeline/0.4.0"
mkdir -p "$BNM_CACHE/skills/run" "$BNM_CACHE/skills/plan-issue" "$BNM_CACHE/skills/classify-issue"
touch "$BNM_CACHE/skills/run/SKILL.md" "$BNM_CACHE/skills/plan-issue/SKILL.md" "$BNM_CACHE/skills/classify-issue/SKILL.md"

STDERR_LOG="$WORKDIR/bnm-skills.stderr"
STDOUT_LOG="$WORKDIR/bnm-skills.stdout"
(cd "$PROJ_BNM_SKILLS" && env -u CLAUDE_PLUGIN_ROOT HOME="$WORKDIR/bnm-home" \
   bash "$MIGRATE_SH" --dry-run >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "bnm-skills: exit 0"; else fail_msg "bnm-skills: exit $EXIT"; fi

inc
if grep -qF '[dry-run] would-remove (basename-match): .claude/skills/run' "$STDOUT_LOG"; then
  pass_msg "bnm-skills: 'run' flagged as basename-match"
else
  fail_msg "bnm-skills: 'run' not flagged"
  sed 's/^/      /' "$STDOUT_LOG"
fi

inc
if grep -qF '[dry-run] would-remove (basename-match): .claude/skills/plan-issue' "$STDOUT_LOG"; then
  pass_msg "bnm-skills: 'plan-issue' flagged as basename-match"
else
  fail_msg "bnm-skills: 'plan-issue' not flagged"
fi

inc
if ! grep -qF 'myteam-helper' "$STDOUT_LOG" && ! grep -qF 'userwritten' "$STDOUT_LOG"; then
  pass_msg "bnm-skills: consumer-authored skills not flagged"
else
  fail_msg "bnm-skills: consumer-authored skill incorrectly flagged"
  sed 's/^/      /' "$STDOUT_LOG"
fi

inc
if [ -f "$PROJ_BNM_SKILLS/.claude/skills/run/SKILL.md" ]; then
  pass_msg "bnm-skills: dry-run preserved files"
else
  fail_msg "bnm-skills: dry-run mutated filesystem"
fi

# ---------------------------------------------------------------------------
# Test "basename-match: agents" — same logic for .claude/agents/<name>.md
# ---------------------------------------------------------------------------
echo ""
echo "Test 'basename-match: agent duplicate flagged'"

PROJ_BNM_AGENTS="$WORKDIR/proj-bnm-agents"
mkdir -p "$PROJ_BNM_AGENTS/.claude/agents"
echo "x" > "$PROJ_BNM_AGENTS/.claude/agents/tdd-implementer.md"
echo "x" > "$PROJ_BNM_AGENTS/.claude/agents/handwritten.md"

BNM_AGENT_CACHE="$WORKDIR/bnm-agent-home/.claude/plugins/cache/claude-pipeline/pipeline/0.4.0"
mkdir -p "$BNM_AGENT_CACHE/skills" "$BNM_AGENT_CACHE/agents"
touch "$BNM_AGENT_CACHE/agents/tdd-implementer.md"

STDERR_LOG="$WORKDIR/bnm-agents.stderr"
STDOUT_LOG="$WORKDIR/bnm-agents.stdout"
(cd "$PROJ_BNM_AGENTS" && env -u CLAUDE_PLUGIN_ROOT HOME="$WORKDIR/bnm-agent-home" \
   bash "$MIGRATE_SH" --dry-run >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "bnm-agents: exit 0"; else fail_msg "bnm-agents: exit $EXIT"; fi

inc
if grep -qF '[dry-run] would-remove (basename-match): .claude/agents/tdd-implementer.md' "$STDOUT_LOG"; then
  pass_msg "bnm-agents: 'tdd-implementer.md' flagged"
else
  fail_msg "bnm-agents: 'tdd-implementer.md' not flagged"
  sed 's/^/      /' "$STDOUT_LOG"
fi

inc
if ! grep -qF 'handwritten' "$STDOUT_LOG"; then
  pass_msg "bnm-agents: consumer-authored agent not flagged"
else
  fail_msg "bnm-agents: consumer-authored agent incorrectly flagged"
fi

# ---------------------------------------------------------------------------
# Test "interactive prompt: y deletes, n preserves" — without --assume-*, the
# script asks the operator per candidate. "y" removes the directory; "n"
# preserves it.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'interactive prompt: y deletes, n preserves'"

PROJ_PROMPT_Y="$WORKDIR/proj-prompt-y"
mkdir -p "$PROJ_PROMPT_Y/.claude/skills/run"
echo "x" > "$PROJ_PROMPT_Y/.claude/skills/run/SKILL.md"

PROMPT_CACHE="$WORKDIR/prompt-home/.claude/plugins/cache/claude-pipeline/pipeline/0.4.0"
mkdir -p "$PROMPT_CACHE/skills/run"
touch "$PROMPT_CACHE/skills/run/SKILL.md"

STDERR_LOG="$WORKDIR/prompt-y.stderr"
STDOUT_LOG="$WORKDIR/prompt-y.stdout"
(cd "$PROJ_PROMPT_Y" && env -u CLAUDE_PLUGIN_ROOT HOME="$WORKDIR/prompt-home" \
   bash "$MIGRATE_SH" <<<'y' >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "prompt-y: exit 0"; else fail_msg "prompt-y: exit $EXIT"; fi

inc
if [ ! -d "$PROJ_PROMPT_Y/.claude/skills/run" ]; then
  pass_msg "prompt-y: 'y' answer removed the skill dir"
else
  fail_msg "prompt-y: skill dir still present after 'y' answer"
fi

PROJ_PROMPT_N="$WORKDIR/proj-prompt-n"
mkdir -p "$PROJ_PROMPT_N/.claude/skills/run"
echo "x" > "$PROJ_PROMPT_N/.claude/skills/run/SKILL.md"

STDERR_LOG="$WORKDIR/prompt-n.stderr"
STDOUT_LOG="$WORKDIR/prompt-n.stdout"
(cd "$PROJ_PROMPT_N" && env -u CLAUDE_PLUGIN_ROOT HOME="$WORKDIR/prompt-home" \
   bash "$MIGRATE_SH" <<<'n' >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "prompt-n: exit 0"; else fail_msg "prompt-n: exit $EXIT"; fi

inc
if [ -f "$PROJ_PROMPT_N/.claude/skills/run/SKILL.md" ]; then
  pass_msg "prompt-n: 'n' answer preserved the skill"
else
  fail_msg "prompt-n: skill was deleted despite 'n' answer"
fi

# ---------------------------------------------------------------------------
# Test "--assume-yes: removes every basename-match without prompting"
# ---------------------------------------------------------------------------
echo ""
echo "Test '--assume-yes: removes every basename-match without prompting'"

PROJ_AY="$WORKDIR/proj-ay"
mkdir -p "$PROJ_AY/.claude/skills/run" \
         "$PROJ_AY/.claude/skills/plan-issue" \
         "$PROJ_AY/.claude/skills/myteam-helper" \
         "$PROJ_AY/.claude/agents"
echo "x" > "$PROJ_AY/.claude/skills/run/SKILL.md"
echo "x" > "$PROJ_AY/.claude/skills/plan-issue/SKILL.md"
echo "x" > "$PROJ_AY/.claude/skills/myteam-helper/SKILL.md"
echo "x" > "$PROJ_AY/.claude/agents/tdd-implementer.md"
echo "x" > "$PROJ_AY/.claude/agents/handwritten.md"

AY_CACHE="$WORKDIR/ay-home/.claude/plugins/cache/claude-pipeline/pipeline/0.4.0"
mkdir -p "$AY_CACHE/skills/run" "$AY_CACHE/skills/plan-issue" "$AY_CACHE/agents"
touch "$AY_CACHE/skills/run/SKILL.md" "$AY_CACHE/skills/plan-issue/SKILL.md" \
      "$AY_CACHE/agents/tdd-implementer.md"

STDERR_LOG="$WORKDIR/ay.stderr"
STDOUT_LOG="$WORKDIR/ay.stdout"
(cd "$PROJ_AY" && env -u CLAUDE_PLUGIN_ROOT HOME="$WORKDIR/ay-home" \
   bash "$MIGRATE_SH" --assume-yes </dev/null >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "ay: exit 0"; else fail_msg "ay: exit $EXIT"; fi

inc
if [ ! -d "$PROJ_AY/.claude/skills/run" ] && [ ! -d "$PROJ_AY/.claude/skills/plan-issue" ]; then
  pass_msg "ay: plugin-shipped skills removed"
else
  fail_msg "ay: plugin-shipped skills still present"
fi

inc
if [ ! -f "$PROJ_AY/.claude/agents/tdd-implementer.md" ]; then
  pass_msg "ay: plugin-shipped agent removed"
else
  fail_msg "ay: plugin-shipped agent still present"
fi

inc
if [ -f "$PROJ_AY/.claude/skills/myteam-helper/SKILL.md" ] && \
   [ -f "$PROJ_AY/.claude/agents/handwritten.md" ]; then
  pass_msg "ay: consumer-authored skill + agent preserved"
else
  fail_msg "ay: consumer-authored files were deleted"
fi

inc
if ! grep -qF 'remove unmarkered duplicate' "$STDOUT_LOG" \
   && ! grep -qF 'remove unmarkered duplicate' "$STDERR_LOG"; then
  pass_msg "ay: no interactive prompt printed"
else
  fail_msg "ay: prompt text leaked despite --assume-yes"
fi

# ---------------------------------------------------------------------------
# Test "--assume-no: preserves every basename-match"
# ---------------------------------------------------------------------------
echo ""
echo "Test '--assume-no: preserves every basename-match (recovery for unsure operator)'"

PROJ_AN="$WORKDIR/proj-an"
mkdir -p "$PROJ_AN/.claude/skills/run" \
         "$PROJ_AN/.claude/skills/plan-issue" \
         "$PROJ_AN/.claude/agents"
echo "x" > "$PROJ_AN/.claude/skills/run/SKILL.md"
echo "x" > "$PROJ_AN/.claude/skills/plan-issue/SKILL.md"
echo "x" > "$PROJ_AN/.claude/agents/tdd-implementer.md"

STDERR_LOG="$WORKDIR/an.stderr"
STDOUT_LOG="$WORKDIR/an.stdout"
(cd "$PROJ_AN" && env -u CLAUDE_PLUGIN_ROOT HOME="$WORKDIR/ay-home" \
   bash "$MIGRATE_SH" --assume-no </dev/null >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "an: exit 0"; else fail_msg "an: exit $EXIT"; fi

inc
if [ -f "$PROJ_AN/.claude/skills/run/SKILL.md" ] \
   && [ -f "$PROJ_AN/.claude/skills/plan-issue/SKILL.md" ] \
   && [ -f "$PROJ_AN/.claude/agents/tdd-implementer.md" ]; then
  pass_msg "an: every basename-match preserved"
else
  fail_msg "an: some basename-match files were deleted"
fi

# ---------------------------------------------------------------------------
# Test "consumer-authored skill never flagged" — guarantee that a skill name
# absent from the plugin manifest is never proposed for removal.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'consumer-authored skill never flagged'"

PROJ_CA="$WORKDIR/proj-ca"
mkdir -p "$PROJ_CA/.claude/skills/myteam-helper"
echo "x" > "$PROJ_CA/.claude/skills/myteam-helper/SKILL.md"

STDERR_LOG="$WORKDIR/ca.stderr"
STDOUT_LOG="$WORKDIR/ca.stdout"
(cd "$PROJ_CA" && env -u CLAUDE_PLUGIN_ROOT HOME="$WORKDIR/ay-home" \
   bash "$MIGRATE_SH" </dev/null >"$STDOUT_LOG" 2>"$STDERR_LOG")
EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "ca: exit 0"; else fail_msg "ca: exit $EXIT"; fi

inc
if grep -qiF 'nothing to migrate' "$STDERR_LOG"; then
  pass_msg "ca: 'nothing to migrate' (consumer-authored skill ignored)"
else
  fail_msg "ca: script did not short-circuit on consumer-authored-only project"
  sed 's/^/      stderr: /' "$STDERR_LOG"
  sed 's/^/      stdout: /' "$STDOUT_LOG"
fi

inc
if [ -f "$PROJ_CA/.claude/skills/myteam-helper/SKILL.md" ]; then
  pass_msg "ca: consumer-authored skill preserved"
else
  fail_msg "ca: consumer-authored skill was deleted"
fi

# ---------------------------------------------------------------------------
# Doc-smoke: doctor SKILL.md and migration guide cross-reference the new
# basename-match recovery flow.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'doc smoke: doctor + migration guide cross-reference basename-match recovery'"

DOCTOR_SKILL="$SCRIPT_DIR/../skills/doctor/SKILL.md"

inc
if grep -qF -- '--dry-run' "$DOCTOR_SKILL"; then
  pass_msg "doc: doctor SKILL.md cross-references migrate --dry-run"
else
  fail_msg "doc: doctor SKILL.md missing migrate --dry-run cross-reference"
fi

inc
if grep -qF 'basename-match' "$DOC_GUIDE"; then
  pass_msg "doc: migration guide describes basename-match recovery"
else
  fail_msg "doc: migration guide missing basename-match recovery section"
fi

inc
if grep -qF -- '--dry-run' "$DOC_GUIDE"; then
  pass_msg "doc: migration guide mentions --dry-run"
else
  fail_msg "doc: migration guide missing --dry-run mention"
fi

# ---------------------------------------------------------------------------
# Test "ref-scan: advisory listing referenced removed scripts" — when a
# consumer's CLAUDE.md references a managed script that the migration is
# about to delete, the script emits a NOTE block listing the dangling refs
# before performing the deletion. Default behavior (delete-on-match) is
# unchanged.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'ref-scan: advisory listing referenced removed scripts'"

PROJ_REF="$WORKDIR/proj-ref"
mkdir -p "$PROJ_REF/.claude-pipeline/scripts" "$PROJ_REF/.claude/scripts"
touch "$PROJ_REF/.claude-pipeline/scripts/spawn-claude.sh.template"
echo "managed" > "$PROJ_REF/.claude/scripts/spawn-claude.sh"
cat > "$PROJ_REF/CLAUDE.md" <<'EOF'
# Project

bash .claude/scripts/spawn-claude.sh --web-eval --skill evaluate-issue-pr <worktree> <issue>
EOF
echo "no managed refs here" > "$PROJ_REF/README.md"

STDERR_LOG="$WORKDIR/refscan.stderr"
STDOUT_LOG="$WORKDIR/refscan.stdout"
EXIT=0
(cd "$PROJ_REF" && bash "$MIGRATE_SH" >"$STDOUT_LOG" 2>"$STDERR_LOG") || EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "refscan: exit 0"; else fail_msg "refscan: exit $EXIT"; fi

inc
if [ ! -f "$PROJ_REF/.claude/scripts/spawn-claude.sh" ]; then
  pass_msg "refscan: managed script removed (default delete-on-match unchanged)"
else
  fail_msg "refscan: managed script still present (default behavior broken)"
fi

inc
COUNT=$(grep -cF 'NOTE: removing .claude/scripts/spawn-claude.sh — references found in:' "$STDOUT_LOG" || true)
if [ "$COUNT" = "1" ]; then
  pass_msg "refscan: NOTE block emitted exactly once"
else
  fail_msg "refscan: NOTE block count=$COUNT (expected 1)"
  sed 's/^/      /' "$STDOUT_LOG"
fi

inc
if _gq="$(grep -F 'CLAUDE.md:' "$STDOUT_LOG")" && grep -qF 'bash .claude/scripts/spawn-claude.sh' <<<"$_gq"; then
  pass_msg "refscan: CLAUDE.md:<line> snippet includes referencing command"
else
  fail_msg "refscan: missing CLAUDE.md path + snippet"
  sed 's/^/      /' "$STDOUT_LOG"
fi

inc
if grep -qF 'Run with --keep-referenced to preserve these, or update references manually post-migration.' "$STDOUT_LOG"; then
  pass_msg "refscan: closing --keep-referenced advisory line emitted"
else
  fail_msg "refscan: closing --keep-referenced advisory line missing"
fi

# ---------------------------------------------------------------------------
# Test "ref-scan: --keep-referenced preserves referenced scripts" — same
# fixture as the previous test, but with --keep-referenced. The managed
# script must survive; the manifest cleanup still runs.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'ref-scan: --keep-referenced preserves referenced scripts'"

PROJ_KEEP="$WORKDIR/proj-keep"
mkdir -p "$PROJ_KEEP/.claude-pipeline/scripts" "$PROJ_KEEP/.claude/scripts"
touch "$PROJ_KEEP/.claude-pipeline/scripts/spawn-claude.sh.template"
echo "managed" > "$PROJ_KEEP/.claude/scripts/spawn-claude.sh"
cat > "$PROJ_KEEP/CLAUDE.md" <<'EOF'
# Project

bash .claude/scripts/spawn-claude.sh --web-eval --skill evaluate-issue-pr <worktree> <issue>
EOF

STDERR_LOG="$WORKDIR/keep.stderr"
STDOUT_LOG="$WORKDIR/keep.stdout"
EXIT=0
(cd "$PROJ_KEEP" && bash "$MIGRATE_SH" --keep-referenced >"$STDOUT_LOG" 2>"$STDERR_LOG") || EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "keep: exit 0"; else fail_msg "keep: exit $EXIT"; fi

inc
if [ -f "$PROJ_KEEP/.claude/scripts/spawn-claude.sh" ]; then
  pass_msg "keep: referenced managed script preserved"
else
  fail_msg "keep: referenced managed script was deleted"
fi

inc
if grep -qF 'Preserved due to --keep-referenced: .claude/scripts/spawn-claude.sh' "$STDOUT_LOG"; then
  pass_msg "keep: stdout announces preserved path"
else
  fail_msg "keep: missing 'Preserved due to --keep-referenced' line"
  sed 's/^/      /' "$STDOUT_LOG"
fi

inc
if [ ! -d "$PROJ_KEEP/.claude-pipeline" ]; then
  pass_msg "keep: .claude-pipeline/ manifest still removed"
else
  fail_msg "keep: .claude-pipeline/ unexpectedly preserved"
fi

# ---------------------------------------------------------------------------
# Test "ref-scan: --keep-referenced is a no-op when nothing referenced" —
# the flag is opt-in protection; when scan finds zero hits, behavior is
# identical to a normal run.
# ---------------------------------------------------------------------------
echo ""
echo "Test 'ref-scan: --keep-referenced is a no-op when nothing referenced'"

PROJ_KEEPN="$WORKDIR/proj-keepn"
mkdir -p "$PROJ_KEEPN/.claude-pipeline/scripts" "$PROJ_KEEPN/.claude/scripts"
touch "$PROJ_KEEPN/.claude-pipeline/scripts/spawn-claude.sh.template"
echo "managed" > "$PROJ_KEEPN/.claude/scripts/spawn-claude.sh"
echo "# Project with no managed refs" > "$PROJ_KEEPN/CLAUDE.md"

STDERR_LOG="$WORKDIR/keepn.stderr"
STDOUT_LOG="$WORKDIR/keepn.stdout"
EXIT=0
(cd "$PROJ_KEEPN" && bash "$MIGRATE_SH" --keep-referenced >"$STDOUT_LOG" 2>"$STDERR_LOG") || EXIT=$?

inc
if [ "$EXIT" -eq 0 ]; then pass_msg "keepn: exit 0"; else fail_msg "keepn: exit $EXIT"; fi

inc
if [ ! -f "$PROJ_KEEPN/.claude/scripts/spawn-claude.sh" ]; then
  pass_msg "keepn: managed script removed normally (flag is a no-op without hits)"
else
  fail_msg "keepn: managed script preserved despite no scan hits"
fi

inc
if ! grep -qF 'Preserved due to --keep-referenced' "$STDOUT_LOG"; then
  pass_msg "keepn: no spurious 'Preserved' line emitted"
else
  fail_msg "keepn: 'Preserved' line emitted without scan hits"
fi

echo ""
echo "================================"
echo "  $TESTS tests: $PASS passed, $FAIL failed"
echo "================================"

[ "$FAIL" -eq 0 ] || exit 1
