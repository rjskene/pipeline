#!/bin/bash
set -uo pipefail

# Behavioral test for scripts/resolve-stage-model.sh (issue #1186).
#
# The resolver is the SINGLE SOURCE OF TRUTH for the per-stage model pin of the
# three QUALITY-CRITICAL dispatched stages — `plan`, `plan-eval`, `pr-eval`.
# Before #1186 those stages carried NO `model=` at all: they silently INHERITED
# the orchestrator session model, so the load-bearing W3 property ("pr-eval is
# always Opus") was an inheritance side-effect rather than a pin. Under a Fable
# session every one of those sites silently upshifts to Fable — doubling the
# most expensive lanes and routing the security-adjacent W2 carve-out onto the
# model most likely to return `stop_reason: refusal` mid-gate.
#
# This resolver replaces the assumption with an explicit pin. It mirrors
# scripts/resolve-execute-dispatch.sh (#1056 lesson: prose drifts, scripts
# don't): one token per line on stdout, ALWAYS exit 0 in normal operation
# (the verdict rides the tokens), exit 2 reserved for a usage error.
#
#   ISSUE=<N>
#   STAGE=<plan|plan-eval|pr-eval>
#   PATH=<A|B|C|D>
#   MODEL=<fable|opus|sonnet|haiku>   # ALWAYS named; `inherit` is NEVER emitted
#   REASON=<default-pin|follows-producer|high-uncertainty|explicit-knob>
#
# Routing rules under test:
#   pr-eval   -> ${PIPELINE_STAGE_MODEL_PR_EVAL:-opus}. No carve-out lowers it.
#               An explicitly-set knob BELOW the resolved execute tier is
#               HONORED (REASON=explicit-knob) but emits a stderr WARN —
#               operator override is allowed, silence is not.
#   plan      -> PATH A/B/C ⇒ ${PIPELINE_PATH_<X>_MODEL_PLAN:-opus} (#1513,
#               #1720); PATH D ⇒ ${PIPELINE_PATH_D_MODEL_EXECUTE:-opus} (D has
#               no plan knob: it plans on its execute model). Unlabelled issues
#               resolve PATH=B ⇒ B knob. A W2 high-uncertainty match
#               (scripts/_high-uncertainty-match.sh — the regex is NEVER
#               redefined, #1039) ⇒ opus, overriding every knob (the
#               refusal-risk carve-out wins, same
#               precedence as the execute resolver).
#   plan-eval -> tier-max(this issue's resolved plan model,
#               ${PIPELINE_STAGE_MODEL_PLAN_EVAL:-opus}) so the gate NEVER lands
#               below its producer. REASON=follows-producer when the producer
#               tier decided it. On PATH A/C/D without W2, a higher-tier
#               PIPELINE_PATH_B_MODEL_PLAN floors the producer (the first plan
#               of an unlabelled issue ran on the B knob before classification).
#   Tier order for max/WARN comparisons: haiku(1) < sonnet(2) < opus(3) < fable(4).
#
# PATH detection mirrors plan-issue Step 3a label precedence: `docs-only`⇒A,
# `quick-fix`⇒D, `multi-task`⇒C, else B — from ONE
# `gh issue view --json title,body,labels` fetch (which also feeds the W2 match).
#
# Test shape copied from tests/test-resolve-execute-dispatch.sh: a `gh` stub on
# PATH serving canned title/body/labels fixtures, plus a temp pipeline.config
# via PIPELINE_PROJECT_ROOT, plus an env scrub of every knob the resolver reads
# (a dogfood host exports the live config, #1144) so each case's cfgroot — or its
# intentional absence ⇒ shipped default — is authoritative.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HELPER="$SCRIPT_DIR/../scripts/resolve-stage-model.sh"

PASS=0
FAIL=0
TESTS=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc()      { TESTS=$((TESTS + 1)); }

echo "== test-resolve-stage-model (issue #1186) =="

# The helper's ABSENCE is itself a failure, but the cases below still run so the
# RED signal is per-case (each assert reports the token it wanted and got none)
# rather than a single opaque abort.
inc
if [ -f "$HELPER" ]; then
  pass_msg "helper exists at scripts/resolve-stage-model.sh"
else
  fail_msg "helper NOT found at $HELPER (resolve-stage-model.sh: No such file)"
fi

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

STUB_DIR="$WORKDIR/stub"
mkdir -p "$STUB_DIR"

# `gh` stub: emits a canned JSON document read from $GH_FIXTURE for the
# `gh issue view <N> --json title,body,labels` call (and its --jq variants).
# Mirrors tests/test-resolve-execute-dispatch.sh so the resolver's internal
# delegation to resolve-execute-dispatch.sh / path-b-execute-eligible.sh (the
# pr-eval WARN comparison) sees the SAME fixture.
cat > "$STUB_DIR/gh" <<'EOF'
#!/bin/bash
JQ_EXPR=""
prev=""
for a in "$@"; do
  if [ "$prev" = "--jq" ]; then JQ_EXPR="$a"; fi
  prev="$a"
done
if [ -n "$JQ_EXPR" ]; then
  jq -r "$JQ_EXPR" < "$GH_FIXTURE"
else
  cat "$GH_FIXTURE"
fi
exit 0
EOF
chmod +x "$STUB_DIR/gh"

# Build a {title,body,labels} JSON fixture file and return its path.
make_fixture() {
  local title="$1" body="$2" labels_json="$3"
  local f="$WORKDIR/fixture-$RANDOM$RANDOM.json"
  jq -n --arg t "$title" --arg b "$body" --argjson l "$labels_json" \
    '{title:$t, body:$b, labels:$l}' > "$f"
  echo "$f"
}

# Build a temp pipeline.config + .git marker dir carrying the requested knobs,
# return its path (consumed via PIPELINE_PROJECT_ROOT by _resolve-config.sh).
make_config_root() {
  local root="$WORKDIR/cfgroot-$RANDOM$RANDOM"
  mkdir -p "$root"
  echo "gitdir: /tmp/fake" > "$root/.git"
  {
    echo "set -a"
    echo 'PIPELINE_REPO="owner/repo"'
    echo 'PIPELINE_BASE_BRANCH="staging"'
    local kv
    for kv in "$@"; do echo "$kv"; done
    echo "set +a"
  } > "$root/pipeline.config"
  echo "$root"
}

# Every stdout block the resolver produced, accumulated in a FILE (a variable
# would not survive the command-substitution subshell) for the case-(11)
# never-emits-inherit sweep.
ALL_OUT_FILE="$WORKDIR/all-stage-outputs.txt"
: > "$ALL_OUT_FILE"

