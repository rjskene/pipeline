#!/bin/bash
# shellcheck shell=bash
# _effort.sh — sourceable helper (issue #1634).
#
# Shared single source of truth for the per-stage `effort` lever (the Agent
# tool's `effort` parameter). BOTH resolvers — scripts/resolve-stage-model.sh
# (plan / plan-eval / pr-eval) and scripts/resolve-execute-dispatch.sh
# (execute) — source this file so validation and the W2 floor are encoded ONCE
# (#1056: prose drifts, scripts don't).
#
#   resolve_effort <knob-name> <raw> <default> <w2:0|1>
#
#   - empty <raw>                      ⇒ <default>, silently
#   - <raw> ∉ low|medium|high|xhigh   ⇒ <default> + ONE stderr WARN naming
#                                        <knob-name> (stdout is a machine-parsed
#                                        token block; the WARN never reaches it)
#   - <w2>=1                          ⇒ low|medium raised to `high`; high|xhigh
#                                        left alone (a FLOOR, not a pin — no
#                                        refusal-risk reason to pull xhigh down)
#
# Echoes the resolved value on stdout. `set -u` safe.
#
#   effort_source <raw>   (#1721)
#
#   - <raw> ∈ low|medium|high|xhigh   ⇒ `explicit` (the knob decided EFFORT=)
#   - anything else (empty, garbage)  ⇒ `default`  (the stage default decided it)
#
# Feeds the config-only (`--path`) EFFORT_SOURCE= token of both resolvers.

resolve_effort() {
  local knob="$1" raw="$2" def="$3" w2="${4:-0}" val
  case "$raw" in
    "") val="$def" ;;
    low|medium|high|xhigh) val="$raw" ;;
    *)
      echo "WARN: ${knob}='${raw}' is not low|medium|high|xhigh — falling back to ${def}." >&2
      val="$def"
      ;;
  esac
  if [ "$w2" = "1" ]; then
    case "$val" in
      low|medium) val="high" ;;
    esac
  fi
  printf '%s\n' "$val"
}

effort_source() {
  case "${1:-}" in
    low|medium|high|xhigh) printf 'explicit\n' ;;
    *) printf 'default\n' ;;
  esac
}
