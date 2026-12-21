#!/bin/bash
set -uo pipefail
#
# tests/test-evaluate-issue-pr-fetch-plan.sh — which plan-evaluation text the
# PR evaluator's fetch helper prints, per verdict shape (#1768).
#
#   T1  Approve + recommendations -> advisory PLAN-RECOMMENDATIONS section only
#   T2  Revise -> PLAN-AMENDMENTS + the whole evaluation, no advisory section
#   T3  Approve + `None`, or no evaluation -> plan only
#   T4  only the latest trusted evaluation is printed
#   T5  no trusted plan -> STOP line rc 1, no advisory section
#
# `gh` is a PATH stub; fixtures live under one mktemp -d.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo ""; echo "-- $1 --"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/proj"

# gh stub: `issue view ... --json <fields naming comments>` prints $GH_COMMENTS_JSON.
cat > "$TMP/bin/gh" <<'STUB'
#!/bin/bash
if [ "$1" = "issue" ] && [ "$2" = "view" ]; then
  case " $* " in
    *comments*) cat "$GH_COMMENTS_JSON"; exit 0 ;;
  esac
fi
echo "gh stub: unrecognized call: $*" >&2
exit 2
STUB
chmod +x "$TMP/bin/gh"

FETCH="$ROOT/scripts/evaluate-issue-pr-fetch-plan.sh"

# Fixture comments, one compact JSON object per line.
comment() { jq -cn --arg a "$1" --arg b "$2" '{authorAssociation:$a, body:$b}'; }
plan() { comment OWNER $'## Implementation Plan\n\n- TRUSTED-PLAN-BODY\n'; }
# evaluation <association> <verdict> <text following "**Recommendations:**">
evaluation() {
  comment "$1" "$(printf '## Plan Evaluation\n\n**Verdict:** %s\n\n**Spec gaps:** SPEC-GAP-TEXT\n\n**Recommendations:**%s\n' "$2" "$3")"
}
RECS=$'\n- REC-ONE\n- REC-TWO'

# run_fetch — feeds the comments on stdin to the helper; stdout in $TMP/out.
run_fetch() {
  jq -s '{body:"b", comments:.}' > "$TMP/comments.json"
  ( cd "$TMP/proj" && env PATH="$TMP/bin:$PATH" PIPELINE_REPO=fake/repo PIPELINE_BASE_BRANCH=main \
      GH_COMMENTS_JSON="$TMP/comments.json" CLAUDE_PLUGIN_ROOT="$ROOT" \
      bash "$FETCH" 77 ) > "$TMP/out" 2>"$TMP/err"
}
out_has() { grep -qF -- "$1" "$TMP/out"; }
dump() { echo "rc=$rc stdout: $(tr '\n' ' ' < "$TMP/out") stderr: $(tr '\n' ' ' < "$TMP/err")"; }

scenario "T1: Approve + recommendations -> advisory section"
{ plan; evaluation OWNER Approve "$RECS"; } | run_fetch; rc=$?
if [ "$rc" -eq 0 ] && out_has 'TRUSTED-PLAN-BODY' && out_has 'PLAN-RECOMMENDATIONS (advisory' \
   && out_has 'REC-ONE' && out_has 'REC-TWO' && ! out_has 'PLAN-AMENDMENTS' && ! out_has 'SPEC-GAP-TEXT'; then
  pass_msg "Approve -> plan + advisory Recommendations only"
else
  fail_msg "Approve: $(dump)"
fi

scenario "T2: Revise -> PLAN-AMENDMENTS + whole evaluation"
{ plan; evaluation OWNER Revise "$RECS"; } | run_fetch; rc=$?
if [ "$rc" -eq 0 ] && out_has 'TRUSTED-PLAN-BODY' && out_has 'PLAN-AMENDMENTS' && out_has 'REC-ONE' \
   && out_has 'SPEC-GAP-TEXT' && ! out_has 'PLAN-RECOMMENDATIONS'; then
  pass_msg "Revise -> binding amendments, no advisory section"
else
  fail_msg "Revise: $(dump)"
fi

scenario "T3: nothing to recommend -> plan only"
{ plan; evaluation OWNER Approve ' None'; } | run_fetch; rc=$?
if [ "$rc" -eq 0 ] && out_has 'TRUSTED-PLAN-BODY' && ! out_has 'PLAN-RECOMMENDATIONS'; then
  pass_msg "Recommendations: None -> plan only"
else
  fail_msg "None: $(dump)"
fi
plan | run_fetch; rc=$?
if [ "$rc" -eq 0 ] && out_has 'TRUSTED-PLAN-BODY' && ! out_has 'PLAN-RECOMMENDATIONS'; then
  pass_msg "no evaluation comment -> plan only"
else
  fail_msg "no evaluation: $(dump)"
fi

scenario "T4: only the latest trusted evaluation is printed"
{ plan; evaluation OWNER Approve $'\n- OLD-REC'; evaluation OWNER Approve $'\n- REC-ONE'
  evaluation NONE Approve $'\n- FAKE-REC'; } | run_fetch; rc=$?
if [ "$rc" -eq 0 ] && out_has 'REC-ONE' && ! out_has 'OLD-REC' && ! out_has 'FAKE-REC'; then
  pass_msg "older and untrusted evaluations dropped"
else
  fail_msg "latest trusted: $(dump)"
fi

scenario "T5: no trusted plan -> STOP line, rc 1"
evaluation OWNER Approve "$RECS" | run_fetch; rc=$?
if [ "$rc" -eq 1 ] && out_has 'No implementation plan found for issue #77.' && ! out_has 'PLAN-RECOMMENDATIONS'; then
  pass_msg "no trusted plan -> STOP line only"
else
  fail_msg "no plan: $(dump)"
fi

echo ""
echo "=============================="
echo "  PASS: $PASS   FAIL: $FAIL"
echo "=============================="
[ "$FAIL" -eq 0 ]
