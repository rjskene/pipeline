#!/bin/bash
set -uo pipefail

# Behavioral test for scripts/resolve-execute-dispatch.sh (issue #1056).
#
# The resolver is the SINGLE SOURCE OF TRUTH for the inline execute dispatch
# spec: given an issue number and a path letter (A|B|C|D), it resolves the full
# dispatch spec the orchestrator must apply — the execute `model=` plus an
# advisory eligibility/scope/reason audit — folding the #1042 model knob and the
# W2 high-uncertainty always-Opus carve-out into ONE place so config + SKILL prose can no
# longer drift (the #1056 root cause). It REUSES
# scripts/_high-uncertainty-match.sh and scripts/path-b-execute-eligible.sh — it
# never redefines the carve-out regex (that was bug #1039).
#
# #1420 — the #881 split-role dispatch SHAPE is retired. Every path now
# dispatches ONE execute agent, so the resolver emits NO shape key at all —
# neither `SPLIT_ROLE=` nor (#1476) the constant `ROLES=single`; a
# PIPELINE_PATH_B_SPLIT_ROLE value left in a consumer's config is silently
# ignored (no WARN — there is nothing left to opt out of). PATH B's unset-knob
# default also flips sonnet -> `opus` (REASON=default-opus): the split lane's
# Opus test-author was what made a cheap implementer safe, so collapsing to one
# agent without raising its model would have lowered the quality floor.
#
# The resolver emits one token per line on stdout and ALWAYS exits 0 (the
# verdict rides the tokens, mirroring scripts/path-b-execute-eligible.sh):
#
#   ISSUE=<N>
#   PATH=<A|B|C|D>
#   MODEL=<sonnet|opus|haiku|fable>     # ALWAYS a NAMED model (#1186)
#   SCOPE=<all|low-blast>               # resolved PIPELINE_PATH_B_ELIGIBLE_SCOPE (B)
#   ELIGIBLE=<low-blast|high-blast>     # advisory passthrough (B only)
#   REASON=<token>                      # why MODEL resolved as it did (audit)
#
# #1186 — `inherit` is RETIRED as an emission. Under a Fable-ceiling session an
# unpinned dispatch silently becomes Fable, so "inherit the strong safe model"
# stopped being true: the two carve-out branches that emitted `MODEL=inherit`
# (`scope-low-blast-gated` and the since-removed PATH-D label carve-out) now emit the NAMED
# `MODEL=opus` they always meant. The resolver additionally accepts PATH A and
# PATH C — previously those dispatched with no `model=` at all (no knob existed)
# — reading PIPELINE_PATH_{A,C}_MODEL_EXECUTE, unset ⇒ `opus`
# (`REASON=default-opus`), with no eligibility predicate and no carve-outs
# (execute's opus ceiling is already the default there).
#
# Usage guard: reject any argument that is not a path letter (A|B|C|D) with
# exit 2 + usage on stderr. Stage words (`pr-eval`, `plan`) stay refused — the
# W3 structural guard that pr-eval is NEVER routed through this resolver.
#
# This test stubs `gh` on PATH (same pattern as
# tests/test-path-b-execute-eligible.sh) so `gh issue view <N> --json
# title,body,labels` returns canned fixtures, and sources config from a temp
# pipeline.config via PIPELINE_PROJECT_ROOT so the per-path model/scope knobs are
# exercised without touching the host config.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HELPER="$SCRIPT_DIR/../scripts/resolve-execute-dispatch.sh"

PASS=0
FAIL=0
TESTS=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc()      { TESTS=$((TESTS + 1)); }

if [ ! -f "$HELPER" ]; then
  echo "ERROR: helper not found at $HELPER (resolve-execute-dispatch.sh: No such file)" >&2
  echo ""
  echo "== summary: 0 passed, 1 failed (of 1) =="
  exit 1
fi

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

STUB_DIR="$WORKDIR/stub"
mkdir -p "$STUB_DIR"

# `gh` stub: emits a canned JSON document read from $GH_FIXTURE for the
# `gh issue view ... --json title,body,labels` call. Mirrors
# tests/test-path-b-execute-eligible.sh: shells out to the real `jq` against the
# fixture when a --jq expression is present, else cats the fixture verbatim.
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
# Args: each "VAR=value" assignment to write into the config.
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
# would not survive the command-substitution subshell) for the #1186
# never-emits-inherit sweep at the end of the file.
ALL_OUT_FILE="$WORKDIR/all-dispatch-outputs.txt"
: > "$ALL_OUT_FILE"

# Run the resolver against a fixture + config root + path letter; echo full
# stdout (multi-line token block).
run_resolver() {
  local fixture="$1" cfgroot="$2" pathletter="$3"
  local out
  # Hermeticity (#1144, #1199): a dogfood host exports PIPELINE_REPO+
  # PIPELINE_BASE_BRANCH (run-test-suite.sh sources the live config). This
  # function itself re-sets PIPELINE_REPO="owner/repo" below, so once
  # PIPELINE_BASE_BRANCH is ALSO non-empty (inherited from the host), BOTH
  # halves of _resolve-config.sh's early-return predicate
  # (`[ -n "$PIPELINE_REPO" ] && [ -n "$PIPELINE_BASE_BRANCH" ]`) are true and
  # it no-ops — the temp make_config_root config is never sourced, so every
  # case's cfgroot is silently skipped in favor of shipped defaults (#1199).
  # PIPELINE_BASE_BRANCH is NOT just another leaked knob like the PATH-*
  # ones below: it is one of the two PREDICATE vars that gate whether the
  # fixture config is read AT ALL. Scrubbing the PATH-* knobs alone (the
  # #1144 remedy) cannot fix this — only unsetting PIPELINE_BASE_BRANCH (or
  # PIPELINE_REPO) restores the predicate to false so _resolve-config.sh
  # sources the cfgroot config, whose own PIPELINE_REPO/PIPELINE_BASE_BRANCH
  # lines (see make_config_root) then apply. If a future author adds a new
  # per-path or per-stage knob to this scrub list, that is
  # necessary for THAT knob's value but does nothing for this mechanism —
  # PIPELINE_BASE_BRANCH must stay scrubbed regardless of knob churn.
  # #1186 adds PIPELINE_PATH_{A,C}_MODEL_EXECUTE to the scrub set.
  out="$(PATH="$STUB_DIR:$PATH" GH_FIXTURE="$fixture" \
    PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$cfgroot" \
    env -u PIPELINE_BASE_BRANCH \
        -u PIPELINE_PATH_A_MODEL_EXECUTE \
        -u PIPELINE_PATH_B_MODEL_EXECUTE \
        -u PIPELINE_PATH_C_MODEL_EXECUTE \
        -u PIPELINE_PATH_D_MODEL_EXECUTE \
        -u PIPELINE_PATH_B_ELIGIBLE_SCOPE \
        -u PIPELINE_PATH_B_SPLIT_ROLE \
        -u PIPELINE_TRUST_PROFILE \
        -u PIPELINE_PRE_PR_REVIEW \
        -u PIPELINE_PATH_C_FANOUT \
        -u PIPELINE_PATH_B_EFFORT_EXECUTE \
        -u PIPELINE_PATH_D_EFFORT_EXECUTE \
    bash "$HELPER" 999 "$pathletter" 2>/dev/null)"
  printf '%s\n' "$out" >> "$ALL_OUT_FILE"
  printf '%s\n' "$out"
}

