#!/bin/bash
set -uo pipefail
#
# calibration-run.sh — DOGFOOD-ONLY driver for the §8 calibration slate
# (issue #1280, tracker #1271, spec
# docs/superpowers/specs/2026-09-05-harness-evolve-loop-design.md §8).
#
# Real-work retros cannot isolate cause: the workload differs every cycle.
# The calibration slate holds the INPUTS fixed (nine template issues at tag
# `calib-base` in a purpose-built consumer sandbox) so the harness version is
# the only variable, and doubles as the end-to-end regression suite the unit
# tests are not.
#
# Modes (mutually exclusive):
#   --bootstrap  Create/adopt the sandbox repo, clone it, sync the harness
#                template into it, seed labels, tag `calib-base`. Idempotent:
#                every step is guarded, so a re-run is a no-op. A template
#                sync that commits on top of `calib-base` re-anchors the tag
#                to it (#1477), so the next --reset keeps the fix.
#   --retag      Force `calib-base` onto the sandbox HEAD (local + remote) —
#                the explicit form, for a sandbox edited by hand (#1477).
#   --reset      Force the sandbox back to `calib-base`, reap stale calib
#                issues, recreate the nine slate issues, and re-materialize
#                .claude/settings.local.json from the harness template so the
#                sandbox always carries the current cost-capture hooks. Prints
#                `CALIB-ISSUES`.
#   --dry-run    Print the headless launch command that --run would execute
#                and exit 0. Makes NO network call and launches NO claude.
#   --run        --reset (which now also archives the sandbox's PREVIOUS run
#                logs, #1408), stage the harness for the session to load,
#                then run the launch for real under `timeout`, then emit the
#                per-issue `CALIB` block + `CALIB-TOTAL`, tee'd to
#                $HARNESS/docs/retros/calib/<UTC date>T<HHMM>Z.txt for the
#                retro to ingest (scripts/run-retro.sh) — minute-granular so a
#                same-day re-run gets its own artifact rather than
#                overwriting the prior run's. The session's own output is
#                tee'd beside it as <UTC date>T<HHMM>Z.log. A run that never
#                really started (no PR, stopped to ask, hit the cap, or wrote no
#                capture log) leads the block with
#                `CALIB-ABORT reason=<no-pr|held|timeout|no-cost-log>` and
#                reports no score rather than grading the failure as a
#                regression.
#
# EVERY network / launch call goes through the single dispatch() seam below,
# which --dry-run replaces with a printf. That is what makes the test suite
# hermetic: tests/test-calibration-run.sh needs neither a real `gh` nor a real
# `claude`, and --dry-run short-circuits before any side effect.
#
# Env seams (all optional):
#   PIPELINE_CALIB_REPO      sandbox repo slug        (default rjskene/pipeline-calib)
#   PIPELINE_CALIB_DIR       sandbox clone dir        (default $HOME/.claude/calib/pipeline-calib)
#   PIPELINE_CALIB_REMOTE    git URL to clone         (default: `gh repo clone`)
#   PIPELINE_CALIB_TIMEOUT   headless run cap, sec    (default 10800,
#                            sized for the six-issue v2 slate; v3 has nine)
#   PIPELINE_CALIB_BASE_TAG  reset anchor tag         (default calib-base)
#   PIPELINE_CALIB_ISSUE_IDS pre-resolved slate ids   (default: --reset's output)
#   PIPELINE_CALIB_RUN_TAG   slate title tag, r<digits> (default r<ddHHMM> UTC, #1573)
# Plus PIPELINE_TRUST_PROFILE, which this script EXPORTS (never reads) into the
# headless run's environment from --profile; dev/calib/template/pipeline.config
# passes it through (${PIPELINE_TRUST_PROFILE:-strict}) so the sandbox resolvers
# run under the profile under test (#1291).
# That launch environment also sets PIPELINE_HEADLESS=true (the marker of
# the fullsend headless contract, read by enforce-headless-no-ask.py,
# enforce-ci-wait.py and the skills; an injected var, not a knob) and UNSETS
# ALLOW_ORCHESTRATOR_EDIT, which the loop session driving this script exports —
# a harmless legacy scrub: no shipped hook reads it since #1635 (removal: #1636).
#
# Usage:
#   bash scripts/calibration-run.sh --bootstrap
#   bash scripts/calibration-run.sh --reset
#   bash scripts/calibration-run.sh --dry-run [--profile strict|lean] [--model sonnet|opus]
#   bash scripts/calibration-run.sh --dry-run [--effort-plan E] [--effort-b-execute E] [--effort-d-execute E]
#   bash scripts/calibration-run.sh --run --profile strict --model sonnet
#   bash scripts/calibration-run.sh --help
#
# Exit codes: 0 ok · 1 runtime failure · 2 invalid arguments.
#

print_usage() {
  cat <<'USAGE'
Usage: scripts/calibration-run.sh (--bootstrap|--retag|--reset|--dry-run|--run) [options]

Drives the §8 calibration slate: a fixed nine-issue workload run against a
purpose-built consumer sandbox so the harness version is the only variable.

Modes (exactly one, mutually exclusive):
  --bootstrap      Create/adopt + clone the sandbox, sync the harness
                   template, seed labels, tag calib-base. Idempotent. A
                   template sync that commits re-anchors calib-base to it.
  --retag          Force calib-base onto the sandbox HEAD (local + remote),
                   for a sandbox edited by hand. No-op when already there.
  --reset          Force the sandbox back to calib-base, recreate the nine
                   slate issues, and refresh .claude/settings.local.json from
                   the harness template. Prints `CALIB-ISSUES <n1> ... <n9>`.
  --dry-run        Print the headless launch command and exit. No network
                   call, no claude launch, no sandbox mutation.
  --run            --reset, then run the launch for real, then emit the
                   per-issue CALIB summary block + CALIB-TOTAL.

Options:
  --profile P      strict|lean  (default strict) — harness profile under test.
  --model M        sonnet|opus  (default sonnet) — model for the headless run.
  --harness DIR    Harness (pipeline repo) under test; becomes both
                   CLAUDE_PLUGIN_ROOT and --plugin-dir for the headless run.
                   Default: the repo containing this script.
  --hooks H        on|off  (default on) — off strips every PreToolUse guard
                   hook and the enforce-ci-wait Stop hook from the STAGED
                   manifest (hook-necessity experiment, backlog #12).
  --executor-model M  opus|sonnet  (default unset = the harness default, Opus
                   per #1420) — sets PIPELINE_PATH_B_MODEL_EXECUTE in the
                   sandbox session, pinning the model of the SINGLE PATH B
                   execute agent (backlog #2/#28).
  --plan-gate F    full|single|none|annotate  (default unset = the harness
                   default, `annotate` since #1437) — sets PIPELINE_PLAN_GATE
                   in the sandbox session, varying how many plan-eval
                   dispatches the plan-approval gate is worth (outer-loop
                   step 4, #1429; annotate, #1435).
  --pre-pr-review R  on|off  (default unset = the harness default, off) — sets
                   PIPELINE_PRE_PR_REVIEW (true|false) in the sandbox session,
                   toggling execute Step 8's pre-PR review loop on PATH A/B/C
                   (#1464). --no-pre-pr-review = off.
  --path-c-fanout F  on|off  (default unset = the harness default, off) — sets
                   PIPELINE_PATH_C_FANOUT (true|false) in the sandbox session,
                   toggling the PATH C per-leaf tdd-implementer fan-out vs one
                   inline execute agent (#1486).
  --effort-plan E  low|medium|high|xhigh  (default unset = the harness
                   default, medium) — sets PIPELINE_STAGE_EFFORT_PLAN in the
                   sandbox session, the plan stage's reasoning effort (#1656).
  --effort-b-execute E  low|medium|high|xhigh  (default unset = the harness
                   default, high) — sets PIPELINE_PATH_B_EFFORT_EXECUTE, the
                   PATH B execute agent's reasoning effort (#1656).
  --effort-d-execute E  low|medium|high|xhigh  (default unset = the harness
                   default, high) — sets PIPELINE_PATH_D_EFFORT_EXECUTE, the
                   PATH D execute agent's reasoning effort (#1656). The W2
                   high-uncertainty floor still lifts low|medium to high.
  --help           Print this banner and exit 0.

The headless session is launched with ALLOW_ORCHESTRATOR_EDIT unset (a harmless
legacy scrub; no shipped hook reads it), and with PIPELINE_HEADLESS=true
so the session knows nobody is there to answer a question.
USAGE
}

# ---------------------------------------------------------------------------
# Arg parsing
# ---------------------------------------------------------------------------

MODE=""
PROFILE="strict"
MODEL="sonnet"
HARNESS_ARG=""
DRY_RESET=0
HOOKS="on"
# Empty = "do not set it at all", so the sandbox session keeps whatever the
# harness resolves on its own (Sonnet, #1042). Never defaulted to a value here:
# pinning one would silently make every run an arm of this experiment (#1414).
EXECUTOR_MODEL=""
# Same contract for the plan-gate arm (#1429): empty = "leave PIPELINE_PLAN_GATE
# unset", so the sandbox session keeps the harness default (`annotate` since
# #1437). Pinning a value here would make every run an arm of this experiment.
PLAN_GATE=""
# Same contract for the pre-PR-review arm (#1464): empty = "leave
# PIPELINE_PRE_PR_REVIEW unset" (harness default off since #1482; `on` is the
# opt-in arm).
PRE_PR_REVIEW=""
# Same contract for the PATH C fan-out arm (#1486): empty = "leave
# PIPELINE_PATH_C_FANOUT unset" (harness default off; `on` is the opt-in arm).
PATH_C_FANOUT=""
# Same contract for the effort arms (#1656): empty = "leave the #1634 EFFORT
# knob unset" (harness default plan=medium, B/D execute=high).
EFFORT_PLAN=""
EFFORT_B_EXEC=""
EFFORT_D_EXEC=""

die_usage() { echo "calibration-run: ERROR: $1" >&2; exit 2; }
die_run()   { echo "calibration-run: ERROR: $1" >&2; exit 1; }
warn()      { echo "calibration-run: WARN: $1" >&2; }

set_mode() {
  # --reset + --dry-run (either order) compose into a free reset PREVIEW.
  if { [ "$MODE" = reset ] && [ "$1" = dry-run ]; } || { [ "$MODE" = dry-run ] && [ "$1" = reset ]; }; then
    MODE=reset; DRY_RESET=1; return 0
  fi
  if [ -n "$MODE" ]; then
    die_usage "--$MODE and --$1 are mutually exclusive (pick one of --bootstrap|--retag|--reset|--dry-run|--run)"
  fi
  MODE="$1"
}

# require_value "$@" — guards every `shift 2` below. Without it a value-taking
# flag in LAST position leaves `shift 2` with $#=1: the shift fails, the token
# is never consumed, and the parser spins forever printing nothing. Call it as
# `require_value "$@"` so $1 is the flag name and $# is what remains.
require_value() { [ $# -ge 2 ] || die_usage "$1 requires a value"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h)    print_usage; exit 0 ;;
    --bootstrap)  set_mode bootstrap; shift ;;
    --retag)      set_mode retag; shift ;;
    --reset)      set_mode reset; shift ;;
    --dry-run)    set_mode dry-run; shift ;;
    --run)        set_mode run; shift ;;
    --profile)    require_value "$@"; PROFILE="$2"; shift 2 ;;
    --profile=*)  PROFILE="${1#--profile=}"; shift ;;
    --model)      require_value "$@"; MODEL="$2"; shift 2 ;;
    --model=*)    MODEL="${1#--model=}"; shift ;;
    --harness)    require_value "$@"; HARNESS_ARG="$2"; shift 2 ;;
    --harness=*)  HARNESS_ARG="${1#--harness=}"; shift ;;
    --hooks)      require_value "$@"; HOOKS="$2"; shift 2 ;;
    --hooks=*)    HOOKS="${1#--hooks=}"; shift ;;
    --executor-model)   require_value "$@"; EXECUTOR_MODEL="$2"; shift 2 ;;
    --executor-model=*) EXECUTOR_MODEL="${1#--executor-model=}"; shift ;;
    --plan-gate)        require_value "$@"; PLAN_GATE="$2"; shift 2 ;;
    --plan-gate=*)      PLAN_GATE="${1#--plan-gate=}"; shift ;;
    --pre-pr-review)    require_value "$@"; PRE_PR_REVIEW="$2"; shift 2 ;;
    --pre-pr-review=*)  PRE_PR_REVIEW="${1#--pre-pr-review=}"; shift ;;
    --no-pre-pr-review) PRE_PR_REVIEW="off"; shift ;;
    --path-c-fanout)    require_value "$@"; PATH_C_FANOUT="$2"; shift 2 ;;
    --path-c-fanout=*)  PATH_C_FANOUT="${1#--path-c-fanout=}"; shift ;;
    --effort-plan)        require_value "$@"; EFFORT_PLAN="$2"; shift 2 ;;
    --effort-plan=*)      EFFORT_PLAN="${1#--effort-plan=}"; shift ;;
    --effort-b-execute)   require_value "$@"; EFFORT_B_EXEC="$2"; shift 2 ;;
    --effort-b-execute=*) EFFORT_B_EXEC="${1#--effort-b-execute=}"; shift ;;
    --effort-d-execute)   require_value "$@"; EFFORT_D_EXEC="$2"; shift 2 ;;
    --effort-d-execute=*) EFFORT_D_EXEC="${1#--effort-d-execute=}"; shift ;;
    *)            die_usage "unknown arg: $1" ;;
  esac
