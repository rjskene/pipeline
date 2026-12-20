#!/usr/bin/env bash
# Single-source per-stage model resolver (issue #1186).
#
# The three QUALITY-CRITICAL dispatched stages — `plan`, `plan-eval`, `pr-eval`
# — carried NO `model=` at all before #1186: they silently INHERITED the
# orchestrator session model. That made the load-bearing W3 property ("pr-eval
# is always Opus") an inheritance SIDE-EFFECT rather than a pin. The moment the
# session model stops being Opus (a Fable-ceiling session), every one of those
# sites silently upshifts — doubling the most expensive lanes and routing the
# security-adjacent W2 carve-out onto the model most likely to return
# `stop_reason: refusal` mid-gate. An auto-merge gate that can refuse mid-verdict
# on exactly the high-uncertainty PRs is a broken gate.
#
# This script replaces the assumption with an explicit pin. It mirrors
# scripts/resolve-execute-dispatch.sh (the #1056 lesson: prose drifts, scripts
# don't): the routing rules are encoded ONCE here and the skill read-sites
# consume the emitted tokens verbatim.
#
# Emits one token per line on stdout and ALWAYS exits 0 in normal operation (the
# verdict rides the tokens). Exit 2 is reserved for a usage error.
#
#   ISSUE=<N>
#   STAGE=<plan|plan-eval|pr-eval>
#   PATH=<A|B|C|D>
#   MODEL=<fable|opus|sonnet|haiku>   # ALWAYS named; `inherit` is NEVER emitted
#   REASON=<default-pin|follows-producer|high-uncertainty|explicit-knob>
#   EFFORT=<low|medium|high|xhigh>    # ALWAYS emitted (#1634) — the Agent
#                                     # `effort` lever; see the effort rule below.
#   GATE=<full|single|none|annotate>  # OPTIONAL (#1429) — emitted on EVERY
#                                     # plan-eval resolution (including the
#                                     # `annotate` default) and on NO other stage.
#                                     # Callers may ignore it.
#   SKIP=true                         # OPTIONAL (#1291) — emitted ONLY when the
#                                     # stage may be elided. Absent otherwise.
#   MODEL_SOURCE=<explicit|default>   # CONFIG-ONLY (#1721) — see below.
#   EFFORT_SOURCE=<explicit|default>  # CONFIG-ONLY (#1721) — see below.
#
# Token order is ISSUE/STAGE/PATH/MODEL/REASON/EFFORT, then the optional GATE=, then
# the conditional SKIP=true — so the pre-#1429 tail shape is preserved for
# any caller that matches by name and ignores GATE=. The per-issue form ends
# there; the *_SOURCE= pair is emitted ONLY by the config-only form.
#
# === Config-only mode (#1721): `$0 --path <A|B|C|D> <stage>` ===
# Resolves the stage for a PATH letter from config alone: ISSUE=-, NO
# `gh issue view` fetch, so no labels and no W2 carve-out (W2 is per-issue and
# is listed as a rule by scripts/render-routing-table.sh, the advisory reader of
# this mode). Appends MODEL_SOURCE= (`explicit` iff REASON=explicit-knob;
# follows-producer inherits the plan's source) and EFFORT_SOURCE= (`explicit`
# iff the stage effort knob is a valid value). pr-eval's execute-tier
# comparison calls `resolve-execute-dispatch.sh --path <L>` in this mode.
#
# === Encoded routing rules (the single place the stage knobs + carve-outs apply) ===
#
#   pr-eval   -> ${PIPELINE_STAGE_MODEL_PR_EVAL:-opus}. No carve-out lowers it.
#               An explicitly-set knob BELOW the resolved EXECUTE tier is
#               HONORED verbatim (REASON=explicit-knob) but emits a stderr WARN:
#               an operator override is allowed, silence is not. The execute tier
#               for that comparison comes from resolve-execute-dispatch.sh — the
#               SAME single source the execute dispatch consumes.
#   plan      -> PATH A/B/C ⇒ ${PIPELINE_PATH_<X>_MODEL_PLAN:-opus} (#1720;
#               #1513: Fable list price is 2.5× Opus with no measured quality
#               return on the calibration slate; set a knob to `fable` to opt
#               back in). Unset ⇒ opus/default-pin; set ⇒ verbatim/explicit-knob.
#               Unlabelled issues resolve PATH=B, so the B knob governs every
#               unclassified issue's first plan. PATH D ⇒
#               ${PIPELINE_PATH_D_MODEL_EXECUTE:-opus}: there is no separate D
#               plan dispatch (the collapsed inline agent classifies, plans and
#               executes on the EXECUTE model); resolved here defensively to
#               match it rather than erroring. No PIPELINE_PATH_D_MODEL_PLAN.
#               W2 high-uncertainty ⇒ opus, REASON=high-uncertainty — overriding
#               every knob (incl. `fable`, incl. D's execute knob). For a
#               `fable` plan that is a deliberate DOWNGRADE: security-vocab
#               issues on Fable risk `stop_reason: refusal` mid-pipeline and
#               Fable's documented review gains explicitly exclude security
#               analysis. The carve-out wins, same precedence as the execute
#               resolver's W2 branch.
#   plan-eval -> tier-max(this issue's resolved plan model,
#               ${PIPELINE_STAGE_MODEL_PLAN_EVAL:-opus}) so the GATE NEVER lands
#               below its PRODUCER (plan approval is an auto-gate with no human
#               behind it in fullsend; equal tier is fine — the evaluator's value
#               is independent context — below is not).
#               A `fable` plan therefore pulls plan-eval to `fable` too (cost
#               ×2.5 on BOTH stages).
#               B-knob floor (#1720): on PATH A/C/D with no W2 match, a set
#               PIPELINE_PATH_B_MODEL_PLAN of a higher tier than the resolved
#               plan model lifts it — an unlabelled issue is planned on the B
#               knob BEFORE plan-issue Step 5a labels it A/C/D, so this arm can
#               re-derive a path whose knob never produced the plan. Cost:
#               PIPELINE_PATH_B_MODEL_PLAN=fable makes every non-W2 plan-eval
#               Fable (×2.5). The `plan` stage is NOT floored.
#               REASON=follows-producer when the producer tier decided it,
#               explicit-knob when a set knob did, else default-pin.
#               #1291 trust profile — PIPELINE_TRUST_PROFILE is normalized ONCE
#               by the shared scripts/_trust-profile.sh (strict, the DEFAULT and
#               the fallback for any unrecognized value with a stderr WARN |
#               lean); it is NEVER re-normalized at this read-site. Under `lean`
#               this arm ALSO emits `SKIP=true`, meaning the caller may skip the
#               plan-eval gate entirely — but ONLY for the CHEAP paths A and D,
#               and ONLY when the W2 high-uncertainty carve-out did NOT fire.
#               PATH B/C always keep their gate; `plan` (the producer) is never
#               elided; and pr-eval — the W3 auto-merge gate — NEVER carries
#               SKIP at all. MODEL=/REASON= are emitted verbatim alongside it,
#               so a caller that IGNORES SKIP behaves exactly as pre-#1291.
#               #1429 plan gate — PIPELINE_PLAN_GATE (annotate, the DEFAULT
#               and the fallback for any unrecognized value with a stderr WARN
#               (#1437) | full | single | none) is normalized INLINE in this
#               arm, its ONLY read-site, and emitted as the optional second
#               token GATE=<full|single|none|annotate> (annotate, #1435)
#               after REASON= and before the conditional SKIP=true. It is
#               stage-scoped: `plan` and `pr-eval` emit no GATE= line at all.
#               GATE= tells fullsend how many evaluate DISPATCHES the plan gate
#               is worth (annotate = one eval, a Revise carried into execute as
#               binding amendments, #1435 | full = the explicit 3-round loop |
#               single = one eval + one re-plan | none = skip the gate); the
#               resolver itself makes no skip decision beyond SKIP=, and a
#               caller that IGNORES GATE= behaves exactly as pre-#1429. When
#               lean SKIP=true and GATE=none both fire, SKIP wins at the
#               call-site.
#
#   effort    -> (#1634) every stage emits EFFORT=. Defaults: plan `medium`,
#               plan-eval `high`, pr-eval `high`; knobs
#               PIPELINE_STAGE_EFFORT_PLAN / PIPELINE_STAGE_EFFORT_PLAN_EVAL /
#               PIPELINE_STAGE_EFFORT_PR_EVAL. Validation and the W2 floor
#               (low|medium ⇒ high) live ONCE in the shared scripts/_effort.sh,
#               also sourced by resolve-execute-dispatch.sh.
#
# Tier order for max/WARN comparisons: haiku(1) < sonnet(2) < opus(3) < fable(4).
# An unrecognized knob token is honored VERBATIM in MODEL= (fail-loud at Agent
# dispatch) and compares as tier 0.
#
# PATH detection mirrors plan-issue Step 3a label precedence — `docs-only`⇒A,
# `quick-fix`⇒D, `multi-task`⇒C, else B — from ONE `gh issue view` fetch, which
# also feeds the W2 match. The high-uncertainty regex is REUSED from
# scripts/_high-uncertainty-match.sh and is NEVER redefined here (bug #1039).
#
# The EXECUTE stage is NOT resolved here: use
# scripts/resolve-execute-dispatch.sh <N> <A|B|C|D>.
#
# NOTE (#1485): there is NO `classify` stage arm.
# Classification runs inline in the `plan` dispatch (plan-issue Step 3a),
# so it shares the plan pin.
# The standalone `/pipeline:classify-issue` inherits the session model.
# `$0 <N> classify` is a usage error (exit 2) by design.