# Shared env scrub: every knob the resolver (and its internal execute-tier
# delegation) reads.
#
# PIPELINE_BASE_BRANCH (#1199): this function re-sets PIPELINE_REPO=
# "owner/repo" below, so once PIPELINE_BASE_BRANCH is ALSO non-empty
# (inherited from a dogfood host's sourced pipeline.config), BOTH halves of
# _resolve-config.sh's early-return predicate are true and it no-ops — the
# temp make_config_root config is never sourced. PIPELINE_BASE_BRANCH is one
# of the two PREDICATE vars that gate whether the fixture config is read at
# all, not just another leaked knob like the PATH_*/STAGE_* ones below —
# scrubbing knobs alone cannot fix this; PIPELINE_BASE_BRANCH must stay in
# this list regardless of which knobs are added later.
run_stage_raw() {
  # run_stage_raw <fixture> <cfgroot> <stage> <redirect-mode: out|err>
  local fixture="$1" cfgroot="$2" stage="$3" mode="$4"
  if [ "$mode" = "err" ]; then
    PATH="$STUB_DIR:$PATH" GH_FIXTURE="$fixture" \
      PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$cfgroot" \
      env -u PIPELINE_BASE_BRANCH \
          -u PIPELINE_STAGE_MODEL_PLAN_EVAL \
          -u PIPELINE_STAGE_MODEL_PR_EVAL \
          -u PIPELINE_PATH_A_MODEL_PLAN \
          -u PIPELINE_PATH_B_MODEL_PLAN \
          -u PIPELINE_PATH_C_MODEL_PLAN \
          -u PIPELINE_PATH_A_MODEL_EXECUTE \
          -u PIPELINE_PATH_B_MODEL_EXECUTE \
          -u PIPELINE_PATH_C_MODEL_EXECUTE \
          -u PIPELINE_PATH_D_MODEL_EXECUTE \
          -u PIPELINE_PATH_B_ELIGIBLE_SCOPE \
          -u PIPELINE_TRUST_PROFILE \
          -u PIPELINE_PLAN_GATE \
          -u PIPELINE_STAGE_EFFORT_PLAN \
          -u PIPELINE_STAGE_EFFORT_PLAN_EVAL \
          -u PIPELINE_STAGE_EFFORT_PR_EVAL \
          -u PIPELINE_PATH_B_EFFORT_EXECUTE \
          -u PIPELINE_PATH_D_EFFORT_EXECUTE \
      bash "$HELPER" 999 "$stage" 2>&1 >/dev/null
  else
    PATH="$STUB_DIR:$PATH" GH_FIXTURE="$fixture" \
      PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$cfgroot" \
      env -u PIPELINE_BASE_BRANCH \
          -u PIPELINE_STAGE_MODEL_PLAN_EVAL \
          -u PIPELINE_STAGE_MODEL_PR_EVAL \
          -u PIPELINE_PATH_A_MODEL_PLAN \
          -u PIPELINE_PATH_B_MODEL_PLAN \
          -u PIPELINE_PATH_C_MODEL_PLAN \
          -u PIPELINE_PATH_A_MODEL_EXECUTE \
          -u PIPELINE_PATH_B_MODEL_EXECUTE \
          -u PIPELINE_PATH_C_MODEL_EXECUTE \
          -u PIPELINE_PATH_D_MODEL_EXECUTE \
          -u PIPELINE_PATH_B_ELIGIBLE_SCOPE \
          -u PIPELINE_TRUST_PROFILE \
          -u PIPELINE_PLAN_GATE \
          -u PIPELINE_STAGE_EFFORT_PLAN \
          -u PIPELINE_STAGE_EFFORT_PLAN_EVAL \
          -u PIPELINE_STAGE_EFFORT_PR_EVAL \
          -u PIPELINE_PATH_B_EFFORT_EXECUTE \
          -u PIPELINE_PATH_D_EFFORT_EXECUTE \
      bash "$HELPER" 999 "$stage" 2>/dev/null
  fi
}

# Run the resolver, record stdout in the sweep file, echo it back.
run_stage() {
  local out
  out="$(run_stage_raw "$1" "$2" "$3" out)"
  printf '%s\n' "$out" >> "$ALL_OUT_FILE"
  printf '%s\n' "$out"
}

# Run the resolver and echo STDERR only (the WARN channel).
run_stage_err() {
  run_stage_raw "$1" "$2" "$3" err
}

# Assert a token (literal "KEY=VALUE") is present on its own line in $out.
assert_tok() {
  local desc="$1" tok="$2" out="$3"
  inc
  if grep -qxF "$tok" <<<"$out"; then
    pass_msg "$desc -> has '$tok'"
  else
    fail_msg "$desc: expected line '$tok', got:
$out"
  fi
}

# Assert NO line of $out starts with the given "KEY=" prefix (#1291: SKIP= is an
# OPTIONAL token — it is emitted only where the lean profile actually elides a
# stage, so its ABSENCE is the assertion everywhere else).
assert_no_key() {
  local desc="$1" key="$2" out="$3"
  inc
  if grep -qE "^${key}=" <<<"$out"; then
    fail_msg "$desc: expected NO '${key}=' line, got:
$out"
  else
    pass_msg "$desc -> emits no '${key}=' line"
  fi
}

# Clean single-module body (no W2 signal).
BODY_LOW=$'## Summary\nadjust a helper\n\n## Affected areas\n- `scripts/foo.sh`\n'
# W2 high-uncertainty body (security/auth vocab — the shared #1039 regex).
BODY_W2=$'## Summary\nHarden the authentication and security path.\n\n## Affected areas\n- `scripts/foo.sh`\n'
# PATH C decomposition body (leaf targets).
BODY_C=$'## Summary\nsplit across leaves\n\n## Tasks\n- target=scripts/\n- target=skills/\n'
# PATH C body carrying W2 vocab (the refusal-risk downgrade case).
BODY_C_W2=$'## Summary\nSplit the authentication/security migration across leaves.\n\n## Tasks\n- target=scripts/\n- target=skills/\n'

LBL_NONE='[]'
LBL_A='[{"name":"docs-only"}]'
LBL_C='[{"name":"multi-task"}]'
LBL_D='[{"name":"quick-fix"}]'

# ---- pr-eval: the W3 pin ----------------------------------------------------

# (1) pr-eval, knobs unset -> opus by DEFAULT PIN (not by inheritance).
CFG1=$(make_config_root)
FIX1=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT1=$(run_stage "$FIX1" "$CFG1" pr-eval)
assert_tok "(1) pr-eval default" "MODEL=opus" "$OUT1"
assert_tok "(1) pr-eval default" "REASON=default-pin" "$OUT1"
assert_tok "(1) pr-eval default" "STAGE=pr-eval" "$OUT1"
assert_tok "(1) pr-eval default" "PATH=B" "$OUT1"
assert_tok "(1) pr-eval default" "ISSUE=999" "$OUT1"

# (2) pr-eval, PIPELINE_STAGE_MODEL_PR_EVAL=sonnet on a PATH B issue whose
#     EXECUTE tier resolves opus (W2 vocab body). knob-tier sonnet(2) <
#     execute-tier opus(3) => the knob is HONORED verbatim (operator override)
#     but the resolver MUST emit a stderr WARN. Silence is the bug.
CFG2=$(make_config_root 'PIPELINE_STAGE_MODEL_PR_EVAL=sonnet')
FIX2=$(make_fixture "fix(auth): harden" "$BODY_W2" "$LBL_NONE")
OUT2=$(run_stage "$FIX2" "$CFG2" pr-eval)
assert_tok "(2) pr-eval explicit sonnet knob" "MODEL=sonnet" "$OUT2"
assert_tok "(2) pr-eval explicit sonnet knob" "REASON=explicit-knob" "$OUT2"
ERR2=$(run_stage_err "$FIX2" "$CFG2" pr-eval)
inc
if grep -q "WARN" <<<"$ERR2"; then
  pass_msg "(2) pr-eval knob below execute tier -> stderr WARN (override honored, never silent)"