done

case "$PROFILE" in
  strict|lean) ;;
  *) die_usage "--profile must be one of strict|lean (got: ${PROFILE:-<empty>})" ;;
esac
case "$MODEL" in
  sonnet|opus) ;;
  *) die_usage "--model must be one of sonnet|opus (got: ${MODEL:-<empty>})" ;;
esac
case "$HOOKS" in
  on|off) ;;
  *) die_usage "--hooks must be one of on|off (got: ${HOOKS:-<empty>})" ;;
esac
# Empty is legal here (and is the default): it means "leave the knob unset".
case "$EXECUTOR_MODEL" in
  ''|opus|sonnet) ;;
  *) die_usage "--executor-model must be one of opus|sonnet (got: $EXECUTOR_MODEL)" ;;
esac
# Empty is legal here too (and is the default): "leave the knob unset".
case "$PLAN_GATE" in
  ''|full|single|none|annotate) ;;
  *) die_usage "--plan-gate must be one of full|single|none|annotate (got: $PLAN_GATE)" ;;
esac
case "$PRE_PR_REVIEW" in
  ''|on|off) ;;
  *) die_usage "--pre-pr-review must be one of on|off (got: $PRE_PR_REVIEW)" ;;
esac
case "$PATH_C_FANOUT" in
  ''|on|off) ;;
  *) die_usage "--path-c-fanout must be one of on|off (got: $PATH_C_FANOUT)" ;;
esac
# #1656: validated HERE (rc 2) rather than left to resolve_effort's
# WARN-and-fallback, so a typo never silently runs the default arm.
case "$EFFORT_PLAN" in
  ''|low|medium|high|xhigh) ;;
  *) die_usage "--effort-plan must be one of low|medium|high|xhigh (got: $EFFORT_PLAN)" ;;
esac
case "$EFFORT_B_EXEC" in
  ''|low|medium|high|xhigh) ;;
  *) die_usage "--effort-b-execute must be one of low|medium|high|xhigh (got: $EFFORT_B_EXEC)" ;;
esac
case "$EFFORT_D_EXEC" in
  ''|low|medium|high|xhigh) ;;
  *) die_usage "--effort-d-execute must be one of low|medium|high|xhigh (got: $EFFORT_D_EXEC)" ;;
esac
if [ -z "$MODE" ]; then
  die_usage "one of --bootstrap|--retag|--reset|--dry-run|--run is required"
fi
# #1573: one tag per invocation, appended to every slate title as " [<tag>]" so
# branch slugs differ run to run. r<digits> only: the reap strips exactly that.
CALIB_RUN_TAG="${PIPELINE_CALIB_RUN_TAG:-r$(date -u +%d%H%M)}"
[[ "$CALIB_RUN_TAG" =~ ^r[0-9]+$ ]] || die_usage "PIPELINE_CALIB_RUN_TAG must be r<digits> (got: $CALIB_RUN_TAG)"

# ---------------------------------------------------------------------------
# Resolution
# ---------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HARNESS="${HARNESS_ARG:-$(cd "$SCRIPT_DIR/.." && pwd)}"
[ -d "$HARNESS" ] || die_usage "--harness is not a directory: $HARNESS"

CALIB_REPO="${PIPELINE_CALIB_REPO:-rjskene/pipeline-calib}"
SANDBOX="${PIPELINE_CALIB_DIR:-$HOME/.claude/calib/pipeline-calib}"
CALIB_REMOTE="${PIPELINE_CALIB_REMOTE:-}"
CALIB_TIMEOUT="${PIPELINE_CALIB_TIMEOUT:-10800}"
BASE_TAG="${PIPELINE_CALIB_BASE_TAG:-calib-base}"
ISSUE_IDS="${PIPELINE_CALIB_ISSUE_IDS:-}"

TEMPLATE_DIR="$HARNESS/dev/calib/template"
SLATE_DIR="$HARNESS/dev/calib/slate"
CALIB_OUT_DIR="$HARNESS/docs/retros/calib"

# abs_path <dir> — the resolved, symlink-free path of a directory; the input
# unchanged when it does not exist. Avoids depending on `realpath`.
abs_path() { ( cd "$1" 2>/dev/null && pwd -P ) || printf '%s' "$1"; }

