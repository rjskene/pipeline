#!/bin/bash
# test-lite-plugin-build — fixture-driven behaviour of scripts/build-lite-plugin.sh
# (#1628): assembles plugins/lite/ from canonical sources, idempotent, `--check`
# flags drift, missing sources exit 2, the `.assembled` ledger bounds prune, and
# hand-authored / non-ledger files are never touched.
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$REPO_ROOT/scripts/build-lite-plugin.sh"
PASS=0; FAIL=0
assert() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1"; FAIL=$((FAIL+1)); fi; }

SOURCES=(
  docs/consumer-contract.md
  shared/consumer-contract/labels.psv
  shared/consumer-contract/issue-body.md
  shared/consumer-contract/tracker-body.md
  scripts/lib/repo-contract-setup.sh
  lite-src/create-issues/SKILL.md.tmpl
)
DESTS=(
  shared/consumer-contract.md
  shared/consumer-contract/labels.psv
  shared/consumer-contract/issue-body.md
  shared/consumer-contract/tracker-body.md
  scripts/lib/repo-contract-setup.sh
  skills/create-issues/SKILL.md
)

SANDBOXES=()
cleanup() { for d in "${SANDBOXES[@]:-}"; do [ -n "$d" ] && rm -rf "$d"; done; }
trap cleanup EXIT

# Sandbox: copy the build script into <sb>/scripts/, fake the canonical
# sources and a hand-authored plugins/lite manifest. Echoes the sandbox path.
make_sandbox() {
  local dir
  dir=$(mktemp -d)
  mkdir -p "$dir/scripts/lib" "$dir/docs" "$dir/shared/consumer-contract" \
           "$dir/lite-src/create-issues" "$dir/plugins/lite/.claude-plugin"
  cp "$BUILD" "$dir/scripts/build-lite-plugin.sh" 2>/dev/null || true
  echo '# Consumer contract (fixture)'        > "$dir/docs/consumer-contract.md"
  printf 'plan-pending|fbca04|desc\n'         > "$dir/shared/consumer-contract/labels.psv"
  echo '## Context (issue fixture)'           > "$dir/shared/consumer-contract/issue-body.md"
  echo '## Rollout sequence (tracker fixture)' > "$dir/shared/consumer-contract/tracker-body.md"
  echo '# repo-contract-setup (lib fixture, #1629)' > "$dir/scripts/lib/repo-contract-setup.sh"
  # `include` transform with no directives renders the skeleton verbatim (#1630).
  echo '# lite skill skeleton (fixture, #1630)' > "$dir/lite-src/create-issues/SKILL.md.tmpl"
  echo '{"name":"pipeline-lite"}'             > "$dir/plugins/lite/.claude-plugin/plugin.json"
  echo "$dir"
}
run_build() { (cd "$1" && bash scripts/build-lite-plugin.sh "${@:2}") 2>&1; }

assert "build script exists" "[ -f '$BUILD' ]"

# (a) build creates byte-equal dests + the ledger.
SB=$(make_sandbox); SANDBOXES+=("$SB")
run_build "$SB" >/dev/null || true
for i in "${!SOURCES[@]}"; do
  assert "(a) ${DESTS[$i]} byte-equal to ${SOURCES[$i]}" \
    "cmp -s '$SB/${SOURCES[$i]}' '$SB/plugins/lite/${DESTS[$i]}'"
done
assert "(a) .assembled ledger lists every dest, sorted" \
  "[ \"\$(cat '$SB/plugins/lite/.assembled' 2>/dev/null)\" = \"\$(printf '%s\n' ${DESTS[*]} | LC_ALL=C sort)\" ]"

# (b) second build is a no-op.
SNAP=$(mktemp -d); SANDBOXES+=("$SNAP")
cp -a "$SB/plugins" "$SNAP/plugins"
run_build "$SB" >/dev/null || true
assert "(b) second build changes nothing (diff -r)" "diff -r '$SNAP/plugins' '$SB/plugins' >/dev/null"

# (c) --check exits 0 when fresh.
assert "(c) --check exits 0 when fresh" "run_build '$SB' --check >/dev/null"

# (d) edit source => --check exits 1 naming the stale dest.
echo 'drift' >> "$SB/docs/consumer-contract.md"
OUT=$(run_build "$SB" --check; echo "rc=$?") || true
assert "(d) --check exits 1 after source edit" "printf '%s' \"\$OUT\" | grep -q 'rc=1'"
assert "(d) --check prints STALE: shared/consumer-contract.md" \
  "printf '%s' \"\$OUT\" | grep -qx 'STALE: shared/consumer-contract.md'"