else
  fail_msg "(2) pr-eval knob below execute tier: expected a stderr WARN, got err='$ERR2'"
fi

# ---- plan: opus floor, PATH C opus, W2 downgrade ---------------------------

# (3a) plan, PATH A (docs-only) -> opus default pin.
CFG3A=$(make_config_root)
FIX3A=$(make_fixture "docs: update readme" "$BODY_LOW" "$LBL_A")
OUT3A=$(run_stage "$FIX3A" "$CFG3A" plan)
assert_tok "(3a) plan PATH A" "MODEL=opus" "$OUT3A"
assert_tok "(3a) plan PATH A" "REASON=default-pin" "$OUT3A"
assert_tok "(3a) plan PATH A" "PATH=A" "$OUT3A"

# (3b) plan, PATH B (no path label) -> opus default pin.
CFG3B=$(make_config_root)
FIX3B=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT3B=$(run_stage "$FIX3B" "$CFG3B" plan)
assert_tok "(3b) plan PATH B" "MODEL=opus" "$OUT3B"
assert_tok "(3b) plan PATH B" "REASON=default-pin" "$OUT3B"
assert_tok "(3b) plan PATH B" "PATH=B" "$OUT3B"

# (3c) plan, PATH D (quick-fix) — never dispatched through this resolver (the
#      collapsed inline D dispatch carries the resolved EXECUTE model), but the
#      script still resolves defensively and exits 0 rather than erroring.
CFG3C=$(make_config_root)
FIX3C=$(make_fixture "fix(foo): quick" "$BODY_LOW" "$LBL_D")
OUT3C=$(run_stage "$FIX3C" "$CFG3C" plan)
assert_tok "(3c) plan PATH D defensive" "MODEL=opus" "$OUT3C"
assert_tok "(3c) plan PATH D defensive" "REASON=default-pin" "$OUT3C"
assert_tok "(3c) plan PATH D defensive" "PATH=D" "$OUT3C"

# (4) plan, PATH C (multi-task) -> opus default pin, same as A/B (#1513).
CFG4=$(make_config_root)
FIX4=$(make_fixture "feat(x): multi-leaf rollout" "$BODY_C" "$LBL_C")
OUT4=$(run_stage "$FIX4" "$CFG4" plan)
assert_tok "(4) plan PATH C" "MODEL=opus" "$OUT4"
assert_tok "(4) plan PATH C" "REASON=default-pin" "$OUT4"
assert_tok "(4) plan PATH C" "PATH=C" "$OUT4"

# (5) plan, PATH C + W2 vocab -> DOWNGRADE to opus. Deliberate: security-vocab
#     issues on Fable risk stop_reason:refusal mid-pipeline, and Fable's review
#     gains explicitly exclude security analysis.
CFG5=$(make_config_root)
FIX5=$(make_fixture "feat(auth): security migration rollout" "$BODY_C_W2" "$LBL_C")
OUT5=$(run_stage "$FIX5" "$CFG5" plan)
assert_tok "(5) plan PATH C + W2" "MODEL=opus" "$OUT5"
assert_tok "(5) plan PATH C + W2" "REASON=high-uncertainty" "$OUT5"

# (5b) The W2 carve-out beats an EXPLICIT fable knob too (refusal-risk wins,
#      same precedence as the execute resolver's W2 carve-out).
CFG5B=$(make_config_root 'PIPELINE_PATH_C_MODEL_PLAN=fable')
FIX5B=$(make_fixture "feat(auth): security migration rollout" "$BODY_C_W2" "$LBL_C")
OUT5B=$(run_stage "$FIX5B" "$CFG5B" plan)
assert_tok "(5b) plan PATH C + W2 overrides explicit fable knob" "MODEL=opus" "$OUT5B"
assert_tok "(5b) plan PATH C + W2 overrides explicit fable knob" "REASON=high-uncertainty" "$OUT5B"

# (6) plan, PATH C + PIPELINE_PATH_C_MODEL_PLAN=opus -> honored verbatim.
CFG6=$(make_config_root 'PIPELINE_PATH_C_MODEL_PLAN=opus')
FIX6=$(make_fixture "feat(x): multi-leaf rollout" "$BODY_C" "$LBL_C")
OUT6=$(run_stage "$FIX6" "$CFG6" plan)
assert_tok "(6) plan PATH C explicit knob" "MODEL=opus" "$OUT6"
assert_tok "(6) plan PATH C explicit knob" "REASON=explicit-knob" "$OUT6"

# ---- plan: per-path knobs (#1720) -------------------------------------------

# (6a) plan, PATH A + PIPELINE_PATH_A_MODEL_PLAN=fable -> honored verbatim.
CFG6A=$(make_config_root 'PIPELINE_PATH_A_MODEL_PLAN=fable')
FIX6A=$(make_fixture "docs: update readme" "$BODY_LOW" "$LBL_A")
OUT6A=$(run_stage "$FIX6A" "$CFG6A" plan)
assert_tok "(6a) plan PATH A explicit fable knob" "MODEL=fable" "$OUT6A"
assert_tok "(6a) plan PATH A explicit fable knob" "REASON=explicit-knob" "$OUT6A"
assert_tok "(6a) plan PATH A explicit fable knob" "PATH=A" "$OUT6A"

# (6b) plan, PATH B (unlabelled) + PIPELINE_PATH_B_MODEL_PLAN=fable -> honored.
#      Unlabelled issues resolve PATH=B before classification (fullsend Step
#      1b), so the B knob governs the first plan of every unclassified issue.
CFG6B=$(make_config_root 'PIPELINE_PATH_B_MODEL_PLAN=fable')
FIX6B=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT6B=$(run_stage "$FIX6B" "$CFG6B" plan)
assert_tok "(6b) plan PATH B explicit fable knob" "MODEL=fable" "$OUT6B"
assert_tok "(6b) plan PATH B explicit fable knob" "REASON=explicit-knob" "$OUT6B"
assert_tok "(6b) plan PATH B explicit fable knob" "PATH=B" "$OUT6B"

# (6c) plan, PATH A + W2 + A knob fable -> W2 wins (opus, high-uncertainty).
CFG6C=$(make_config_root 'PIPELINE_PATH_A_MODEL_PLAN=fable')
FIX6C=$(make_fixture "docs: auth notes" "$BODY_W2" "$LBL_A")
OUT6C=$(run_stage "$FIX6C" "$CFG6C" plan)
assert_tok "(6c) plan PATH A + W2 overrides fable knob" "MODEL=opus" "$OUT6C"
assert_tok "(6c) plan PATH A + W2 overrides fable knob" "REASON=high-uncertainty" "$OUT6C"

# (6d) plan, PATH B + W2 + B knob fable -> W2 wins (opus, high-uncertainty).
CFG6D=$(make_config_root 'PIPELINE_PATH_B_MODEL_PLAN=fable')
FIX6D=$(make_fixture "fix(auth): harden" "$BODY_W2" "$LBL_NONE")
OUT6D=$(run_stage "$FIX6D" "$CFG6D" plan)
assert_tok "(6d) plan PATH B + W2 overrides fable knob" "MODEL=opus" "$OUT6D"
assert_tok "(6d) plan PATH B + W2 overrides fable knob" "REASON=high-uncertainty" "$OUT6D"