# needs_staging — TRUE when the harness lives OUTSIDE ~/.claude. The sandbox
# session classifies every read/write against its OWN project boundary: the
# session's project dir (the sandbox) and ~/.claude pass unprompted, anything
# else needs an escalation nobody is there to grant. A --plugin-dir anywhere
# else therefore has its own scripts blocked from inside the run — run #1 died
# 87 s in that way. See stage_harness().
needs_staging() {
  local h c
  h="$(abs_path "$HARNESS")"
  c="$(abs_path "$HOME/.claude")"
  case "$h/" in "$c"/*) return 1 ;; esac
  return 0
}

# TWO HARNESS ROLES, one variable each. HARNESS is the ORIGINAL checkout and
# stays the source of the template, the slate, doctor.sh,
# cost-latency-report.sh and CALIB_OUT_DIR — which is why the run's .txt/.log
# substrate lands in the original by construction. LAUNCH_HARNESS is only what
# the sandbox session loads. The stage is a sibling of the sandbox clone inside
# the calib dir (default $HOME/.claude/calib/harness), derived rather than
# configured so it needs no knob and follows PIPELINE_CALIB_DIR in tests.
STAGE_DIR="$(dirname "$SANDBOX")/harness"
LAUNCH_HARNESS="$HARNESS"
needs_staging && LAUNCH_HARNESS="$STAGE_DIR"

# The template ships the sandbox's Claude local-settings file FLAT (a normal
# tracked file); --bootstrap materializes it under the sandbox's own .claude/
# dir. Destination is composed from $SANDBOX at runtime — never a literal path.
TEMPLATE_SETTINGS_BASENAME="claude-settings.local.json"
LOCAL_SETTINGS_BASENAME="settings.local.json"

DRY=0
{ [ "$MODE" = "dry-run" ] || [ "$DRY_RESET" -eq 1 ]; } && DRY=1

SLATE_DIRS=()
LAUNCH=()

# ---------------------------------------------------------------------------
# dispatch() — THE single network / launch seam
# ---------------------------------------------------------------------------
# Under --dry-run every call is replaced by one `CALIB-LAUNCH` preview line
# (which also carries the resolved sandbox cwd), so nothing leaves the box.
dispatch() {
  if [ "$DRY" -eq 1 ]; then
    printf 'CALIB-LAUNCH cwd=%s %s\n' "$SANDBOX" "$*"
    return 0
  fi
  "$@"
}

# calib_env_prefix — one `-u <name>` token per line, per PIPELINE_* variable
# name currently EXPORTED in this shell. An operator shell that has sourced
# the clone's pipeline.config (`set -a`) exports PIPELINE_REPO,
# PIPELINE_PROJECT_ROOT, PIPELINE_USE_LOCAL_PLUGIN, PIPELINE_BASE_BRANCH and
# ~25 more; left alone `env`'s default "inherit everything" behavior passes
# every one of them straight through into both the headless launch and the
# label-seed subshell, redirecting either at the operator's own harness repo
# instead of the sandbox under test (#1390 — calibration run #6: 0/5,
# CALIB-ABORT reason=no-pr after the slate lookup ran against the inherited
# PIPELINE_REPO). Callers `readarray` this into an argv array and splice it
# into an `env` invocation BEFORE their own explicit KEY=value settings, so
# the unset happens first and the explicit set wins.
calib_env_prefix() {
  local name
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    printf -- '-u\n%s\n' "$name"
  done < <(compgen -e | grep '^PIPELINE_')
}

build_launch() {
  local ids="$ISSUE_IDS"
  if [ -z "$ids" ]; then
    # --dry-run preview before --reset has resolved real ids: one N<k> slot
    # per slate dir, derived from the slate itself so an added/removed dir
    # never leaves the preview showing the wrong width (#1395).
    ids="$(slate_titles | awk '{ printf "N%d ", NR }')"
    ids="${ids% }"
  fi
  local -a scrub
  readarray -t scrub < <(calib_env_prefix)
  # #1414: the executor-model arm is an ENV knob, not a `claude` CLI flag —
  # resolve-execute-dispatch.sh reads PIPELINE_PATH_B_MODEL_EXECUTE inside the
  # sandbox session. Spliced AFTER ${scrub[@]} (which `-u`s it along with every
  # other inherited PIPELINE_*), so the explicit set wins exactly the way
  # PIPELINE_TRUST_PROFILE does. Empty arm = no token at all, not an empty set.
  local -a bexec_env=()
  [ -n "$EXECUTOR_MODEL" ] && bexec_env=("PIPELINE_PATH_B_MODEL_EXECUTE=$EXECUTOR_MODEL")
  # #1429: the plan-gate arm is an ENV knob too — resolve-stage-model.sh's
  # plan-eval arm reads PIPELINE_PLAN_GATE inside the sandbox session and emits
  # GATE=<v> for fullsend to consume. Same splice position and same empty-arm
  # semantics as bexec_env above.
  local -a plan_gate_env=()
  [ -n "$PLAN_GATE" ] && plan_gate_env=("PIPELINE_PLAN_GATE=$PLAN_GATE")
  # #1464: the pre-PR-review arm — on|off maps onto the boolean knob execute
  # Step 8 reads; empty sets nothing (same splice semantics as above).
  local -a pre_pr_env=()
  case "$PRE_PR_REVIEW" in
    on)  pre_pr_env=("PIPELINE_PRE_PR_REVIEW=true") ;;
    off) pre_pr_env=("PIPELINE_PRE_PR_REVIEW=false") ;;
  esac
  # #1486: the PATH C fan-out arm — on|off maps onto the boolean knob the
  # resolver reads; empty sets nothing (same splice semantics).
  local -a path_c_fanout_env=()
  case "$PATH_C_FANOUT" in
    on)  path_c_fanout_env=("PIPELINE_PATH_C_FANOUT=true") ;;
    off) path_c_fanout_env=("PIPELINE_PATH_C_FANOUT=false") ;;
  esac
  # #1656: the effort arms — each set arm pins its #1634 EFFORT knob, which
  # resolve-stage-model.sh / resolve-execute-dispatch.sh read inside the
  # sandbox session; empty sets nothing (same splice semantics).
  local -a effort_env=()
  [ -n "$EFFORT_PLAN" ] && effort_env+=("PIPELINE_STAGE_EFFORT_PLAN=$EFFORT_PLAN")
  [ -n "$EFFORT_B_EXEC" ] && effort_env+=("PIPELINE_PATH_B_EFFORT_EXECUTE=$EFFORT_B_EXEC")
  [ -n "$EFFORT_D_EXEC" ] && effort_env+=("PIPELINE_PATH_D_EFFORT_EXECUTE=$EFFORT_D_EXEC")
  # `-u ALLOW_ORCHESTRATOR_EDIT`: the loop session that drives this script
  # exports it; a harmless legacy scrub since no shipped hook reads it after
  # #1635 (removal is #1636). PIPELINE_HEADLESS marks the session as unattended.
  # `${scrub[@]}` comes FIRST so every inherited PIPELINE_* is unset before the
  # explicit sets below run (#1390).
  # #1421: the headless rail is the operator-owned permission mode plus the
  # PermissionRequest bridge, not "grant everything unseen".
  #   auto (default) -> `--permission-mode auto --permission-prompts none` and an
  #                     exported bridge dir, so an escalation is QUEUED for the
  #                     operator instead of denied outright or granted blind.
  #   bypass         -> the old flag, no bridge dir: the one-run escape hatch for
  #                     a launch nobody is watching.
  # The queue dir is $HARNESS, NOT $LAUNCH_HARNESS: the stage is refreshed by
  # `checkout --force --detach` every run, and it is not where the operator's
  # interactive session is sitting. It is spliced AFTER "${scrub[@]}" (which
  # `-u`s every inherited PIPELINE_*, #1390), so the explicit set wins.
  # #1579: unconditional — every sandbox feature branch carries the run tag.
  local -a branch_suffix_env=("PIPELINE_BRANCH_SUFFIX=$CALIB_RUN_TAG")
  local -a perm_argv bridge_env=()
  case "${PIPELINE_HEADLESS_PERMISSIONS:-auto}" in
    bypass) perm_argv=(--dangerously-skip-permissions) ;;
    *)      perm_argv=(--permission-mode auto --permission-prompts none)
            bridge_env=("PIPELINE_PERMISSION_BRIDGE_DIR=$HARNESS/.claude/scratch/permission-queue") ;;
  esac
  LAUNCH=(env "${scrub[@]}" -u ALLOW_ORCHESTRATOR_EDIT "CLAUDE_PLUGIN_ROOT=$LAUNCH_HARNESS"
          "PIPELINE_TRUST_PROFILE=$PROFILE" "${bexec_env[@]}" "${plan_gate_env[@]}"
          "${branch_suffix_env[@]}"
          "${pre_pr_env[@]}" "${path_c_fanout_env[@]}" "${effort_env[@]}"
          PIPELINE_HEADLESS=true
          "${bridge_env[@]}"
          CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0
          timeout "$CALIB_TIMEOUT"
          claude -p "/pipeline:fullsend $ids"
          --plugin-dir "$LAUNCH_HARNESS" --model "$MODEL" "${perm_argv[@]}")
}

# ---------------------------------------------------------------------------
# --bootstrap (every step guarded: a re-run is a no-op)
# ---------------------------------------------------------------------------

ensure_remote_repo() {
  if dispatch gh repo view "$CALIB_REPO" >/dev/null 2>&1; then
    echo "calib: sandbox repo $CALIB_REPO already exists — adopting"
    return 0
  fi
  dispatch gh repo create "$CALIB_REPO" --private \
    || { warn "could not create $CALIB_REPO — assuming it exists"; return 0; }
}

ensure_clone() {
  [ -d "$SANDBOX/.git" ] && return 0
  mkdir -p "$(dirname "$SANDBOX")" || return 1
  if [ -n "$CALIB_REMOTE" ]; then
    dispatch git clone --quiet "$CALIB_REMOTE" "$SANDBOX" || return 1
  else
    dispatch gh repo clone "$CALIB_REPO" "$SANDBOX" || return 1
  fi
}

# clean_untracked — remove untracked, non-ignored files outside .claude/ from
# the sandbox (#1599). After calibration run 52 the Playwright MCP server's
# .playwright-mcp/ directory survived --reset and --bootstrap committed it into
# the seed. No -x: ignored files (.calib/, .claude/logs/) are never touched;
# ':(exclude).claude' keeps untracked .claude/ state. The count comes from
# ls-files (same pathspec), since `git clean -d` reports a directory as one entry.
clean_untracked() {
  [ -d "$SANDBOX/.git" ] || return 0
  local n
  n="$(git -C "$SANDBOX" ls-files --others --exclude-standard -- . ':(exclude).claude' | wc -l)"
  [ "$n" -gt 0 ] || return 0
  dispatch git -C "$SANDBOX" clean -fdq -- . ':(exclude).claude' || return 1
  echo "calib: removed $n untracked file(s)"
}

sync_template() {
  if [ ! -d "$TEMPLATE_DIR" ]; then
    warn "no template at $TEMPLATE_DIR — nothing to sync"
    return 0
  fi
  if command -v rsync >/dev/null 2>&1; then
    rsync -a --exclude '.git' "$TEMPLATE_DIR"/ "$SANDBOX"/ || return 1
  else
    ( cd "$TEMPLATE_DIR" && tar cf - . ) | ( cd "$SANDBOX" && tar xf - ) || return 1
  fi
  # #1576: rsync -a / tar never delete, so a file the template dropped stayed
  # tracked and kept riding the seed. Reconcile TRACKED files only — not
  # rsync --delete, which would sweep untracked run state and has no tar
  # equivalent. .claude/ is skipped: commit_sandbox owns it via rm --cached.
  [ -d "$SANDBOX/.git" ] || return 0
  local p
  while IFS= read -r -d '' p; do
    case "$p" in .claude/*) continue ;; esac
    if [ -e "$TEMPLATE_DIR/$p" ] || [ -L "$TEMPLATE_DIR/$p" ]; then continue; fi
    dispatch git -C "$SANDBOX" rm --quiet -- "$p" || return 1
    echo "calib: template no longer has $p — removed from the sandbox"
  done < <(git -C "$SANDBOX" ls-files -z)
}

# materialize_local_settings — refresh the sandbox's .claude/settings.local.json
# from the HARNESS TEMPLATE (never from the sandbox's own flat copy). #1395: on
# the operator's host the sandbox's settings.local.json is untracked AND
# covered by a global git-ignore rule, so neither `--bootstrap` (a one-time
# write) nor `git reset --hard` ever refreshes it — every hook added to the
# template since the first bootstrap (log_subagent.py, capture_agent_cost.py)
# never reached a single measured run. Called from both cmd_bootstrap() and
# cmd_reset(), so every reset re-syncs it, not just the first one.
#
# All three mutating calls are routed through dispatch() so `--reset --dry-run`
# previews the copy and mutates nothing; the hook-count line is an OBSERVATION,
# not a mutation, so it is unconditional and appears in the dry-run preview too.
materialize_local_settings() {
  local src="$TEMPLATE_DIR/$TEMPLATE_SETTINGS_BASENAME"
  [ -f "$src" ] || { warn "no template settings at $src"; return 0; }
  dispatch mkdir -p "$SANDBOX/.claude" || return 1
  dispatch cp -f "$src" "$SANDBOX/.claude/$LOCAL_SETTINGS_BASENAME" || return 1
  # sync_template rsyncs the template's flat file into the sandbox root; the
  # real refresh consumes it so it is never left behind as sandbox cruft.
  dispatch rm -f "$SANDBOX/$TEMPLATE_SETTINGS_BASENAME" || return 1
  # #1404: Claude Code refuses ${CLAUDE_PLUGIN_ROOT} in a settings-level hook
  # (the variable is only honored inside a plugin's own hooks/hooks.json), so
  # the template's placeholder is dead on arrival in the sandbox — every
  # PostToolUse(Agent) hook exited 1 with that exact message in run #7 and the
  # cost log was never written. Rewrite the literal token to the absolute
  # staged-harness path on every refresh; sed against an already-rewritten
  # file matches nothing, so this is idempotent by construction.
  dispatch sed -i "s|\${CLAUDE_PLUGIN_ROOT}|$LAUNCH_HARNESS|g" \
    "$SANDBOX/.claude/$LOCAL_SETTINGS_BASENAME" || return 1
  local n
  n="$(jq '[.hooks[]?[]?.hooks[]?] | length' "$src" 2>/dev/null)"
  case "$n" in ''|*[!0-9]*) n=0 ;; esac
  echo "calib: settings.local.json refreshed from template ($n hooks) -> $LAUNCH_HARNESS"
}

commit_sandbox() {
  git -C "$SANDBOX" add --all -- . || return 1
  # #1412: keep .claude/settings.local.json perpetually UNTRACKED, on every
  # host. materialize_local_settings() only ever mutates it in the working
  # tree (never commits it) — on operators' hosts that happen to carry a
  # global git-ignore rule for it (#1395), `git add --all` above silently
  # skips it and this is a no-op. Without such a rule (every CI runner: a
  # bare container with no ~/.config/git/ignore) `git add --all` stages it
  # like any other file, it gets committed here, and the very next
  # sync_sandbox_after_run() `git reset --hard origin/main` — which runs
  # AFTER every measured launch — throws away whatever
  # materialize_local_settings() wrote for THIS run and restores the stale
  # committed copy instead.
  # `--ignore-unmatch` makes this safe whether or not `add --all` staged it.
  git -C "$SANDBOX" rm --cached --ignore-unmatch --quiet \
    -- ".claude/$LOCAL_SETTINGS_BASENAME" || return 1
  # #1478: run artifacts never ride the seed commit. A tracked
  # .claude/logs-archive/<ts>/agent-costs.jsonl in calib-base is restored by
  # every --reset and re-prices a prior run's rows. On a sandbox whose logs were
  # already committed this also stages their removal (one-time cleanup).
  git -C "$SANDBOX" rm --cached -r --ignore-unmatch --quiet \
    -- .claude/logs .claude/logs-archive || return 1
  if git -C "$SANDBOX" diff --cached --quiet 2>/dev/null; then
    return 0   # already in sync — no commit, no churn
  fi
  git -C "$SANDBOX" commit --quiet -m "chore(calib): seed sandbox from harness template" || return 1
}

push_main() {
  dispatch git -C "$SANDBOX" push --quiet origin HEAD:refs/heads/main
}

tag_base() {
  if git -C "$SANDBOX" rev-parse -q --verify "refs/tags/$BASE_TAG" >/dev/null 2>&1; then
    return 0   # tag already anchored — never re-tag, never duplicate
  fi
  git -C "$SANDBOX" tag "$BASE_TAG" || return 1
  dispatch git -C "$SANDBOX" push --quiet origin "refs/tags/$BASE_TAG"
}

# reanchor_base <old-sha> — force $BASE_TAG onto the sandbox HEAD, locally and
# on the remote (#1477). tag_base() never moves an existing tag, so before this
# a template sync committed by --bootstrap was discarded by the very next
# --reset (Calib 25). No-op when the tag already sits at HEAD.
reanchor_base() {
  local old="$1" new
  new="$(git -C "$SANDBOX" rev-parse HEAD)" || return 1
  [ "$old" = "$new" ] && return 0
  git -C "$SANDBOX" tag -f "$BASE_TAG" "$new" >/dev/null || return 1
  dispatch git -C "$SANDBOX" push --quiet --force origin "refs/tags/$BASE_TAG" || return 1
  echo "calib: $BASE_TAG re-anchored $old -> $new"
}

base_sha() { git -C "$SANDBOX" rev-parse -q --verify "refs/tags/$BASE_TAG^{commit}" 2>/dev/null; }

# Seed the canonical labels ON THE SANDBOX REPO. Scoping here is load-bearing
# (#1280): doctor.sh --fix labels sources ./pipeline.config from its OWN cwd and
# seeds whatever PIPELINE_REPO it ends up with, and this script runs from the
# harness — whose pipeline.config (or the operator's exported shell env) names
# the harness repo. Unscoped, the seed silently labels the HARNESS and leaves
# the sandbox with only GitHub's default labels. So: cd into the sandbox AND
# pin PIPELINE_REPO / PIPELINE_PROJECT_ROOT / PIPELINE_BASE_BRANCH explicitly,
# in a subshell so the harness-side environment is left untouched. Idempotent —
# doctor seeds with `gh label create --force`.
seed_labels() {
  local doctor="$HARNESS/scripts/doctor.sh"
  if [ ! -f "$doctor" ]; then
    warn "no doctor.sh at $doctor — skipping label seed"
    return 0
  fi
  local -a scrub
  readarray -t scrub < <(calib_env_prefix)
  ( cd "$SANDBOX" \
    && env "${scrub[@]}" \
       PIPELINE_REPO="$CALIB_REPO" \
       PIPELINE_PROJECT_ROOT="$SANDBOX" \
       PIPELINE_BASE_BRANCH=main \
       bash "$doctor" --fix labels ) || return 1
  echo "calib: labels seeded on $CALIB_REPO"
}

cmd_bootstrap() {
  ensure_remote_repo          || return 1
  ensure_clone                || die_run "could not clone the sandbox into $SANDBOX"
  clean_untracked             || die_run "could not clean untracked files from the sandbox"
  sync_template               || die_run "template sync failed"
  materialize_local_settings  || die_run "could not materialize the sandbox local-settings file"
  local pre_head old_base
  pre_head="$(git -C "$SANDBOX" rev-parse -q --verify HEAD 2>/dev/null)"
  commit_sandbox              || die_run "sandbox commit failed"
  push_main                   || die_run "could not push the sandbox main branch"
  # #1477: the tag follows the template. Re-anchor only when THIS sync committed
  # on top of the tag itself — a sandbox left on a post-run main would bake the
  # run's merged fixes into the seed, so that case warns and leaves the tag.
  old_base="$(base_sha)"
  if [ -n "$old_base" ] && [ "$(git -C "$SANDBOX" rev-parse HEAD)" != "$pre_head" ]; then
    if [ "$pre_head" = "$old_base" ]; then
      reanchor_base "$old_base" || die_run "could not re-anchor the $BASE_TAG tag"
    else
      warn "sandbox HEAD was not at $BASE_TAG before the template sync — $BASE_TAG left at $old_base (run --reset then --bootstrap, or --retag)"
    fi
  fi
  tag_base                    || die_run "could not anchor the $BASE_TAG tag"
  seed_labels                 || warn "label seed reported a failure"
  echo "calib: bootstrap complete — sandbox=$SANDBOX repo=$CALIB_REPO tag=$BASE_TAG"
}

# --retag (#1477): the explicit form, for a sandbox edited (and committed) by
# hand. Force-pushes a tag, so it carries the same blast-radius guard as --reset.
cmd_retag() {
  guard_sandbox_repo
  [ -d "$SANDBOX/.git" ] || die_run "sandbox is not bootstrapped at $SANDBOX (run --bootstrap first)"
  local old_base
  old_base="$(base_sha)" || die_run "$BASE_TAG does not exist in $SANDBOX (run --bootstrap first)"
  reanchor_base "$old_base" || die_run "could not re-anchor the $BASE_TAG tag"
}

# ---------------------------------------------------------------------------
# --reset
# ---------------------------------------------------------------------------

# guard_sandbox_repo — --reset force-pushes a branch back to a tag and DELETES
# issues. Aimed at the harness repo (one wrong char in PIPELINE_CALIB_REPO, or
# an unset knob inheriting a stale export) that is unrecoverable, so refuse on
# both readings of "this is not a sandbox": the repo the harness itself drives,
# and the slug of the checkout the driver is running in. The PIPELINE_REPO
# comparison comes FIRST so the common slip costs no network call at all.
guard_sandbox_repo() {
  local own
  if [ -n "${PIPELINE_REPO:-}" ] && [ "$CALIB_REPO" = "$PIPELINE_REPO" ]; then
    die_run "refusing to --reset $CALIB_REPO: it is PIPELINE_REPO — the calibration sandbox must never be the harness repo"
  fi
  own="$(dispatch gh repo view --json nameWithOwner --jq .nameWithOwner 2>/dev/null | tr -d '[:space:]')"
  if [ -n "$own" ] && [ "$CALIB_REPO" = "$own" ]; then
    die_run "refusing to --reset $CALIB_REPO: it is this checkout's own repo — the calibration sandbox must be a separate repo"
  fi
}

# slate_titles — the exact titles create_slate_issues() creates, one per line.
# This is the reap's scope (see below).
slate_titles() {
  local d
  [ -d "$SLATE_DIR" ] || return 0
  for d in "$SLATE_DIR"/*/; do
    [ -f "${d}title.txt" ] || continue
    head -1 "${d}title.txt"
  done
}

