#!/bin/bash
set -uo pipefail

# Behavioral test for scripts/render-routing-table.sh (issue #1721).
#
# The renderer prints a read-only stage x path routing table (model/effort per
# cell) built ONLY from the config-only (`--path`) output of the two single
# sources: scripts/resolve-stage-model.sh and scripts/resolve-execute-dispatch.sh.
# It never reads an issue (no `gh` call), never gates (always exit 0), and
# never re-derives a knob itself.
#
# Scenarios:
#   (1) defaults golden — exact stdout
#   (2) drift — every resolver-backed cell == the resolver's own tokens, with
#       defaults AND with knobs set
#   (3) knobbed spot checks (C plan fable/medium*, C plan-eval fable/high*,
#       B execute opus/xhigh*, A plan-eval skip, Overrides line values)
#   (4) no gh call during a render
#   (5) garbage knob -> exit 0, WARN on stderr only, table intact
#   (6) placement — status Step 0 fence, fullsend + campaign after Boot
#
# Hermeticity: temp pipeline.config via PIPELINE_PROJECT_ROOT + an env scrub
# of every knob either resolver reads (a dogfood host exports the live config,
# #1144/#1199 — PIPELINE_BASE_BRANCH must stay in the scrub).

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
RENDER="$REPO_ROOT/scripts/render-routing-table.sh"
RSM="$REPO_ROOT/scripts/resolve-stage-model.sh"
RED="$REPO_ROOT/scripts/resolve-execute-dispatch.sh"

PASS=0
FAIL=0
TESTS=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc()      { TESTS=$((TESTS + 1)); }

echo "== test-render-routing-table (issue #1721) =="

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

STUB_DIR="$WORKDIR/stub"
mkdir -p "$STUB_DIR"
GH_CALL_LOG="$WORKDIR/gh-calls.log"
cat > "$STUB_DIR/gh" <<'EOF'
#!/bin/bash
echo "gh $*" >> "$GH_CALL_LOG"
echo '{"title":"security","body":"security","labels":[{"name":"security"}]}'
exit 0
EOF
chmod +x "$STUB_DIR/gh"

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

# scrubbed <cfgroot> <cmd...> — run a command under the hermetic env.
scrubbed() {
  local cfgroot="$1"; shift
  PATH="$STUB_DIR:$PATH" GH_CALL_LOG="$GH_CALL_LOG" \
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
        -u PIPELINE_PATH_B_SPLIT_ROLE \
        -u PIPELINE_TRUST_PROFILE \
        -u PIPELINE_PLAN_GATE \
        -u PIPELINE_STAGE_EFFORT_PLAN \
        -u PIPELINE_STAGE_EFFORT_PLAN_EVAL \
        -u PIPELINE_STAGE_EFFORT_PR_EVAL \
        -u PIPELINE_PATH_B_EFFORT_EXECUTE \
        -u PIPELINE_PATH_D_EFFORT_EXECUTE \
        -u PIPELINE_PRE_PR_REVIEW \
        -u PIPELINE_PATH_C_FANOUT \
    "$@"
}

# render <cfgroot> <tag> — stdout -> $WORKDIR/<tag>.out, stderr -> .err, rc -> .rc
render() {
  local cfgroot="$1" tag="$2"
  scrubbed "$cfgroot" bash "$RENDER" > "$WORKDIR/$tag.out" 2> "$WORKDIR/$tag.err"
  echo "$?" > "$WORKDIR/$tag.rc"
}

# cell <tag> <stage> <A|B|C|D> — the table cell from a rendered table.
cell() {
  local col
  case "$3" in A) col=2 ;; B) col=3 ;; C) col=4 ;; D) col=5 ;; esac
  awk -v s="$2" -v c="$col" '$1==s {print $c; exit}' "$WORKDIR/$1.out"
}

