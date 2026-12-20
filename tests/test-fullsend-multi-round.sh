#!/bin/bash
set -uo pipefail
#
# tests/test-fullsend-multi-round.sh — issues that ship in more than one PR
# (#1680). Each round gets its own `wt-<N>-<slug>` worktree and branch; the
# fullsend merge machinery must resolve the round whose branch has an OPEN PR
# (not the first glob match), refuse to pick when more than one is open, and
# leave the issue open when the merged PR only `Refs` it.
#
# Substrate (shape of tests/test-fullsend-helpers.sh): a stub `gh` on PATH logs
# every call and answers `pr list --head feature/<slug>` PER BRANCH from env
# (`GH_OPEN_<slug>`, or `GH_MERGED_<slug>` when `--state merged` is in argv);
# real `git init` worktree dirs under $PROJ/.claude/worktrees/ supply branches.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
S="$ROOT/scripts"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo ""; echo "-- $1 --"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin"
cat > "$TMP/bin/gh" <<'STUB'
#!/bin/bash
echo "gh $*" >> "$GH_LOG"
args=" $* "
case "$1 $2" in
  "pr list")
    case "$args" in
      *" --head feature/"*)
        slug=${args#* --head feature/}; slug=${slug%% *}
        case "$args" in
          *" --state merged "*) v="GH_MERGED_$slug" ;;
          *) v="GH_OPEN_$slug" ;;
        esac
        f="GH_FAIL_$slug"; [ -n "${!f:-}" ] && { echo "HTTP 502" >&2; exit 1; }
        echo "${!v:-}" ;;
      *) echo "" ;;
    esac ;;
  "pr view")
    case "$args" in
      *baseRefName*) echo "$PIPELINE_BASE_BRANCH" ;;
      *mergeCommit*) echo "abc123" ;;
      *closingIssuesReferences*)
        # GH_PR_JSON set => evaluate the script's REAL --jq over that payload
        # (exercises the body-regex arm); else the canned GH_CLOSES answer.
        if [ -n "${GH_PR_JSON:-}" ]; then
          jqx=${args#* --jq }; jqx=${jqx% }
          printf '%s' "$GH_PR_JSON" | jq -r "$jqx"
        else
          echo "${GH_CLOSES:-}"
        fi ;;
      *) echo "" ;;
    esac ;;
  "issue view") printf '%s\n' ${GH_LABELS:-} ;;
esac
exit 0
STUB
chmod +x "$TMP/bin/gh"

export GH_LOG="$TMP/gh.log" PATH="$TMP/bin:$PATH"
export PIPELINE_REPO=o/r PIPELINE_BASE_BRANCH=evolve
export PIPELINE_WORKTREE_PREFIX=wt PIPELINE_SCREENSHOT_REWRITE_ENABLED=false
unset CLAUDE_PLUGIN_ROOT MANUAL_MERGE GH_CLOSES 2>/dev/null || true

# mk_wt <proj> <issue> <slug> <mtime> — a real git worktree dir on feature/<slug>
mk_wt() {
  local wt="$1/.claude/worktrees/wt-$2-$3"
  mkdir -p "$wt"
  git -C "$wt" init -q -b "feature/$3" 2>/dev/null \
    || { git -C "$wt" init -q && git -C "$wt" symbolic-ref HEAD "refs/heads/feature/$3"; }
  touch -d "$4" "$wt"
}