# (6e) cross-path isolation: a knob only governs its own path's plan stage.
CFG6E1=$(make_config_root 'PIPELINE_PATH_A_MODEL_PLAN=fable')
FIX6E1=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT6E1=$(run_stage "$FIX6E1" "$CFG6E1" plan)
assert_tok "(6e) A knob does not reach PATH B plan" "MODEL=opus" "$OUT6E1"
assert_tok "(6e) A knob does not reach PATH B plan" "REASON=default-pin" "$OUT6E1"
CFG6E2=$(make_config_root 'PIPELINE_PATH_B_MODEL_PLAN=fable')
FIX6E2=$(make_fixture "feat(x): multi-leaf rollout" "$BODY_C" "$LBL_C")
OUT6E2=$(run_stage "$FIX6E2" "$CFG6E2" plan)
assert_tok "(6e) B knob does not reach PATH C plan" "MODEL=opus" "$OUT6E2"
assert_tok "(6e) B knob does not reach PATH C plan" "REASON=default-pin" "$OUT6E2"

# (6f) PATH D has no plan knob: its plan model IS PIPELINE_PATH_D_MODEL_EXECUTE
#      (the collapsed inline agent classifies/plans/executes on it). Unset ->
#      opus default pin (case 3c); set -> honored; W2 still wins.
CFG6F1=$(make_config_root 'PIPELINE_PATH_D_MODEL_EXECUTE=sonnet')
FIX6F1=$(make_fixture "fix(foo): quick" "$BODY_LOW" "$LBL_D")
OUT6F1=$(run_stage "$FIX6F1" "$CFG6F1" plan)
assert_tok "(6f) plan PATH D follows execute knob" "MODEL=sonnet" "$OUT6F1"
assert_tok "(6f) plan PATH D follows execute knob" "REASON=explicit-knob" "$OUT6F1"
assert_tok "(6f) plan PATH D follows execute knob" "PATH=D" "$OUT6F1"
CFG6F2=$(make_config_root 'PIPELINE_PATH_D_MODEL_EXECUTE=sonnet')
FIX6F2=$(make_fixture "fix(auth): quick harden" "$BODY_W2" "$LBL_D")
OUT6F2=$(run_stage "$FIX6F2" "$CFG6F2" plan)
assert_tok "(6f) plan PATH D + W2 overrides execute knob" "MODEL=opus" "$OUT6F2"
assert_tok "(6f) plan PATH D + W2 overrides execute knob" "REASON=high-uncertainty" "$OUT6F2"

# ---- plan-eval: gate never below producer -----------------------------------

# (7) plan-eval, PATH C -> follows an explicitly-Fable producer, so the gate is not
#     evaluating a fable-produced plan from a lower tier.
CFG7=$(make_config_root 'PIPELINE_PATH_C_MODEL_PLAN=fable')
FIX7=$(make_fixture "feat(x): multi-leaf rollout" "$BODY_C" "$LBL_C")
OUT7=$(run_stage "$FIX7" "$CFG7" plan-eval)
assert_tok "(7) plan-eval PATH C" "MODEL=fable" "$OUT7"
assert_tok "(7) plan-eval PATH C" "REASON=follows-producer" "$OUT7"
assert_tok "(7) plan-eval PATH C" "STAGE=plan-eval" "$OUT7"

# (8) plan-eval, PATH B -> opus default pin (producer is opus; tier-max is opus).
CFG8=$(make_config_root)
FIX8=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT8=$(run_stage "$FIX8" "$CFG8" plan-eval)
assert_tok "(8) plan-eval PATH B" "MODEL=opus" "$OUT8"
assert_tok "(8) plan-eval PATH B" "REASON=default-pin" "$OUT8"

# (9) plan-eval, PATH C + PIPELINE_STAGE_MODEL_PLAN_EVAL=sonnet -> the knob
#     CANNOT drop the gate below its producer: tier-max(fable, sonnet) = fable.
CFG9=$(make_config_root 'PIPELINE_STAGE_MODEL_PLAN_EVAL=sonnet' 'PIPELINE_PATH_C_MODEL_PLAN=fable')
FIX9=$(make_fixture "feat(x): multi-leaf rollout" "$BODY_C" "$LBL_C")
OUT9=$(run_stage "$FIX9" "$CFG9" plan-eval)
assert_tok "(9) plan-eval PATH C, knob below producer" "MODEL=fable" "$OUT9"
assert_tok "(9) plan-eval PATH C, knob below producer" "REASON=follows-producer" "$OUT9"

# (10) plan-eval, PATH C + W2 -> the producer downgraded to opus, so the gate
#      lands on opus too (never below its producer, never on the refusal-risk
#      model for security-vocab work).
CFG10=$(make_config_root)
FIX10=$(make_fixture "feat(auth): security migration rollout" "$BODY_C_W2" "$LBL_C")
OUT10=$(run_stage "$FIX10" "$CFG10" plan-eval)
assert_tok "(10) plan-eval PATH C + W2" "MODEL=opus" "$OUT10"

# (9a) plan-eval follows a per-path fable producer on A and on B (unlabelled).
CFG9A1=$(make_config_root 'PIPELINE_PATH_A_MODEL_PLAN=fable')
FIX9A1=$(make_fixture "docs: update readme" "$BODY_LOW" "$LBL_A")
OUT9A1=$(run_stage "$FIX9A1" "$CFG9A1" plan-eval)
assert_tok "(9a) plan-eval PATH A follows fable producer" "MODEL=fable" "$OUT9A1"
assert_tok "(9a) plan-eval PATH A follows fable producer" "REASON=follows-producer" "$OUT9A1"
assert_tok "(9a) plan-eval PATH A follows fable producer" "STAGE=plan-eval" "$OUT9A1"
CFG9A2=$(make_config_root 'PIPELINE_PATH_B_MODEL_PLAN=fable')
FIX9A2=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT9A2=$(run_stage "$FIX9A2" "$CFG9A2" plan-eval)
assert_tok "(9a) plan-eval PATH B follows fable producer" "MODEL=fable" "$OUT9A2"
assert_tok "(9a) plan-eval PATH B follows fable producer" "REASON=follows-producer" "$OUT9A2"
assert_tok "(9a) plan-eval PATH B follows fable producer" "STAGE=plan-eval" "$OUT9A2"

# (9b) B-knob floor on plan-eval. The planner applies docs-only/multi-task/
#      quick-fix in plan-issue Step 5a AFTER planning an unlabelled issue on the
#      B knob, so at plan-eval the issue may already read PATH C while its plan
#      came from the B knob. The gate must never land below that producer.
CFG9B=$(make_config_root 'PIPELINE_PATH_B_MODEL_PLAN=fable')
FIX9B=$(make_fixture "feat(x): multi-leaf rollout" "$BODY_C" "$LBL_C")
OUT9B=$(run_stage "$FIX9B" "$CFG9B" plan-eval)
assert_tok "(9b) plan-eval PATH C floored by B knob" "MODEL=fable" "$OUT9B"
assert_tok "(9b) plan-eval PATH C floored by B knob" "REASON=follows-producer" "$OUT9B"
assert_tok "(9b) plan-eval PATH C floored by B knob" "PATH=C" "$OUT9B"