# NOTE: #1420 removed the stderr-capturing run_resolver_err() helper along with
# the invalid-PIPELINE_TRUST_PROFILE WARN case it served. This resolver no longer
# sources scripts/_trust-profile.sh, so it has no WARN to emit; the
# one-WARN-on-stderr contract now belongs entirely to
# tests/test-resolve-stage-model.sh, whose resolver still reads the knob.

# Assert a token (literal "KEY=VALUE") is present on its own line in $out.
assert_tok() {
  local desc="$1" tok="$2" out="$3"
  inc
  if printf '%s\n' "$out" | grep -qxF "$tok"; then
    pass_msg "$desc -> has '$tok'"
  else
    fail_msg "$desc: expected line '$tok', got:
$out"
  fi
}

# Assert NO line of $out starts with the given "KEY=" prefix (#1186: PATH A/C
# have no eligibility predicate, so they emit neither SCOPE= nor ELIGIBLE=).
assert_no_key() {
  local desc="$1" key="$2" out="$3"
  inc
  if printf '%s\n' "$out" | grep -qE "^${key}="; then
    fail_msg "$desc: expected NO '${key}=' line, got:
$out"
  else
    pass_msg "$desc -> emits no '${key}=' line"
  fi
}

echo "== test-resolve-execute-dispatch (issue #1056) =="

# Low-blast single-source body (single module, no W2 signal): used wherever a
# clean PATH B issue is needed.
BODY_LOW=$'## Summary\nadjust a helper\n\n## Affected areas\n- `scripts/foo.sh`\n'
# Multi-module body => high-blast eligibility.
BODY_HIGH=$'## Affected areas\n- `scripts/a.sh`\n- `skills/x/SKILL.md`\n'
# W2 high-uncertainty body (security/auth vocab).
BODY_W2=$'## Summary\nHarden the authentication and security path.\n\n## Affected areas\n- `scripts/foo.sh`\n'
# W2 high-uncertainty for PATH D (concurrency/deadlock vocab).
BODY_W2D=$'## Summary\nFix a deadlock in the concurrency path.\n'
# Listed-but-unedited path token (#1381): the ONLY carve-out hit rides inside a
# backticked PATH-SHAPED token on a `do not edit — verify only:` line. A
# filename is not a risk claim, so this must resolve the cheap default.
BODY_PATHTOK=$'## Summary\nrename a dispatch token.\n\n## Affected areas\n- `scripts/foo.sh`\n- do not edit — verify only: `docs/security-model.md`\n'

# ---- Task 1: model resolution + carve-outs ----------------------------------

# (1) PATH B, knobs unset -> #1420 opus default, single shape, scope all, and NO
#     SPLIT_ROLE= line at all (the key is retired, not merely set to false: a
#     `false` emission would keep every downstream parser reading a dead token).
CFG1=$(make_config_root)
FIX1=$(make_fixture "fix(foo): tweak" "$BODY_LOW" '[]')
OUT1=$(run_resolver "$FIX1" "$CFG1" B)
assert_tok "(1) B knobs unset" "MODEL=opus" "$OUT1"
assert_tok "(1) B knobs unset" "REASON=default-opus" "$OUT1"
assert_no_key "(1) B knobs unset" "ROLES" "$OUT1"
assert_no_key "(1) B knobs unset" "SPLIT_ROLE" "$OUT1"
assert_tok "(1) B knobs unset" "SCOPE=all" "$OUT1"
assert_tok "(1) B knobs unset" "PATH=B" "$OUT1"
assert_tok "(1) B knobs unset" "ISSUE=999" "$OUT1"

# (2) PATH B, explicit opus -> honored verbatim. #1420: the audit REASON is
#     `explicit-knob`, NOT `default-opus` — an operator who pinned the value must
#     stay distinguishable from the shipped default, or the audit trail cannot
#     tell a deliberate pin from a default flip.
CFG2=$(make_config_root 'PIPELINE_PATH_B_MODEL_EXECUTE=opus')
FIX2=$(make_fixture "fix(foo): tweak" "$BODY_LOW" '[]')
OUT2=$(run_resolver "$FIX2" "$CFG2" B)
assert_tok "(2) B explicit opus" "MODEL=opus" "$OUT2"
assert_tok "(2) B explicit opus" "REASON=explicit-knob" "$OUT2"

# (2b) PATH B, explicit sonnet -> honored verbatim (the #1420 opus default is
#      reversible: PIPELINE_PATH_B_MODEL_EXECUTE=sonnet restores the cheap lane).
CFG2B=$(make_config_root 'PIPELINE_PATH_B_MODEL_EXECUTE=sonnet')
FIX2B=$(make_fixture "fix(foo): tweak" "$BODY_LOW" '[]')
OUT2B=$(run_resolver "$FIX2B" "$CFG2B" B)
assert_tok "(2b) B explicit sonnet" "MODEL=sonnet" "$OUT2B"
assert_tok "(2b) B explicit sonnet" "REASON=explicit-knob" "$OUT2B"
assert_no_key "(2b) B explicit sonnet" "ROLES" "$OUT2B"

# (3) PATH B, W2 vocab in body, knobs default -> opus, reason high-uncertainty.
CFG3=$(make_config_root)
FIX3=$(make_fixture "fix(auth): harden" "$BODY_W2" '[]')
OUT3=$(run_resolver "$FIX3" "$CFG3" B)
assert_tok "(3) B W2 vocab" "MODEL=opus" "$OUT3"
assert_tok "(3) B W2 vocab" "REASON=high-uncertainty" "$OUT3"