# expect_cell <cfgroot> <stage> <L> — the cell the resolvers say it must be.
expect_cell() {
  local cfgroot="$1" stage="$2" L="$3" out model effort
  if [ "$stage" = "execute" ]; then
    out="$(scrubbed "$cfgroot" bash "$RED" --path "$L" 2>/dev/null)"
  else
    out="$(scrubbed "$cfgroot" bash "$RSM" --path "$L" "$stage" 2>/dev/null)"
  fi
  if grep -qxF 'SKIP=true' <<<"$out"; then
    echo "skip"; return
  fi
  model="$(printf '%s\n' "$out" | sed -n 's/^MODEL=//p')"
  effort="$(printf '%s\n' "$out" | sed -n 's/^EFFORT=//p')"
  if grep -qE '^(MODEL|EFFORT)_SOURCE=explicit$' <<<"$out"; then
    echo "${model}/${effort}*"
  else
    echo "${model}/${effort}"
  fi
}

check_drift() {
  local cfgroot="$1" tag="$2" stage L got want
  for stage in plan plan-eval execute pr-eval; do
    for L in A B C D; do
      if [ "$L" = "D" ] && { [ "$stage" = "plan" ] || [ "$stage" = "plan-eval" ]; }; then
        continue   # literal (collapsed)/(auto-flip) cells; not resolver-backed
      fi
      got="$(cell "$tag" "$stage" "$L")"
      want="$(expect_cell "$cfgroot" "$stage" "$L")"
      inc
      if [ -n "$got" ] && [ "$got" = "$want" ]; then
        pass_msg "($tag) drift $stage/$L = $got"
      else
        fail_msg "($tag) drift $stage/$L: table '$got' != resolver '$want'"
      fi
    done
  done
}

# (1) defaults golden ----------------------------------------------------------
CFGDEF=$(make_config_root)
: > "$GH_CALL_LOG"
render "$CFGDEF" def
cat > "$WORKDIR/golden.txt" <<'EOF'
Routing table (config only; cells are model/effort, a knob-set cell ends in an asterisk)
stage      A              B              C              D
plan       opus/medium    opus/medium    opus/medium    (collapsed)
plan-eval  opus/high      opus/high      opus/high      (auto-flip)
execute    opus/high      opus/high      opus/high      opus/high
pr-eval    opus/high      opus/high      opus/high      opus/high
Overrides: W2 vocab ⇒ opus on plan + B/D execute, effort ≥ high; B scope=all; plan-gate=annotate; trust=strict; PATH_C_FANOUT=off; pre-pr-review=off
Source: resolve-stage-model.sh --path <L> <stage> and resolve-execute-dispatch.sh --path <L>; per-issue W2 shows on DISPATCH lines
EOF
inc
if diff -u "$WORKDIR/golden.txt" "$WORKDIR/def.out" > "$WORKDIR/golden.diff"; then
  pass_msg "(1) defaults golden matches"
else
  fail_msg "(1) defaults golden differs:
$(cat "$WORKDIR/golden.diff")"
fi
inc
if grep -qF '*' "$WORKDIR/def.out"; then
  fail_msg "(1) defaults: no '*' expected anywhere"
else
  pass_msg "(1) defaults: no '*' anywhere"
fi
inc
if [ "$(cat "$WORKDIR/def.rc")" = "0" ]; then pass_msg "(1) exit 0"; else fail_msg "(1) exit $(cat "$WORKDIR/def.rc")"; fi

# (4) no gh call during a render
inc
if [ ! -s "$GH_CALL_LOG" ]; then
  pass_msg "(4) render makes no gh call"
else
  fail_msg "(4) expected empty gh call log, got: $(cat "$GH_CALL_LOG")"
fi

# (2) drift, defaults ------------------------------------------------------------
check_drift "$CFGDEF" def

# (2)+(3) drift + spot checks, knobbed -------------------------------------------
CFGK=$(make_config_root 'PIPELINE_PATH_C_MODEL_PLAN=fable' 'PIPELINE_PATH_B_EFFORT_EXECUTE=xhigh' \
  'PIPELINE_TRUST_PROFILE=lean' 'PIPELINE_PLAN_GATE=full' 'PIPELINE_PATH_C_FANOUT=true')
: > "$GH_CALL_LOG"
render "$CFGK" knob
check_drift "$CFGK" knob
for _spec in "plan C fable/medium*" "plan-eval C fable/high*" "execute B opus/xhigh*" "plan-eval A skip"; do
  set -- $_spec
  inc
  _got="$(cell knob "$1" "$2")"
  if [ "$_got" = "$3" ]; then
    pass_msg "(3) knobbed $1/$2 = $3"
  else
    fail_msg "(3) knobbed $1/$2: expected '$3', got '$_got'"
  fi