# (9c) The B-knob floor yields to W2: security-vocab work stays on opus.
CFG9C=$(make_config_root 'PIPELINE_PATH_B_MODEL_PLAN=fable')
FIX9C=$(make_fixture "feat(auth): security migration rollout" "$BODY_C_W2" "$LBL_C")
OUT9C=$(run_stage "$FIX9C" "$CFG9C" plan-eval)
assert_tok "(9c) plan-eval PATH C + W2, B-knob floor does not fire" "MODEL=opus" "$OUT9C"

# ---- (11) never-emits-inherit sweep -----------------------------------------
# `inherit` is NOT a valid emission of this resolver in ANY configuration — that
# is the whole point of #1186 (an unpinned dispatch silently becomes the session
# model). Sweep EVERY stdout block produced above.
# The sweep must never pass VACUOUSLY: it asserts a MODEL= line was captured for
# every resolver invocation above (13), so "no output at all" fails here too.
MODEL_LINES="$(grep -c '^MODEL=' "$ALL_OUT_FILE" 2>/dev/null || echo 0)"
inc
if [ "$MODEL_LINES" -ge 13 ]; then
  pass_msg "(11) sweep substrate non-vacuous ($MODEL_LINES MODEL= emissions captured)"
else
  fail_msg "(11) sweep substrate vacuous: expected >= 13 MODEL= emissions, captured $MODEL_LINES"
fi

inc
if [ "$MODEL_LINES" -ge 13 ] && ! grep -q "inherit" "$ALL_OUT_FILE"; then
  pass_msg "(11a) no case emitted 'inherit' (MODEL= is ALWAYS a named model)"
else
  fail_msg "(11a) resolver emitted 'inherit' (or produced no output):
$(grep -n 'inherit' "$ALL_OUT_FILE" 2>/dev/null || echo '<no output captured>')"
fi

# Every emitted MODEL= must be one of the four named models.
inc
BAD_MODELS="$(grep '^MODEL=' "$ALL_OUT_FILE" 2>/dev/null | grep -vE '^MODEL=(fable|opus|sonnet|haiku)$' || true)"
if [ "$MODEL_LINES" -ge 13 ] && [ -z "$BAD_MODELS" ]; then
  pass_msg "(11b) every MODEL= is one of fable|opus|sonnet|haiku"
else
  fail_msg "(11b) non-named MODEL= emissions: '${BAD_MODELS:-<no output captured>}'"
fi

# ---- (12) usage guard + exit-code contract ----------------------------------