set -uo pipefail

usage() {
  echo "Usage: $0 <issue-number> <plan|plan-eval|pr-eval>" >&2
  echo "       $0 --path <A|B|C|D> <plan|plan-eval|pr-eval>   (config-only: no issue read)" >&2
  echo "  Resolves the explicit model pin for a dispatched plan / plan-eval / pr-eval stage." >&2
  echo "  MODEL= is ALWAYS a named model (fable|opus|sonnet|haiku); 'inherit' is never emitted." >&2
  echo "  The execute stage is resolved by scripts/resolve-execute-dispatch.sh <N> <A|B|C|D>." >&2
}

if [ $# -lt 2 ]; then
  usage
  exit 2
fi

CONFIG_ONLY=0
if [ "$1" = "--path" ]; then
  # #1721 config-only: `--path <L> <stage>`; no issue is read.
  if [ $# -lt 3 ]; then
    usage
    exit 2
  fi
  case "$2" in
    A|B|C|D) ;;
    *)
      usage
      exit 2
      ;;
  esac
  CONFIG_ONLY=1
  N="-"
  CFG_PATH_LETTER="$2"
  STAGE="$3"
else
  N="$1"
  STAGE="$2"
fi

case "$STAGE" in
  plan|plan-eval|pr-eval) ;;
  *)
    usage
    exit 2
    ;;