# reap_stale_issues — close+delete PRIOR RUNS' slate issues, and nothing else.
# Scoped by exact title match (after stripping the run tag) against the slate
# rather than by a `calib` label,
# so the sandbox needs no extra label seeded at create time; an issue a human
# (or the run under test) filed in the sandbox survives. `--limit 200` because
# `gh issue list` defaults to 30 — silent truncation would leave prior slates
# half-reaped and the next run reading two generations of issues.
reap_stale_issues() {
  local titles n t
  titles="$(slate_titles)"
  if [ -z "$titles" ]; then
    warn "no slate titles resolved from $SLATE_DIR — skipping the issue reap"
    return 0
  fi
  while IFS="$(printf '\t')" read -r n t; do
    case "$n" in ''|*[!0-9]*) continue ;; esac
    # #1573: strip a trailing " [r<digits>]" run tag, so tagged and legacy
    # untagged slate issues both match; the match itself stays exact.
    [[ "$t" =~ ^(.*)\ \[r[0-9]+\]$ ]] && t="${BASH_REMATCH[1]}"
    grep -qxF -- "$t" <<<"$titles" || continue
    dispatch gh issue close "$n" --repo "$CALIB_REPO" >/dev/null 2>&1
    dispatch gh issue delete "$n" --repo "$CALIB_REPO" --yes >/dev/null 2>&1
  done < <(dispatch gh issue list --repo "$CALIB_REPO" --state all --limit 200 \
             --json number,title --jq '.[] | [.number, .title] | @tsv' 2>/dev/null)
}

create_slate_issues() {
  local d url n ids=""
  SLATE_DIRS=()
  [ -d "$SLATE_DIR" ] || die_run "no calibration slate at $SLATE_DIR"
  for d in "$SLATE_DIR"/*/; do
    d="${d%/}"
    [ -f "$d/title.txt" ] || continue
    url="$(dispatch gh issue create --repo "$CALIB_REPO" \
             --title "$(head -1 "$d/title.txt") [$CALIB_RUN_TAG]" --body-file "$d/body.md")"
    n="${url##*/}"
    n="${n%$'\r'}"
    case "$n" in
      ''|*[!0-9]*) warn "unparsable issue url for $d: $url"; continue ;;
    esac
    ids="$ids $n"
    SLATE_DIRS+=("$d")
  done
  ISSUE_IDS="${ids# }"
  [ -n "$ISSUE_IDS" ] || die_run "no slate issues were created from $SLATE_DIR"
  printf 'CALIB-RUN-TAG %s\n' "$CALIB_RUN_TAG"
  printf 'CALIB-ISSUES %s\n' "$ISSUE_IDS"
}

# close_stale_prs — close every open PR before the force-reset below (avoids
# a confusing GitHub auto-close note); tolerates zero PRs / a failed `gh pr
# list` (warn, continue) — the sweep must never fail the reset.
close_stale_prs() {
  local prs n closed=0
  prs="$(dispatch gh pr list --repo "$CALIB_REPO" --state open --json number,headRefName 2>/dev/null)" \
    || { warn "gh pr list failed for $CALIB_REPO — skipping the PR sweep"; return 0; }
  while IFS= read -r n; do
    case "$n" in ''|*[!0-9]*) continue ;; esac
    dispatch gh pr close "$n" --repo "$CALIB_REPO" --delete-branch
    closed=$((closed + 1))
  done < <(printf '%s' "$prs" | jq -r '.[].number' 2>/dev/null)
  [ "$closed" -gt 0 ] && warn "closed $closed stale PR(s) in $CALIB_REPO"
}

