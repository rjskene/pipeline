#!/usr/bin/env bash
# render-routing-table.sh — read-only stage x path routing table (issue #1721).
#
# Prints, for each dispatched stage (plan, plan-eval, execute, pr-eval) and each
# path (A B C D), the model/effort the pipeline will route to under the CURRENT
# config. A cell ending in `*` was set by a knob (MODEL_SOURCE= or
# EFFORT_SOURCE= is `explicit`); `skip` means the resolver emitted SKIP=true;
# `?` means a resolver call failed.
#
# Single source: every cell comes from the config-only (`--path`) tokens of
#   scripts/resolve-stage-model.sh --path <L> <plan|plan-eval|pr-eval>
#   scripts/resolve-execute-dispatch.sh --path <L>
# This script never reads a model/effort knob itself, so a new knob shows up
# here with no change. The D plan / plan-eval cells are literals: D's collapsed
# inline agent plans on its execute model, and fullsend auto-flips D past
# plan-eval. Per-issue rules (W2 high-uncertainty, B low-blast scope gating)
# are listed on the Overrides line; per-issue W2 shows on DISPATCH lines.
#
# ADVISORY ONLY: never gates, never reads an issue (no `gh` call), ALWAYS
# exits 0. Resolver WARNs are passed through to stderr once each; stdout is
# the table only. Call sites use `|| true`. Not shipped to pipeline-lite.
#
# Usage: render-routing-table.sh [--help]

set -uo pipefail

case "${1:-}" in
  -h|--help)
    echo "Usage: $0" >&2
    echo "  Prints the stage x path routing table (model/effort) from the config-only" >&2
    echo "  --path mode of resolve-stage-model.sh and resolve-execute-dispatch.sh." >&2
    exit 0
    ;;
esac

_rrt_dir="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
RSM="${_rrt_dir}/resolve-stage-model.sh"
RED="${_rrt_dir}/resolve-execute-dispatch.sh"

ERRLOG="$(mktemp 2>/dev/null || echo "/tmp/render-routing-table.$$")"
trap 'rm -f "$ERRLOG"' EXIT

# tok <block> <KEY> — first value of KEY= in a token block.
tok() { printf '%s\n' "$1" | sed -n "s/^$2=//p" | head -1; }

# stage_out <L> <stage> / exec_out <L> — resolver token blocks ("" on failure).
stage_out() { bash "$RSM" --path "$1" "$2" 2>>"$ERRLOG" || true; }
exec_out()  { bash "$RED" --path "$1" 2>>"$ERRLOG" || true; }

# cell_of <block> — model/effort[*] | skip | ?
cell_of() {
  local out="$1" model effort
  if printf '%s\n' "$out" | grep -qxF 'SKIP=true'; then
    printf 'skip'; return
  fi
  model="$(tok "$out" MODEL)"
  effort="$(tok "$out" EFFORT)"
  if [ -z "$model" ] || [ -z "$effort" ]; then
    printf '?'; return
  fi
  if [ "$(tok "$out" MODEL_SOURCE)" = "explicit" ] || [ "$(tok "$out" EFFORT_SOURCE)" = "explicit" ]; then
    printf '%s/%s*' "$model" "$effort"
  else
    printf '%s/%s' "$model" "$effort"
  fi
}

row() { printf '%-10s %-14s %-14s %-14s %s\n' "$1" "$2" "$3" "$4" "$5"; }

PLAN_A="$(stage_out A plan)"; PLAN_B="$(stage_out B plan)"; PLAN_C="$(stage_out C plan)"
PE_A="$(stage_out A plan-eval)"; PE_B="$(stage_out B plan-eval)"; PE_C="$(stage_out C plan-eval)"
EX_A="$(exec_out A)"; EX_B="$(exec_out B)"; EX_C="$(exec_out C)"; EX_D="$(exec_out D)"
PR_A="$(stage_out A pr-eval)"; PR_B="$(stage_out B pr-eval)"; PR_C="$(stage_out C pr-eval)"; PR_D="$(stage_out D pr-eval)"

# Trust profile: the shared normalizer (no re-normalization here). Config is
# self-resolved first so a sourced-but-unexported knob is seen, as in the resolvers.
if [ -f "${_rrt_dir}/_resolve-config.sh" ]; then
  # shellcheck disable=SC1090,SC1091
  source "${_rrt_dir}/_resolve-config.sh" 2>>"$ERRLOG"
fi
# shellcheck source=scripts/_trust-profile.sh
. "${_rrt_dir}/_trust-profile.sh" 2>>"$ERRLOG"

or_q() { [ -n "$1" ] && printf '%s' "$1" || printf '?'; }

echo "Routing table (config only; cells are model/effort, a knob-set cell ends in an asterisk)"
row "stage" A B C D
row "plan"      "$(cell_of "$PLAN_A")" "$(cell_of "$PLAN_B")" "$(cell_of "$PLAN_C")" "(collapsed)"
row "plan-eval" "$(cell_of "$PE_A")"   "$(cell_of "$PE_B")"   "$(cell_of "$PE_C")"   "(auto-flip)"
row "execute"   "$(cell_of "$EX_A")"   "$(cell_of "$EX_B")"   "$(cell_of "$EX_C")"   "$(cell_of "$EX_D")"
row "pr-eval"   "$(cell_of "$PR_A")"   "$(cell_of "$PR_B")"   "$(cell_of "$PR_C")"   "$(cell_of "$PR_D")"
printf 'Overrides: W2 vocab ⇒ opus on plan + B/D execute, effort ≥ high; B scope=%s; plan-gate=%s; trust=%s; PATH_C_FANOUT=%s; pre-pr-review=%s\n' \
  "$(or_q "$(tok "$EX_B" SCOPE)")" "$(or_q "$(tok "$PE_B" GATE)")" "$(or_q "${TRUST_PROFILE:-}")" \
  "$(or_q "$(tok "$EX_C" PATH_C_FANOUT)")" "$(or_q "$(tok "$EX_B" PRE_PR_REVIEW)")"
echo "Source: resolve-stage-model.sh --path <L> <stage> and resolve-execute-dispatch.sh --path <L>; per-issue W2 shows on DISPATCH lines"

# Resolver WARNs: once each, in first-seen order, stderr only.
awk '!seen[$0]++' "$ERRLOG" >&2 2>/dev/null || true
exit 0