esac

# --- Self-resolve config (export-on-source) ---------------------------------
# Same pattern as resolve-execute-dispatch.sh: source the co-located
# _resolve-config.sh so PIPELINE_STAGE_MODEL_PR_EVAL /
# PIPELINE_STAGE_MODEL_PLAN_EVAL / PIPELINE_PATH_{A,B,C}_MODEL_PLAN /
# PIPELINE_PATH_D_MODEL_EXECUTE are available even when callers
# source-but-don't-export them.
_rsm_dir="$(dirname "${BASH_SOURCE[0]:-$0}")"
if [ -f "${_rsm_dir}/_resolve-config.sh" ]; then
  # shellcheck disable=SC1090,SC1091
  source "${_rsm_dir}/_resolve-config.sh"
fi

# --- Resolve the #1291 trust profile (ONE normalization, shared) ------------
# shellcheck source=scripts/_trust-profile.sh
. "${_rsm_dir}/_trust-profile.sh"
# shellcheck source=scripts/_effort.sh
. "${_rsm_dir}/_effort.sh"

REPO="${PIPELINE_REPO:-}"

# --- ONE issue fetch: feeds BOTH the path detection and the W2 match ---------
# Config-only (#1721): no fetch; empty title/body/labels.
RAW=""
if [ "$CONFIG_ONLY" = "0" ]; then
  RAW="$(gh issue view "$N" --repo "$REPO" --json title,body,labels 2>/dev/null || true)"
fi
TITLE="$(printf '%s' "$RAW" | jq -r '.title // ""' 2>/dev/null || true)"
BODY="$(printf '%s' "$RAW" | jq -r '.body // ""' 2>/dev/null || true)"
LABELS="$(printf '%s' "$RAW" | jq -r '[.labels[].name] | join(" ")' 2>/dev/null || true)"

# PATH detection — label precedence mirrors plan-issue Step 3a.
PATH_LETTER="B"
if printf '%s\n' "$LABELS" | grep -iqwE 'docs-only'; then
  PATH_LETTER="A"
elif printf '%s\n' "$LABELS" | grep -iqwE 'quick-fix'; then
  PATH_LETTER="D"
elif printf '%s\n' "$LABELS" | grep -iqwE 'multi-task'; then
  PATH_LETTER="C"
fi
[ "$CONFIG_ONLY" = "1" ] && PATH_LETTER="$CFG_PATH_LETTER"