# (5) PATH B, scope=low-blast, high-blast (multi-module) issue -> the conservative
#     lane PINS opus (#1186: was MODEL=inherit — the reason token is unchanged,
#     only the emission is now the NAMED model the branch always meant).
CFG5=$(make_config_root 'PIPELINE_PATH_B_ELIGIBLE_SCOPE=low-blast')
FIX5=$(make_fixture "feat(x): big" "$BODY_HIGH" '[]')
OUT5=$(run_resolver "$FIX5" "$CFG5" B)
assert_tok "(5) B scope=low-blast high-blast" "MODEL=opus" "$OUT5"
assert_tok "(5) B scope=low-blast high-blast" "REASON=scope-low-blast-gated" "$OUT5"
assert_tok "(5) B scope=low-blast high-blast" "ELIGIBLE=high-blast" "$OUT5"
assert_tok "(5) B scope=low-blast high-blast" "SCOPE=low-blast" "$OUT5"

# (6) PATH B, scope=low-blast, low-blast (single module) issue -> the resolved
#     knob applies (#1420: unset => opus), ELIGIBLE=low-blast.
CFG6=$(make_config_root 'PIPELINE_PATH_B_ELIGIBLE_SCOPE=low-blast')
FIX6=$(make_fixture "fix(foo): tweak" "$BODY_LOW" '[]')
OUT6=$(run_resolver "$FIX6" "$CFG6" B)
assert_tok "(6) B scope=low-blast low-blast" "MODEL=opus" "$OUT6"
assert_tok "(6) B scope=low-blast low-blast" "REASON=default-opus" "$OUT6"
assert_tok "(6) B scope=low-blast low-blast" "ELIGIBLE=low-blast" "$OUT6"

# (7) PATH D, knobs unset -> opus default, single shape (no eligibility
#     predicate). #1428 collapses PATH D's default onto A/B/C: the
#     Sonnet-vs-Opus executor split never moved cost in any priced calibration
#     run, so the odd path out is retired. An explicit
#     PIPELINE_PATH_D_MODEL_EXECUTE=sonnet remains the documented way back.
CFG7=$(make_config_root)
FIX7=$(make_fixture "fix(foo): quick" "$BODY_LOW" '[]')
OUT7=$(run_resolver "$FIX7" "$CFG7" D)
assert_tok "(7) D knobs unset" "MODEL=opus" "$OUT7"
assert_tok "(7) D knobs unset" "REASON=default-opus" "$OUT7"
assert_no_key "(7) D knobs unset" "ROLES" "$OUT7"
assert_no_key "(7) D knobs unset" "SPLIT_ROLE" "$OUT7"
assert_tok "(7) D knobs unset" "PATH=D" "$OUT7"

# (9) PATH D, W2 vocab (concurrency/deadlock) -> opus, reason high-uncertainty.
CFG9=$(make_config_root)
FIX9=$(make_fixture "fix(foo): contention" "$BODY_W2D" '[]')
OUT9=$(run_resolver "$FIX9" "$CFG9" D)
assert_tok "(9) D W2 vocab" "MODEL=opus" "$OUT9"
assert_tok "(9) D W2 vocab" "REASON=high-uncertainty" "$OUT9"

# (9b) PATH D, #1381: the only carve-out hit is a LISTED path token -> the cheap
#      default. Case (9) directly above is its CONTROL — genuine PROSE signal
#      still resolves opus / high-uncertainty — as is case (3) for PATH B.
CFG9B=$(make_config_root)
FIX9B=$(make_fixture "fix(foo): rename a token" "$BODY_PATHTOK" '[]')
OUT9B=$(run_resolver "$FIX9B" "$CFG9B" D)
assert_tok "(9b) D listed path token" "MODEL=opus" "$OUT9B"
assert_tok "(9b) D listed path token" "REASON=default-opus" "$OUT9B"

# (9c) PATH B, same body -> the #1420 opus default + low-blast. ALSO exercises the
#      strip in scripts/path-b-execute-eligible.sh (the PATH B arm shells out to
#      it). The PROPERTY under test is that no carve-out fired, so the resolved
#      KNOB applies — not which model the knob happens to default to.
CFG9C=$(make_config_root)
FIX9C=$(make_fixture "fix(foo): rename a token" "$BODY_PATHTOK" '[]')
OUT9C=$(run_resolver "$FIX9C" "$CFG9C" B)
assert_tok "(9c) B listed path token" "MODEL=opus" "$OUT9C"
assert_tok "(9c) B listed path token" "ELIGIBLE=low-blast" "$OUT9C"
assert_tok "(9c) B listed path token" "REASON=default-opus" "$OUT9C"

