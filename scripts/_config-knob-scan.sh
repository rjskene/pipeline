#!/bin/bash
# scripts/_config-knob-scan.sh — sourceable PIPELINE_* knob scans shared by
# scripts/check-config-drift.sh (declared-vs-referenced lint) and scripts/doctor.sh
# (the stale_config_knobs check and the `--fix config` prune arm).
#
# Functions (no side effects beyond stdout; safe under `set -euo pipefail`):
#   ckscan_declared <example>
#       PIPELINE_* keys assigned in <example>, live OR commented, sorted unique.
#   ckscan_referenced [grep-args...] <dir...>
#       PIPELINE_* word tokens grepped across the given dirs, sorted unique.
#       Extra grep args (e.g. --exclude-dir=retros) pass straight through.
#   ckscan_stale_keys <host> <example> <plugin_root>
#       Prints `<lineno> <KEY>` for every UNCOMMENTED host assignment whose key
#       is not declared in <example> (commented or not), not an exact reference
#       under <plugin_root>/{scripts,hooks,skills,agents,plugins}, and not
#       covered by a scanned reference token ending in `_` (a concat-prefix
#       reader that builds the name at runtime). The drift-lint allowlist is an
#       exemption list, not a reader signal, and is deliberately NOT consulted.
#       A missing host or example prints nothing.

ckscan_declared() {
  { grep -hE '^\s*#?\s*PIPELINE_[A-Z0-9_]+=' "$1" 2>/dev/null || true; } \
    | sed -E 's/^\s*#?\s*(PIPELINE_[A-Z0-9_]+)=.*/\1/' \
    | sort -u
}

ckscan_referenced() {
  { grep -rEohI -e '\bPIPELINE_[A-Z0-9_]+\b' "$@" 2>/dev/null || true; } \
    | sort -u
}

ckscan_stale_keys() {
  local host="$1" example="$2" root="$3"
  [ -f "$host" ] && [ -f "$example" ] || return 0

  local dirs=() d
  for d in scripts hooks skills agents plugins; do
    [ -d "$root/$d" ] && dirs+=("$root/$d")
  done

  local declared referenced prefixes
  declared="$(ckscan_declared "$example")"
  referenced=""
  if [ "${#dirs[@]}" -gt 0 ]; then
    referenced="$(ckscan_referenced "${dirs[@]}")"
  fi
  # Concat-prefix readers: reference tokens ending `_` (the bare stem never
  # matches the token regex, so every prefix here names at least one segment).
  prefixes="$(printf '%s\n' "$referenced" | grep -E '_$' || true)"

  local lineno rest key p covered
  while IFS=: read -r lineno rest; do
    [ -n "$lineno" ] || continue
    key="$(printf '%s' "$rest" | sed -E 's/^[[:space:]]*([A-Z][A-Z0-9_]*)=.*/\1/')"
    printf '%s\n' "$declared" | grep -qxF -- "$key" && continue
    printf '%s\n' "$referenced" | grep -qxF -- "$key" && continue
    covered=0
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      case "$key" in
        "$p"*) covered=1; break ;;
      esac
    done <<<"$prefixes"
    [ "$covered" -eq 1 ] && continue
    printf '%s %s\n' "$lineno" "$key"
  done < <(grep -nE '^[[:space:]]*PIPELINE_[A-Z0-9_]+=' "$host" 2>/dev/null || true)
}