# W2 high-uncertainty carve-out — DIRECT match of the shared regex against
# title+body+labels. REUSE the helper; do NOT redefine the regex (bug #1039).
# shellcheck source=scripts/_high-uncertainty-match.sh
. "${_rsm_dir}/_high-uncertainty-match.sh"
W2=0
if [ "$CONFIG_ONLY" = "0" ] \
   && printf '%s\n%s\n%s\n' "$TITLE" "$BODY" "$LABELS" | grep -iEq "$HIGH_UNCERTAINTY_RE"; then
  W2=1
fi

# --- Tier ladder -------------------------------------------------------------
tier() {
  case "$1" in
    haiku)  printf '1' ;;
    sonnet) printf '2' ;;
    opus)   printf '3' ;;
    fable)  printf '4' ;;
    *)      printf '0' ;;   # unrecognized token: honored verbatim, tier 0
  esac
}

MODEL=""
REASON=""
SKIP_OUT=""   # #1291: non-empty ⇒ emit the optional SKIP=true token
GATE_OUT=""   # #1429: non-empty ⇒ emit the optional GATE=<v> token

# --- plan ---------------------------------------------------------------------
# Sets PLAN_MODEL / PLAN_REASON. Also consumed by the plan-eval branch so the
# gate can follow its producer (the rule is encoded ONCE).
PLAN_MODEL=""
PLAN_REASON=""
PLAN_SOURCE="default"   # #1721: explicit iff a set knob produced PLAN_MODEL
resolve_plan() {
  local knob=""
  # #1720 per-path plan knobs. PATH D has no plan knob: its collapsed inline
  # agent plans on its EXECUTE model, so the defensive D arm reads that.
  case "$PATH_LETTER" in
    A) knob="${PIPELINE_PATH_A_MODEL_PLAN:-}" ;;
    B) knob="${PIPELINE_PATH_B_MODEL_PLAN:-}" ;;
    C) knob="${PIPELINE_PATH_C_MODEL_PLAN:-}" ;;
    D) knob="${PIPELINE_PATH_D_MODEL_EXECUTE:-}" ;;
  esac
  if [ -n "$knob" ]; then
    PLAN_MODEL="$knob"; PLAN_REASON="explicit-knob"; PLAN_SOURCE="explicit"
  else
    # Unset knob on every path: opus (#1513).
    PLAN_MODEL="opus"; PLAN_REASON="default-pin"
  fi
  # W2 refusal-risk carve-out wins over the default AND over an explicit knob.
  if [ "$W2" = "1" ]; then
    PLAN_MODEL="opus"; PLAN_REASON="high-uncertainty"; PLAN_SOURCE="default"
  fi
}