assert "(d) --check prints the rebuild hint" \
  "printf '%s' \"\$OUT\" | grep -qF 'run: bash scripts/build-lite-plugin.sh'"
assert "(d) --check does not modify the tree" \
  "! cmp -s '$SB/docs/consumer-contract.md' '$SB/plugins/lite/shared/consumer-contract.md'"

# (e) dest deleted => --check exits 1.
SB=$(make_sandbox); SANDBOXES+=("$SB")
run_build "$SB" >/dev/null || true
rm -f "$SB/plugins/lite/shared/consumer-contract/labels.psv"
OUT=$(run_build "$SB" --check; echo "rc=$?") || true
assert "(e) --check exits 1 when a dest is deleted" "printf '%s' \"\$OUT\" | grep -q 'rc=1'"
assert "(e) --check names the deleted dest" \
  "printf '%s' \"\$OUT\" | grep -qx 'STALE: shared/consumer-contract/labels.psv'"

# (f) each missing source => build exits 2 with MISSING-SOURCE: <src>.
for src in "${SOURCES[@]}"; do
  SB=$(make_sandbox); SANDBOXES+=("$SB")
  rm -f "$SB/$src"
  OUT=$(run_build "$SB"; echo "rc=$?") || true
  assert "(f) missing $src => build exits 2" "printf '%s' \"\$OUT\" | grep -q 'rc=2'"
  assert "(f) missing $src => MISSING-SOURCE: $src" \
    "printf '%s' \"\$OUT\" | grep -qx 'MISSING-SOURCE: $src'"
done

# (g) a ledger entry no longer in ASSEMBLY: --check flags it, build prunes it.
SB=$(make_sandbox); SANDBOXES+=("$SB")
run_build "$SB" >/dev/null || true
mkdir -p "$SB/plugins/lite/shared/retired"
echo old > "$SB/plugins/lite/shared/retired/old.md"
printf '%s\n' "$(cat "$SB/plugins/lite/.assembled" 2>/dev/null)" shared/retired/old.md | LC_ALL=C sort \
  > "$SB/plugins/lite/.assembled.tmp" && mv "$SB/plugins/lite/.assembled.tmp" "$SB/plugins/lite/.assembled"
OUT=$(run_build "$SB" --check; echo "rc=$?") || true
assert "(g) --check exits 1 on an orphan ledger entry" "printf '%s' \"\$OUT\" | grep -q 'rc=1'"
assert "(g) --check prints STALE: shared/retired/old.md" \
  "printf '%s' \"\$OUT\" | grep -qx 'STALE: shared/retired/old.md'"
run_build "$SB" >/dev/null || true
assert "(g) build prunes the orphan ledger file" "[ ! -e '$SB/plugins/lite/shared/retired/old.md' ]"
assert "(g) build drops the orphan from the ledger" "! grep -qx 'shared/retired/old.md' '$SB/plugins/lite/.assembled'"
assert "(g) --check is fresh after the prune" "run_build '$SB' --check >/dev/null"

# (h) hand-authored plugin.json and non-ledger files are never touched or pruned.
SB=$(make_sandbox); SANDBOXES+=("$SB")
mkdir -p "$SB/plugins/lite/skills/setup" "$SB/plugins/lite/shared"
echo '# hand-authored skill' > "$SB/plugins/lite/skills/setup/SKILL.md"
echo 'hand note'             > "$SB/plugins/lite/shared/notes.md"
cp "$SB/plugins/lite/.claude-plugin/plugin.json" "$SB/manifest.before"
run_build "$SB" >/dev/null || true
assert "(h) hand-authored plugin.json untouched" \
  "cmp -s '$SB/manifest.before' '$SB/plugins/lite/.claude-plugin/plugin.json'"
assert "(h) non-ledger skill file survives build" "[ -f '$SB/plugins/lite/skills/setup/SKILL.md' ]"
assert "(h) non-ledger shared file survives build" "[ -f '$SB/plugins/lite/shared/notes.md' ]"
assert "(h) non-ledger files are not in the ledger" "[ -f '$SB/plugins/lite/.assembled' ] && ! grep -qE '^(skills/setup/|shared/notes\.md|\.claude-plugin/)' '$SB/plugins/lite/.assembled'"
assert "(h) --check fresh with non-ledger files present" "run_build '$SB' --check >/dev/null"

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
