#!/bin/bash
set -uo pipefail

# Regression guard for #1095, re-pinned by #1420 (split-role lane removed).
#
# skills/fullsend/SKILL.md restates the PATH B execute dispatch shape in THREE
# prose homes:
#
#   (A) Step 6 "Split dispatch" region
#   (B) Routing-reference PATH B EXECUTE block
#   (C) Resolver section ("Per-path execute MODEL routing — SINGLE-SOURCE resolver")
#
# Before #1420 those three homes had to AGREE on the two-phase split-role token
# set (red:opus / green: / [split-role-red] / "two sequential"). #1420 collapses
# PATH B execute to ONE agent, so the agreement contract inverts: every home must
# carry the SINGLE-shape tokens (a resolved `model=` plus the canonical
# `execute-issue-plan #<N>` attribution description) and NONE may carry any
# surviving split-role token. Cross-section agreement is still the point — two
# regions must not silently contradict each other, one describing a single agent
# while another still describes a red/green pair.
#
# Assertions (1)-(4): static-grep/awk over skills/fullsend/SKILL.md (no live
# dispatch). Assertion (5) (#1633) widens scope to every tracked skills/**/*.md:
# each `pipeline:` Agent shape must pin `model=` / `model:` and (#1634)
# `effort=` / `effort:`. Never compares
# version literals and never whole-repo greps (per CLAUDE.md release-hygiene).
# Assertion (6) (#1649) pins the test-run rules (Bash `timeout: 600000`, no
# `| tail`/`| head` on a commit-gating rc, wait-for-sentinel.sh waits) in the
# fullsend dispatch contract, execute-issue-plan Turn discipline and
# evaluate-issue-pr Step 7.
# Assertion (7) (#1665) pins the pr-eval verdict set `Approved|Flagged` across
# the fullsend PR-eval contract, evaluate-issue-pr Step 9 and auto-merge-gate row 1.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FULLSEND="$ROOT/skills/fullsend/SKILL.md"
# #1444 — regions (B) and (C) live in the `## Dispatch routing by path tier
# (reference)` section, whose BODY moved out of the hot path into fullsend's
# reference file. Region (A) is Step 6 prose and stays in SKILL.md.
FULLSEND_ROUTING="$ROOT/skills/fullsend/references/dispatch-routing.md"

PASS=0
FAIL=0
TESTS=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc()      { TESTS=$((TESTS + 1)); }

for f in "$FULLSEND" "$FULLSEND_ROUTING"; do
  if [ ! -f "$f" ]; then echo "ERROR: $f not found" >&2; exit 1; fi
done

echo "== test-fullsend-dispatch-prose-consistency (issue #1095) =="