done
_ovr="$(grep '^Overrides:' "$WORKDIR/knob.out")"
for _frag in "plan-gate=full" "trust=lean" "PATH_C_FANOUT=on"; do
  inc
  case "$_ovr" in
    *"$_frag"*) pass_msg "(3) Overrides line has '$_frag'" ;;
    *) fail_msg "(3) Overrides line lacks '$_frag': $_ovr" ;;
  esac
done
inc
if [ ! -s "$GH_CALL_LOG" ]; then
  pass_msg "(4) knobbed render makes no gh call"
else
  fail_msg "(4) knobbed: expected empty gh call log, got: $(cat "$GH_CALL_LOG")"
fi

# (5) garbage knob -> exit 0, WARN on stderr only, table intact ------------------
CFGG=$(make_config_root 'PIPELINE_PLAN_GATE=bogus')
render "$CFGG" bad
inc
if [ "$(cat "$WORKDIR/bad.rc")" = "0" ]; then pass_msg "(5) garbage knob -> exit 0"; else fail_msg "(5) garbage knob exit $(cat "$WORKDIR/bad.rc")"; fi
inc
if grep -q '^WARN:.*PIPELINE_PLAN_GATE' "$WORKDIR/bad.err"; then
  pass_msg "(5) WARN on stderr"
else
  fail_msg "(5) expected a PIPELINE_PLAN_GATE WARN on stderr, got: $(cat "$WORKDIR/bad.err")"
fi
inc
if grep -q 'WARN' "$WORKDIR/bad.out"; then
  fail_msg "(5) WARN leaked onto stdout"
else
  pass_msg "(5) no WARN on stdout"
fi
inc
if [ "$(grep -cE '^(plan|plan-eval|execute|pr-eval) ' "$WORKDIR/bad.out")" = "4" ] \
   && grep -q '^Overrides:.*plan-gate=annotate' "$WORKDIR/bad.out"; then
  pass_msg "(5) table intact (4 stage rows, plan-gate=annotate)"
else
  fail_msg "(5) table not intact:
$(cat "$WORKDIR/bad.out")"
fi

# (6) placement — the three read-sites call the renderer; status calls it from
#     its Step 0 fence (no new fence; status is at its fence ceiling) and no
#     Boot fence carries it (Boot fences are pinned by
#     tests/test-skill-boot-snippet-anchor.sh).
# first_fence_after <file> <start-regex> — the first ``` fence body after the
# first line matching <start-regex>.
first_fence_after() {
  awk -v re="$2" '
    !started && $0 ~ re { started=1; next }
    started && !infence && /^[[:space:]]*```/ { infence=1; next }
    started && infence && /^[[:space:]]*```/ { exit }
    started && infence { print }
  ' "$1"
}
for _sk in status fullsend campaign; do
  _f="$REPO_ROOT/skills/$_sk/SKILL.md"
  inc
  if grep -qF 'scripts/render-routing-table.sh' "$_f"; then
    pass_msg "(6) skills/$_sk/SKILL.md calls scripts/render-routing-table.sh"
  else
    fail_msg "(6) skills/$_sk/SKILL.md does not call scripts/render-routing-table.sh"
  fi
  inc
  if _gq="$(first_fence_after "$_f" '^## Boot')" && grep -qF 'render-routing-table.sh' <<<"$_gq"; then
    fail_msg "(6) skills/$_sk/SKILL.md Boot fence must NOT carry the renderer"
  else
    pass_msg "(6) skills/$_sk/SKILL.md Boot fence is renderer-free"
  fi
done
inc
if _gq="$(first_fence_after "$REPO_ROOT/skills/status/SKILL.md" '^0[.] [*][*]Housekeeping')" && grep -qF 'scripts/render-routing-table.sh' <<<"$_gq"; then
  pass_msg "(6) status Step 0 fence calls the renderer"
else
  fail_msg "(6) status Step 0 fence does not call the renderer"
fi

echo ""
echo "== summary: $PASS passed, $FAIL failed (of $TESTS) =="
[ "$FAIL" -eq 0 ]