case "$STAGE" in
  plan)
    resolve_plan
    MODEL="$PLAN_MODEL"; REASON="$PLAN_REASON"
    ;;

  plan-eval)
    # Gate never below producer: tier-max(plan model, plan-eval knob).
    resolve_plan
    # #1720 B-knob floor: an unlabelled issue is planned on the B knob, then
    # plan-issue Step 5a may label it A/C/D, so this arm re-derives a different
    # PATH than its producer saw. Lift to a higher-tier B knob unless W2 fired.
    B_PLAN_KNOB="${PIPELINE_PATH_B_MODEL_PLAN:-}"
    if [ "$PATH_LETTER" != "B" ] && [ "$W2" != "1" ] && [ -n "$B_PLAN_KNOB" ] \
       && [ "$(tier "$B_PLAN_KNOB")" -gt "$(tier "$PLAN_MODEL")" ]; then
      PLAN_MODEL="$B_PLAN_KNOB"; PLAN_SOURCE="explicit"
    fi
    GATE_KNOB="${PIPELINE_STAGE_MODEL_PLAN_EVAL:-}"
    if [ -n "$GATE_KNOB" ]; then
      GATE_MODEL="$GATE_KNOB"; GATE_REASON="explicit-knob"
    else
      GATE_MODEL="opus"; GATE_REASON="default-pin"
    fi
    if [ "$(tier "$PLAN_MODEL")" -gt "$(tier "$GATE_MODEL")" ]; then
      MODEL="$PLAN_MODEL"; REASON="follows-producer"
    else
      MODEL="$GATE_MODEL"; REASON="$GATE_REASON"
    fi
    # #1291 lean: elide the gate where the second opinion buys least — the
    # CHEAP paths (A/D) with no W2 signal. The resolved MODEL is still emitted
    # verbatim, so a caller that ignores SKIP behaves exactly as before.
    if [ "$TRUST_PROFILE" = "lean" ] && [ "$W2" != "1" ] \
       && { [ "$PATH_LETTER" = "A" ] || [ "$PATH_LETTER" = "D" ]; }; then
      SKIP_OUT="true"
    fi
    # #1429 plan gate — normalized HERE and nowhere else (this arm is the knob's
    # only read-site, so a sourceable helper would create a second home for a
    # decision only this arm makes). Unset AND empty ⇒ annotate, silently
    # (#1437); an unrecognized value ⇒ annotate plus exactly ONE stderr WARN
    # (stdout is a machine-parsed token block, so the WARN must never reach it).
    PLAN_GATE_RAW="${PIPELINE_PLAN_GATE:-annotate}"
    case "$PLAN_GATE_RAW" in
      full|single|none|annotate) GATE_OUT="$PLAN_GATE_RAW" ;;
      *)
        echo "WARN: PIPELINE_PLAN_GATE='$PLAN_GATE_RAW' is not full|single|none|annotate — falling back to annotate." >&2
        GATE_OUT="annotate"
        ;;
    esac
    ;;

  pr-eval)
    # W3 as a real pin. No carve-out can lower it; only an explicit operator
    # knob can, and never silently.
    PR_KNOB="${PIPELINE_STAGE_MODEL_PR_EVAL:-}"
    if [ -n "$PR_KNOB" ]; then
      MODEL="$PR_KNOB"; REASON="explicit-knob"
      # Compare against the EXECUTE tier resolved by the same single source the
      # execute dispatch consumes. A gate below its producer is exactly the
      # failure this design exists to prevent — honored, but never silent.
      if [ "$CONFIG_ONLY" = "1" ]; then
        EXEC_SPEC="$(PIPELINE_REPO="$REPO" bash "${_rsm_dir}/resolve-execute-dispatch.sh" --path "$PATH_LETTER" 2>/dev/null || true)"
      else
        EXEC_SPEC="$(PIPELINE_REPO="$REPO" bash "${_rsm_dir}/resolve-execute-dispatch.sh" "$N" "$PATH_LETTER" 2>/dev/null || true)"
      fi
      EXEC_MODEL="$(printf '%s\n' "$EXEC_SPEC" | sed -n 's/^MODEL=\(.*\)$/\1/p' | head -1)"
      if [ -n "$EXEC_MODEL" ] && [ "$(tier "$MODEL")" -lt "$(tier "$EXEC_MODEL")" ]; then
        echo "WARN: PIPELINE_STAGE_MODEL_PR_EVAL=$MODEL is BELOW the resolved PATH $PATH_LETTER execute tier ($EXEC_MODEL) for issue $N — the pr-eval gate is running under its producer. Override honored; fix the knob or accept a weaker auto-merge gate." >&2
      fi
    else
      MODEL="opus"; REASON="default-pin"
    fi
    ;;
esac

# --- #1634 effort: per-stage default + knob, W2 floor (shared helper) ---------
case "$STAGE" in
  plan)      EFFORT_RAW="${PIPELINE_STAGE_EFFORT_PLAN:-}"
             EFFORT="$(resolve_effort PIPELINE_STAGE_EFFORT_PLAN "$EFFORT_RAW" medium "$W2")" ;;
  plan-eval) EFFORT_RAW="${PIPELINE_STAGE_EFFORT_PLAN_EVAL:-}"
             EFFORT="$(resolve_effort PIPELINE_STAGE_EFFORT_PLAN_EVAL "$EFFORT_RAW" high "$W2")" ;;
  pr-eval)   EFFORT_RAW="${PIPELINE_STAGE_EFFORT_PR_EVAL:-}"
             EFFORT="$(resolve_effort PIPELINE_STAGE_EFFORT_PR_EVAL "$EFFORT_RAW" high "$W2")" ;;
esac

# --- #1721 config-only provenance -------------------------------------------
MODEL_SOURCE="default"
if [ "$REASON" = "explicit-knob" ]; then
  MODEL_SOURCE="explicit"
elif [ "$REASON" = "follows-producer" ]; then
  MODEL_SOURCE="$PLAN_SOURCE"
fi

echo "ISSUE=$N"
echo "STAGE=$STAGE"
echo "PATH=$PATH_LETTER"
echo "MODEL=$MODEL"
echo "REASON=$REASON"
echo "EFFORT=$EFFORT"
if [ -n "$GATE_OUT" ]; then
  echo "GATE=$GATE_OUT"
fi
if [ -n "$SKIP_OUT" ]; then
  echo "SKIP=true"
fi
if [ "$CONFIG_ONLY" = "1" ]; then
  echo "MODEL_SOURCE=$MODEL_SOURCE"
  echo "EFFORT_SOURCE=$(effort_source "$EFFORT_RAW")"
fi
exit 0