run_usage_case() {
  # run_usage_case <label> <args...> ; asserts exit 2 + usage on stderr.
  local label="$1"; shift
  local cfg fix err rc
  cfg=$(make_config_root)
  fix=$(make_fixture "x" "$BODY_LOW" "$LBL_NONE")
  inc
  err=$(PATH="$STUB_DIR:$PATH" GH_FIXTURE="$fix" \
        PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$cfg" \
        env -u PIPELINE_STAGE_MODEL_PLAN_EVAL \
            -u PIPELINE_STAGE_MODEL_PR_EVAL \
            -u PIPELINE_PATH_C_MODEL_PLAN \
            -u PIPELINE_TRUST_PROFILE \
        bash "$HELPER" "$@" 2>&1 >/dev/null)
  rc=$?
  if [ "$rc" -eq 2 ] && grep -qiE 'usage' <<<"$err"; then
    pass_msg "(12) $label -> exit 2 + usage on stderr"
  else
    fail_msg "(12) $label: expected exit 2 + usage, got rc=$rc err='$err'"
  fi
}

run_usage_case "no args"
run_usage_case "issue only" 999
run_usage_case "bad stage 'execute'" 999 execute
run_usage_case "bad stage 'pr_eval'" 999 pr_eval
run_usage_case "bad stage 'B'" 999 B

# Exit-0 contract on a normal verdict (the token carries the verdict).
inc
CFGE=$(make_config_root)
FIXE=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
PATH="$STUB_DIR:$PATH" GH_FIXTURE="$FIXE" \
  PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$CFGE" \
  env -u PIPELINE_STAGE_MODEL_PLAN_EVAL \
      -u PIPELINE_STAGE_MODEL_PR_EVAL \
      -u PIPELINE_PATH_C_MODEL_PLAN \
      -u PIPELINE_TRUST_PROFILE \
  bash "$HELPER" 999 pr-eval >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 0 ]; then
  pass_msg "exit 0 on normal verdict (token carries verdict, not exit code)"
else
  fail_msg "exit $rc on normal verdict (expected 0)"
fi

# ---- #1291 trust profile: the lean plan-eval SKIP ---------------------------
# PIPELINE_TRUST_PROFILE (strict, the default | lean) is normalized ONCE by the
# shared scripts/_trust-profile.sh. Under `lean` the plan-eval GATE is elided
# (SKIP=true) exactly where the second opinion buys least: the cheap paths, A
# and D, with no W2 signal. SKIP= is an OPTIONAL token — every other lane emits
# NO SKIP= line at all, and pr-eval NEVER carries it. `strict` stays
# byte-identical to the pre-#1291 resolver; an unrecognized profile falls back
# to strict with ONE stderr WARN. (15)-(19) are CONTROLS.

# (13) lean + PATH A, clean body, plan-eval -> gate elided; the resolved model
#      is still emitted verbatim so a caller that IGNORES SKIP is unchanged.
CFG13=$(make_config_root 'PIPELINE_TRUST_PROFILE=lean')
FIX13=$(make_fixture "docs: update readme" "$BODY_LOW" "$LBL_A")
OUT13=$(run_stage "$FIX13" "$CFG13" plan-eval)
assert_tok "(13) lean PATH A plan-eval" "MODEL=opus" "$OUT13"
assert_tok "(13) lean PATH A plan-eval" "REASON=default-pin" "$OUT13"
assert_tok "(13) lean PATH A plan-eval" "SKIP=true" "$OUT13"

# (14) lean + PATH D, clean body, plan-eval -> gate elided.
CFG14=$(make_config_root 'PIPELINE_TRUST_PROFILE=lean')
FIX14=$(make_fixture "fix(foo): quick" "$BODY_LOW" "$LBL_D")
OUT14=$(run_stage "$FIX14" "$CFG14" plan-eval)
assert_tok "(14) lean PATH D plan-eval" "SKIP=true" "$OUT14"

# (15) CONTROL: lean is A/D ONLY. PATH B and PATH C plan-eval keep their gate,
#      and PATH C still follows an explicit fable producer.
CFG15B=$(make_config_root 'PIPELINE_TRUST_PROFILE=lean')
FIX15B=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT15B=$(run_stage "$FIX15B" "$CFG15B" plan-eval)
assert_no_key "(15) CONTROL lean PATH B plan-eval" "SKIP" "$OUT15B"
CFG15C=$(make_config_root 'PIPELINE_TRUST_PROFILE=lean' 'PIPELINE_PATH_C_MODEL_PLAN=fable')
FIX15C=$(make_fixture "feat(x): multi-leaf rollout" "$BODY_C" "$LBL_C")
OUT15C=$(run_stage "$FIX15C" "$CFG15C" plan-eval)
assert_no_key "(15) CONTROL lean PATH C plan-eval" "SKIP" "$OUT15C"
assert_tok "(15) CONTROL lean PATH C plan-eval" "MODEL=fable" "$OUT15C"

# (16) CONTROL: SKIP is a plan-eval-ONLY token. The producer stage (`plan`) is
#      never elided, and pr-eval — the W3 auto-merge gate — NEVER carries it.
CFG16=$(make_config_root 'PIPELINE_TRUST_PROFILE=lean')
FIX16=$(make_fixture "docs: update readme" "$BODY_LOW" "$LBL_A")
OUT16P=$(run_stage "$FIX16" "$CFG16" plan)
assert_no_key "(16) CONTROL lean PATH A plan" "SKIP" "$OUT16P"
OUT16E=$(run_stage "$FIX16" "$CFG16" pr-eval)
assert_no_key "(16) CONTROL lean PATH A pr-eval" "SKIP" "$OUT16E"
assert_tok "(16) CONTROL lean PATH A pr-eval" "MODEL=opus" "$OUT16E"

# (17) CONTROL: strict is a byte-identical no-op vs. no profile line at all, and
#      emits no SKIP= (the pre-#1291 emission, unchanged).
CFG17_NONE=$(make_config_root)
CFG17_STRICT=$(make_config_root 'PIPELINE_TRUST_PROFILE=strict')
FIX17=$(make_fixture "docs: update readme" "$BODY_LOW" "$LBL_A")
OUT17_NONE=$(run_stage "$FIX17" "$CFG17_NONE" plan-eval)
OUT17_STRICT=$(run_stage "$FIX17" "$CFG17_STRICT" plan-eval)
inc
if [ "$OUT17_NONE" = "$OUT17_STRICT" ]; then
  pass_msg "(17) strict is byte-identical to no profile line (plan-eval)"
else
  fail_msg "(17) strict diverged from no profile line (plan-eval):
$(diff <(printf '%s\n' "$OUT17_NONE") <(printf '%s\n' "$OUT17_STRICT"))"
fi
assert_no_key "(17) CONTROL strict PATH A plan-eval" "SKIP" "$OUT17_STRICT"

# (18) An UNRECOGNIZED profile falls back to strict (no SKIP=), with exactly ONE
#      WARN on stderr — a typo'd knob must never silently DELETE a gate.
CFG18=$(make_config_root 'PIPELINE_TRUST_PROFILE=turbo')
FIX18=$(make_fixture "docs: update readme" "$BODY_LOW" "$LBL_A")
OUT18=$(run_stage "$FIX18" "$CFG18" plan-eval)
assert_no_key "(18) unknown profile falls back to strict" "SKIP" "$OUT18"
inc
WARN18="$(run_stage_err "$FIX18" "$CFG18" plan-eval | grep -c '^WARN:.*PIPELINE_TRUST_PROFILE')"
if [ "$WARN18" -eq 1 ]; then
  pass_msg "(18) unknown profile -> exactly one WARN line on stderr"
else
  fail_msg "(18) expected exactly 1 '^WARN:.*PIPELINE_TRUST_PROFILE' stderr line, got $WARN18"
fi

# (19) CONTROL: lean + PATH D + W2 vocab -> the high-uncertainty carve-out WINS
#      and the gate SURVIVES. lean never elides a second opinion on the issues
#      most likely to need one.
CFG19=$(make_config_root 'PIPELINE_TRUST_PROFILE=lean')
FIX19=$(make_fixture "fix(auth): harden" "$BODY_W2" "$LBL_D")
OUT19=$(run_stage "$FIX19" "$CFG19" plan-eval)
assert_no_key "(19) CONTROL lean PATH D + W2" "SKIP" "$OUT19"

# ---- #1429 PIPELINE_PLAN_GATE: the GATE= token on the plan-eval arm ---------

# (20) PIPELINE_PLAN_GATE=full on plan-eval -> GATE=full.
CFG20=$(make_config_root 'PIPELINE_PLAN_GATE=full')
FIX20=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT20=$(run_stage "$FIX20" "$CFG20" plan-eval)
assert_tok "(20) plan-gate full" "GATE=full" "$OUT20"
assert_tok "(20) plan-gate full" "MODEL=opus" "$OUT20"

# (21) PIPELINE_PLAN_GATE=single on plan-eval -> GATE=single.
CFG21=$(make_config_root 'PIPELINE_PLAN_GATE=single')
FIX21=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT21=$(run_stage "$FIX21" "$CFG21" plan-eval)
assert_tok "(21) plan-gate single" "GATE=single" "$OUT21"

# (22) PIPELINE_PLAN_GATE=none on plan-eval -> GATE=none. The MODEL=/REASON=
#      pins are emitted verbatim alongside it: a caller that IGNORES GATE=
#      behaves exactly as pre-#1429.
CFG22=$(make_config_root 'PIPELINE_PLAN_GATE=none')
FIX22=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT22=$(run_stage "$FIX22" "$CFG22" plan-eval)
assert_tok "(22) plan-gate none" "GATE=none" "$OUT22"
assert_tok "(22) plan-gate none" "MODEL=opus" "$OUT22"
assert_tok "(22) plan-gate none" "REASON=default-pin" "$OUT22"

# (23) No knob line at all -> GATE=annotate (the default is EMITTED, not
#      omitted, and since #1437 the default is `annotate`) and NOTHING on the
#      WARN channel. The unset default must be silent.
CFG23=$(make_config_root)
FIX23=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT23=$(run_stage "$FIX23" "$CFG23" plan-eval)
assert_tok "(23) plan-gate unset -> annotate" "GATE=annotate" "$OUT23"
inc
WARN23="$(run_stage_err "$FIX23" "$CFG23" plan-eval | grep -c '^WARN:')"
if [ "$WARN23" -eq 0 ]; then
  pass_msg "(23) plan-gate unset -> no WARN on stderr"
else
  fail_msg "(23) expected 0 '^WARN:' stderr lines for an unset knob, got $WARN23"
fi

# (24) An UNRECOGNIZED value falls back to annotate (#1437), with exactly ONE
#      WARN on stderr — a typo'd knob must never silently DELETE the plan gate.
CFG24=$(make_config_root 'PIPELINE_PLAN_GATE=garbage')
FIX24=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT24=$(run_stage "$FIX24" "$CFG24" plan-eval)
assert_tok "(24) unknown plan-gate falls back to annotate" "GATE=annotate" "$OUT24"
inc
WARN24="$(run_stage_err "$FIX24" "$CFG24" plan-eval | grep -c '^WARN:.*PIPELINE_PLAN_GATE')"
if [ "$WARN24" -eq 1 ]; then
  pass_msg "(24) unknown plan-gate -> exactly one WARN line on stderr"
else
  fail_msg "(24) expected exactly 1 '^WARN:.*PIPELINE_PLAN_GATE' stderr line, got $WARN24"
fi

# (25) CONTROLS: GATE= is a plan-eval-ONLY token (stage-scoped, like SKIP=), and
#      when the lean SKIP and GATE=none both fire BOTH are emitted with GATE=
#      printed BEFORE the conditional SKIP=true (the pre-#1429 tail shape is
#      preserved: the conditional token stays last).
CFG25=$(make_config_root 'PIPELINE_PLAN_GATE=none')
FIX25=$(make_fixture "docs: update readme" "$BODY_LOW" "$LBL_A")
OUT25P=$(run_stage "$FIX25" "$CFG25" plan)
assert_no_key "(25) CONTROL plan-gate none, plan stage" "GATE" "$OUT25P"
OUT25R=$(run_stage "$FIX25" "$CFG25" pr-eval)
assert_no_key "(25) CONTROL plan-gate none, pr-eval stage" "GATE" "$OUT25R"

CFG25L=$(make_config_root 'PIPELINE_TRUST_PROFILE=lean' 'PIPELINE_PLAN_GATE=none')
OUT25L=$(run_stage "$FIX25" "$CFG25L" plan-eval)
assert_tok "(25) lean + PATH A + plan-gate none" "GATE=none" "$OUT25L"
assert_tok "(25) lean + PATH A + plan-gate none" "SKIP=true" "$OUT25L"
inc
if _gq="$(printf '%s\n' "$OUT25L" | grep -A1 '^GATE=none$')" && grep -qxF 'SKIP=true' <<<"$_gq"; then
  pass_msg "(25) GATE= is printed BEFORE the conditional SKIP=true"
else
  fail_msg "(25) expected 'SKIP=true' on the line directly after 'GATE=none', got:
$OUT25L"
fi

# (26) #1435 PIPELINE_PLAN_GATE=annotate on plan-eval -> GATE=annotate. The
#      annotate arm is a FOURTH recognized value, not a fallback: it must reach
#      stdout verbatim and emit NO WARN.
CFG26=$(make_config_root 'PIPELINE_PLAN_GATE=annotate')
FIX26=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT26=$(run_stage "$FIX26" "$CFG26" plan-eval)
assert_tok "(26) plan-gate annotate" "GATE=annotate" "$OUT26"
assert_tok "(26) plan-gate annotate" "MODEL=opus" "$OUT26"
inc
WARN26="$(run_stage_err "$FIX26" "$CFG26" plan-eval | grep -c '^WARN:')"
if [ "$WARN26" -eq 0 ]; then
  pass_msg "(26) plan-gate annotate -> no WARN on stderr"
else
  fail_msg "(26) expected 0 '^WARN:' stderr lines for annotate, got $WARN26"
fi

# (26b) The case-(24) fallback WARN must NAME annotate in its accepted-value
#       enumeration, so a typo'd knob tells the operator every legal value.
inc
WARN26B="$(run_stage_err "$FIX24" "$CFG24" plan-eval | grep '^WARN:.*PIPELINE_PLAN_GATE')"
case "$WARN26B" in
  *annotate*) pass_msg "(26b) fallback WARN names 'annotate'" ;;
  *) fail_msg "(26b) expected the PIPELINE_PLAN_GATE fallback WARN to name 'annotate', got: $WARN26B" ;;