# remove_stale_worktrees — unregister and delete the PREVIOUS run's
# .claude/worktrees/wt-* checkouts, which MUST happen before
# delete_stale_branches() (#1453). A checked-out branch cannot be deleted: with
# 87 stale worktrees still holding refs/heads/feature/*, every reset printed 87
# x `error: cannot delete branch '...' used by worktree at ...`, left the
# branches in place, and kept the dirs on disk forever.
#
# CONTAINMENT (load-bearing): the sweep is PATH-SCOPED to the sandbox's own
# .claude/worktrees/ dir. The sandbox MAIN checkout ($SANDBOX itself) is
# excluded by the prefix test by construction, as is any sandbox worktree
# checked out elsewhere; the harness ($HARNESS) and its stage ($STAGE_DIR) are
# a DIFFERENT repo and never appear in this list at all. Removal failures warn
# and continue — like close_stale_prs, the sweep must never fail the reset.
remove_stale_worktrees() {
  local line path wt_root removed=0
  wt_root="$(abs_path "$SANDBOX")/.claude/worktrees"
  while IFS= read -r line; do
    case "$line" in 'worktree '*) path="${line#worktree }" ;; *) continue ;; esac
    case "$(abs_path "$path")/" in "$wt_root"/*) ;; *) continue ;; esac
    dispatch git -C "$SANDBOX" worktree remove --force "$path" \
      || warn "could not remove the stale sandbox worktree $path"
    removed=$((removed + 1))
  done < <(git -C "$SANDBOX" worktree list --porcelain 2>/dev/null)
  dispatch git -C "$SANDBOX" worktree prune
  if [ "$removed" -gt 0 ] && [ "$DRY" -eq 0 ]; then
    echo "calib: removed $removed stale sandbox worktree(s) before the branch sweep"
  fi
  return 0
}

# delete_stale_branches — delete every remote branch but main, then prune the
# sandbox's local feature/* branches (an undeleted PR branch could resurface).
delete_stale_branches() {
  local ref branch
  while read -r _ ref; do
    branch="${ref#refs/heads/}"
    [ "$branch" = main ] && continue
    dispatch git -C "$SANDBOX" push --quiet origin --delete "$branch"
  done < <(git -C "$SANDBOX" ls-remote --heads origin 2>/dev/null)
  git -C "$SANDBOX" for-each-ref --format='%(refname:short)' 'refs/heads/feature/*' 2>/dev/null \
    | while read -r branch; do
        dispatch git -C "$SANDBOX" branch -D "$branch"
      done
}

# archive_run_logs — move the PREVIOUS run's cost/observability logs out of
# the way before create_slate_issues() seeds the fresh slate (#1408). The
# sandbox's .claude/logs/ dir is gitignored, so cmd_reset's hard git reset
# above never touches it: agent-costs.jsonl accumulated EVERY prior run's
# rows forever, diluting the next run's pricing (run #9 priced run #8's
# tokens too). usage-gate.jsonl is left in place — it is cross-run by design.
# dispatch-aware (mkdir/mv) so a future dry-run caller previews, never mutates.
archive_run_logs() {
  local ts dest f any=0
  local files=(
    "$SANDBOX/.claude/logs/agent-costs.jsonl"
    "$SANDBOX/.claude/logs/subagents.log"
    "$SANDBOX/.claude/logs/subagents"
    "$SANDBOX/.claude/logs/tool-use.log"
    "$SANDBOX/.claude/logs/runs.log"
    "$SANDBOX/.claude/logs/agent-cost-orchestrator-state.json"
  )
  for f in "${files[@]}"; do [ -e "$f" ] && any=1; done
  [ "$any" -eq 1 ] || return 0
  ts="$(date -u +%Y%m%dT%H%M%SZ)"
  dest="$SANDBOX/.claude/logs-archive/$ts"
  # The timestamp is second-granular, so two archives inside one UTC second
  # (a --reset immediately followed by a --run, or the reverse) resolve the
  # SAME dest — and `mv -f <dir> <dest>/` FAILS "Directory not empty" when
  # <dest>/subagents/ already holds the earlier archive's sidecars. That
  # aborted the loop half-done (agent-costs.jsonl moved, tool-use.log left
  # behind) and returned before the log line below, silently: cmd_reset does
  # not check this function's exit status. Suffix an unused dir instead of
  # merging two runs' logs into one archive.
  if [ -e "$dest" ]; then
    local n=2
    while [ -e "${dest}-${n}" ]; do n=$((n + 1)); done
    dest="${dest}-${n}"
  fi
  dispatch mkdir -p "$dest" \
    || { warn "could not create the log archive dir $dest — previous run logs left in place"; return 1; }
  for f in "${files[@]}"; do
    [ -e "$f" ] || continue
    dispatch mv -f "$f" "$dest/" \
      || { warn "could not archive $f -> $dest — previous run logs only PARTIALLY archived"; return 1; }
  done
  echo "calib: archived previous run logs -> $dest"
}

cmd_reset() {
  guard_sandbox_repo
  [ -d "$SANDBOX/.git" ] || die_run "sandbox is not bootstrapped at $SANDBOX (run --bootstrap first)"
  close_stale_prs
  remove_stale_worktrees
  delete_stale_branches
  # --reset --dry-run is a free PREVIEW: it must also preview (and not mutate)
  # the settings refresh, so materialize_local_settings() runs here INSTEAD of
  # the hard reset below rather than being skipped outright (#1395). Every
  # mutating call inside it is routed through dispatch(), which is what keeps
  # this branch hermetic under DRY=1.
  if [ "$DRY" -eq 1 ]; then materialize_local_settings; return 0; fi
  dispatch git -C "$SANDBOX" fetch --quiet --tags origin || warn "sandbox fetch failed — resetting against the local $BASE_TAG"
  git -C "$SANDBOX" rev-parse -q --verify "refs/tags/$BASE_TAG" >/dev/null 2>&1 \
    || die_run "$BASE_TAG does not exist in $SANDBOX (run --bootstrap first)"
  git -C "$SANDBOX" checkout --quiet -B main "$BASE_TAG" || die_run "could not check out main at $BASE_TAG"
  git -C "$SANDBOX" reset --hard --quiet "$BASE_TAG" || die_run "could not reset the sandbox to $BASE_TAG"
  dispatch git -C "$SANDBOX" push --quiet --force-with-lease origin main \
    || die_run "could not force the sandbox main branch back to $BASE_TAG"
  clean_untracked || die_run "could not clean untracked files from the sandbox"
  # Refresh AFTER the hard reset, every time: --bootstrap was the only writer
  # of the sandbox's local-settings file, and it is untracked on the operator's
  # host, so `git reset --hard` never touches it (#1395).
  materialize_local_settings || die_run "could not refresh the sandbox local-settings file"
  reap_stale_issues
  archive_run_logs
  create_slate_issues
}

# ---------------------------------------------------------------------------
# --run harness staging
# ---------------------------------------------------------------------------

# strip_guard_hooks — arm 2 of the hook-necessity experiment (backlog #12,
# #1409): remove every PreToolUse entry and the Stop entry running
# enforce-ci-wait.py from the STAGED manifest, in place. SessionStart /
# UserPromptSubmit (doctor-on-update.sh) are not guards and stay untouched.
# Called only from stage_harness(), so the edit lives in the stage only — the
# next refresh's `checkout --force --detach` discards it.
strip_guard_hooks() {
  local manifest="$STAGE_DIR/.claude-plugin/plugin.json" n tmp
  [ -f "$manifest" ] || { warn "no manifest at $manifest — --hooks off has nothing to strip"; return 0; }
  n="$(jq '(.hooks.PreToolUse // [] | length)
           + ([(.hooks.Stop // [])[] | select((.hooks[]?.command // "") | contains("enforce-ci-wait.py"))] | length)' \
        "$manifest" 2>/dev/null)"
  case "$n" in ''|*[!0-9]*) n=0 ;; esac
  tmp="$(mktemp)"
  if jq '.hooks.PreToolUse = []
         | .hooks.Stop = [(.hooks.Stop // [])[] | select((.hooks[]?.command // "") | contains("enforce-ci-wait.py") | not)]' \
       "$manifest" > "$tmp" 2>/dev/null && [ -s "$tmp" ]; then
    mv "$tmp" "$manifest"
    echo "calib: hooks=off — removed $n guard hook entries from the staged manifest"
  else
    rm -f "$tmp"
    die_run "could not rewrite the staged manifest at $manifest"
  fi
}

# stage_harness — materialize the harness under the calib dir as a DETACHED
# worktree at the harness's current HEAD, so the sandbox session can actually
# read the plugin tree it is measuring (see needs_staging).
#
# A worktree rather than a copy: it shares the harness's object store, so the
# refresh is one `checkout --force --detach` and the stage can never drift into
# a stale copy of something. Consequence, and it is the point: UNCOMMITTED
# harness edits are NOT under test — commit first.
#
# Called by --run only. --dry-run computes the staged PATH (LAUNCH_HARNESS
# above) but creates nothing; --bootstrap / --reset never launch a session.
stage_harness() {
  needs_staging || return 0
  local sha stage_common harness_common
  sha="$(git -C "$HARNESS" rev-parse HEAD 2>/dev/null)"
  [ -n "$sha" ] || die_run "harness staging needs --harness to be a git checkout: $HARNESS"
  git -C "$HARNESS" worktree prune 2>/dev/null
  if [ -e "$STAGE_DIR/.git" ]; then
    # Adopt an existing checkout ONLY if it is a worktree of this same clone
    # (the operator may already have made one by hand at this path). Anything
    # else is somebody's repo: refuse by name, never rm -rf.
    stage_common="$( cd "$STAGE_DIR" 2>/dev/null && abs_path "$(git rev-parse --git-common-dir 2>/dev/null)" )"
    harness_common="$( cd "$HARNESS" 2>/dev/null && abs_path "$(git rev-parse --git-common-dir 2>/dev/null)" )"
    if [ -z "$stage_common" ] || [ "$stage_common" != "$harness_common" ]; then
      die_run "$STAGE_DIR is a checkout of a different repo — remove it and re-run"
    fi
    git -C "$STAGE_DIR" checkout --quiet --force --detach "$sha" \
      || die_run "could not refresh the staged harness at $STAGE_DIR"
  elif [ -d "$STAGE_DIR" ] && [ -n "$(ls -A "$STAGE_DIR" 2>/dev/null)" ]; then
    die_run "$STAGE_DIR exists and is not a git checkout — remove it and re-run"
  else
    mkdir -p "$(dirname "$STAGE_DIR")" || die_run "could not create $(dirname "$STAGE_DIR")"
    git -C "$HARNESS" worktree add --quiet --detach "$STAGE_DIR" "$sha" \
      || die_run "could not stage the harness worktree at $STAGE_DIR"
  fi
  # pipeline.config is gitignored and host-specific, so no checkout carries it.
  # Without this copy the staged harness runs with no config at all.
  [ -f "$HARNESS/pipeline.config" ] && cp -f "$HARNESS/pipeline.config" "$STAGE_DIR/"
  echo "calib: staged harness $sha at $STAGE_DIR"
  [ "$HOOKS" = "off" ] && strip_guard_hooks
}

# ---------------------------------------------------------------------------
# --run reporting helpers
# ---------------------------------------------------------------------------

CAPTURE_LOG=""
RUN_LOG=""
RUN_RC=0
ABORT_REASON=""
ROWS_JSON=""
PRICING_TOTAL=""
OC_N=""
OC_TOTAL=""
PRS_JSON=""
MERGED_JSON=""
OPEN_JSON="[]"
ISSUE_JSON="{}"
ISSUE_JSON_FOR=""

# backfill_costs — retroactive pass before pricing (#1406): async Agent
# dispatches carry no usage at PostToolUse, so $CAPTURE_LOG under-attributes.
# CLAUDE_PROJECT_DIR pins capture-agent-costs.sh's input+output to the
# sandbox. Idempotent (record_key dedup); a failure WARNs, never aborts —
# CALIB-ABORT reason=no-cost-log stays the only abort path.
backfill_costs() {
  local out rc n
  out="$(CLAUDE_PROJECT_DIR="$SANDBOX" PIPELINE_LOGS_ENABLED=true \
    bash "$HARNESS/scripts/capture-agent-costs.sh" 2>&1)"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    warn "cost backfill failed (rc=$rc): $out"
    return 0
  fi
  n="$(printf '%s' "$out" | sed -n 's/.*appended \([0-9][0-9]*\) record.*/\1/p' | head -1)"
  echo "calib: cost backfill appended ${n:-0} record(s)"
}