# (10) GENUINELY invalid arguments -> exit 2 + usage on stderr. #1186 narrows this
#      set: `A` and `C` are now ACCEPTED path letters (cases 16-19 below), so the
#      loop keeps only a non-path letter plus the STAGE words — the W3 structural
#      guard that pr-eval/plan are never routed through the execute resolver.
for bad in E pr-eval plan plan-eval; do
  inc
  CFGX=$(make_config_root)
  FIXX=$(make_fixture "x" "$BODY_LOW" '[]')
  ERR=$(PATH="$STUB_DIR:$PATH" GH_FIXTURE="$FIXX" \
        PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$CFGX" \
        env -u PIPELINE_PATH_A_MODEL_EXECUTE \
            -u PIPELINE_PATH_B_MODEL_EXECUTE \
            -u PIPELINE_PATH_C_MODEL_EXECUTE \
            -u PIPELINE_PATH_D_MODEL_EXECUTE \
            -u PIPELINE_PATH_B_ELIGIBLE_SCOPE \
            -u PIPELINE_PATH_B_SPLIT_ROLE \
            -u PIPELINE_TRUST_PROFILE \
        bash "$HELPER" 999 "$bad" 2>&1 >/dev/null)
  rc=$?
  if [ "$rc" -eq 2 ] && printf '%s' "$ERR" | grep -qiE 'usage'; then
    pass_msg "(10) invalid arg '$bad' -> exit 2 + usage"
  else
    fail_msg "(10) invalid arg '$bad': expected exit 2 + usage, got rc=$rc err='$ERR'"
  fi
done

# Exit-0 contract on a normal verdict.
inc
CFGE=$(make_config_root)
FIXE=$(make_fixture "fix(foo): tweak" "$BODY_LOW" '[]')
PATH="$STUB_DIR:$PATH" GH_FIXTURE="$FIXE" \
  PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$CFGE" \
  env -u PIPELINE_PATH_B_MODEL_EXECUTE \
      -u PIPELINE_PATH_D_MODEL_EXECUTE \
      -u PIPELINE_PATH_B_ELIGIBLE_SCOPE \
      -u PIPELINE_PATH_B_SPLIT_ROLE \
      -u PIPELINE_TRUST_PROFILE \
  bash "$HELPER" 999 B >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 0 ]; then
  pass_msg "exit 0 on normal verdict (token carries verdict, not exit code)"
else
  fail_msg "exit $rc on normal verdict (expected 0)"
fi

# ---- #1420: ONE dispatch shape, and PIPELINE_PATH_B_SPLIT_ROLE is inert -------
#
# Before #1420 this section pinned the #881 two-agent PATH B shape
# (SPLIT_ROLE=true, ROLES=red:opus,green:<model>) against the
# PIPELINE_PATH_B_SPLIT_ROLE knob. Calibration runs #11-#13 showed no cost or
# latency return for the split, so the lane is gone and cases (11)-(15) collapse
# into ONE property: EVERY path emits NO `ROLES=`/`SPLIT_ROLE=` line (#1476),
# and a stale `PIPELINE_PATH_B_SPLIT_ROLE=true` left behind in a consumer's
# config is SILENTLY IGNORED — not honored, and not an error either. Ignoring it
# rather than erroring is what lets an existing consumer upgrade without editing
# config first; asserting it on the knob's most dangerous value (`true`, the old
# default every #1057-era config carries) is what proves the read site is gone
# rather than merely renamed.

# (11) The knob is set to its old default on EVERY path letter -> single shape.
for pl in A B C D; do
  CFG11=$(make_config_root 'PIPELINE_PATH_B_SPLIT_ROLE=true')
  FIX11=$(make_fixture "fix(foo): tweak" "$BODY_LOW" '[]')
  OUT11=$(run_resolver "$FIX11" "$CFG11" "$pl")
  assert_no_key  "(11) PATH $pl + ignored PIPELINE_PATH_B_SPLIT_ROLE=true" "ROLES" "$OUT11"
  assert_no_key  "(11) PATH $pl + ignored PIPELINE_PATH_B_SPLIT_ROLE=true" "SPLIT_ROLE" "$OUT11"
done

# ---- #1186: PATH A / PATH C acceptance --------------------------------------
# Before #1186 PATH A execute and every PATH C `tdd-implementer` leaf dispatched
# with NO `model=` at all (no knob existed), so they silently rode the session
# model. They now resolve through this same resolver: unset knob ⇒ the `opus`
# execute ceiling (REASON=default-opus), an explicit knob honored verbatim
# (REASON=explicit-knob). No eligibility predicate, no W2
# carve-out (the default IS already the carve-out target).

# (16) PATH A, knobs unset -> opus default, single shape.
CFG16=$(make_config_root)
FIX16=$(make_fixture "docs: update readme" "$BODY_LOW" '[{"name":"docs-only"}]')
OUT16=$(run_resolver "$FIX16" "$CFG16" A)
assert_tok "(16) A knobs unset" "PATH=A" "$OUT16"
assert_tok "(16) A knobs unset" "MODEL=opus" "$OUT16"
assert_tok "(16) A knobs unset" "REASON=default-opus" "$OUT16"
assert_no_key "(16) A knobs unset" "SPLIT_ROLE" "$OUT16"
assert_no_key "(16) A knobs unset" "ROLES" "$OUT16"
assert_no_key "(16) A knobs unset" "SCOPE" "$OUT16"
assert_no_key "(16) A knobs unset" "ELIGIBLE" "$OUT16"

# (17) PATH A + explicit PIPELINE_PATH_A_MODEL_EXECUTE=sonnet -> honored verbatim
#      (an operator override is honored, consistent with the B/D explicit-knob rule).
CFG17=$(make_config_root 'PIPELINE_PATH_A_MODEL_EXECUTE=sonnet')
FIX17=$(make_fixture "docs: update readme" "$BODY_LOW" '[{"name":"docs-only"}]')
OUT17=$(run_resolver "$FIX17" "$CFG17" A)
assert_tok "(17) A explicit sonnet" "MODEL=sonnet" "$OUT17"
assert_tok "(17) A explicit sonnet" "REASON=explicit-knob" "$OUT17"

# (18) PATH C, knobs unset -> opus default (applied to EVERY leaf dispatch),
#      single shape.
CFG18=$(make_config_root)
FIX18=$(make_fixture "feat(x): multi-leaf rollout" "$BODY_HIGH" '[{"name":"multi-task"}]')
OUT18=$(run_resolver "$FIX18" "$CFG18" C)
assert_tok "(18) C knobs unset" "PATH=C" "$OUT18"
assert_tok "(18) C knobs unset" "MODEL=opus" "$OUT18"
assert_tok "(18) C knobs unset" "REASON=default-opus" "$OUT18"
assert_no_key "(18) C knobs unset" "SPLIT_ROLE" "$OUT18"
assert_no_key "(18) C knobs unset" "ROLES" "$OUT18"
assert_no_key "(18) C knobs unset" "SCOPE" "$OUT18"
assert_no_key "(18) C knobs unset" "ELIGIBLE" "$OUT18"

# (19) PATH C + explicit PIPELINE_PATH_C_MODEL_EXECUTE=sonnet -> honored verbatim.
CFG19=$(make_config_root 'PIPELINE_PATH_C_MODEL_EXECUTE=sonnet')
FIX19=$(make_fixture "feat(x): multi-leaf rollout" "$BODY_HIGH" '[{"name":"multi-task"}]')
OUT19=$(run_resolver "$FIX19" "$CFG19" C)
assert_tok "(19) C explicit sonnet" "MODEL=sonnet" "$OUT19"
assert_tok "(19) C explicit sonnet" "REASON=explicit-knob" "$OUT19"

# (20) NEVER-EMITS-INHERIT sweep over EVERY case output above. `inherit` is
#      retired as an emission (#1186): under a Fable-ceiling session an unpinned
#      dispatch silently becomes Fable, so every carve-out must name its model.
#      The sweep also asserts its own substrate is non-vacuous, so "no output at
#      all" cannot pass it.
MODEL_LINES="$(grep -c '^MODEL=' "$ALL_OUT_FILE" 2>/dev/null || echo 0)"
inc
if [ "$MODEL_LINES" -ge 18 ]; then
  pass_msg "(20) sweep substrate non-vacuous ($MODEL_LINES MODEL= emissions captured)"
else
  fail_msg "(20) sweep substrate vacuous: expected >= 18 MODEL= emissions, captured $MODEL_LINES"
fi
inc
if [ "$MODEL_LINES" -ge 18 ] && ! grep -q 'inherit' "$ALL_OUT_FILE"; then
  pass_msg "(20a) no case emitted 'inherit' (MODEL= is ALWAYS a named model)"
else
  fail_msg "(20a) resolver emitted 'inherit' (or produced no output):
$(grep -n 'inherit' "$ALL_OUT_FILE" 2>/dev/null || echo '<no output captured>')"
fi
inc
BAD_MODELS="$(grep '^MODEL=' "$ALL_OUT_FILE" 2>/dev/null | grep -vE '^MODEL=(fable|opus|sonnet|haiku)$' || true)"
if [ "$MODEL_LINES" -ge 18 ] && [ -z "$BAD_MODELS" ]; then
  pass_msg "(20b) every MODEL= is one of fable|opus|sonnet|haiku"
else
  fail_msg "(20b) non-named MODEL= emissions: '${BAD_MODELS:-<no output captured>}'"
fi

# (21) Suite hermeticity regression guard (#1199): with PIPELINE_BASE_BRANCH
#      exported in THIS test process's own environment (simulating a dogfood
#      host that has sourced the live pipeline.config into the calling
#      shell), a representative explicit-knob case must still resolve from
#      its make_config_root fixture, not silently fall back to the shipped
#      default. Before #1199, run_resolver() re-set PIPELINE_REPO but never
#      scrubbed the inherited PIPELINE_BASE_BRANCH, so BOTH halves of
#      _resolve-config.sh's early-return predicate were true, the fixture
#      config was never sourced, and this case's MODEL=opus fell back to
#      MODEL=sonnet (the shipped PATH B default) instead.
export PIPELINE_BASE_BRANCH="staging"
CFG21=$(make_config_root 'PIPELINE_PATH_B_MODEL_EXECUTE=opus')
FIX21=$(make_fixture "fix(foo): tweak" "$BODY_LOW" '[]')
OUT21=$(run_resolver "$FIX21" "$CFG21" B)
unset PIPELINE_BASE_BRANCH
assert_tok "(21) hermeticity guard: explicit knob survives host PIPELINE_BASE_BRANCH" "MODEL=opus" "$OUT21"
assert_tok "(21) hermeticity guard: explicit knob survives host PIPELINE_BASE_BRANCH" "REASON=explicit-knob" "$OUT21"

# ---- #1291 trust profile (#1420: inert for THIS resolver) -------------------
# PIPELINE_TRUST_PROFILE (strict, the default | lean) used to have TWO halves:
# collapse the #881 split-role PAIR here, and skip the non-W2 PATH A/D plan-eval
# second opinion in scripts/resolve-stage-model.sh. #1420 deleted the split lane
# outright, so the profile's execute half has nothing left to collapse — every
# path was already single — and this resolver no longer sources
# scripts/_trust-profile.sh at all. The surviving property is therefore the
# STRONGEST one: the profile is a total no-op HERE, on every path letter,
# including PATH B (`lean` used to change PATH B and only PATH B). The plan-eval
# half is still covered by tests/test-resolve-stage-model.sh, and the
# unrecognized-value stderr WARN is asserted there too — the resolver that still
# reads the knob is the one that must warn about it.

# (27) strict is a byte-identical no-op (an explicit `strict` matches "no profile
#      line at all"), and since #1420 `lean` is byte-identical too — on EVERY path
#      letter, PATH B included. Before #1420 PATH B was the one lane lean changed
#      (SPLIT_ROLE=false REASON=lean-single); a lean PATH B that still diverges
#      here means a trust-profile read survived in the execute resolver.
CFG27_NONE=$(make_config_root 'PIPELINE_PATH_B_MODEL_EXECUTE=opus')
CFG27_STRICT=$(make_config_root 'PIPELINE_PATH_B_MODEL_EXECUTE=opus' 'PIPELINE_TRUST_PROFILE=strict')
FIX27=$(make_fixture "fix(foo): tweak" "$BODY_LOW" '[]')
inc
if [ "$(run_resolver "$FIX27" "$CFG27_NONE" B)" = "$(run_resolver "$FIX27" "$CFG27_STRICT" B)" ]; then
  pass_msg "(27) strict is byte-identical to no profile line (PATH B)"
else
  fail_msg "(27) strict diverged from no profile line (PATH B):
$(diff <(run_resolver "$FIX27" "$CFG27_NONE" B) <(run_resolver "$FIX27" "$CFG27_STRICT" B))"
fi
for pl in A B C D; do
  CFG27P_NONE=$(make_config_root "PIPELINE_PATH_${pl}_MODEL_EXECUTE=opus")
  CFG27P_LEAN=$(make_config_root "PIPELINE_PATH_${pl}_MODEL_EXECUTE=opus" 'PIPELINE_TRUST_PROFILE=lean')
  inc
  if [ "$(run_resolver "$FIX27" "$CFG27P_NONE" "$pl")" = "$(run_resolver "$FIX27" "$CFG27P_LEAN" "$pl")" ]; then
    pass_msg "(27) lean is a no-op for PATH $pl (#1420: no trust-profile read left)"
  else
    fail_msg "(27) lean changed PATH $pl output (#1420: the execute resolver must not read the profile)"
  fi
done

# (28) BOTH retired knobs present at once (lean + PIPELINE_PATH_B_SPLIT_ROLE=false)
#      -> both ignored, the audit reason stays the MODEL reason. This is the
#      upgrade-path case: a #1291-era config carries both lines, and neither may
#      perturb the emitted spec or inject a stale REASON token like `lean-single`.
CFG28=$(make_config_root 'PIPELINE_TRUST_PROFILE=lean' 'PIPELINE_PATH_B_MODEL_EXECUTE=opus' 'PIPELINE_PATH_B_SPLIT_ROLE=false')
FIX28=$(make_fixture "fix(foo): tweak" "$BODY_LOW" '[]')
OUT28=$(run_resolver "$FIX28" "$CFG28" B)
assert_no_key "(28) lean + retired split-role knob" "SPLIT_ROLE" "$OUT28"
assert_no_key "(28) lean + retired split-role knob" "ROLES" "$OUT28"
assert_tok "(28) lean + retired split-role knob" "REASON=explicit-knob" "$OUT28"

# ---- #1468 PRE_PR_REVIEW dispatch token --------------------------------------
# The resolver maps PIPELINE_PRE_PR_REVIEW onto a PRE_PR_REVIEW=<on|off> token the
# orchestrator relays into the execute dispatch prompt (the dispatched agent never
# reads env). unset/false|off|0 -> off (#1482: default off); true|on -> on;
# other -> off + one WARN.
# PATH D is always off (D already skips Step 8), with no WARN.
FIX29=$(make_fixture "fix(foo): tweak" "$BODY_LOW" '[]')

# (29) no knob, PATH B -> off (#1482: pre-PR review is opt-in)
OUT29=$(run_resolver "$FIX29" "$(make_config_root)" B)
assert_tok "(29) no knob PATH B" "PRE_PR_REVIEW=off" "$OUT29"

# (30) false|off|0 -> off (PATH A and B)
for v in false off 0; do
  CFG30=$(make_config_root "PIPELINE_PRE_PR_REVIEW=$v")
  for pl in A B; do
    assert_tok "(30) PIPELINE_PRE_PR_REVIEW=$v PATH $pl" "PRE_PR_REVIEW=off" "$(run_resolver "$FIX29" "$CFG30" "$pl")"
  done
done

# (31) true|on -> on
for v in true on; do
  CFG31=$(make_config_root "PIPELINE_PRE_PR_REVIEW=$v")
  assert_tok "(31) PIPELINE_PRE_PR_REVIEW=$v PATH B" "PRE_PR_REVIEW=on" "$(run_resolver "$FIX29" "$CFG31" B)"
done

# (32) garbage -> off (#1482) + exactly one stderr WARN naming the knob. run_resolver drops
#      stderr, so invoke directly with the same hermetic env prefix.
CFG32=$(make_config_root 'PIPELINE_PRE_PR_REVIEW=bogus')
OUT32="$(PATH="$STUB_DIR:$PATH" GH_FIXTURE="$FIX29" \
  PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$CFG32" \
  env -u PIPELINE_BASE_BRANCH \
      -u PIPELINE_PATH_A_MODEL_EXECUTE \
      -u PIPELINE_PATH_B_MODEL_EXECUTE \
      -u PIPELINE_PATH_C_MODEL_EXECUTE \
      -u PIPELINE_PATH_D_MODEL_EXECUTE \
      -u PIPELINE_PATH_B_ELIGIBLE_SCOPE \
      -u PIPELINE_PATH_B_SPLIT_ROLE \
      -u PIPELINE_TRUST_PROFILE \
      -u PIPELINE_PRE_PR_REVIEW \
      -u PIPELINE_PATH_C_FANOUT \
      -u PIPELINE_PATH_B_EFFORT_EXECUTE \
      -u PIPELINE_PATH_D_EFFORT_EXECUTE \
  bash "$HELPER" 999 B 2>"$WORKDIR/err32")"