esac

# ---- #1634 EFFORT= token: per-stage effort routing --------------------------

# (27) Defaults on a clean PATH B issue: plan medium, plan-eval high, pr-eval high.
CFG27=$(make_config_root)
FIX27=$(make_fixture "fix(foo): tweak" "$BODY_LOW" "$LBL_NONE")
OUT27P=$(run_stage "$FIX27" "$CFG27" plan)
OUT27E=$(run_stage "$FIX27" "$CFG27" plan-eval)
OUT27R=$(run_stage "$FIX27" "$CFG27" pr-eval)
assert_tok "(27) default plan effort" "EFFORT=medium" "$OUT27P"
assert_tok "(27) default plan-eval effort" "EFFORT=high" "$OUT27E"
assert_tok "(27) default pr-eval effort" "EFFORT=high" "$OUT27R"

# (28) Knobs honored per stage.
CFG28=$(make_config_root 'PIPELINE_STAGE_EFFORT_PLAN=low' 'PIPELINE_STAGE_EFFORT_PLAN_EVAL=medium' 'PIPELINE_STAGE_EFFORT_PR_EVAL=xhigh')
OUT28P=$(run_stage "$FIX27" "$CFG28" plan)
OUT28E=$(run_stage "$FIX27" "$CFG28" plan-eval)
OUT28R=$(run_stage "$FIX27" "$CFG28" pr-eval)
assert_tok "(28) PIPELINE_STAGE_EFFORT_PLAN=low" "EFFORT=low" "$OUT28P"
assert_tok "(28) PIPELINE_STAGE_EFFORT_PLAN_EVAL=medium" "EFFORT=medium" "$OUT28E"
assert_tok "(28) PIPELINE_STAGE_EFFORT_PR_EVAL=xhigh" "EFFORT=xhigh" "$OUT28R"

# (29) W2 is a FLOOR (low|medium -> high), not a cap.
FIX29=$(make_fixture "fix(auth): harden" "$BODY_W2" "$LBL_NONE")
OUT29P=$(run_stage "$FIX29" "$CFG27" plan)
assert_tok "(29) W2 plan default -> high" "EFFORT=high" "$OUT29P"
CFG29L=$(make_config_root 'PIPELINE_STAGE_EFFORT_PLAN=low')
OUT29L=$(run_stage "$FIX29" "$CFG29L" plan)
assert_tok "(29) W2 plan + knob low -> high" "EFFORT=high" "$OUT29L"
CFG29X=$(make_config_root 'PIPELINE_STAGE_EFFORT_PR_EVAL=xhigh')
OUT29X=$(run_stage "$FIX29" "$CFG29X" pr-eval)
assert_tok "(29) W2 pr-eval + knob xhigh -> xhigh (floor, not cap)" "EFFORT=xhigh" "$OUT29X"

# (30) Garbage knob -> stage default + exactly ONE WARN on stderr.
CFG30=$(make_config_root 'PIPELINE_STAGE_EFFORT_PLAN=turbo')
OUT30=$(run_stage "$FIX27" "$CFG30" plan)
assert_tok "(30) garbage plan effort -> default medium" "EFFORT=medium" "$OUT30"
inc
WARN30="$(run_stage_err "$FIX27" "$CFG30" plan | grep -c '^WARN:.*PIPELINE_STAGE_EFFORT_PLAN')"
if [ "$WARN30" -eq 1 ]; then
  pass_msg "(30) garbage effort knob -> exactly one WARN line on stderr"
else
  fail_msg "(30) expected exactly 1 '^WARN:.*PIPELINE_STAGE_EFFORT_PLAN' stderr line, got $WARN30"
fi

# (31) Order: EFFORT= directly follows REASON= on every stage; on plan-eval
#      GATE= directly follows EFFORT= (case 25's GATE= -> SKIP=true adjacency
#      is asserted above and must still hold).
for _o in "$OUT27P" "$OUT27E" "$OUT27R"; do
  inc
  if _gq="$(printf '%s\n' "$_o" | grep -A1 '^REASON=' | sed -n 2p)" && grep -q '^EFFORT=' <<<"$_gq"; then
    pass_msg "(31) EFFORT= directly follows REASON= ($(printf '%s\n' "$_o" | grep '^STAGE='))"
  else
    fail_msg "(31) expected EFFORT= on the line after REASON=, got:
$_o"
  fi
done
inc
if _gq="$(printf '%s\n' "$OUT27E" | grep -A1 '^EFFORT=' | sed -n 2p)" && grep -q '^GATE=' <<<"$_gq"; then
  pass_msg "(31) plan-eval: GATE= directly follows EFFORT="
else
  fail_msg "(31) expected GATE= on the line after EFFORT= (plan-eval), got:
$OUT27E"
fi

