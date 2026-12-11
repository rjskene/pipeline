#!/bin/bash
# build-lite-plugin — assemble plugins/lite/ (the `pipeline-lite` plugin, #1628)
# from its canonical sources. Plugin sources must be self-contained directories
# (symlinks do not survive the plugin cache copy), so shared content is COPIED
# in here and committed; CI runs `--check` to fail on drift.
#
# Usage:
#   bash scripts/build-lite-plugin.sh           # assemble (idempotent)
#   bash scripts/build-lite-plugin.sh --check   # exit 1 + `STALE: <dest>` on drift
#
# Ownership boundary: the `plugins/lite/.assembled` ledger (one dest path per
# line, sorted). Build only writes/prunes ledger paths, so hand-authored files
# (`.claude-plugin/plugin.json`, hand-written skills) are never touched.
#
# Exit codes: 0 fresh/built, 1 stale (--check), 2 missing source / bad usage.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LITE="$REPO_ROOT/plugins/lite"
LEDGER="$LITE/.assembled"

# Declarative assembly list: <source (repo-relative)>|<dest (lite-relative)>|<transform>.
# `copy` is the only transform today; it is the extension point for trimmed skills.
ASSEMBLY=(
  "docs/consumer-contract.md|shared/consumer-contract.md|copy"
  "shared/consumer-contract/labels.psv|shared/consumer-contract/labels.psv|copy"
  "shared/consumer-contract/issue-body.md|shared/consumer-contract/issue-body.md|copy"
  "shared/consumer-contract/tracker-body.md|shared/consumer-contract/tracker-body.md|copy"
  "scripts/lib/repo-contract-setup.sh|scripts/lib/repo-contract-setup.sh|copy"
)

MODE=build
case "${1:-}" in
  "") ;;
  --check) MODE=check ;;
  *) echo "usage: bash scripts/build-lite-plugin.sh [--check]" >&2; exit 2 ;;
esac

cd "$REPO_ROOT"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

# Render every entry into the staging tree.
missing=0
DESTS=()
for entry in "${ASSEMBLY[@]}"; do
  IFS='|' read -r src dest xform <<< "$entry"
  if [ ! -f "$src" ]; then
    echo "MISSING-SOURCE: $src" >&2
    missing=1
    continue
  fi
  mkdir -p "$STAGE/$(dirname "$dest")"
  case "$xform" in
    copy) cp "$src" "$STAGE/$dest" ;;
    *) echo "UNKNOWN-TRANSFORM: $xform ($src)" >&2; exit 2 ;;
  esac
  DESTS+=("$dest")
done
[ "$missing" = 0 ] || exit 2

printf '%s\n' "${DESTS[@]}" | LC_ALL=C sort -u > "$STAGE/.assembled"

# Previous ledger entries no longer assembled are orphans (pruned by build).
# Unsafe entries (absolute, `..`) are ignored — the ledger never escapes LITE.
ORPHANS=()
if [ -f "$LEDGER" ]; then
  while IFS= read -r old; do
    [ -z "$old" ] && continue
    case "$old" in /*|*..*) continue ;; esac
    grep -qxF -- "$old" "$STAGE/.assembled" || ORPHANS+=("$old")
  done < "$LEDGER"
fi

if [ "$MODE" = check ]; then
  stale=0
  for dest in "${DESTS[@]}"; do
    if ! cmp -s "$STAGE/$dest" "$LITE/$dest"; then
      echo "STALE: $dest"; stale=1
    fi
  done
  for old in "${ORPHANS[@]:-}"; do
    [ -z "$old" ] && continue
    echo "STALE: $old"; stale=1
  done
  if ! cmp -s "$STAGE/.assembled" "$LEDGER"; then
    echo "STALE: .assembled"; stale=1
  fi
  if [ "$stale" = 1 ]; then
    echo "plugins/lite is stale against its canonical sources — run: bash scripts/build-lite-plugin.sh"
    exit 1
  fi
  echo "build-lite-plugin: fresh"
  exit 0
fi

mkdir -p "$LITE"
for dest in "${DESTS[@]}"; do
  if ! cmp -s "$STAGE/$dest" "$LITE/$dest"; then
    mkdir -p "$LITE/$(dirname "$dest")"
    cp "$STAGE/$dest" "$LITE/$dest"
    echo "assembled: $dest"
  fi
done
for old in "${ORPHANS[@]:-}"; do
  [ -z "$old" ] && continue
  rm -f "$LITE/$old"
  # Drop now-empty parent dirs, never LITE itself.
  d="$(dirname "$old")"
  while [ "$d" != "." ] && rmdir "$LITE/$d" 2>/dev/null; do d="$(dirname "$d")"; done
  echo "pruned: $old"
done
cmp -s "$STAGE/.assembled" "$LEDGER" || cp "$STAGE/.assembled" "$LEDGER"
echo "build-lite-plugin: ok"