# resolve <proj> <fn> <issue> — run a resolver in a subshell, print its outputs
# (REF = PR_REFUSED: 1 on a refusal, so callers tell "refused" from "no PR")
resolve() {
  : > "$GH_LOG"
  RES="$( { cd "$1" && export PIPELINE_PROJECT_ROOT="$1" && source "$S/_fullsend-resolve-pr.sh" \
    && "$2" "$3"; echo "WT=[${WT##*/}] BR=[$BR] PR=[$PR_NUM] REF=[${PR_REFUSED:-}]"; } 2>"$TMP/err")"
}

# ---------------------------------------------------------------------------
scenario "(a) older merged round sorts first, newer round has the open PR"
P="$TMP/pa"
mk_wt "$P" 7 alpha "2026-01-01 00:00"
mk_wt "$P" 7 zeta  "2026-02-01 00:00"
GH_MERGED_alpha=41 GH_OPEN_zeta=45 resolve "$P" fullsend_resolve_pr 7
[ "$RES" = "WT=[wt-7-zeta] BR=[feature/zeta] PR=[45] REF=[]" ] \
  && pass_msg "(a) resolves the round with the open PR" || fail_msg "(a) got $RES"

# ---------------------------------------------------------------------------
scenario "(b) two rounds with open PRs => refuse to pick (fail closed)"
GH_OPEN_alpha=44 GH_OPEN_zeta=45 resolve "$P" fullsend_resolve_pr 7
[ "$RES" = "WT=[] BR=[] PR=[] REF=[1]" ] && pass_msg "(b) PR_NUM, WT, BR empty, PR_REFUSED=1" || fail_msg "(b) got $RES"
grep -q '#44' "$TMP/err" && grep -q '#45' "$TMP/err" \
  && pass_msg "(b) stderr names both candidates" || fail_msg "(b) stderr: $(cat "$TMP/err")"
grep -q 'multiple open PRs' "$TMP/err" \
  && pass_msg "(b) stderr says multiple open PRs" || fail_msg "(b) stderr: $(cat "$TMP/err")"

GH_FAIL_alpha=1 GH_OPEN_zeta=45 resolve "$P" fullsend_resolve_pr 7
[ "$RES" = "WT=[] BR=[] PR=[] REF=[1]" ] \
  && pass_msg "(b) a failed gh read across rounds => refuse (PR_REFUSED=1)" || fail_msg "(b) gh failure got $RES"
grep -q 'refusing to pick' "$TMP/err" \
  && pass_msg "(b) gh failure refusal on stderr" || fail_msg "(b) stderr: $(cat "$TMP/err")"

# ---------------------------------------------------------------------------
scenario "(c) single worktree: unchanged (one --head call, PR 42)"
P="$TMP/pc"
mk_wt "$P" 7 solo "2026-01-01 00:00"
GH_OPEN_solo=42 resolve "$P" fullsend_resolve_pr 7
[ "$RES" = "WT=[wt-7-solo] BR=[feature/solo] PR=[42] REF=[]" ] \
  && pass_msg "(c) single worktree resolves PR 42" || fail_msg "(c) got $RES"
[ "$(cat "$GH_LOG")" = "gh pr list --repo o/r --head feature/solo --json number --jq .[0].number" ] \
  && pass_msg "(c) exactly the legacy gh call" || fail_msg "(c) gh calls: $(cat "$GH_LOG")"
resolve "$P" fullsend_resolve_pr 7
[ "$RES" = "WT=[wt-7-solo] BR=[feature/solo] PR=[] REF=[]" ] \
  && pass_msg "(c) single worktree, no PR => WT/BR kept, PR empty" || fail_msg "(c) got $RES"

# ---------------------------------------------------------------------------
scenario "(d) no worktree => all empty, no --head gh call (fail closed)"
P="$TMP/pd"; mkdir -p "$P/.claude/worktrees"
GH_OPEN_alpha=44 resolve "$P" fullsend_resolve_pr 7
[ "$RES" = "WT=[] BR=[] PR=[] REF=[]" ] && pass_msg "(d) all empty" || fail_msg "(d) got $RES"
grep -q -- '--head' "$GH_LOG" && fail_msg "(d) gh --head called" || pass_msg "(d) no --head call"

# ---------------------------------------------------------------------------
scenario "(e) closed-issue re-entry: latest merged round PR wins"
P="$TMP/pa"
GH_MERGED_alpha=41 GH_MERGED_zeta=45 resolve "$P" fullsend_resolve_merged_pr 7
[ "$RES" = "WT=[wt-7-zeta] BR=[feature/zeta] PR=[45] REF=[]" ] \
  && pass_msg "(e) highest merged PR (45) wins" || fail_msg "(e) got $RES"
GH_MERGED_alpha=46 GH_MERGED_zeta=45 resolve "$P" fullsend_resolve_merged_pr 7
case "$RES" in *"PR=[46] REF=[]") pass_msg "(e) highest number wins regardless of mtime" ;; *) fail_msg "(e) got $RES" ;; esac
grep -q -- '--state merged' "$GH_LOG" && pass_msg "(e) reads --state merged" || fail_msg "(e) gh calls: $(cat "$GH_LOG")"
P="$TMP/pd"
GH_MERGED_alpha=41 resolve "$P" fullsend_resolve_merged_pr 7
[ "$RES" = "WT=[] BR=[] PR=[] REF=[]" ] && pass_msg "(e) no worktree => empty" || fail_msg "(e) got $RES"
grep -q -- '--head' "$GH_LOG" && fail_msg "(e) gh --head called" || pass_msg "(e) no --head call"
P="$TMP/pc"
GH_MERGED_solo=42 resolve "$P" fullsend_resolve_merged_pr 7
[ "$(cat "$GH_LOG")" = "gh pr list --repo o/r --head feature/solo --state merged --json number --jq .[0].number" ] \
  && pass_msg "(e) single worktree: exactly the legacy pre-pass gh call" || fail_msg "(e) gh calls: $(cat "$GH_LOG")"