assert_tok "(32) garbage knob PATH B" "PRE_PR_REVIEW=off" "$OUT32"
inc
WARN32=$(grep -cE '^WARN:.*PIPELINE_PRE_PR_REVIEW' "$WORKDIR/err32" || true)
if [ "$WARN32" = "1" ]; then
  pass_msg "(32) garbage knob -> exactly one stderr WARN"
else
  fail_msg "(32) garbage knob: expected 1 WARN line, got $WARN32:
$(cat "$WORKDIR/err32")"
fi

# (33) PATH D always off (knob true, and unset)
assert_tok "(33) PATH D knob=true" "PRE_PR_REVIEW=off" "$(run_resolver "$FIX29" "$(make_config_root 'PIPELINE_PRE_PR_REVIEW=true')" D)"
assert_tok "(33) PATH D knob unset" "PRE_PR_REVIEW=off" "$(run_resolver "$FIX29" "$(make_config_root)" D)"

# (34) existing keys unchanged on PATH B no-knob output
assert_no_key "(34) existing keys PATH B" "ROLES" "$OUT29"
inc
if printf '%s\n' "$OUT29" | grep -qE '^MODEL=' && printf '%s\n' "$OUT29" | grep -qE '^REASON='; then
  pass_msg "(34) MODEL= and REASON= still emitted"