# ===========================================================================
# (32)-(37) #1721 config-only mode: `--path <A|B|C|D> <stage>`. No issue is
# read (ISSUE=-, no W2, no labels); MODEL_SOURCE=/EFFORT_SOURCE= are appended
# ONLY in this mode. A LOGGING gh stub proves no `gh` call is made.
# ===========================================================================
LOG_STUB_DIR="$WORKDIR/logstub"
mkdir -p "$LOG_STUB_DIR"
cat > "$LOG_STUB_DIR/gh" <<'EOF'
#!/bin/bash
echo "gh $*" >> "$GH_CALL_LOG"
cat "$GH_FIXTURE"
exit 0
EOF
chmod +x "$LOG_STUB_DIR/gh"
GH_CALL_LOG="$WORKDIR/gh-calls.log"

# run_cfg <fixture> <cfgroot> <args...> — stdout only; rc in $WORKDIR/cfg-rc.
run_cfg() {
  local fixture="$1" cfgroot="$2"; shift 2
  PATH="$LOG_STUB_DIR:$PATH" GH_FIXTURE="$fixture" GH_CALL_LOG="$GH_CALL_LOG" \
    PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$cfgroot" \
    env -u PIPELINE_BASE_BRANCH \
        -u PIPELINE_STAGE_MODEL_PLAN_EVAL \
        -u PIPELINE_STAGE_MODEL_PR_EVAL \
        -u PIPELINE_PATH_A_MODEL_PLAN \
        -u PIPELINE_PATH_B_MODEL_PLAN \
        -u PIPELINE_PATH_C_MODEL_PLAN \
        -u PIPELINE_PATH_A_MODEL_EXECUTE \
        -u PIPELINE_PATH_B_MODEL_EXECUTE \
        -u PIPELINE_PATH_C_MODEL_EXECUTE \
        -u PIPELINE_PATH_D_MODEL_EXECUTE \
        -u PIPELINE_PATH_B_ELIGIBLE_SCOPE \
        -u PIPELINE_TRUST_PROFILE \
        -u PIPELINE_PLAN_GATE \
        -u PIPELINE_STAGE_EFFORT_PLAN \
        -u PIPELINE_STAGE_EFFORT_PLAN_EVAL \
        -u PIPELINE_STAGE_EFFORT_PR_EVAL \
        -u PIPELINE_PATH_B_EFFORT_EXECUTE \
        -u PIPELINE_PATH_D_EFFORT_EXECUTE \
        -u PIPELINE_PRE_PR_REVIEW \
        -u PIPELINE_PATH_C_FANOUT \
    bash "$HELPER" "$@" 2>/dev/null
  echo "$?" > "$WORKDIR/cfg-rc"
}

FIXSEC=$(make_fixture "security: harden auth" "security vulnerability in auth" '[{"name":"security"}]')
CFGDEF=$(make_config_root)

# (32) --path B plan defaults; no gh call.
: > "$GH_CALL_LOG"
OUT32=$(run_cfg "$FIXSEC" "$CFGDEF" --path B plan)
for _t in "ISSUE=-" "STAGE=plan" "PATH=B" "MODEL=opus" "REASON=default-pin" \
          "EFFORT=medium" "MODEL_SOURCE=default" "EFFORT_SOURCE=default"; do
  assert_tok "(32) --path B plan" "$_t" "$OUT32"
done
inc
if [ ! -s "$GH_CALL_LOG" ]; then
  pass_msg "(32) --path B plan makes no gh call"
else
  fail_msg "(32) expected empty gh call log, got: $(cat "$GH_CALL_LOG")"
fi

# (33) --path C plan with an explicit C plan knob; no W2 even with a security fixture.
CFG33=$(make_config_root 'PIPELINE_PATH_C_MODEL_PLAN=fable')
: > "$GH_CALL_LOG"
OUT33=$(run_cfg "$FIXSEC" "$CFG33" --path C plan)
assert_tok "(33) --path C plan + C knob fable" "MODEL=fable" "$OUT33"
assert_tok "(33) --path C plan + C knob fable" "MODEL_SOURCE=explicit" "$OUT33"
assert_tok "(33) --path C plan (no issue => no W2)" "REASON=explicit-knob" "$OUT33"
OUT33E=$(run_cfg "$FIXSEC" "$CFG33" --path C plan-eval)
assert_tok "(33) --path C plan-eval follows producer" "MODEL=fable" "$OUT33E"
assert_tok "(33) --path C plan-eval follows producer" "REASON=follows-producer" "$OUT33E"
assert_tok "(33) follows-producer inherits the plan's explicit source" "MODEL_SOURCE=explicit" "$OUT33E"
inc
if [ ! -s "$GH_CALL_LOG" ]; then
  pass_msg "(33) --path C plan/plan-eval make no gh call"
else
  fail_msg "(33) expected empty gh call log, got: $(cat "$GH_CALL_LOG")"
fi

# (34) lean trust profile: A plan-eval SKIP + GATE=annotate; B plan-eval no SKIP.
CFG34=$(make_config_root 'PIPELINE_TRUST_PROFILE=lean')
OUT34A=$(run_cfg "$FIXSEC" "$CFG34" --path A plan-eval)
assert_tok "(34) --path A plan-eval lean" "SKIP=true" "$OUT34A"
assert_tok "(34) --path A plan-eval lean" "GATE=annotate" "$OUT34A"
OUT34B=$(run_cfg "$FIXSEC" "$CFG34" --path B plan-eval)
assert_no_key "(34) --path B plan-eval lean" "SKIP" "$OUT34B"

# (35) effort source: valid knob explicit; garbage knob default.
CFG35=$(make_config_root 'PIPELINE_STAGE_EFFORT_PLAN=high')
OUT35=$(run_cfg "$FIXSEC" "$CFG35" --path B plan)
assert_tok "(35) effort knob high" "EFFORT=high" "$OUT35"
assert_tok "(35) effort knob high" "EFFORT_SOURCE=explicit" "$OUT35"
CFG35G=$(make_config_root 'PIPELINE_STAGE_EFFORT_PLAN=bogus')
OUT35G=$(run_cfg "$FIXSEC" "$CFG35G" --path B plan)
assert_tok "(35) effort knob bogus" "EFFORT=medium" "$OUT35G"
assert_tok "(35) effort knob bogus" "EFFORT_SOURCE=default" "$OUT35G"

# (36) usage errors: bad letter, execute stage, bare --path.
for _args in "--path X plan" "--path B execute" "--path"; do
  # shellcheck disable=SC2086
  run_cfg "$FIXSEC" "$CFGDEF" $_args >/dev/null
  inc
  if [ "$(cat "$WORKDIR/cfg-rc")" = "2" ]; then
    pass_msg "(36) '$_args' -> exit 2"
  else
    fail_msg "(36) '$_args' expected exit 2, got $(cat "$WORKDIR/cfg-rc")"
  fi
done

# (37) per-issue form keeps its token shape: no *_SOURCE= lines.
OUT37=$(run_cfg "$FIXSEC" "$CFGDEF" 999 plan)
assert_tok "(37) per-issue 999 plan" "ISSUE=999" "$OUT37"
assert_no_key "(37) per-issue 999 plan" "MODEL_SOURCE" "$OUT37"
assert_no_key "(37) per-issue 999 plan" "EFFORT_SOURCE" "$OUT37"

echo ""
echo "== summary: $PASS passed, $FAIL failed (of $TESTS) =="
[ "$FAIL" -eq 0 ]