# ---------------------------------------------------------------------------
# fullsend-merge-green.sh on a fixture COPY of scripts/ with a fake green gate
# (as tests/test-fullsend-merge-green-regate.sh does). Issue 7 has two rounds:
# alpha (merged) and zeta (open PR 45).
mkdir -p "$TMP/scripts"
cp -r "$S/." "$TMP/scripts/"
cat > "$TMP/scripts/auto-merge-gate.sh" <<'FAKE'
# fake gate (test fixture): always green
auto_merge_should_fire() { echo green; }
FAKE
P="$TMP/pa"
merge_green() {
  : > "$GH_LOG"
  OUT="$(cd "$P" && env PIPELINE_PROJECT_ROOT="$P" GH_MERGED_alpha=41 GH_OPEN_zeta=45 \
    GH_LABELS="pr-open quick-fix" "$@" bash "$TMP/scripts/fullsend-merge-green.sh" 7 2>"$TMP/err")"; RC=$?
}

scenario "(f) Refs-only PR: merged, issue left open, no merged label"
merge_green GH_CLOSES=false
[ "$RC" -eq 0 ] && pass_msg "(f) rc 0" || fail_msg "(f) rc=$RC err=$(cat "$TMP/err")"
printf '%s\n' "$OUT" | grep -qx 'MERGE: issue=#7 pr=#45 reason=green sha=abc123' \
  && pass_msg "(f) MERGE line for the current round PR 45" || fail_msg "(f) out: $OUT"
grep -q '^gh pr merge 45 ' "$GH_LOG" && pass_msg "(f) gh pr merge 45" || fail_msg "(f) no merge 45"
grep -q '^gh issue close 7' "$GH_LOG" && fail_msg "(f) issue 7 closed" || pass_msg "(f) issue 7 not closed"
grep -q -- '--add-label merged' "$GH_LOG" && fail_msg "(f) merged label added" || pass_msg "(f) no merged label"
grep -q '^gh issue edit 7 .*--remove-label pr-open' "$GH_LOG" \
  && pass_msg "(f) pr-open stripped" || fail_msg "(f) gh calls: $(cat "$GH_LOG")"
grep -q -- '--remove-label quick-fix' "$GH_LOG" && fail_msg "(f) path label stripped" || pass_msg "(f) path label kept"
grep -qF 'gh issue comment 7 --repo o/r --body Merged via #45 (Refs — issue left open)' "$GH_LOG" \
  && pass_msg "(f) Refs comment posted" || fail_msg "(f) gh calls: $(cat "$GH_LOG")"
printf '%s\n' "$OUT" | grep -qx 'Issue #7 left open: PR #45 only references it.' \
  && pass_msg "(f) left-open line" || fail_msg "(f) out: $OUT"
grep -q 'closingIssuesReferences,body' "$GH_LOG" \
  && pass_msg "(f) closing check reads closingIssuesReferences + body" || fail_msg "(f) gh calls: $(cat "$GH_LOG")"

scenario "(g) Closes PR: issue closed + merged label (legacy order kept)"
merge_green GH_CLOSES=true
printf '%s\n' "$OUT" | grep -qx 'MERGE: issue=#7 pr=#45 reason=green sha=abc123' \
  && pass_msg "(g) MERGE line" || fail_msg "(g) out: $OUT"
grep -q -- '--add-label merged' "$GH_LOG" && pass_msg "(g) merged label added" || fail_msg "(g) gh calls: $(cat "$GH_LOG")"
grep -q '^gh issue close 7' "$GH_LOG" && pass_msg "(g) issue 7 closed" || fail_msg "(g) gh calls: $(cat "$GH_LOG")"
grep -q '^gh issue comment 7' "$GH_LOG" && fail_msg "(g) Refs comment posted" || pass_msg "(g) no Refs comment"