else
  fail_msg "(34) MODEL=/REASON= missing:
$OUT29"
fi
assert_no_key "(34) existing keys PATH B" "SPLIT_ROLE" "$OUT29"

# ---- #1486 PATH_C_FANOUT dispatch token --------------------------------------
# PIPELINE_PATH_C_FANOUT gates the PATH C per-leaf tdd-implementer fan-out.
# unset/false|off|0 -> off (default: PATH C runs as one inline execute agent, as
# PATH B); true|on -> on; other -> off + one WARN. Emitted on PATH C ONLY.

# (35) PATH C, knob unset -> off
assert_tok "(35) PATH C knob unset" "PATH_C_FANOUT=off" "$(run_resolver "$FIX29" "$(make_config_root)" C)"

# (36) true|on -> on
for v in true on; do
  assert_tok "(36) PIPELINE_PATH_C_FANOUT=$v PATH C" "PATH_C_FANOUT=on" \
    "$(run_resolver "$FIX29" "$(make_config_root "PIPELINE_PATH_C_FANOUT=$v")" C)"
done

# (37) false|off|0 -> off
for v in false off 0; do
  assert_tok "(37) PIPELINE_PATH_C_FANOUT=$v PATH C" "PATH_C_FANOUT=off" \
    "$(run_resolver "$FIX29" "$(make_config_root "PIPELINE_PATH_C_FANOUT=$v")" C)"
done

# (38) garbage -> off + exactly one stderr WARN naming the knob.
CFG38=$(make_config_root 'PIPELINE_PATH_C_FANOUT=bogus')
OUT38="$(PATH="$STUB_DIR:$PATH" GH_FIXTURE="$FIX29" \
  PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$CFG38" \
  env -u PIPELINE_BASE_BRANCH \
      -u PIPELINE_PATH_A_MODEL_EXECUTE \
      -u PIPELINE_PATH_B_MODEL_EXECUTE \
      -u PIPELINE_PATH_C_MODEL_EXECUTE \
      -u PIPELINE_PATH_D_MODEL_EXECUTE \
      -u PIPELINE_PATH_B_ELIGIBLE_SCOPE \
      -u PIPELINE_PATH_B_SPLIT_ROLE \
      -u PIPELINE_TRUST_PROFILE \
      -u PIPELINE_PRE_PR_REVIEW \
      -u PIPELINE_PATH_C_FANOUT \
      -u PIPELINE_PATH_B_EFFORT_EXECUTE \
      -u PIPELINE_PATH_D_EFFORT_EXECUTE \
  bash "$HELPER" 999 C 2>"$WORKDIR/err38")"