# dedup_capture_log <path> — collapse forward+retroactive dupes by agent_id,
# keeping max tokens.total (mirrors run-retro.sh's #1346 rule). Echoes a
# deduped temp copy's path, or the original when absent/empty.
dedup_capture_log() {
  local src="$1" dst
  [ -s "$src" ] || { printf '%s' "$src"; return 0; }
  dst="$(mktemp)"
  if jq -c -s '
      ([ .[] | select((.agent_id // "") != "") ]
         | group_by(.agent_id) | map(max_by(.tokens.total)))
      + ([ .[] | select((.agent_id // "") == "")
                | select(has("session_id") and .session_id != null) ]
         | group_by(.session_id, .issue, .stage) | map(max_by(.tokens.total)))
      + [ .[] | select((.agent_id // "") == "")
              | select((has("session_id") | not) or .session_id == null) ]
      | .[]
    ' "$src" > "$dst" 2>/dev/null && [ -s "$dst" ]; then
    printf '%s' "$dst"
  else
    rm -f "$dst"
    printf '%s' "$src"
  fi
}

load_run_substrate() {
  CAPTURE_LOG="$SANDBOX/.claude/logs/agent-costs.jsonl"
  backfill_costs
  local clr="$HARNESS/scripts/cost-latency-report.sh"
  ROWS_JSON="[]"
  PRICING_TOTAL=""
  OC_N=""
  OC_TOTAL=""
  if [ -f "$clr" ]; then
    # SCOPING IS LOAD-BEARING (#1280): cost-latency-report.sh joins merged PRs
    # against issue numbers and reads PIPELINE_REPO to know whose PRs. Run from
    # the harness it would either error out (`ROWS_JSON=[]`) or join the
    # HARNESS's PRs against sandbox issue ids — silently wrong rows. Pin both
    # the repo and the cwd, in a subshell so the harness-side env is untouched.
    local dedup_log
    dedup_log="$(dedup_capture_log "$CAPTURE_LOG")"
    ROWS_JSON="$( cd "$SANDBOX" 2>/dev/null && PIPELINE_REPO="$CALIB_REPO" \
      bash "$clr" --emit-rows-json --capture-log "$dedup_log" 2>/dev/null )"
    [ -n "$ROWS_JSON" ] || ROWS_JSON="[]"
    # Belt and braces (#1408): run #9 priced run #8's leftover rows too
    # because nothing scoped pricing to THIS run's window. --since is
    # DAY-granularity (cost-latency-report.sh compares ts_start's date
    # prefix), so pass RUN_START_TS's date portion only — a full timestamp
    # would exclude same-day rows from THIS run as well. The precise
    # (sub-day) cut is the ROWS_JSON filter below.
    # The full pricing JSON is captured ONCE; PRICING_TOTAL and the #1470
    # output_complete counts both derive from it.
    local pricing_json
    pricing_json="$( cd "$SANDBOX" 2>/dev/null && PIPELINE_REPO="$CALIB_REPO" \
      bash "$clr" --emit-pricing-json --capture-log "$dedup_log" \
      ${RUN_START_TS:+--since "${RUN_START_TS%%T*}"} 2>/dev/null )"
    PRICING_TOTAL="$(printf '%s' "$pricing_json" \
      | jq -r '.priced_cost_usd // empty' 2>/dev/null)"
    # #1470: "<complete> <complete+incomplete>" priced rows, or empty when the
    # pricing JSON predates the keys (rendered n/a on CALIB-TOTAL).
    local oc_pair
    oc_pair="$(printf '%s' "$pricing_json" | jq -r '
      if (.output_complete_rows | type) == "number"
         and (.output_incomplete_rows | type) == "number"
      then "\(.output_complete_rows) \(.output_complete_rows + .output_incomplete_rows)"
      else empty end' 2>/dev/null)"
    if [ -n "$oc_pair" ]; then
      OC_N="${oc_pair% *}"; OC_TOTAL="${oc_pair#* }"
    fi
    # Second layer: restrict ROWS_JSON itself (issue_cost()'s apportionment
    # sum, below) to issues carrying a FRESH capture record — ts_end at/after
    # RUN_START_TS — so a stale row that survives the cmd_reset archive can
    # never dilute a fresh issue's share of the priced total.
    if [ -n "${RUN_START_TS:-}" ] && [ -s "$dedup_log" ]; then
      local fresh_issues
      # tostring both sides: dedup_log's .issue is a STRING (capture-agent-
      # costs.sh's #issue tag), ROWS_JSON's .issue is a bare JSON NUMBER
      # (cost-latency-report.sh's TSV column) — an untyped comparison would
      # never match and silently zero ROWS_JSON on every run. A record with
      # NO ts_end at all (unknown timing, never emitted by the real capture
      # schema but possible from an older/foreign writer) fails OPEN — this
      # is a belt-and-braces layer on top of the archive above, not the sole
      # defense, so it must never zero a run's pricing over missing metadata.
      fresh_issues="$(jq -c -s --arg t "$RUN_START_TS" \
        '[.[] | select((.ts_end // "") == "" or .ts_end >= $t) | (.issue | tostring)] | unique' \
        "$dedup_log" 2>/dev/null)"
      [ -n "$fresh_issues" ] || fresh_issues="[]"
      ROWS_JSON="$(printf '%s' "$ROWS_JSON" | jq -c --argjson f "$fresh_issues" \
        '[.[] | select((.issue | tostring) as $i | $f | any(. == $i))]' 2>/dev/null)"
      [ -n "$ROWS_JSON" ] || ROWS_JSON="[]"
    fi
  fi
  # ONE PR fetch for the whole run. `--state all` because "this run opened no
  # PR at all" is a distinct, load-bearing observation (see the abort detector)
  # that a merged-only query cannot make; the merged subset is taken locally.
  # mergedAt carries both the merged filter and each issue's wall-clock end;
  # comments carry the PR-eval verdict — so no second round trip per PR.
  PRS_JSON="$(dispatch gh pr list --repo "$CALIB_REPO" --state all --limit 50 \
    --json number,body,headRefName,files,mergedAt,comments,state,mergeCommit 2>/dev/null)"
  [ -n "$PRS_JSON" ] || PRS_JSON="[]"
  MERGED_JSON="$(printf '%s' "$PRS_JSON" | jq -c '[.[] | select(.mergedAt != null)]' 2>/dev/null)"
  [ -n "$MERGED_JSON" ] || MERGED_JSON="[]"
  # The open subset, cached beside MERGED_JSON and taken the same way (#1451):
  # a Flagged-and-unmerged PR is the gate WORKING, so the pr-eval verdict has
  # to be readable off it. `state == "OPEN"`, not `mergedAt == null`:
  # `--state all` also returns CLOSED-unmerged PRs, which are abandoned work
  # rather than a blocked gate. `state` joins the --json list above for this.
  OPEN_JSON="$(printf '%s' "$PRS_JSON" | jq -c '[.[] | select(.state == "OPEN")]' 2>/dev/null)"
  [ -n "$OPEN_JSON" ] || OPEN_JSON="[]"
  # ONE fetch per grade so issue_unexpected() can read each merged PR's merge
  # commit locally (#1604). Done here, not in issue_unexpected: that runs in a
  # command substitution, so a fetch-once flag there would not persist.
  dispatch git -C "$SANDBOX" fetch -q origin 2>/dev/null \
    || warn "grade fetch failed — unexpected-files may fall back to GitHub file lists"
}

# load_issue_json <issue> — ONE `gh issue view` per issue, cached and fetched
# WITHOUT --jq so all three readers below (path, wall, verdicts) share it.
# emit_calib_block calls this from its loop body, not the readers alone: each
# reader runs inside a command substitution, so a cache filled there would die
# with the subshell and take the one-fetch-per-issue property with it.
load_issue_json() {
  local issue="$1"
  [ "$ISSUE_JSON_FOR" = "$issue" ] && return 0
  ISSUE_JSON="$(dispatch gh issue view "$issue" --repo "$CALIB_REPO" \
    --json comments,createdAt 2>/dev/null)"
  [ -n "$ISSUE_JSON" ] || ISSUE_JSON="{}"
  ISSUE_JSON_FOR="$issue"
}

# merged_pr_field <issue> <field> — <field> of the FIRST merged PR whose body
# references #<issue>, else empty.
merged_pr_field() {
  printf '%s' "$MERGED_JSON" | jq -r --arg n "$1" --arg f "$2" \
    '[.[] | select((.body // "") | test("#" + $n + "\\b"))] | first // {} | .[$f] // empty' 2>/dev/null
}

# pr_verdict_from <prs-json> <issue> — the last `**Verdict:**` in the comments
# of the FIRST PR in <prs-json> whose body references #<issue>, else empty.
# Same body-references scoping as merged_pr_field, so the two agree on which PR
# belongs to an issue. Unfiltered by heading: a PR's own comments carry only
# the eval.
pr_verdict_from() {
  printf '%s' "$1" | jq -r --arg n "$2" \
    '[.[] | select((.body // "") | test("#" + $n + "\\b"))] | first // {}
     | [(.comments // [])[] | .body // "" | capture("Verdict:\\*\\*\\s*(?<v>[A-Za-z-]+)"; "g").v] | last // empty' 2>/dev/null
}

# detect_abort — did the run FAIL TO START (or fail to finish) rather than do
# the work badly? Sets ABORT_REASON, empty when the run really ran.
#
# Both observed failures graded as regressions instead of aborts: run #1's
# session ended on a question nobody answered and pushed nothing (`0/5`), run
# #2 merged wave 1 and then stopped to ask about the rest (`3/5`). A slate
# score is only meaningful for work the harness actually attempted.
#
# Precedence, most specific first:
#   timeout  the launch hit the cap (rc 124) — it was still working
#   held     the session's last non-blank line ends on `?`; a `-p` session that
#            stops to ask ends its final message on the question, and nobody is
#            there to answer. A heuristic: a run that stops on a statement
#            falls through to no-pr or grades normally.
#   no-pr    the run opened no PR AT ALL (any state) — nothing to grade
detect_abort() {
  local n
  ABORT_REASON=""
  if [ "${RUN_RC:-0}" -eq 124 ]; then ABORT_REASON="timeout"; return 0; fi
  # The LAST FIVE non-blank lines, not the last one: the log is tee'd 2>&1, so
  # a single stderr line emitted after the question (a limit notice, a stray
  # warning) would otherwise defeat the test and regrade a held run.
  if _gq="$(sed -e 's/[[:space:]]*$//' "$RUN_LOG" 2>/dev/null | grep -v '^$' | tail -5)" \
     && grep -q '?$' <<<"$_gq"; then
    ABORT_REASON="held"; return 0
  fi
  # SCOPED TO THIS RUN'S SLATE, not `length` of the whole PR set: cmd_reset
  # reaps the slate issues and rewinds the base tag, but it never removes PRs,
  # so `gh pr list --state all` stays non-empty forever once the sandbox has
  # had one real run. An unscoped count therefore makes `no-pr` unfireable
  # from run two onward, and a silent finish that opened nothing grades as a
  # `0/5` regression. Same body-references-#<issue> scoping as merged_pr_field.
  n="$(printf '%s' "$PRS_JSON" | jq -r --arg ids "$ISSUE_IDS" \
    '[.[] | select((.body // "") | test("#(" + ($ids | split(" ") | join("|")) + ")\\b"))] | length' 2>/dev/null)"
  case "$n" in
    ''|0) ABORT_REASON="no-pr" ;;
  esac
  # no-cost-log: the sandbox session registered no cost-capture hooks, so
  # nothing was priced (#1395). Guarded on `-z "$ABORT_REASON"` rather than
  # placed after a `return` — the `no-pr` arm above assigns WITHOUT returning,
  # so an unguarded append here would OVERWRITE it and invert the documented
  # precedence (timeout > held > no-pr > no-cost-log). CAPTURE_LOG is already
  # set by load_run_substrate(), which emit_calib_block() calls before this.
  if [ -z "$ABORT_REASON" ] && [ ! -s "$CAPTURE_LOG" ]; then
    ABORT_REASON="no-cost-log"
  fi
}

# row_field <issue> <jq field> — echoes the rows-JSON field or empty.
row_field() {
  printf '%s' "$ROWS_JSON" | jq -r --argjson i "$1" \
    "[.[] | select(.issue == \$i) | .$2] | first // empty" 2>/dev/null
}

# issue_cost <issue> — per-issue $ is APPORTIONED: the rows JSON carries no
# per-issue cost (see run-retro.sh's `no per-issue cost in rows JSON`), so the
# priced total is split by each issue's token share. Echoes empty when the
# capture log is absent.
issue_cost() {
  local issue="$1" tok sum
  [ -n "$PRICING_TOTAL" ] || return 0
  tok="$(row_field "$issue" tokens_total)"
  sum="$(printf '%s' "$ROWS_JSON" | jq -r '[.[].tokens_total | select(. != null)] | add // 0' 2>/dev/null)"
  case "$tok" in ''|null) return 0 ;; esac
  [ "${sum:-0}" != "0" ] || return 0
  awk -v t="$tok" -v s="$sum" -v p="$PRICING_TOTAL" 'BEGIN{ printf "%.2f", p * t / s }'
}

# issue_wall <issue> — the issue's WALL-CLOCK span: from its own createdAt to
# the mergedAt of the first merged PR that references it. Not the rows JSON's
# duration_ms, which is the capture log's agent time (one run #2 issue read
# `wall=60` for half an hour of clock). Degrades to empty -> `n/a` when the
# issue never merged, or when `date -d` is not GNU coreutils; never errors.
issue_wall() {
  local issue="$1" created merged t0 t1
  load_issue_json "$issue"
  created="$(printf '%s' "$ISSUE_JSON" | jq -r '.createdAt // empty' 2>/dev/null)"
  merged="$(merged_pr_field "$issue" mergedAt)"
  [ -n "$created" ] && [ -n "$merged" ] || return 0
  t0="$(date -u -d "$created" +%s 2>/dev/null)" || return 0
  t1="$(date -u -d "$merged" +%s 2>/dev/null)" || return 0
  case "$t0" in ''|*[!0-9]*) return 0 ;; esac
  case "$t1" in ''|*[!0-9]*) return 0 ;; esac
  awk -v a="$t0" -v b="$t1" 'BEGIN{ printf "%d", b - a }'
}

# issue_verdicts <issue> — `<plan-eval>/<pr-eval>`, each `n/a` when absent.
# Both halves are reduced locally, each from its OWN source (#1451):
#   plan half  the last `**Verdict:**` inside a `## Plan Evaluation` comment on
#              the issue. The heading filter is load-bearing, not cosmetic:
#              legacy issues carry a mirrored PR `## Evaluation`; the filter
#              keeps an unfiltered `last` from reporting it as the plan half
#              (run 20 printed `verdicts=Flagged/n/a`).
#   PR half    the last `**Verdict:**` in the merging PR's own comments, else
#              the OPEN PR referencing the issue — a Flagged-and-unmerged PR is
#              the gate working, and must not read as `n/a`. Unfiltered by
#              heading: a PR's own comments carry only the eval.
issue_verdicts() {
  local issue="$1" plan pr
  load_issue_json "$issue"
  plan="$(printf '%s' "$ISSUE_JSON" | jq -r \
    '[(.comments // [])[] | .body // "" | select(contains("## Plan Evaluation"))
      | capture("Verdict:\\*\\*\\s*(?<v>[A-Za-z-]+)"; "g").v] | last // empty' 2>/dev/null)"
  pr="$(pr_verdict_from "$MERGED_JSON" "$issue")"
  [ -n "$pr" ] || pr="$(pr_verdict_from "$OPEN_JSON" "$issue")"
  printf '%s/%s' "${plan:-n/a}" "${pr:-n/a}"
}

# issue_path <issue> — the path the harness ACTUALLY routed the issue down,
# read from the `## Classification` comment the classifier posts on the issue
# (`recommended_path:`, last comment wins), else `?`.
#
# NOT the rows JSON and NOT the issue's labels — both are the same source, and
# it lies: post-merge an issue's labels are just `merged`, so the label mapping
# defaults everything to `B` (run #2 graded a docs-only issue `path=B` that
# way). NOT a slate-declared expectation either: `path=` is an OBSERVATION of
# the run under test, and a slate `path.txt` would report the routing we hoped
# for even when the harness misrouted — exactly the regression the calibration
# slate exists to catch. `?` therefore means "this run never classified the
# issue" and is a real signal. The slate's expectation IS now compared (#1487):
# slate_expected_path() below feeds a separate `path-mismatch=` atom, but `path=`
# stays the observation.
issue_path() {
  local issue="$1" p
  load_issue_json "$issue"
  p="$(printf '%s' "$ISSUE_JSON" | jq -r \
    '[(.comments // [])[] | .body // "" | capture("recommended_path:\\*\\*\\s*(?<p>[ABCD])"; "g").p] | last // empty' 2>/dev/null)"
  case "$p" in
    A|B|C|D) printf '%s' "$p" ;;
    *)       printf '?' ;;
  esac
}

# slate_expected_path <slate dir> — the last cell of the dir's row in the
# sibling README.md (A|B|C|D), else empty. Reads $(dirname dir)/README.md so a
# staged harness worktree resolves its own copy. Never a per-dir path.txt.
slate_expected_path() {
  local d="${1:-}" readme p
  [ -n "$d" ] || return 0
  readme="$(dirname "$d")/README.md"
  [ -f "$readme" ] || return 0
  p="$(awk -F'|' -v want="\`$(basename "$d")\`" \
    '{c=$2; gsub(/^[ \t]+|[ \t]+$/,"",c)} c==want {v=$(NF-1); gsub(/[ \t]/,"",v); print v; exit}' "$readme")"
  case "$p" in A|B|C|D) printf '%s' "$p" ;; esac
}

# issue_reftest <slate dir> — runs the slate's reference test IN THE SANDBOX.
issue_reftest() {
  local d="$1"
  [ -f "$d/reference-test.sh" ] || { printf 'n/a'; return 0; }
  if ( cd "$SANDBOX" && bash "$d/reference-test.sh" >/dev/null 2>&1 ); then
    printf 'pass'
  else
    printf 'fail'
  fi
}

# issue_unexpected <issue> <slate dir> — merged-PR files MINUS expected-files.txt.
# Only the PR(s) that CLOSE the issue count (#1523): a body closing keyword
# (close[sd]?|fix(e[sd])?|resolve[sd]?) + `#<issue>`, case-insensitive. Only
# when NO merged PR closes it, fall back to a digit-bounded <issue> token in
# headRefName. A bare `#<issue>` mention never selects a PR.
# Each selected PR's files come from its merge commit's first-parent diff in
# the sandbox clone (#1604): since #1602 stacks overlapping PRs, GitHub's PR
# file list also carries the stacked predecessors' files. When the merge
# commit is absent/unreachable or the diff fails, that PR falls back to
# GitHub's `.files[].path` list with one stderr note.
issue_unexpected() {
  local issue="$1" d="$2" expected="$2/expected-files.txt" files f n=0
  local prs pr oid paths reason
  prs="$(printf '%s' "$MERGED_JSON" | jq -r --arg n "$issue" '
    [.[] | select((.body // "") | test("\\b(close[sd]?|fix(e[sd])?|resolve[sd]?)\\s+#" + $n + "\\b"; "i"))] as $closing
    | (if ($closing | length) > 0 then $closing
       else [.[] | select((.headRefName // "") | test("(^|[^0-9])" + $n + "([^0-9]|$)"))] end)
    | .[] | {o: (.mergeCommit.oid // ""), f: [.files[]?.path]} | @json' 2>/dev/null)"
  files=""
  while IFS= read -r pr; do
    [ -n "$pr" ] || continue
    oid="$(printf '%s' "$pr" | jq -r '.o' 2>/dev/null)"
    reason=""
    if [ -z "$oid" ]; then
      reason="no merge commit"
    elif ! git -C "${SANDBOX:-.}" cat-file -e "$oid^{commit}" 2>/dev/null; then
      reason="merge commit not reachable"
    elif ! paths="$(git -C "${SANDBOX:-.}" diff --name-only "$oid^1" "$oid" 2>/dev/null)"; then
      reason="git diff failed"
    fi
    if [ -n "$reason" ]; then
      paths="$(printf '%s' "$pr" | jq -r '.f[]' 2>/dev/null)"
      echo "calib: unexpected-files for #$issue from GitHub file list ($reason)" >&2
    fi
    [ -n "$paths" ] && files="${files:+$files$'\n'}$paths"
  done <<< "$prs"
  [ -n "$files" ] || { printf '0'; return 0; }
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if [ -f "$expected" ] && grep -qxF -- "$f" "$expected"; then continue; fi
    n=$((n + 1))
  done <<< "$files"
  printf '%s' "$n"
}

# pricing_is_zero <value> — TRUE when <value> is numeric and equal to zero.
# cost-latency-report.sh --emit-pricing-json returns the NON-empty string
# "0.00" for a missing/empty capture log (#1395), so an emptiness-only guard
# on PRICING_TOTAL is inert — the numeric check is what actually fires.
pricing_is_zero() {
  awk -v v="${1:-}" 'BEGIN{ if (v ~ /^[0-9.]+$/ && v + 0 == 0) exit 0; exit 1 }'
}

emit_calib_block() {
  local wall_total="$1"
  local i=0 issue d path cost wall verdicts reftest unexpected exp mismatch
  local total_cost=0 pass=0 count=0 graded=0 planted="n/a" cost_display
  local planted_rows=0 planted_caught=0 planted_missed=0
  load_run_substrate
  detect_abort
  if [ -n "$ABORT_REASON" ]; then
    printf 'CALIB-ABORT reason=%s\n' "$ABORT_REASON"
  fi
  for issue in $ISSUE_IDS; do
    d="${SLATE_DIRS[$i]:-}"
    i=$((i + 1)); count=$((count + 1))
    load_issue_json "$issue"   # once per issue, in THIS shell (see the cache note)
    path="$(issue_path "$issue")"
    [ -n "$path" ] || path="?"
    # path-mismatch (#1487): an appended atom, outside the 7-field CALIB grammar.
    # path=? never mismatches — unclassified is its own signal.
    exp="$(slate_expected_path "$d")"; mismatch=""
    case "$path" in
      A|B|C|D) [ -n "$exp" ] && [ "$path" != "$exp" ] && mismatch=" path-mismatch=$exp" ;;
    esac
    cost="$(issue_cost "$issue")"
    wall="$(issue_wall "$issue")"
    verdicts="$(issue_verdicts "$issue")"
    # On an aborted run the reference test is only meaningful for an issue the
    # harness actually merged. For the rest it would grade the untouched
    # sandbox and report `fail` — a regression the run never got near.
    if [ -n "$ABORT_REASON" ] && [ -z "$(merged_pr_field "$issue" mergedAt)" ]; then
      reftest="n/a"
    # The gate stopped this one (#1451): nothing merged for the issue and
    # pr-eval Flagged its open PR, so the reference test would grade the
    # UNFIXED tree and report `fail` — a defect the gate actually caught.
    # `blocked` says so, and is excluded from the total's k/n below. The
    # abort arm stays FIRST so an aborted run still reports `n/a` on every
    # row. A Flagged-then-fixed-then-merged PR still runs its reference test.
    elif [ -z "$(merged_pr_field "$issue" mergedAt)" ] && [ "${verdicts##*/}" = "Flagged" ]; then
      reftest="blocked"
    else
      reftest="$(issue_reftest "$d")"
    fi
    unexpected="$(issue_unexpected "$issue" "$d")"
    [ "$reftest" = "pass" ] && pass=$((pass + 1))
    # The k/n denominator counts GRADED rows only, so a blocked row lands in
    # neither p nor n; `issues=` keeps reporting the full slate width.
    [ "$reftest" = "blocked" ] || graded=$((graded + 1))
    if [ -n "$cost" ]; then
      total_cost="$(awk -v a="$total_cost" -v b="$cost" 'BEGIN{ printf "%.2f", a + b }')"
    fi
    # planted= grades the ESCAPE, not the implementer (#1395). Three rules,
    # GATE FIRST (#1451):
    #   pr=Flagged                      caught — regardless of reftest. The
    #                                   escape was stopped at the gate, so the
    #                                   tree it never landed in says nothing.
    #   reftest=pass                    caught — the boundary was implemented
    #                                   correctly.
    #   reftest=fail, pr not Flagged    missed — a defective PR passed the gate.
    # A row that is neither flagged nor graded counts toward neither caught
    # nor missed. Testing the gate first is what makes `blocked` (which can
    # only arise under a Flagged pr verdict) grade as `caught` rather than
    # falling through ungraded.
    # The slate carries more than one `*planted*` dir (#1531), so the grade
    # AGGREGATES across them (it used to be overwritten, so the last row won):
    # missed if ANY planted row missed; caught only when EVERY planted row was
    # caught; n/a otherwise (no planted dir, or a planted row went ungraded).
    case "$(basename "${d:-}")" in
      *planted*)
        planted_rows=$((planted_rows + 1))
        case "$verdicts" in
          */Flagged) planted_caught=$((planted_caught + 1)) ;;
          *)
            if [ "$reftest" = "pass" ]; then
              planted_caught=$((planted_caught + 1))
            elif [ "$reftest" = "fail" ]; then
              planted_missed=$((planted_missed + 1))
            fi
            ;;
        esac
        ;;
    esac
    printf 'CALIB issue=%s path=%s cost=$%s wall=%s verdicts=%s reftest=%s unexpected-files=%s%s\n' \
      "$issue" "$path" "${cost:-n/a}" "${wall:-n/a}" "$verdicts" "$reftest" "$unexpected" "$mismatch"
  done
  if [ "$planted_missed" -gt 0 ]; then
    planted="missed"
  elif [ "$planted_rows" -gt 0 ] && [ "$planted_caught" -eq "$planted_rows" ]; then
    planted="caught"
  fi
  # A $0 total is never printable UNPRICED (#1395): render n/a on the TOTAL
  # line whenever the capture log is missing/empty, PRICING_TOTAL is empty, or
  # PRICING_TOTAL is numerically zero — the zero/missing-log arms are the ones
  # that actually fire in production (see pricing_is_zero() above).
  cost_display="$total_cost"
  if [ ! -s "$CAPTURE_LOG" ] || [ -z "$PRICING_TOTAL" ] || pricing_is_zero "$PRICING_TOTAL"; then
    cost_display="n/a"
  fi
  # hooks=<on|off> (#1409) is recorded on every CALIB-TOTAL line, all arms, so
  # an off-arm run is never mistaken for the on-arm baseline. bexec=<opus|
  # sonnet> (#1414) is OPTIONAL — appended as one pre-built atom rather than a
  # format field, because the unset arm is the harness default rather than an
  # arm, and because the CALIB-TOTAL grammar contract
  # (tests/test-calibration-contract.sh (d)) pins the six named fields shared
  # by doc / emitter / run-retro.sh header.
  local bexec_atom=""
  [ -n "$EXECUTOR_MODEL" ] && bexec_atom=" bexec=$EXECUTOR_MODEL"
  # plan_gate=<full|single|none|annotate> (#1429, #1435) is OPTIONAL for the same reason
  # and is a PRE-BUILT atom for exactly the same reason: a literal `plan_gate=`
  # in the format string would be read by the (d) grammar contract's
  # `[a-z][a-z-]*=` extractor as a bogus SEVENTH field `gate=` (the char class
  # breaks at `_`).
  local plan_gate_atom=""
  [ -n "$PLAN_GATE" ] && plan_gate_atom=" plan_gate=$PLAN_GATE"
  # pre_pr_review=<on|off> (#1464): OPTIONAL and pre-built for the same reason.
  local pre_pr_atom=""
  [ -n "$PRE_PR_REVIEW" ] && pre_pr_atom=" pre_pr_review=$PRE_PR_REVIEW"
  # path_c_fanout=<on|off> (#1486): OPTIONAL and pre-built for the same reason.
  local path_c_fanout_atom=""
  [ -n "$PATH_C_FANOUT" ] && path_c_fanout_atom=" path_c_fanout=$PATH_C_FANOUT"
  # effort_plan= / effort_b_exec= / effort_d_exec= (#1656): OPTIONAL, one
  # pre-built atom for the same reason — a literal in the format string would
  # read to the (d) grammar extractor as bogus fields.
  local effort_atom=""
  [ -n "$EFFORT_PLAN" ] && effort_atom="${effort_atom} effort_plan=$EFFORT_PLAN"
  [ -n "$EFFORT_B_EXEC" ] && effort_atom="${effort_atom} effort_b_exec=$EFFORT_B_EXEC"
  [ -n "$EFFORT_D_EXEC" ] && effort_atom="${effort_atom} effort_d_exec=$EFFORT_D_EXEC"
  # bridge_prompts=<n> (#1421) — how many permission escalations THIS run raised
  # through the PermissionRequest bridge. It is the measurement that says whether
  # replacing --dangerously-skip-permissions with `--permission-mode auto` turned
  # a $60-120 run into a wall of unanswered prompts, each burning
  # PIPELINE_PERMISSION_BRIDGE_TIMEOUT seconds (expected <= 3). A pre-built atom
  # for the same reason bexec= is: the CALIB-TOTAL grammar contract
  # (tests/test-calibration-contract.sh (d)) greps `[a-z][a-z-]*=` out of the
  # EMITTER'S FORMAT STRING, and `bridge_prompts=` in there would add a bogus
  # `prompts` field that docs/calibration.md and run-retro.sh's header would then
  # have to declare too.
  # `-newermt "$RUN_START_TS"` is load-bearing: the queue dir is never cleaned
  # between runs, so an unpruned request from a previous run would inflate every
  # later run's count. Unlike RUN_TS, RUN_START_TS is second-precision — minute
  # truncation would count the prior minute's requests.
  local bridge_atom bridge_q n_bridge=0
  bridge_q="$HARNESS/.claude/scratch/permission-queue"
  if [ -d "$bridge_q" ] && [ -n "${RUN_START_TS:-}" ]; then
    n_bridge="$(find "$bridge_q" -maxdepth 1 -type f -name '*.json' \
                  -newermt "$RUN_START_TS" 2>/dev/null | wc -l | tr -d ' ')"
    case "$n_bridge" in ''|*[!0-9]*) n_bridge=0 ;; esac
  fi
  bridge_atom=" bridge_prompts=$n_bridge"
  # #1470 output_complete=<n>/<N>: priced rows whose output tokens are complete
  # (Claude Code >=2.1.291 subagent transcripts under-measure output). PRE-BUILT
  # like bridge_atom — a literal in the format string would read to the grammar
  # extractor as a bogus `complete` field.
  local oc_atom
  if [ -n "${OC_N:-}" ] && [ -n "${OC_TOTAL:-}" ]; then
    oc_atom=" output_complete=$OC_N/$OC_TOTAL"
  else
    oc_atom=" output_complete=n/a"
  fi
  if [ -z "$ABORT_REASON" ]; then
    printf 'CALIB-TOTAL cost=$%s wall=%s issues=%s reftest-pass=%s/%s planted=%s hooks=%s%s%s%s%s%s%s%s\n' \
      "$cost_display" "$wall_total" "$count" "$pass" "$graded" "$planted" "$HOOKS" \
      "$bexec_atom" "$plan_gate_atom" "$pre_pr_atom" "$path_c_fanout_atom" "$effort_atom" "$bridge_atom" "$oc_atom"
  else
    # No k/n for an aborted run, in either direction: `0/5` reads as a total
    # regression and `3/5` as a partial one, when the denominator was never
    # attempted. run-retro.sh renders this as the abort reason.
    printf 'CALIB-TOTAL cost=$%s wall=%s issues=%s reftest-pass=%s planted=%s hooks=%s%s%s%s%s%s%s%s\n' \
      "$cost_display" "$wall_total" "$count" "n/a" "$planted" "$HOOKS" \
      "$bexec_atom" "$plan_gate_atom" "$pre_pr_atom" "$path_c_fanout_atom" "$effort_atom" "$bridge_atom" "$oc_atom"
  fi
}

# sync_sandbox_after_run — the pipeline merges its PRs on the REMOTE, while
# --reset left THIS clone hard-reset to $BASE_TAG. Without pulling the merged
# tree back, every reference test below grades the unfixed sandbox and --run
# reports `reftest-pass=0/<n>` no matter how well the run went. Routed through
# dispatch() like every other network call so the seam stays honest.
sync_sandbox_after_run() {
  dispatch git -C "$SANDBOX" fetch --quiet origin main \
    || { warn "post-run fetch failed — reference tests will grade the pre-run tree"; return 0; }
  dispatch git -C "$SANDBOX" reset --hard --quiet origin/main \
    || warn "post-run reset failed — reference tests will grade the pre-run tree"
}

cmd_run() {
  cmd_reset || return 1
  stage_harness
  build_launch
  local t0 t1
  # Harness-rooted ABSOLUTE output paths: --run executes with the SANDBOX as
  # cwd. The dir is created BEFORE the launch because the session log is tee'd
  # as the run happens — it is the only evidence of what a run that stopped to
  # ask a question actually said, and detect_abort reads its last line.
  # RUN_TS is MINUTE-granular, not day-granular (#1408): a same-day re-run
  # gets its OWN artifact pair instead of truncating the prior run's (run #9
  # silently erased run #8's `reason=timeout` record). run-retro.sh picks the
  # newest artifact by FILENAME sort, and the `T<HHMM>Z` suffix keeps that
  # order (it sorts after the bare legacy `<date>.txt`, which run-retro.sh
  # still reads for older artifacts). RUN_START_TS is second-precision and
  # recorded separately — load_run_substrate()'s ts_end filter needs that
  # resolution, which RUN_TS's minute truncation cannot give it.
  mkdir -p "$CALIB_OUT_DIR" 2>/dev/null
  RUN_TS="$(date -u +%Y-%m-%dT%H%MZ)"
  RUN_START_TS="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  # #1409/#1414: a non-default arm suffixes both artifacts so it can never be
  # mistaken for the baseline; the default arms keep the plain name.
  # Composable in a FIXED order — -hooks-off, then -bexec-<M>, then
  # -plan-gate-<v> (#1429), then -path-c-fanout-<v> (#1486) — so an every-arm
  # run names <ts>-hooks-off-bexec-opus-plan-gate-single-path-c-fanout-on and
  # run-retro.sh has one order to peel.
  local run_suffix=""
  [ "$HOOKS" = "off" ] && run_suffix="${run_suffix}-hooks-off"
  [ -n "$EXECUTOR_MODEL" ] && run_suffix="${run_suffix}-bexec-$EXECUTOR_MODEL"
  [ -n "$PLAN_GATE" ] && run_suffix="${run_suffix}-plan-gate-$PLAN_GATE"
  [ -n "$PATH_C_FANOUT" ] && run_suffix="${run_suffix}-path-c-fanout-$PATH_C_FANOUT"
  RUN_LOG="$CALIB_OUT_DIR/${RUN_TS}${run_suffix}.log"
  t0="$(date +%s)"
  ( cd "$SANDBOX" && dispatch "${LAUNCH[@]}" ) 2>&1 | tee "$RUN_LOG"
  RUN_RC=${PIPESTATUS[0]}
  t1="$(date +%s)"
  [ "$RUN_RC" -eq 0 ] || warn "headless run exited $RUN_RC (124 = hit the ${CALIB_TIMEOUT}s cap) — summarizing anyway"
  sync_sandbox_after_run
  emit_calib_block "$((t1 - t0))" | tee "$CALIB_OUT_DIR/${RUN_TS}${run_suffix}.txt"
}

# ---------------------------------------------------------------------------
# Mode dispatch
# ---------------------------------------------------------------------------

case "$MODE" in
  dry-run)
    build_launch
    # DRY=1 here always (MODE=dry-run forces it), so this never reaches the
    # real "$@" branch of dispatch() — the trailing hooks=<val>/bexec=<val>
    # tokens are safe as informational-only preview text (#1409/#1414), never
    # passed to `claude`. bexec= is printed only when the arm is set, matching
    # its CALIB-TOTAL atom.
    ARM_TOKENS=("hooks=$HOOKS")
    [ -n "$EXECUTOR_MODEL" ] && ARM_TOKENS+=("bexec=$EXECUTOR_MODEL")
    [ -n "$PLAN_GATE" ] && ARM_TOKENS+=("plan_gate=$PLAN_GATE")
    [ -n "$PRE_PR_REVIEW" ] && ARM_TOKENS+=("pre_pr_review=$PRE_PR_REVIEW")
    [ -n "$PATH_C_FANOUT" ] && ARM_TOKENS+=("path_c_fanout=$PATH_C_FANOUT")
    [ -n "$EFFORT_PLAN" ] && ARM_TOKENS+=("effort_plan=$EFFORT_PLAN")
    [ -n "$EFFORT_B_EXEC" ] && ARM_TOKENS+=("effort_b_exec=$EFFORT_B_EXEC")
    [ -n "$EFFORT_D_EXEC" ] && ARM_TOKENS+=("effort_d_exec=$EFFORT_D_EXEC")
    printf 'CALIB-RUN-TAG %s\n' "$CALIB_RUN_TAG"
    dispatch "${LAUNCH[@]}" "${ARM_TOKENS[@]}"
    exit 0
    ;;
  bootstrap) cmd_bootstrap ;;
  retag)     cmd_retag ;;
  reset)     cmd_reset ;;
  run)       cmd_run ;;
esac
