#!/bin/bash
# scripts/lib/repo-contract-setup.sh — shared, sourceable primitives for the
# consumer-repo contract (docs/consumer-contract.md) phases 3 (gitignore) and
# 4 (labels). Sourced by scripts/doctor.sh, scripts/init.sh and (as the
# build-assembled copy) plugins/lite/scripts/lite-init.sh (#1629).
#
# Sourcing defines functions only: no `set -e`, no output, no file writes.
#
# Functions:
#   resolve_label_name <key> <default>      — effective name(s), `|`-separated
#   contract_expected_label_names           — rows on stdin → resolved names, one per line
#   contract_seed_labels <repo>             — rows on stdin → `gh label create --force` upsert
#   contract_gitignore_has_entry <e> [file] — 0 when <e> (or `/<e>`) is a line
#   contract_ensure_gitignore_entry <e> [file] — append once; prints present|appended
#
# Label rows are `<key>|<default-name>|<color>|<description>`
# (shared/consumer-contract/labels.psv); `#` lines and blank lines are skipped.

# Resolve the effective label name for a row, honoring PIPELINE_LABELS_<KEY> /
# PIPELINE_NEXT_LABEL overrides for the configurable rows. A `|`-separated
# override names several labels.
resolve_label_name() {
  local key="$1" default="$2"
  case "$key" in
    EXCLUDED)   echo "${PIPELINE_LABELS_EXCLUDED:-$default}" ;;
    LATER)      echo "${PIPELINE_LABELS_LATER:-$default}" ;;
    HUMAN)      echo "${PIPELINE_LABELS_HUMAN:-$default}" ;;
    BRAINSTORM) echo "${PIPELINE_LABELS_BRAINSTORM:-$default}" ;;
    NEXT)       echo "${PIPELINE_NEXT_LABEL:-$default}" ;;
    *)          echo "$default" ;;
  esac
}

# Rows on stdin → every resolved label name, one per line (split on `|`).
contract_expected_label_names() {
  local row key default color desc name
  local -a names
  while IFS= read -r row || [ -n "$row" ]; do
    case "$row" in ''|'#'*) continue ;; esac
    IFS='|' read -r key default color desc <<<"$row"
    IFS='|' read -r -a names <<<"$(resolve_label_name "$key" "$default")"
    for name in "${names[@]}"; do
      [ -n "$name" ] && printf '%s\n' "$name"
    done
  done
  return 0
}

# Rows on stdin → one `gh label create <name> --repo <repo> --color --description
# --force` upsert per resolved name. Prints the `Seeded N labels on <repo> …`
# line, sets CONTRACT_SEEDED_COUNT (names attempted) and CONTRACT_SEED_FAILED
# (gh calls that exited non-zero); returns 1 when any gh call failed.
contract_seed_labels() {
  local repo="$1"
  local row key default color desc name
  local -a names
  CONTRACT_SEEDED_COUNT=0
  CONTRACT_SEED_FAILED=0
  while IFS= read -r row || [ -n "$row" ]; do
    case "$row" in ''|'#'*) continue ;; esac
    IFS='|' read -r key default color desc <<<"$row"
    IFS='|' read -r -a names <<<"$(resolve_label_name "$key" "$default")"
    for name in "${names[@]}"; do
      [ -n "$name" ] || continue
      gh label create "$name" --repo "$repo" --color "$color" --description "$desc" --force </dev/null \
        || CONTRACT_SEED_FAILED=$((CONTRACT_SEED_FAILED + 1))
      CONTRACT_SEEDED_COUNT=$((CONTRACT_SEEDED_COUNT + 1))
    done
  done
  echo "Seeded $CONTRACT_SEEDED_COUNT labels on $repo (idempotent — safe to re-run)."
  [ "$CONTRACT_SEED_FAILED" = 0 ]
}

# 0 when <entry> (or its root-anchored `/<entry>` form) is a whole line of <file>.
contract_gitignore_has_entry() {
  local entry="$1" file="${2:-.gitignore}"
  [ -f "$file" ] || return 1
  grep -Fxq -e "$entry" -e "/$entry" "$file"
}

# Append <entry> to <file> (default .gitignore) unless already present.
# Prints `present` or `appended`. Never glues onto an unterminated last line.
contract_ensure_gitignore_entry() {
  local entry="$1" file="${2:-.gitignore}"
  if contract_gitignore_has_entry "$entry" "$file"; then
    echo "present"
    return 0
  fi
  if [ -f "$file" ] && [ -n "$(tail -c1 "$file" 2>/dev/null)" ]; then
    printf '\n' >> "$file"
  fi
  printf '%s\n' "$entry" >> "$file"
  echo "appended"
}