assert_tok "(38) garbage knob PATH C" "PATH_C_FANOUT=off" "$OUT38"
inc
WARN38=$(grep -cE '^WARN:.*PIPELINE_PATH_C_FANOUT' "$WORKDIR/err38" || true)
if [ "$WARN38" = "1" ]; then
  pass_msg "(38) garbage knob -> exactly one stderr WARN"
else
  fail_msg "(38) garbage knob: expected 1 WARN line, got $WARN38:
$(cat "$WORKDIR/err38")"
fi

# (39) PATH A/B/D with the knob on emit NO PATH_C_FANOUT= line
CFG39=$(make_config_root 'PIPELINE_PATH_C_FANOUT=true')
for pl in A B D; do
  assert_no_key "(39) PATH $pl knob=true" "PATH_C_FANOUT" "$(run_resolver "$FIX29" "$CFG39" "$pl")"
done

# ---- #1634 EFFORT= token: execute effort routing ------------------------------
# Default `high` on every path (the single execute agent is the quality floor
# since #1420). Knobs PIPELINE_PATH_B_EFFORT_EXECUTE / PIPELINE_PATH_D_EFFORT_EXECUTE
# (B/D only); W2 is a floor (low|medium -> high). Shared scripts/_effort.sh.

# (40) knobs unset -> EFFORT=high on A, B, C, D.
CFG40=$(make_config_root)
for pl in A B C D; do
  assert_tok "(40) PATH $pl knobs unset" "EFFORT=high" "$(run_resolver "$FIX29" "$CFG40" "$pl")"
done

# (41) knobs honored on their own path.
assert_tok "(41) PIPELINE_PATH_B_EFFORT_EXECUTE=medium PATH B" "EFFORT=medium" \
  "$(run_resolver "$FIX29" "$(make_config_root 'PIPELINE_PATH_B_EFFORT_EXECUTE=medium')" B)"
assert_tok "(41) PIPELINE_PATH_D_EFFORT_EXECUTE=low PATH D" "EFFORT=low" \
  "$(run_resolver "$FIX29" "$(make_config_root 'PIPELINE_PATH_D_EFFORT_EXECUTE=low')" D)"

# (42) W2 fixture + knob low -> high (floor) on B (via REASON=high-uncertainty) and D.
OUT42B=$(run_resolver "$FIX3" "$(make_config_root 'PIPELINE_PATH_B_EFFORT_EXECUTE=low')" B)
assert_tok "(42) W2 PATH B + knob low" "REASON=high-uncertainty" "$OUT42B"
assert_tok "(42) W2 PATH B + knob low -> high" "EFFORT=high" "$OUT42B"
OUT42D=$(run_resolver "$FIX9" "$(make_config_root 'PIPELINE_PATH_D_EFFORT_EXECUTE=low')" D)
assert_tok "(42) W2 PATH D + knob low -> high" "EFFORT=high" "$OUT42D"

# (43) B/D knobs do NOT affect A or C.
CFG43=$(make_config_root 'PIPELINE_PATH_B_EFFORT_EXECUTE=low' 'PIPELINE_PATH_D_EFFORT_EXECUTE=low')
for pl in A C; do
  assert_tok "(43) PATH $pl ignores B/D effort knobs" "EFFORT=high" "$(run_resolver "$FIX29" "$CFG43" "$pl")"
done

# (44) garbage knob -> high + exactly ONE stderr WARN naming the knob.
CFG44=$(make_config_root 'PIPELINE_PATH_B_EFFORT_EXECUTE=turbo')
OUT44="$(PATH="$STUB_DIR:$PATH" GH_FIXTURE="$FIX29" \
  PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$CFG44" \
  env -u PIPELINE_BASE_BRANCH \
      -u PIPELINE_PATH_A_MODEL_EXECUTE \
      -u PIPELINE_PATH_B_MODEL_EXECUTE \
      -u PIPELINE_PATH_C_MODEL_EXECUTE \
      -u PIPELINE_PATH_D_MODEL_EXECUTE \
      -u PIPELINE_PATH_B_ELIGIBLE_SCOPE \
      -u PIPELINE_PATH_B_SPLIT_ROLE \
      -u PIPELINE_TRUST_PROFILE \
      -u PIPELINE_PRE_PR_REVIEW \
      -u PIPELINE_PATH_C_FANOUT \
      -u PIPELINE_PATH_B_EFFORT_EXECUTE \
      -u PIPELINE_PATH_D_EFFORT_EXECUTE \
  bash "$HELPER" 999 B 2>"$WORKDIR/err44")"
assert_tok "(44) garbage effort knob PATH B" "EFFORT=high" "$OUT44"
inc
WARN44=$(grep -cE '^WARN:.*PIPELINE_PATH_B_EFFORT_EXECUTE' "$WORKDIR/err44" || true)
if [ "$WARN44" = "1" ]; then
  pass_msg "(44) garbage effort knob -> exactly one stderr WARN"
else
  fail_msg "(44) garbage effort knob: expected 1 WARN line, got $WARN44:
$(cat "$WORKDIR/err44")"
fi

# (45) order: EFFORT= directly follows MODEL= on every path.
for pl in A B C D; do
  _o45=$(run_resolver "$FIX29" "$CFG40" "$pl")
  inc
  if printf '%s\n' "$_o45" | grep -A1 '^MODEL=' | sed -n 2p | grep -q '^EFFORT='; then
    pass_msg "(45) PATH $pl: EFFORT= directly follows MODEL="
  else
    fail_msg "(45) PATH $pl: expected EFFORT= on the line after MODEL=, got:
$_o45"
  fi
done