scenario "(g2) empty closing read => legacy close path (fail toward pre-change)"
merge_green
grep -q '^gh issue close 7' "$GH_LOG" && pass_msg "(g2) issue 7 closed" || fail_msg "(g2) gh calls: $(cat "$GH_LOG")"

scenario "(g3) staging base: empty closingIssuesReferences, body keyword decides (real jq)"
# On a non-default base GitHub leaves closingIssuesReferences EMPTY, so the body
# arm is what closes a normal pipeline PR. Positive/negative differ only in body.
merge_green GH_PR_JSON='{"closingIssuesReferences":[],"body":"Closes #7\n\nSummary"}'
grep -q '^gh issue close 7' "$GH_LOG" && grep -q -- '--add-label merged' "$GH_LOG" \
  && pass_msg "(g3) body 'Closes #7' closes + merged" || fail_msg "(g3) gh calls: $(cat "$GH_LOG")"
merge_green GH_PR_JSON='{"closingIssuesReferences":[],"body":"Refs #7\n\nSummary"}'
grep -q '^gh issue close 7' "$GH_LOG" && fail_msg "(g3) Refs body closed issue 7" \
  || pass_msg "(g3) body 'Refs #7' leaves issue open"
merge_green GH_PR_JSON='{"closingIssuesReferences":[],"body":"Closes #70"}'
grep -q '^gh issue close 7' "$GH_LOG" && fail_msg "(g3) 'Closes #70' closed issue 7" \
  || pass_msg "(g3) 'Closes #70' does not close #7"

scenario "(h) two open round PRs => block-no-pr, nothing merged"
merge_green GH_OPEN_alpha=44 GH_CLOSES=true
printf '%s\n' "$OUT" | grep -qx 'MERGE: issue=#7 pr=#none reason=block-no-pr' \
  && pass_msg "(h) block-no-pr" || fail_msg "(h) out: $OUT"
grep -q '^gh pr merge' "$GH_LOG" && fail_msg "(h) gh pr merge called" || pass_msg "(h) no merge"
grep -q '#44' "$TMP/err" && grep -q '#45' "$TMP/err" \
  && pass_msg "(h) stderr names both candidates" || fail_msg "(h) err: $(cat "$TMP/err")"

scenario "(i) fullsend-preflight: two open round PRs => block no-pr, no preflight call"
# The caller must not pass `--pr ""` to pr-eval-preflight.sh (#1713): its cascade
# would fall back to `issue view … closedByPullRequestsReferences` / in:body and
# could pick an unrelated PR. No `issue view` / `pr view` call proves it.
P="$TMP/pa"
preflight() {
  : > "$GH_LOG"
  OUT="$(cd "$P" && env PIPELINE_PROJECT_ROOT="$P" "$@" bash "$S/fullsend-preflight.sh" "$ISS" 2>"$TMP/err")"
}
ISS=7 preflight GH_OPEN_alpha=44 GH_OPEN_zeta=45
[ "$OUT" = "PREFLIGHT issue=#7 PREFLIGHT=block REASON=no-pr PR=0 FIXED=none" ] \
  && pass_msg "(i) block no-pr line" || fail_msg "(i) out: $OUT"
grep -q '#44' "$TMP/err" && grep -q '#45' "$TMP/err" \
  && pass_msg "(i) stderr names both candidates" || fail_msg "(i) err: $(cat "$TMP/err")"
grep -qE '^gh (issue|pr) view' "$GH_LOG" \
  && fail_msg "(i) pr-eval-preflight.sh invoked: $(cat "$GH_LOG")" || pass_msg "(i) no issue view / pr view call"

scenario "(i2) fullsend-preflight: no worktree => block no-pr, no preflight call"
P="$TMP/pd"
ISS=8 preflight
[ "$OUT" = "PREFLIGHT issue=#8 PREFLIGHT=block REASON=no-pr PR=0 FIXED=none" ] \
  && pass_msg "(i2) block no-pr line" || fail_msg "(i2) out: $OUT"
grep -q '^gh pr view' "$GH_LOG" && fail_msg "(i2) gh pr view called" || pass_msg "(i2) no pr view call"
grep -q '^gh issue view' "$GH_LOG" && fail_msg "(i2) gh issue view called: $(cat "$GH_LOG")" || pass_msg "(i2) no issue view call"

echo ""
echo "  PASS: $PASS   FAIL: $FAIL"
[ "$FAIL" -eq 0 ]