# --- region extractors -------------------------------------------------------
#
# (A) Step 6 "Split dispatch" region. #1725 moved the block into the routing
#     reference (SKILL.md Step 6 keeps a pointer); the region ends at the next
#     bold-led line or heading.
split_dispatch_region() {
  awk '
    /\*\*Split dispatch for PATH D/ { inblock = 1; print; next }
    inblock && (/^[[:space:]]*\*\*/ || /^#/) { inblock = 0 }
    inblock { print }
  ' "$FULLSEND_ROUTING"
}
split_dispatch_flat() { split_dispatch_region | tr "\n" " "; }

# (B) Routing-reference PATH B EXECUTE block — mirrors the extractor in
#     test-fullsend-split-role-dispatch.sh. Collects every PATH B item and
#     emits only the one carrying "execute-issue-plan".
routing_pathb_execute_block() {
  awk '
    /^   - \*\*PATH B\*\* \(standard\): dispatch inline/ { inblock = 1; buf = $0 ORS; next }
    inblock && /^   - \*\*PATH [ACD]\*\*/ {
      if (buf ~ /execute-issue-plan/) printf "%s", buf
      inblock = 0; buf = ""
    }
    inblock { buf = buf $0 ORS }
    END { if (inblock && buf ~ /execute-issue-plan/) printf "%s", buf }
  ' "$FULLSEND_ROUTING"
}
routing_pathb_execute_flat() { routing_pathb_execute_block | tr "\n" " "; }

# (C) Resolver section — from the "Per-path execute MODEL routing" bullet to
#     the next top-level section header ("## ...").  Terminate on "^##" only:
#     the section has deep sub-bullets whose own "**..." patterns are NOT valid
#     terminators (they are nested inside the same list item).
resolver_section() {
  awk '
    /^\s+- \*\*Per-path execute MODEL routing/ { inblock = 1; print; next }
    inblock && /^##/ { inblock = 0 }
    inblock { print }
  ' "$FULLSEND_ROUTING"
}
resolver_flat() { resolver_section | tr "\n" " "; }

# Guard: all three regions must be non-empty (anchors still match). If an
# extractor returns nothing the SKILL was restructured — fail loud.
inc
if [ -n "$(split_dispatch_region)" ]; then
  pass_msg "anchor-A: Step 6 'Split dispatch' region extracted"
else
  fail_msg "anchor-A: Step 6 'Split dispatch' region is EMPTY (SKILL restructured?)"
fi
inc
if [ -n "$(routing_pathb_execute_block)" ]; then
  pass_msg "anchor-B: routing-reference PATH B execute block extracted"
else
  fail_msg "anchor-B: routing-reference PATH B execute block is EMPTY (SKILL restructured?)"
fi
inc
if [ -n "$(resolver_section)" ]; then
  pass_msg "anchor-C: resolver section extracted"
else
  fail_msg "anchor-C: resolver section is EMPTY (SKILL restructured?)"
fi

# === Assertion (3): every prose home encodes the SINGLE-agent dispatch shape.
#     Required, per region:
#       (3a) a resolved model pin — `model='<resolved-model>'` or `model=$MODEL`
#       (3b) the canonical attribution description `execute-issue-plan #<N>`
REQUIRED_DESC='execute-issue-plan #<N>'

assert_model_pin() {
  local label="$1" flat="$2"
  inc
  if printf '%s' "$flat" | grep -Fq "model='<resolved-model>'" \
     || printf '%s' "$flat" | grep -Fq 'model=$MODEL'; then
    pass_msg "$label: names a resolved model pin (model='<resolved-model>' or model=\$MODEL)"
  else
    fail_msg "$label: no resolved model pin — an unpinned dispatch inherits the session model"
  fi
}

# #1634: the effort lever rides beside the model pin in every prose home.
assert_effort_pin() {
  local label="$1" flat="$2"
  inc
  if printf '%s' "$flat" | grep -Fq "effort='<resolved-effort>'" \
     || printf '%s' "$flat" | grep -Fq 'effort=$EFFORT'; then
    pass_msg "$label: names a resolved effort pin (effort='<resolved-effort>' or effort=\$EFFORT)"
  else
    fail_msg "$label: no resolved effort pin — an unpinned dispatch runs at the session effort (#1634)"
  fi
}

assert_desc() {
  local label="$1" flat="$2"
  inc
  if printf '%s' "$flat" | grep -Fq "$REQUIRED_DESC"; then
    pass_msg "$label: names the canonical '$REQUIRED_DESC' dispatch description"
  else
    fail_msg "$label: missing the canonical '$REQUIRED_DESC' dispatch description (cost attribution key)"
  fi
}

A_FLAT="$(split_dispatch_flat)"
B_FLAT="$(routing_pathb_execute_flat)"
C_FLAT="$(resolver_flat)"

assert_model_pin "(3a) region-A Step 6 split dispatch" "$A_FLAT"
assert_effort_pin "(3c) region-A Step 6 split dispatch" "$A_FLAT"
assert_desc      "(3b) region-A Step 6 split dispatch" "$A_FLAT"
assert_model_pin "(3a) region-B routing PATH B execute" "$B_FLAT"
assert_effort_pin "(3c) region-B routing PATH B execute" "$B_FLAT"
assert_desc      "(3b) region-B routing PATH B execute" "$B_FLAT"
assert_model_pin "(3a) region-C resolver section" "$C_FLAT"
assert_effort_pin "(3c) region-C resolver section" "$C_FLAT"
assert_desc      "(3b) region-C resolver section" "$C_FLAT"

# === Assertion (4): CROSS-SECTION AGREEMENT on the single shape (#1420) — NO
#     region may carry a surviving split-role token. Per-region presence of the
#     single-shape tokens (assertion 3) does not prove the regions agree: one
#     region could name the single agent while another still prescribes the
#     retired red/green pair, which is exactly the contradiction this asserts
#     away.
BANNED=(
  'red:opus'
  'green:'
  '[split-role-red]'
  'SPLIT_ROLE'
  'two sequential'
)

assert_no_banned() {
  local label="$1" flat="$2" needle
  for needle in "${BANNED[@]}"; do
    inc
    if printf '%s' "$flat" | grep -Fiq -- "$needle"; then
      fail_msg "$label: still carries the retired split-role token '$needle' (#1420 collapsed PATH B to one execute agent)"
    else
      pass_msg "$label: free of the retired split-role token '$needle'"
    fi
  done
}

assert_no_banned "(4) region-A Step 6 split dispatch" "$A_FLAT"
assert_no_banned "(4) region-B routing PATH B execute" "$B_FLAT"
assert_no_banned "(4) region-C resolver section" "$C_FLAT"

# === Assertion (5) (#1633): every `pipeline:` Agent shape in tracked
#     skills/**/*.md pins a model. The head of each shape (from `Agent(` to the
#     FIRST `description`, `prompt` or `)`, capped at 600 chars) must carry
#     `model=` / `model:` and (#1634) `effort=` / `effort:` — this also
#     enforces the arg order subagent_type, model, effort, description, prompt.
MODEL_SCAN="$(cd "$ROOT" && git ls-files skills | grep '\.md$' | python3 -c '
import re, sys
files = [l.strip() for l in sys.stdin if l.strip()]
total = 0
per = {}
for f in files:
    text = open(f, encoding="utf-8").read()
    for m in re.finditer(r"Agent\(", text):
        rest = text[m.end():m.end() + 600]
        cut = re.search(r"description|prompt|\)", rest)
        head = rest[:cut.start()] if cut else rest
        if not re.search(r"subagent_type\s*[=:]\s*[\x27\"]pipeline:", head):
            continue
        total += 1
        per[f] = per.get(f, 0) + 1
        if not re.search(r"\bmodel\s*[=:]", head):
            line = text.count("\n", 0, m.start()) + 1
            print("OFFENDER %s:%d" % (f, line))
        if not re.search(r"\beffort\s*[=:]", head):
            line = text.count("\n", 0, m.start()) + 1
            print("EFFORT-OFFENDER %s:%d" % (f, line))
print("TOTAL %d" % total)
for f, n in per.items():
    print("FILE %s %d" % (f, n))
')"

while IFS= read -r off; do
  [ -n "$off" ] || continue
  inc
  fail_msg "(5) ${off#OFFENDER } — unpinned dispatch inherits the session model (#1633)"
done <<< "$(printf '%s\n' "$MODEL_SCAN" | grep '^OFFENDER ' || true)"

while IFS= read -r off; do
  [ -n "$off" ] || continue
  inc
  fail_msg "(5) ${off#EFFORT-OFFENDER } — no effort pin; the dispatch runs at the session effort (#1634)"
done <<< "$(printf '%s\n' "$MODEL_SCAN" | grep '^EFFORT-OFFENDER ' || true)"

SHAPE_TOTAL="$(printf '%s\n' "$MODEL_SCAN" | sed -n 's/^TOTAL //p')"
inc
if [ "${SHAPE_TOTAL:-0}" -ge 15 ]; then
  pass_msg "(5) non-vacuity: ${SHAPE_TOTAL} pipeline: Agent shapes scanned (>= 15)"
else
  fail_msg "(5) non-vacuity: only ${SHAPE_TOTAL:-0} pipeline: Agent shapes scanned (< 15) — scanner broken?"
fi

for named in skills/fullsend/references/dispatch-routing.md \
             skills/execute-issue-plan/references/path-c-per-leaf-worktrees.md \
             skills/hotfix/SKILL.md \
             skills/plan-issue/SKILL.md; do
  inc
  n="$(printf '%s\n' "$MODEL_SCAN" | awk -v f="$named" '$1 == "FILE" && $2 == f { print $3 }')"
  if [ "${n:-0}" -ge 1 ]; then
    pass_msg "(5) non-vacuity: $named has ${n} pipeline: Agent shape(s)"
  else
    fail_msg "(5) non-vacuity: $named has no pipeline: Agent shape scanned"
  fi
done

# === Assertion (6): the test-run rules ride in all three execute/eval homes.
#     Each region (a single flattened line) must require an explicit Bash
#     `timeout: 600000`, forbid piping a commit-gating rc through `| tail` /
#     `| head`, and route waits through wait-for-sentinel.sh, never
#     `sleep` / `read -t`.
EXECPLAN="$ROOT/skills/execute-issue-plan/SKILL.md"
EVALPR="$ROOT/skills/evaluate-issue-pr/SKILL.md"
for f in "$EXECPLAN" "$EVALPR"; do
  if [ ! -f "$f" ]; then echo "ERROR: $f not found" >&2; exit 1; fi
done

line_region() {
  local file="$1" prefix="$2"
  awk -v p="$prefix" 'index($0, p) == 1 { print }' "$file" | tr '\n' ' '
}

# #1725: the execute contract lives in the routing reference, the PR-eval
# contract in the preflight reference — both as unindented single-line blocks.
FULLSEND_PREVAL="$ROOT/skills/fullsend/references/pr-eval-preflight.md"
F6_FLAT="$(line_region "$FULLSEND_ROUTING" '**Inline execute dispatch prompt contract.**')"
E6_FLAT="$(line_region "$EXECPLAN" '   **Turn discipline.**')"
V6_FLAT="$(line_region "$EVALPR" '7. **Fix**')"

TEST_RUN_NEEDLES=(
  'timeout: 600000'
  '| tail'
  '| head'
  'wait-for-sentinel.sh'
  'sleep'
  'read -t'
)

assert_test_run_rules() {
  local label="$1" flat="$2" needle
  inc
  if [ -n "${flat// /}" ]; then
    pass_msg "(6) anchor $label: region extracted"
  else
    fail_msg "(6) anchor $label: region is EMPTY (SKILL restructured?)"
    return
  fi
  for needle in "${TEST_RUN_NEEDLES[@]}"; do
    inc
    if printf '%s' "$flat" | grep -Fq -- "$needle"; then
      pass_msg "(6) $label: carries '$needle'"
    else
      fail_msg "(6) $label: missing '$needle' (test-run rule: Bash timeout, no rc piping, sentinel waits)"
    fi
  done
}

assert_test_run_rules "fullsend inline execute dispatch contract" "$F6_FLAT"
assert_test_run_rules "execute-issue-plan Turn discipline" "$E6_FLAT"
assert_test_run_rules "evaluate-issue-pr Step 7 Fix" "$V6_FLAT"

inc
if [ -f "$ROOT/scripts/wait-for-sentinel.sh" ]; then
  pass_msg "(6) non-vacuity: scripts/wait-for-sentinel.sh exists"
else
  fail_msg "(6) non-vacuity: scripts/wait-for-sentinel.sh is missing — the named waiter does not exist"
fi

# === Assertion (7) (#1665): the pr-eval verdict vocabulary agrees across its
#     three homes — the fullsend inline PR-eval contract, evaluate-issue-pr's
#     Step 9 template and the auto-merge-gate greenlight row 1. Each region must
#     name the set `Approved|Flagged` and carry no stray verdict token
#     (`Blocked`, `Revise` — plan-eval only — or `for user review`).
GATEREF="$ROOT/skills/fullsend/references/auto-merge-gate.md"
if [ ! -f "$GATEREF" ]; then echo "ERROR: $GATEREF not found" >&2; exit 1; fi

VERDICT_SET='Approved|Flagged'
F7_FLAT="$(line_region "$FULLSEND_PREVAL" '**Inline PR-eval dispatch prompt contract.**')"
V7_FLAT="$(line_region "$EVALPR" '   **Verdict:**')"
G7_FLAT="$(line_region "$GATEREF" '1. Latest `## Evaluation`')"

assert_verdict_set() {
  local label="$1" flat="$2" bad
  inc
  if [ -n "${flat// /}" ]; then
    pass_msg "(7a) anchor $label: region extracted"
  else
    fail_msg "(7a) anchor $label: region is EMPTY (doc restructured?)"
    return
  fi
  inc
  if printf '%s' "$flat" | grep -qF -- "$VERDICT_SET"; then
    pass_msg "(7b) $label: names the verdict set '$VERDICT_SET'"
  else
    fail_msg "(7b) $label: does not name the verdict set '$VERDICT_SET'"
  fi
  for bad in 'Blocked' 'Revise' 'for user review'; do
    inc
    if printf '%s' "$flat" | grep -qF -- "$bad"; then
      fail_msg "(7c) $label: carries stray verdict token '$bad'"
    else
      pass_msg "(7c) $label: no stray '$bad'"
    fi
  done
}

assert_verdict_set "fullsend inline PR-eval dispatch contract" "$F7_FLAT"
assert_verdict_set "evaluate-issue-pr Step 9 Verdict template" "$V7_FLAT"
assert_verdict_set "auto-merge-gate greenlight row 1" "$G7_FLAT"

echo ""
echo "== summary: $PASS passed, $FAIL failed (of $TESTS) =="
[ "$FAIL" -eq 0 ]