# ===========================================================================
# (46)-(51) #1721 config-only mode: `--path <A|B|C|D>`. ISSUE=-, no gh call,
# no path-b-execute-eligible.sh call (so no ELIGIBLE=), no W2; MODEL_SOURCE= /
# EFFORT_SOURCE= ride just before REASON= ONLY in this mode. A LOGGING gh stub
# proves no `gh` call is made (on a pre-#1721 resolver `--path` was taken as
# the issue number: ISSUE=--path plus a `gh issue view --path` call).
# ===========================================================================
LOG_STUB_DIR="$WORKDIR/logstub"
mkdir -p "$LOG_STUB_DIR"
cat > "$LOG_STUB_DIR/gh" <<'EOF'
#!/bin/bash
echo "gh $*" >> "$GH_CALL_LOG"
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
chmod +x "$LOG_STUB_DIR/gh"
GH_CALL_LOG="$WORKDIR/gh-calls.log"

# run_cfg <fixture> <cfgroot> <args...> — stdout only; rc in $WORKDIR/cfg-rc.
run_cfg() {
  local fixture="$1" cfgroot="$2"; shift 2
  PATH="$LOG_STUB_DIR:$PATH" GH_FIXTURE="$fixture" GH_CALL_LOG="$GH_CALL_LOG" \
    PIPELINE_REPO="owner/repo" PIPELINE_PROJECT_ROOT="$cfgroot" \
    env -u PIPELINE_BASE_BRANCH \
        -u PIPELINE_PATH_A_MODEL_EXECUTE \
        -u PIPELINE_PATH_B_MODEL_EXECUTE \
        -u PIPELINE_PATH_C_MODEL_EXECUTE \
        -u PIPELINE_PATH_D_MODEL_EXECUTE \
        -u PIPELINE_PATH_B_ELIGIBLE_SCOPE \
        -u PIPELINE_PATH_B_SPLIT_ROLE \
        -u PIPELINE_TRUST_PROFILE \
        -u PIPELINE_PRE_PR_REVIEW \
        -u PIPELINE_PATH_C_FANOUT \
        -u PIPELINE_PATH_B_EFFORT_EXECUTE \
        -u PIPELINE_PATH_D_EFFORT_EXECUTE \
    bash "$HELPER" "$@" 2>/dev/null
  echo "$?" > "$WORKDIR/cfg-rc"
}

assert_gh_log_empty() {
  inc
  if [ ! -s "$GH_CALL_LOG" ]; then
    pass_msg "$1 -> no gh call"
  else
    fail_msg "$1: expected empty gh call log, got: $(cat "$GH_CALL_LOG")"
  fi
}

FIXSEC=$(make_fixture "security: harden auth" "security vulnerability in auth" '[{"name":"security"}]')
CFGDEF=$(make_config_root)

# (46) --path B defaults.
: > "$GH_CALL_LOG"
OUT46=$(run_cfg "$FIXSEC" "$CFGDEF" --path B)
for _t in "ISSUE=-" "PATH=B" "MODEL=opus" "REASON=default-opus" "SCOPE=all" \
          "MODEL_SOURCE=default" "EFFORT_SOURCE=default"; do
  assert_tok "(46) --path B" "$_t" "$OUT46"
done
assert_no_key "(46) --path B (no eligibility call)" "ELIGIBLE" "$OUT46"
assert_gh_log_empty "(46) --path B"

# (47) --path D with an explicit D knob; no W2 fetch even on a security fixture.
CFG47=$(make_config_root 'PIPELINE_PATH_D_MODEL_EXECUTE=sonnet')
: > "$GH_CALL_LOG"
OUT47=$(run_cfg "$FIXSEC" "$CFG47" --path D)
assert_tok "(47) --path D + D knob sonnet" "MODEL=sonnet" "$OUT47"
assert_tok "(47) --path D + D knob sonnet" "MODEL_SOURCE=explicit" "$OUT47"
assert_tok "(47) --path D + D knob sonnet" "REASON=explicit-knob" "$OUT47"
assert_gh_log_empty "(47) --path D"

# (48) --path C with fan-out on.
CFG48=$(make_config_root 'PIPELINE_PATH_C_FANOUT=true')
: > "$GH_CALL_LOG"
OUT48=$(run_cfg "$FIXSEC" "$CFG48" --path C)
assert_tok "(48) --path C fan-out on" "PATH_C_FANOUT=on" "$OUT48"
assert_tok "(48) --path C" "ISSUE=-" "$OUT48"
assert_gh_log_empty "(48) --path C"

# (49) effort source: B knob explicit; A/C always default.
CFG49=$(make_config_root 'PIPELINE_PATH_B_EFFORT_EXECUTE=xhigh')
OUT49=$(run_cfg "$FIXSEC" "$CFG49" --path B)
assert_tok "(49) --path B effort knob xhigh" "EFFORT=xhigh" "$OUT49"
assert_tok "(49) --path B effort knob xhigh" "EFFORT_SOURCE=explicit" "$OUT49"
for _pl in A C; do
  _o49=$(run_cfg "$FIXSEC" "$CFG49" --path "$_pl")
  assert_tok "(49) --path $_pl effort" "EFFORT_SOURCE=default" "$_o49"
done
# *_SOURCE= sit directly before REASON= (REASON= stays last).
inc
if printf '%s\n' "$OUT49" | tail -3 | tr '\n' ' ' | grep -qE '^MODEL_SOURCE=[a-z]+ EFFORT_SOURCE=[a-z]+ REASON='; then
  pass_msg "(49) MODEL_SOURCE=/EFFORT_SOURCE= directly before REASON="
else
  fail_msg "(49) expected MODEL_SOURCE= EFFORT_SOURCE= REASON= as the last 3 lines, got:
$OUT49"
fi

# (50) W3 guard preserved: stage words and a bare --path are refused.
for _args in "--path pr-eval" "--path plan" "--path"; do
  # shellcheck disable=SC2086
  run_cfg "$FIXSEC" "$CFGDEF" $_args >/dev/null
  inc
  if [ "$(cat "$WORKDIR/cfg-rc")" = "2" ]; then
    pass_msg "(50) '$_args' -> exit 2"
  else
    fail_msg "(50) '$_args' expected exit 2, got $(cat "$WORKDIR/cfg-rc")"
  fi
done

# (51) per-issue form keeps its token shape: no *_SOURCE= lines.
OUT51=$(run_cfg "$FIXSEC" "$CFGDEF" 999 B)
assert_tok "(51) per-issue 999 B" "ISSUE=999" "$OUT51"
assert_no_key "(51) per-issue 999 B" "MODEL_SOURCE" "$OUT51"
assert_no_key "(51) per-issue 999 B" "EFFORT_SOURCE" "$OUT51"

echo ""
echo "== summary: $PASS passed, $FAIL failed (of $TESTS) =="
[ "$FAIL" -eq 0 ]
