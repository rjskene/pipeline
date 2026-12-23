#!/bin/bash
set -uo pipefail
#
# tests/test-fullsend-merge-loop.sh — scripts/fullsend-merge-loop.sh, the ONE
# merge-loop call per wave: order -> rebase -> CI wait -> gate -> merge/block,
# ending in a `LOOP: done` / `LOOP: pending issues=<csv>` trailer.
#
# Substrate (the test-fullsend-merge-green-regate.sh shape): a fixture COPY of
# scripts/ whose auto-merge-gate.sh reads its token from $FAKE_GATE_DIR/<issue>
# (default green) and whose fullsend-merge-rebase.sh logs `rebase pr=<P>
# onto=<v|-> from=<v|->` to $GH_LOG and prints exactly one line,
# REBASE=${FAKE_UNSTACK_<PR>:-done} with --from, else REBASE=${FAKE_REBASE_<PR>:-skip}
# (a `done` stamps $TMP/pushed-<P>; the --watch stub sleeps only what is left of
# GH_WATCH_SLEEP since that push); a stub `gh` on PATH that logs every call;
# real `git init` worktree dirs supplying the branches. PR = issue + 35.
# s1-s5 (#1602) seed the worktrees with commits and an origin => stacking on.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/_lib/git-sandbox.sh
source "$ROOT/tests/_lib/git-sandbox.sh"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo ""; echo "-- $1 --"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t.t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t.t

mkdir -p "$TMP/scripts"
cp -r "$ROOT/scripts/." "$TMP/scripts/"
cat > "$TMP/scripts/auto-merge-gate.sh" <<'FAKE'
# fake gate (test fixture): first line of $FAKE_GATE_DIR/<issue>.seq (consumed)
# when non-empty, else the token from $FAKE_GATE_DIR/<issue>, default green
auto_merge_should_fire() {
  local s="$FAKE_GATE_DIR/$1.seq"
  if [ -s "$s" ]; then
    head -1 "$s"; tail -n +2 "$s" > "$s.t"; mv "$s.t" "$s"; return 0
  fi
  cat "$FAKE_GATE_DIR/$1" 2>/dev/null || echo green
}
FAKE
# fullsend-clear-block-label.sh sources the gate file for its real filter + regex.
grep '^_AMG_' "$ROOT/scripts/auto-merge-gate.sh" >> "$TMP/scripts/auto-merge-gate.sh"
cat > "$TMP/scripts/fullsend-merge-rebase.sh" <<'FAKE'
#!/bin/bash
# fake rebase (test fixture): [--onto <ref> [--from <sha>]] <worktree> <PR>
p="${@: -1}"
onto=-; from=-
while [ "$#" -gt 2 ]; do
  case "$1" in --onto) onto="$2"; shift 2 ;; --from) from="$2"; shift 2 ;; *) shift ;; esac
done
echo "rebase pr=$p onto=$onto from=$from" >> "$GH_LOG"
if [ "$from" != - ]; then v="FAKE_UNSTACK_$p"; r="${!v:-done}"; else v="FAKE_REBASE_$p"; r="${!v:-skip}"; fi
[ "$r" = done ] && date +%s > "${GH_LOG%/*}/pushed-$p"
echo "REBASE=$r"
FAKE

mkdir -p "$TMP/bin"
cat > "$TMP/bin/gh" <<'STUB'
#!/bin/bash
echo "gh $*" >> "$GH_LOG"
args=" $* "
case "$1 $2" in
  "pr list")
    case "$args" in
      *" --head feature/a "*) echo 42 ;;
      *" --head feature/b "*) echo 43 ;;
      *" --head feature/c "*) echo 44 ;;
      *) echo "" ;;
    esac ;;
  "issue view")
    case "$args" in
      *" --json state "*) v="GH_STATE_$3"; echo "${!v:-OPEN}" ;;
      *" --json labels "*) cat "$FAKE_GATE_DIR/labels-$3" 2>/dev/null ;;
      *" --json body,comments "*) cat "$FAKE_GATE_DIR/comments-$3" 2>/dev/null || echo '{"body":"","comments":[]}' ;;
      *) echo "" ;;
    esac ;;
  "issue edit")
    # Clearing the label turns the fake gate green.
    case "$args" in *" --remove-label manual-merge "*) echo green > "$FAKE_GATE_DIR/$3" ;; esac ;;
  "api repos/o/r/issues/7/events")
    # Runs the caller's real --jq filter, which must stay the last argument.
    jq -r "${@: -1}" "$FAKE_GATE_DIR/events-7" ;;
  "pr view")
    case "$args" in
      *" --json files "*) v="GH_FILES_$3"; printf '%b\n' "${!v:-}" ;;
      *title*) echo "feat: pr $3" ;;
      *mergeStateStatus,baseRefName*)  # the real rebase check (s10)
        v="GH_BASE_$3"; printf '{"mergeable":"CONFLICTING","mergeStateStatus":"DIRTY","baseRefName":"%s"}\n' "${!v:-$PIPELINE_BASE_BRANCH}" ;;
      *baseRefName*) v="GH_BASE_$3"; echo "${!v-$PIPELINE_BASE_BRANCH}" ;;
      *headRefOid*) echo "${GH_HEAD-head0}" ;;
      *mergeCommit*) echo "abc$3" ;;
      *statusCheckRollup*)
        # first line of $FAKE_GATE_DIR/rollup-<P>.seq (consumed) when non-empty
        rs="$FAKE_GATE_DIR/rollup-$3.seq"
        if [ -s "$rs" ]; then
          head -1 "$rs"; tail -n +2 "$rs" > "$rs.t"; mv "$rs.t" "$rs"
        else
          v="GH_ROLLUP_$3"; d='{"statusCheckRollup":[]}'; echo "${!v:-$d}"
        fi ;;
      *) echo "" ;;
    esac ;;
  "pr checks")
    case "$args" in
      *" --watch "*)
        wn="${GH_LOG%/*}/watchn"; c=$(cat "$wn" 2>/dev/null); c=$(( ${c:-0} + 1 )); echo "$c" > "$wn"
        if [ -n "${GH_WATCH_NOCHECKS_FIRST:-}" ] && [ "$c" = 1 ]; then
          echo "no checks reported on the 'feature/a' branch" >&2; exit 1
        fi
        # CI started at the PR's push: wait only what is left of the sleep.
        ws="${GH_WATCH_SLEEP:-0}"; pf="${GH_LOG%/*}/pushed-$3"
        if [ -f "$pf" ]; then ws=$(( ws - ($(date +%s) - $(cat "$pf")) )); [ "$ws" -lt 0 ] && ws=0; fi
        echo "$3 $ws" >> "${GH_LOG%/*}/watch-slept"
        sleep "$ws"
        [ -n "${GH_WATCH_FLIP:-}" ] && echo green > "$FAKE_GATE_DIR/$(( $3 - 35 ))"
        ;;
      *" --json name "*)
        # scripts/await-pr-checks.sh registration read (#1709): the first
        # GH_CHECKS_UNREG_<P> reads answer [] (counter under ${GH_LOG%/*}).
        un="GH_CHECKS_UNREG_$3"; k="${!un:-0}"; uf="${GH_LOG%/*}/unreg-$3"
        c=$(cat "$uf" 2>/dev/null); c=$(( ${c:-0} + 1 )); echo "$c" > "$uf"
        if [ "$c" -le "$k" ]; then echo '[]'; else echo '[{"name":"t"}]'; fi ;;
      *) v="GH_CHECKS_$3"; echo "${!v:-[]}" ;;
    esac ;;
esac
exit 0
STUB
chmod +x "$TMP/bin/gh"

PROJ="$TMP/proj"
for spec in 7:a 8:b 9:c; do
  n=${spec%%:*}; x=${spec#*:}
  wt="$PROJ/.claude/worktrees/wt-$n-$x"
  mkdir -p "$wt"
  git -C "$wt" init -q -b "feature/$x" 2>/dev/null \
    || { git -C "$wt" init -q && git -C "$wt" symbolic-ref HEAD "refs/heads/feature/$x"; }
done

export GH_LOG="$TMP/gh.log" FAKE_GATE_DIR="$TMP/gate" PATH="$TMP/bin:$PATH"
export PIPELINE_REPO=o/r PIPELINE_BASE_BRANCH=evolve PIPELINE_PROJECT_ROOT="$PROJ"
export PIPELINE_WORKTREE_PREFIX=wt PIPELINE_SCREENSHOT_REWRITE_ENABLED=false
export PIPELINE_MERGE_LOOP_CI_WAIT_SECS=2 PIPELINE_MERGEABILITY_POLL_SECS=0 PIPELINE_CI_REGISTER_POLL_SECS=0
unset CLAUDE_PLUGIN_ROOT MANUAL_MERGE PIPELINE_MERGE_LOOP_WALL_SECS PIPELINE_MERGE_LOOP_CI_RERUN 2>/dev/null || true

# run <issues...> — OUT/RC/ERR set; the gh log is reset per run.
run() {
  : > "$GH_LOG"; : > "$TMP/watchn"; : > "$TMP/watch-slept"; rm -f "$TMP"/pushed-* "$TMP"/unreg-*
  OUT="$(cd "$PROJ" && bash "$TMP/scripts/fullsend-merge-loop.sh" "$@" 2>"$TMP/err")"; RC=$?
  ERR="$(cat "$TMP/err")"
}
reset_gate() { rm -rf "$FAKE_GATE_DIR" "$PROJ/.claude/scratch/merge-loop"; mkdir -p "$FAKE_GATE_DIR"; }
has_line() { grep -qx -- "$1" <<<"$OUT"; }
rc0() { if [ "$RC" -eq 0 ]; then pass_msg "$1: rc 0"; else fail_msg "$1: rc=$RC err=$ERR"; fi; }

# ---------------------------------------------------------------------------
scenario "(a) three PRs, skip + green: ordered fewest-overlap-first, all merged"
reset_gate
export GH_FILES_42='a.txt\nb.txt' GH_FILES_43='a.txt' GH_FILES_44='b.txt'
run 7 8 9
rc0 "(a)"
has_line 'ORDER: 43 44 42' && pass_msg "(a) ORDER: 43 44 42" || fail_msg "(a) ORDER line wrong: $OUT"
L8=$(printf '%s\n' "$OUT" | grep -nx 'LOOP: issue=#8 pr=#43 outcome=merged sha=abc43' | cut -d: -f1)
L9=$(printf '%s\n' "$OUT" | grep -nx 'LOOP: issue=#9 pr=#44 outcome=merged sha=abc44' | cut -d: -f1)
L7=$(printf '%s\n' "$OUT" | grep -nx 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' | cut -d: -f1)
if [ -n "$L8" ] && [ -n "$L9" ] && [ -n "$L7" ] && [ "$L8" -lt "$L9" ] && [ "$L9" -lt "$L7" ]; then
  pass_msg "(a) three merged LOOP lines in ORDER (43, 44, 42)"
else
  fail_msg "(a) merged LOOP lines missing/out of order: $OUT"
fi
[ "$(printf '%s\n' "$OUT" | tail -1)" = "LOOP: done" ] && pass_msg "(a) trailer LOOP: done is the last line" || fail_msg "(a) no trailing LOOP: done: $OUT"
grep -q '^MERGE: issue=#8 pr=#43 reason=green sha=abc43' <<<"$OUT" \
  && pass_msg "(a) relays the fullsend-merge-green.sh MERGE: line" || fail_msg "(a) MERGE: line not relayed"
unset GH_FILES_42 GH_FILES_43 GH_FILES_44

# ---------------------------------------------------------------------------
scenario "(e) re-entry: a CLOSED issue => already-merged, no merge"
reset_gate
export GH_STATE_7=CLOSED
run 7
rc0 "(e)"
grep -qE '^LOOP: issue=#7 pr=#[0-9a-z]+ outcome=already-merged$' <<<"$OUT" \
  && pass_msg "(e) outcome=already-merged" || fail_msg "(e) no already-merged line: $OUT"
grep -q '^gh pr merge' "$GH_LOG" && fail_msg "(e) gh pr merge called" || pass_msg "(e) zero gh pr merge calls"
has_line 'LOOP: done' && pass_msg "(e) LOOP: done" || fail_msg "(e) no LOOP: done: $OUT"
unset GH_STATE_7

# ---------------------------------------------------------------------------
scenario "(b) REBASE=done + block-ci: CI wait on the rebased PR, then merged"
reset_gate
echo block-ci > "$FAKE_GATE_DIR/7"
export FAKE_REBASE_42=done GH_WATCH_FLIP=1
run 7
rc0 "(b)"
W=$(grep -n '^gh pr checks 42 .*--watch' "$GH_LOG" | head -1 | cut -d: -f1)
M=$(grep -n '^gh pr merge 42 ' "$GH_LOG" | head -1 | cut -d: -f1)
if [ -n "$W" ] && [ -n "$M" ] && [ "$W" -lt "$M" ]; then
  pass_msg "(b) gh pr checks 42 --watch logged before gh pr merge 42"
else
  fail_msg "(b) watch/merge order wrong (watch=${W:-none} merge=${M:-none})"
fi
[ "$(grep -c '^gh pr checks 42 .*--watch' "$GH_LOG")" = 1 ] && pass_msg "(b) exactly one CI wait" || fail_msg "(b) CI wait count != 1"
has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && pass_msg "(b) outcome=merged" || fail_msg "(b) not merged: $OUT"
unset FAKE_REBASE_42 GH_WATCH_FLIP

# ---------------------------------------------------------------------------
scenario "(f) CI wait times out: block-ci handed back, no label"
reset_gate
echo block-ci > "$FAKE_GATE_DIR/7"
export FAKE_REBASE_42=done GH_WATCH_SLEEP=5 GH_WATCH_FLIP=1
PIPELINE_MERGE_LOOP_CI_WAIT_SECS=1 run 7
rc0 "(f)"
has_line 'LOOP: issue=#7 pr=#42 outcome=block-ci' && pass_msg "(f) outcome=block-ci" || fail_msg "(f) no block-ci line: $OUT"
grep -q -- '--add-label' "$GH_LOG" && fail_msg "(f) a label was applied on block-ci" || pass_msg "(f) no --add-label call"
grep -q '^gh pr merge' "$GH_LOG" && fail_msg "(f) gh pr merge called" || pass_msg "(f) no gh pr merge"
has_line 'LOOP: pending issues=7' && pass_msg "(f) LOOP: pending issues=7" || fail_msg "(f) pending trailer wrong: $OUT"
unset FAKE_REBASE_42 GH_WATCH_SLEEP GH_WATCH_FLIP

# ---------------------------------------------------------------------------
scenario "(h) wall guard: every issue deferred, none merged"
reset_gate
PIPELINE_MERGE_LOOP_WALL_SECS=0 run 7 8
rc0 "(h)"
has_line 'LOOP: issue=#7 pr=#42 outcome=deferred' && pass_msg "(h) issue 7 deferred" || fail_msg "(h) issue 7 not deferred: $OUT"
has_line 'LOOP: issue=#8 pr=#43 outcome=deferred' && pass_msg "(h) issue 8 deferred" || fail_msg "(h) issue 8 not deferred: $OUT"
grep -qxE 'LOOP: pending issues=(7,8|8,7)' <<<"$OUT" && pass_msg "(h) pending lists both" || fail_msg "(h) pending trailer wrong: $OUT"
grep -q '^gh pr merge' "$GH_LOG" && fail_msg "(h) gh pr merge called" || pass_msg "(h) no gh pr merge"

# ---------------------------------------------------------------------------
scenario "(c) REBASE=conflict: needs-fix handed back, the sibling still merges"
reset_gate
export FAKE_REBASE_43='conflict FILES=f.txt,g.txt HEAD=abc123'
run 7 8
rc0 "(c)"
has_line 'LOOP: issue=#8 pr=#43 outcome=needs-fix files=f.txt,g.txt head=abc123 attempt=1' && pass_msg "(c) #8 outcome=needs-fix files=f.txt,g.txt head=abc123 attempt=1" || fail_msg "(c) needs-fix line wrong: $OUT"
has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && pass_msg "(c) #7 still merged" || fail_msg "(c) sibling not merged: $OUT"
has_line 'LOOP: pending issues=8' && pass_msg "(c) LOOP: pending issues=8" || fail_msg "(c) pending trailer wrong: $OUT"
grep -q '^gh pr merge 43' "$GH_LOG" && fail_msg "(c) gh pr merge 43 called" || pass_msg "(c) no gh pr merge 43"
unset FAKE_REBASE_43

# ---------------------------------------------------------------------------
scenario "(c2) REBASE=dirty: needs-fix reason=dirty handed back, no merge, no label"
reset_gate
export FAKE_REBASE_42='dirty FILES=pipeline.config HEAD=abc123'
run 7
rc0 "(c2)"
has_line 'LOOP: issue=#7 pr=#42 outcome=needs-fix files=pipeline.config head=abc123 reason=dirty' && pass_msg "(c2) outcome=needs-fix ... reason=dirty" || fail_msg "(c2) needs-fix line wrong: $OUT"
has_line 'LOOP: pending issues=7' && pass_msg "(c2) LOOP: pending issues=7" || fail_msg "(c2) pending trailer wrong: $OUT"
grep -q '^gh pr merge' "$GH_LOG" && fail_msg "(c2) gh pr merge called" || pass_msg "(c2) no gh pr merge"
grep -q -- '--add-label' "$GH_LOG" && fail_msg "(c2) a label was applied" || pass_msg "(c2) no label applied"
[ -e "$PROJ/.claude/scratch/merge-loop/42.conflicts" ] && fail_msg "(c2) reason=dirty wrote 42.conflicts" || pass_msg "(c2) reason=dirty never records 42.conflicts"
unset FAKE_REBASE_42

# ---------------------------------------------------------------------------
scenario "(c3) REBASE=error: routed block-rebase-error once, not pending"
reset_gate
export FAKE_REBASE_42='error REASON=fatal: simulated refusal'
run 7
rc0 "(c3)"
has_line 'LOOP: issue=#7 pr=#42 outcome=block-rebase-error' && pass_msg "(c3) outcome=block-rebase-error" || fail_msg "(c3) outcome wrong: $OUT"
grep -q '^BLOCK: issue=#7 pr=#42 reason=block-rebase-error' <<<"$OUT" && pass_msg "(c3) BLOCK: line relayed" || fail_msg "(c3) no BLOCK: line: $OUT"
[ "$(grep -c '^gh issue edit 7 .*--add-label manual-merge' "$GH_LOG")" = 1 ] \
  && pass_msg "(c3) exactly one manual-merge label call" || fail_msg "(c3) manual-merge label calls != 1"
has_line 'LOOP: done' && pass_msg "(c3) LOOP: done" || fail_msg "(c3) trailer wrong: $OUT"
grep -q '^gh pr merge' "$GH_LOG" && fail_msg "(c3) gh pr merge called" || pass_msg "(c3) no gh pr merge"
unset FAKE_REBASE_42

# ---------------------------------------------------------------------------
CONF_F="$PROJ/.claude/scratch/merge-loop/42.conflicts"
scenario "(viii) first conflict: needs-fix attempt=1, one 42.conflicts record"
reset_gate
export FAKE_REBASE_42='conflict FILES=bin/calibctl HEAD=aaa'
run 7
rc0 "(viii)"
has_line 'LOOP: issue=#7 pr=#42 outcome=needs-fix files=bin/calibctl head=aaa attempt=1' && pass_msg "(viii) needs-fix ... attempt=1" || fail_msg "(viii) needs-fix line wrong: $OUT"
[ "$(grep -c . "$CONF_F" 2>/dev/null)" = 1 ] && pass_msg "(viii) 42.conflicts holds exactly 1 line" || fail_msg "(viii) 42.conflicts lines=$(grep -c . "$CONF_F" 2>/dev/null || echo missing)"
unset FAKE_REBASE_42

# ---------------------------------------------------------------------------
scenario "(x) moved head, same files: a fresh attempt=2, no label"
reset_gate
export FAKE_REBASE_42='conflict FILES=bin/calibctl HEAD=aaa'
run 7
export FAKE_REBASE_42='conflict FILES=bin/calibctl HEAD=bbb'
run 7
rc0 "(x)"
has_line 'LOOP: issue=#7 pr=#42 outcome=needs-fix files=bin/calibctl head=bbb attempt=2' && pass_msg "(x) needs-fix ... head=bbb attempt=2" || fail_msg "(x) needs-fix line wrong: $OUT"
grep -q -- '--add-label' "$GH_LOG" && fail_msg "(x) a label was applied" || pass_msg "(x) no --add-label call"
unset FAKE_REBASE_42

# ---------------------------------------------------------------------------
scenario "(ix) same files + same head again: routed block-mergeable, not pending"
reset_gate
export FAKE_REBASE_42='conflict FILES=bin/calibctl HEAD=aaa'
run 7
run 7
rc0 "(ix)"
grep -q 'outcome=needs-fix' <<<"$OUT" && fail_msg "(ix) second run still needs-fix: $OUT" || pass_msg "(ix) no needs-fix on the repeat"
has_line 'LOOP: issue=#7 pr=#42 outcome=block-mergeable' && pass_msg "(ix) outcome=block-mergeable" || fail_msg "(ix) outcome wrong: $OUT"
grep -q '^BLOCK: issue=#7 pr=#42 reason=block-mergeable' <<<"$OUT" && pass_msg "(ix) BLOCK: line relayed" || fail_msg "(ix) no BLOCK: line: $OUT"
[ "$(grep -c '^gh issue edit 7 .*--add-label manual-merge' "$GH_LOG")" = 1 ] \
  && pass_msg "(ix) exactly one manual-merge label call" || fail_msg "(ix) manual-merge label calls != 1"
grep -qF 'REBASE: pr=#42 repeat=same-head' <<<"$ERR" && pass_msg "(ix) stderr names repeat=same-head" || fail_msg "(ix) repeat=same-head missing: $ERR"
has_line 'LOOP: done' && pass_msg "(ix) LOOP: done" || fail_msg "(ix) trailer wrong: $OUT"
unset FAKE_REBASE_42

# ---------------------------------------------------------------------------
scenario "(xi) attempt past PIPELINE_REBASE_FIX_MAX: routed block-mergeable (repeat=max)"
reset_gate
export FAKE_REBASE_42='conflict FILES=bin/calibctl HEAD=aaa'
run 7
export FAKE_REBASE_42='conflict FILES=bin/calibctl HEAD=bbb'
run 7
export FAKE_REBASE_42='conflict FILES=bin/calibctl HEAD=ccc'
PIPELINE_REBASE_FIX_MAX=2 run 7
rc0 "(xi)"
has_line 'LOOP: issue=#7 pr=#42 outcome=block-mergeable' && pass_msg "(xi) outcome=block-mergeable" || fail_msg "(xi) outcome wrong: $OUT"
grep -q 'outcome=needs-fix' <<<"$OUT" && fail_msg "(xi) still needs-fix past the cap: $OUT" || pass_msg "(xi) no needs-fix past the cap"
grep -qF 'repeat=max' <<<"$ERR" && pass_msg "(xi) stderr names repeat=max" || fail_msg "(xi) repeat=max missing: $ERR"
[ "$(grep -c '^gh issue edit 7 .*--add-label manual-merge' "$GH_LOG")" = 1 ] \
  && pass_msg "(xi) exactly one manual-merge label call" || fail_msg "(xi) manual-merge label calls != 1"
unset FAKE_REBASE_42

# ---------------------------------------------------------------------------
scenario "(xii) merge removes 42.conflicts"
reset_gate
export FAKE_REBASE_42='conflict FILES=bin/calibctl HEAD=aaa'
run 7
[ -e "$CONF_F" ] && pass_msg "(xii) 42.conflicts exists before the merge run" || fail_msg "(xii) 42.conflicts missing before the merge run"
unset FAKE_REBASE_42
run 7
rc0 "(xii)"
has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && pass_msg "(xii) outcome=merged" || fail_msg "(xii) not merged: $OUT"
[ -e "$CONF_F" ] && fail_msg "(xii) 42.conflicts survives the merge" || pass_msg "(xii) merge removes 42.conflicts"

# ---------------------------------------------------------------------------
scenario "(d) block-verdict: routed to fullsend-block-merge.sh once"
reset_gate
echo block-verdict > "$FAKE_GATE_DIR/7"
run 7
rc0 "(d)"
[ "$(grep -c '^gh issue edit 7 .*--add-label manual-merge' "$GH_LOG")" = 1 ] \
  && pass_msg "(d) exactly one manual-merge label call" || fail_msg "(d) manual-merge label calls != 1"
has_line 'LOOP: issue=#7 pr=#42 outcome=block-verdict' && pass_msg "(d) outcome=block-verdict" || fail_msg "(d) outcome wrong: $OUT"
grep -q '^BLOCK: issue=#7 pr=#42 reason=block-verdict' <<<"$OUT" && pass_msg "(d) BLOCK: line relayed" || fail_msg "(d) no BLOCK: line: $OUT"
has_line 'LOOP: done' && pass_msg "(d) a routed block is not pending" || fail_msg "(d) trailer wrong: $OUT"
grep -q '^gh pr merge' "$GH_LOG" && fail_msg "(d) gh pr merge called" || pass_msg "(d) no gh pr merge"
[ -e "$PROJ/.claude/scratch/merge-loop/42.deferred" ] && fail_msg "(d) terminal block-verdict wrote 42.deferred" || pass_msg "(d) terminal token never touches the deferral counter"

# ---------------------------------------------------------------------------
scenario "(d2) no-verdict: routed once, terminal, no manual-merge label"
reset_gate
echo no-verdict > "$FAKE_GATE_DIR/7"
run 7
rc0 "(d2)"
has_line 'LOOP: issue=#7 pr=#42 outcome=no-verdict' && pass_msg "(d2) outcome=no-verdict" || fail_msg "(d2) outcome wrong: $OUT"
grep -q '^BLOCK: issue=#7 pr=#42 reason=no-verdict .*label=skipped' <<<"$OUT" && pass_msg "(d2) BLOCK: line relayed, label=skipped" || fail_msg "(d2) BLOCK: line: $OUT"
[ "$(grep -c -- '--add-label manual-merge' "$GH_LOG")" = 0 ] && pass_msg "(d2) zero manual-merge label calls" || fail_msg "(d2) manual-merge label applied"
has_line 'LOOP: done' && pass_msg "(d2) no-verdict is not pending" || fail_msg "(d2) trailer wrong: $OUT"
grep -q '^gh pr merge' "$GH_LOG" && fail_msg "(d2) gh pr merge called" || pass_msg "(d2) no gh pr merge"
[ -e "$PROJ/.claude/scratch/merge-loop/42.deferred" ] && fail_msg "(d2) no-verdict wrote 42.deferred" || pass_msg "(d2) no-verdict never touches the deferral counter"
_gq="$(bash "$ROOT/scripts/fullsend-merge-loop.sh" --help)" && grep -q no-verdict <<<"$_gq" && pass_msg "(d2) merge-loop --help lists no-verdict" || fail_msg "(d2) merge-loop --help lacks no-verdict"
_gq="$(bash "$ROOT/scripts/fullsend-gate.sh" --help)" && grep -q no-verdict <<<"$_gq" && pass_msg "(d2) gate --help lists no-verdict" || fail_msg "(d2) gate --help lacks no-verdict"

# ---------------------------------------------------------------------------
# seed_label <marker-assoc|none> <labeled-at> [<createdAt> <verdict>]... — issue 7
# carries manual-merge; its loop marker comment is dated 10:00, the evaluations sit
# on PR 42. Times are HH:MM. SEED_EOL is the evaluation bodies' line ending.
seed_label() {
  local assoc="$1" at="$2" d=2026-01-01T; shift 2
  local eol="${SEED_EOL:-$'\n'}" evals='[]'
  reset_gate
  echo block-label > "$FAKE_GATE_DIR/7"
  echo manual-merge > "$FAKE_GATE_DIR/labels-7"
  [ "$assoc" = none ] || jq -n --arg a "$assoc" --arg t "${d}10:00:00Z" \
    '{body:"",comments:[{authorAssociation:$a,author:{login:"u"},createdAt:$t,body:"<!-- pipeline:manual-merge-by-loop -->\nnote"}]}' \
    > "$FAKE_GATE_DIR/comments-7"
  jq -n --arg t "$d$at:00Z" --arg u "${d}23:00:00Z" \
    '[{event:"labeled",label:{name:"manual-merge"},created_at:$t},{event:"labeled",label:{name:"pr-open"},created_at:$u}]' \
    > "$FAKE_GATE_DIR/events-7"
  while [ "$#" -gt 1 ]; do
    evals=$(jq -c --arg t "$d$1:00Z" --arg b "## Evaluation$eol$eol**Verdict:** $2$eol" \
      '. + [{authorAssociation:"OWNER",author:{login:"u"},createdAt:$t,body:$b}]' <<<"$evals")
    shift 2
  done
  jq -n --argjson c "$evals" '{body:"",comments:$c}' > "$FAKE_GATE_DIR/comments-42"
}
# expect_cleared <tag> — label removed once before the merge, then merged.
expect_cleared() {
  local m n
  m=$(grep -n '^gh pr merge 42 ' "$GH_LOG" | head -1 | cut -d: -f1)
  # Stop at the merge: finalize-issue-labels.sh strips the label again afterwards.
  n=$(head -n "${m:-0}" "$GH_LOG" | grep -c '^gh issue edit 7 .*--remove-label manual-merge')
  [ "$n" = 1 ] && pass_msg "$1 label removed exactly once before the merge" || fail_msg "$1 pre-merge label removals=$n (merge line ${m:-none})"
  grep -qxF 'CLEAR: issue=#7 pr=#42 label=cleared reason=approved' <<<"$ERR" && pass_msg "$1 CLEAR: label=cleared reason=approved" || fail_msg "$1 CLEAR line wrong: $ERR"
  has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && pass_msg "$1 outcome=merged" || fail_msg "$1 not merged: $OUT"
}
# expect_kept <tag> <reason> — label untouched, still block-label.
expect_kept() {
  grep -q -- '--remove-label' "$GH_LOG" && fail_msg "$1 label removed" || pass_msg "$1 no --remove-label call"
  grep -qxF "CLEAR: issue=#7 pr=#42 label=kept reason=$2" <<<"$ERR" && pass_msg "$1 CLEAR: label=kept reason=$2" || fail_msg "$1 CLEAR line wrong: $ERR"
  has_line 'LOOP: issue=#7 pr=#42 outcome=block-label' && pass_msg "$1 outcome=block-label" || fail_msg "$1 outcome wrong: $OUT"
}

scenario "(m1) loop-applied label + newer Approved evaluation: label cleared, merged"
seed_label OWNER 09:00 09:00 Flagged 11:00 Approved
run 7
rc0 "(m1)"; expect_cleared "(m1)"

scenario "(m2) no marker: an operator's label is kept"
seed_label none 09:00 11:00 Approved
run 7
expect_kept "(m2)" no-marker

scenario "(m3) label re-applied after the marker: kept"
seed_label OWNER 11:00 12:00 Approved
run 7
expect_kept "(m3)" relabeled

scenario "(m4) latest evaluation newer than the marker is not Approved: kept"
seed_label OWNER 09:00 11:00 Approved 12:00 Flagged
run 7
expect_kept "(m4 re-flagged)" no-approved-eval
seed_label OWNER 09:00 09:00 Approved
run 7
expect_kept "(m4 stale Approved)" no-approved-eval

scenario "(m5) marker from an untrusted author: kept"
seed_label NONE 09:00 11:00 Approved
run 7
expect_kept "(m5)" no-marker

scenario "(m6) MANUAL_MERGE=1: the label is never cleared"
seed_label OWNER 09:00 09:00 Flagged 11:00 Approved
MANUAL_MERGE=1 run 7
grep -q -- '--remove-label' "$GH_LOG" && fail_msg "(m6) label removed" || pass_msg "(m6) no --remove-label call"

scenario "(m7) CRLF evaluation body: cleared like (m1)"
SEED_EOL=$'\r\n' seed_label OWNER 09:00 09:00 Flagged 11:00 Approved
run 7
rc0 "(m7)"; expect_cleared "(m7)"

# ---------------------------------------------------------------------------
scenario "(g) failed check: exactly one rerun of the run id, then block-ci"
reset_gate
echo block-ci > "$FAKE_GATE_DIR/7"
export GH_CHECKS_42='[{"state":"FAILURE","link":"https://github.com/o/r/actions/runs/555/job/9"}]'
PIPELINE_MERGE_LOOP_CI_RERUN=1 run 7
rc0 "(g)"
[ "$(grep -cE '^gh run rerun 555( |$).*--failed' "$GH_LOG")" = 1 ] \
  && pass_msg "(g) exactly one gh run rerun 555 --failed" || fail_msg "(g) rerun calls wrong: $(grep 'run rerun' "$GH_LOG")"
grep -q 'run rerun 9' "$GH_LOG" && fail_msg "(g) reran the job id" || pass_msg "(g) never reruns the trailing job id"
has_line 'LOOP: issue=#7 pr=#42 outcome=block-ci' && pass_msg "(g) outcome=block-ci" || fail_msg "(g) outcome wrong: $OUT"
grep -q -- '--add-label' "$GH_LOG" && fail_msg "(g) a label was applied on block-ci" || pass_msg "(g) no --add-label call"
unset GH_CHECKS_42

# ---------------------------------------------------------------------------
scenario "(i) first watch sees no checks: re-watch once checks register, then merged"
reset_gate
echo block-ci > "$FAKE_GATE_DIR/7"
export FAKE_REBASE_42=done GH_ROLLUP_42='{"statusCheckRollup":[{"name":"t"}]}' GH_WATCH_FLIP=1 GH_WATCH_NOCHECKS_FIRST=1
run 7
rc0 "(i)"
has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && pass_msg "(i) outcome=merged" || fail_msg "(i) not merged: $OUT"
[ "$(grep -c '^gh pr checks 42 .*--watch' "$GH_LOG")" = 2 ] && pass_msg "(i) exactly two watches (empty one not counted)" || fail_msg "(i) watch count != 2: $(grep -c '^gh pr checks 42 .*--watch' "$GH_LOG")"
unset FAKE_REBASE_42 GH_ROLLUP_42 GH_WATCH_FLIP GH_WATCH_NOCHECKS_FIRST

# ---------------------------------------------------------------------------
scenario "(w) checks not yet registered: the loop polls registration before the one --watch (#1709)"
reset_gate
export FAKE_REBASE_42=done GH_CHECKS_UNREG_42=2
run 7
rc0 "(w)"
has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && pass_msg "(w) outcome=merged" || fail_msg "(w) not merged: $OUT"
REG_READS=$(awk '/^gh pr checks 42 .*--watch/ { exit } /^gh pr checks 42 .*--json name/ { c++ } END { print c + 0 }' "$GH_LOG")
[ "$REG_READS" -ge 3 ] && pass_msg "(w) $REG_READS registration reads precede the first watch" || fail_msg "(w) registration reads before the first watch=$REG_READS (want >= 3)"
[ "$(grep -c '^gh pr checks 42 .*--watch' "$GH_LOG")" = 1 ] && pass_msg "(w) exactly one watch" || fail_msg "(w) watch count != 1: $(grep -c '^gh pr checks 42 .*--watch' "$GH_LOG")"
grep -qx 'CHECKS=registered count=1 reads=3' <<<"$ERR" && pass_msg "(w) stderr relays CHECKS=registered ... reads=3" || fail_msg "(w) CHECKS= line missing: $ERR"
unset FAKE_REBASE_42 GH_CHECKS_UNREG_42

# ---------------------------------------------------------------------------
scenario "(v) completed watch, rollup lags: block-ci twice then green => merged, one watch"
reset_gate
printf '%s\n' block-ci block-ci green > "$FAKE_GATE_DIR/7.seq"
export FAKE_REBASE_42=done
run 7
rc0 "(v)"
has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && pass_msg "(v) outcome=merged" || fail_msg "(v) not merged: $OUT"
[ "$(grep -c '^gh pr checks 42 .*--watch' "$GH_LOG")" = 1 ] && pass_msg "(v) exactly one watch (settle reads spend no wait)" || fail_msg "(v) watch count != 1: $(grep -c '^gh pr checks 42 .*--watch' "$GH_LOG")"
unset FAKE_REBASE_42

# ---------------------------------------------------------------------------
scenario "(vi) rollup unchanged from pre-push snapshot twice, then changed: watch starts only after the change"
reset_gate
echo block-ci > "$FAKE_GATE_DIR/7"
export FAKE_REBASE_42=done GH_WATCH_FLIP=1
{
  for _ in 1 2 3; do echo '{"statusCheckRollup":[{"name":"t","status":"COMPLETED","detailsUrl":"u/1"}]}'; done
  echo '{"statusCheckRollup":[{"name":"t","status":"QUEUED","detailsUrl":"u/2"}]}'
} > "$FAKE_GATE_DIR/rollup-42.seq"
run 7
rc0 "(vi)"
has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && pass_msg "(vi) outcome=merged" || fail_msg "(vi) not merged: $OUT"
RB_READS=$(awk '/^gh pr checks 42 .*--watch/ { exit } /^gh pr view 42 .*statusCheckRollup/ { c++ } END { print c + 0 }' "$GH_LOG")
[ "$RB_READS" = 4 ] && pass_msg "(vi) 4 rollup reads (pre-push + 3 settle) precede the first watch" || fail_msg "(vi) rollup reads before the first watch=$RB_READS (want 4)"
unset FAKE_REBASE_42 GH_WATCH_FLIP

# ---------------------------------------------------------------------------
scenario "(vii) LOOP: log= names a merge-loop scratch file holding the REBASE line"
reset_gate
echo block-ci > "$FAKE_GATE_DIR/7"
export FAKE_REBASE_42=done GH_WATCH_FLIP=1
run 7
rc0 "(vii)"
LOG=$(printf '%s\n' "$OUT" | sed -n 's/^LOOP: log=//p')
case "$LOG" in
  "$PROJ/.claude/scratch/merge-loop/"*.log) pass_msg "(vii) LOOP: log= names a merge-loop scratch .log" ;;
  *) fail_msg "(vii) LOOP: log= path wrong: '${LOG}' out=$OUT" ;;
esac
[ -n "$LOG" ] && [ -f "$LOG" ] && pass_msg "(vii) the log file exists" || fail_msg "(vii) log file missing: '${LOG}'"
[ -n "$LOG" ] && grep -q 'REBASE=done' "$LOG" 2>/dev/null && pass_msg "(vii) the log holds the REBASE=done relay" || fail_msg "(vii) REBASE=done not in log: $(cat "$LOG" 2>/dev/null)"
[ "$(printf '%s\n' "$OUT" | tail -1)" = "LOOP: done" ] && pass_msg "(vii) LOOP: done stays the last line" || fail_msg "(vii) last line not LOOP: done: $OUT"
case "$(printf '%s\n' "$OUT" | tail -2 | head -1)" in
  "LOOP: log="*) pass_msg "(vii) LOOP: log= immediately precedes the trailer" ;;
  *) fail_msg "(vii) LOOP: log= not right before the trailer: $OUT" ;;
esac
unset FAKE_REBASE_42 GH_WATCH_FLIP

# ---------------------------------------------------------------------------
DEFER_F="$PROJ/.claude/scratch/merge-loop/42.deferred"
scenario "(ii) block-mergestate settles to green: merged, no label, counter removed"
reset_gate
printf '%s\n' block-mergestate block-mergestate green > "$FAKE_GATE_DIR/7.seq"
mkdir -p "$PROJ/.claude/scratch/merge-loop"; echo 1 > "$DEFER_F"
run 7
rc0 "(ii)"
has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && pass_msg "(ii) outcome=merged" || fail_msg "(ii) not merged: $OUT"
grep -q -- '--add-label manual-merge' "$GH_LOG" && fail_msg "(ii) manual-merge label applied" || pass_msg "(ii) no manual-merge label"
grep -q '^BLOCK:' <<<"$OUT" && fail_msg "(ii) BLOCK: line emitted" || pass_msg "(ii) no BLOCK: line"
[ -e "$DEFER_F" ] && fail_msg "(ii) 42.deferred survives the merge" || pass_msg "(ii) merge removes 42.deferred"

# ---------------------------------------------------------------------------
scenario "(iii) block-mergestate never settles: deferred, counter=1, no label"
reset_gate
echo block-mergestate > "$FAKE_GATE_DIR/7"
run 7
rc0 "(iii)"
has_line 'LOOP: issue=#7 pr=#42 outcome=deferred' && pass_msg "(iii) outcome=deferred" || fail_msg "(iii) not deferred: $OUT"
grep -q -- '--add-label' "$GH_LOG" && fail_msg "(iii) a label was applied" || pass_msg "(iii) no --add-label call"
[ "$(cat "$DEFER_F" 2>/dev/null)" = 1 ] && pass_msg "(iii) 42.deferred reads 1" || fail_msg "(iii) 42.deferred=$(cat "$DEFER_F" 2>/dev/null || echo missing)"
has_line 'LOOP: pending issues=7' && pass_msg "(iii) LOOP: pending issues=7" || fail_msg "(iii) pending trailer wrong: $OUT"

# ---------------------------------------------------------------------------
scenario "(iv) deferral cap reached: routed block-mergestate once"
reset_gate
echo block-mergestate > "$FAKE_GATE_DIR/7"
mkdir -p "$PROJ/.claude/scratch/merge-loop"; echo 3 > "$DEFER_F"
run 7
rc0 "(iv)"
[ "$(grep -c '^gh issue edit 7 .*--add-label manual-merge' "$GH_LOG")" = 1 ] \
  && pass_msg "(iv) exactly one manual-merge label call" || fail_msg "(iv) manual-merge label calls != 1"
has_line 'LOOP: issue=#7 pr=#42 outcome=block-mergestate' && pass_msg "(iv) outcome=block-mergestate" || fail_msg "(iv) outcome wrong: $OUT"
grep -q '^BLOCK: issue=#7 pr=#42 reason=block-mergestate' <<<"$OUT" && pass_msg "(iv) BLOCK: line relayed" || fail_msg "(iv) no BLOCK: line: $OUT"
has_line 'LOOP: done' && pass_msg "(iv) LOOP: done" || fail_msg "(iv) trailer wrong: $OUT"

# ---------------------------------------------------------------------------
# Stacked merge (#1602). seed_stack: a bare origin with an `evolve` commit;
# each worktree gets one distinct commit on top of it => origin/evolve resolves
# and stacking is on (the commit-less scenarios above take the old path).
seed_stack() {
  if [ ! -d "$TMP/origin.git" ]; then
    git init -q --bare "$TMP/origin.git"
    mkdir -p "$TMP/seed"; git_init_sandbox "$TMP/seed"
    git -C "$TMP/seed" checkout -q -b evolve
    echo base > "$TMP/seed/base.txt"; git -C "$TMP/seed" add base.txt
    git -C "$TMP/seed" commit -q -m base
    git -C "$TMP/seed" push -q "$TMP/origin.git" evolve 2>/dev/null
    for spec in 7:a 8:b 9:c; do
      n=${spec%%:*}; x=${spec#*:}; wt="$PROJ/.claude/worktrees/wt-$n-$x"
      git_init_sandbox "$wt"
      git -C "$wt" remote add origin "$TMP/origin.git" 2>/dev/null || true
      git -C "$wt" fetch -q origin 2>/dev/null
      git -C "$wt" checkout -q -B "feature/$x" origin/evolve
      echo "$n" > "$wt/own-$n.txt"; git -C "$wt" add "own-$n.txt"
      git -C "$wt" commit -q -m "own $n"
    done
  fi
  BASE_SHA=$(git -C "$TMP/seed" rev-parse HEAD)
  H42=$(git -C "$PROJ/.claude/worktrees/wt-7-a" rev-parse HEAD)
  H43=$(git -C "$PROJ/.claude/worktrees/wt-8-b" rev-parse HEAD)
  H44=$(git -C "$PROJ/.claude/worktrees/wt-9-c" rev-parse HEAD)
}
first_line() { grep -n -- "$1" "$GH_LOG" | head -1 | cut -d: -f1; }
# stub_sleep_total <watch-slept-file> — sum of the --watch stub's recorded sleeps
# (deterministic: host load only shrinks each recorded sleep, never grows it).
stub_sleep_total() { awk '{s+=$2} END{print s+0}' "$1"; }
no_stack_left() {
  if ls "$PROJ/.claude/scratch/merge-loop/"*.stack >/dev/null 2>&1; then
    fail_msg "$1: .stack record(s) left: $(ls "$PROJ/.claude/scratch/merge-loop/"*.stack)"
  else
    pass_msg "$1: no .stack record left"
  fi
}
export_shared() { export GH_FILES_42='bin/calibctl' GH_FILES_43='bin/calibctl' GH_FILES_44='bin/calibctl'; }

# ---------------------------------------------------------------------------
scenario "(s1) three PRs share a file, all clean: stacked, one blocking wait, merged in order"
reset_gate; seed_stack; export_shared
export FAKE_REBASE_42=done FAKE_REBASE_43=done FAKE_REBASE_44=done GH_WATCH_SLEEP=3
PIPELINE_MERGE_LOOP_CI_WAIT_SECS=5 run 7 8 9
rc0 "(s1)"
has_line 'ORDER: 42 43 44' && pass_msg "(s1) ORDER: 42 43 44" || fail_msg "(s1) ORDER wrong: $OUT"
R42=$(first_line "^rebase pr=42 onto=$BASE_SHA from=-$"); R43=$(first_line "^rebase pr=43 onto=$H42 from=-$"); R44=$(first_line "^rebase pr=44 onto=$H43 from=-$")
if [ -n "$R42" ] && [ -n "$R43" ] && [ -n "$R44" ] && [ "$R42" -lt "$R43" ] && [ "$R43" -lt "$R44" ]; then
  pass_msg "(s1) stacked: 42 onto origin/evolve, 43 onto 42's head, 44 onto 43's head"
else
  fail_msg "(s1) stacked rebase lines wrong: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
fi
LASTRB=$(grep -n '^rebase ' "$GH_LOG" | tail -1 | cut -d: -f1); FW=$(first_line ' --watch')
[ -n "$LASTRB" ] && [ -n "$FW" ] && [ "$LASTRB" -lt "$FW" ] && pass_msg "(s1) every rebase push precedes the first --watch" || fail_msg "(s1) a rebase follows a watch (last rebase=${LASTRB:-none} first watch=${FW:-none})"
grep -qxF "STACK: pr=#43 onto=$H42" <<<"$ERR" && pass_msg "(s1) stderr STACK: pr=#43 onto=<42-head>" || fail_msg "(s1) STACK line missing: $ERR"
[ "$(grep -c ' --watch' "$GH_LOG")" = 3 ] && pass_msg "(s1) three watches" || fail_msg "(s1) watch count=$(grep -c ' --watch' "$GH_LOG")"
[ "$(awk '$2 >= 2' "$TMP/watch-slept" | wc -l | tr -d ' ')" = 1 ] && pass_msg "(s1) exactly one watch blocks for the full sleep" || fail_msg "(s1) blocking watches: $(tr '\n' ';' < "$TMP/watch-slept")"
SLEPT=$(stub_sleep_total "$TMP/watch-slept"); [ "$SLEPT" -lt 6 ] && pass_msg "(s1) stub sleeps total ${SLEPT}s < two full sleeps" || fail_msg "(s1) stub sleeps total ${SLEPT}s >= 6 (serial waits): $(tr '\n' ';' < "$TMP/watch-slept")"
# Negative control: a serial loop (each watch waits its full sleep) must total >= 6.
printf '%s\n' '42 3' '43 3' '44 3' > "$TMP/serial-slept-1702"
[ "$(stub_sleep_total "$TMP/serial-slept-1702")" -ge 6 ] 2>/dev/null && pass_msg "(s1) negative control: serial waits total >= 6" || fail_msg "(s1) negative control: serial fixture total=$(stub_sleep_total "$TMP/serial-slept-1702" 2>&1)"
rm -f "$TMP/serial-slept-1702"
L7=$(printf '%s\n' "$OUT" | grep -nx 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' | cut -d: -f1)
L8=$(printf '%s\n' "$OUT" | grep -nx 'LOOP: issue=#8 pr=#43 outcome=merged sha=abc43' | cut -d: -f1)
L9=$(printf '%s\n' "$OUT" | grep -nx 'LOOP: issue=#9 pr=#44 outcome=merged sha=abc44' | cut -d: -f1)
[ -n "$L7" ] && [ -n "$L8" ] && [ -n "$L9" ] && [ "$L7" -lt "$L8" ] && [ "$L8" -lt "$L9" ] && pass_msg "(s1) three merged LOOP lines in ORDER" || fail_msg "(s1) merged lines wrong: $OUT"
has_line 'LOOP: done' && pass_msg "(s1) LOOP: done" || fail_msg "(s1) trailer wrong: $OUT"
no_stack_left "(s1)"
unset FAKE_REBASE_42 FAKE_REBASE_43 FAKE_REBASE_44 GH_WATCH_SLEEP

# ---------------------------------------------------------------------------
scenario "(s2) middle member conflicts: needs-fix, the third stacks onto the first"
reset_gate; seed_stack; export_shared
export FAKE_REBASE_42=done FAKE_REBASE_43='conflict FILES=bin/calibctl HEAD=x' FAKE_REBASE_44=done
run 7 8 9
rc0 "(s2)"
has_line 'LOOP: issue=#8 pr=#43 outcome=needs-fix files=bin/calibctl head=x attempt=1' && pass_msg "(s2) #8 needs-fix" || fail_msg "(s2) needs-fix line wrong: $OUT"
grep -qx "rebase pr=44 onto=$H42 from=-" "$GH_LOG" && pass_msg "(s2) 44 stacks onto 42's head" || fail_msg "(s2) 44 onto wrong: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && has_line 'LOOP: issue=#9 pr=#44 outcome=merged sha=abc44' && pass_msg "(s2) 42 and 44 merged" || fail_msg "(s2) not merged: $OUT"
has_line 'LOOP: pending issues=8' && pass_msg "(s2) LOOP: pending issues=8" || fail_msg "(s2) trailer wrong: $OUT"
no_stack_left "(s2)"
unset FAKE_REBASE_42 FAKE_REBASE_43 FAKE_REBASE_44

# ---------------------------------------------------------------------------
scenario "(s3) middle member block-ci after a push: the third is un-stacked and deferred"
reset_gate; seed_stack; export_shared
echo block-ci > "$FAKE_GATE_DIR/8"
export FAKE_REBASE_43=done GH_WATCH_SLEEP=3
PIPELINE_MERGE_LOOP_CI_WAIT_SECS=1 run 7 8 9
rc0 "(s3)"
has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && pass_msg "(s3) 42 merged" || fail_msg "(s3) 42 not merged: $OUT"
has_line 'LOOP: issue=#8 pr=#43 outcome=block-ci' && pass_msg "(s3) 43 block-ci" || fail_msg "(s3) 43 outcome wrong: $OUT"
grep -qx "rebase pr=44 onto=$BASE_SHA from=$H43" "$GH_LOG" && pass_msg "(s3) 44 un-stacked: --onto <base> --from <43-head>" || fail_msg "(s3) no un-stack rebase: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
grep -qxF "UNSTACK: pr=#44 onto=$BASE_SHA from=$H43" <<<"$ERR" && pass_msg "(s3) stderr UNSTACK: pr=#44" || fail_msg "(s3) UNSTACK line missing: $ERR"
has_line 'LOOP: issue=#9 pr=#44 outcome=deferred' && pass_msg "(s3) 44 deferred" || fail_msg "(s3) 44 not deferred: $OUT"
grep -q '^gh pr merge 44' "$GH_LOG" && fail_msg "(s3) gh pr merge 44 called" || pass_msg "(s3) no gh pr merge 44"
has_line 'LOOP: pending issues=8,9' && pass_msg "(s3) LOOP: pending issues=8,9" || fail_msg "(s3) trailer wrong: $OUT"
no_stack_left "(s3)"
unset FAKE_REBASE_43 GH_WATCH_SLEEP

# ---------------------------------------------------------------------------
scenario "(s4) an independent PR (no overlap, skip) is never stacked or pushed"
reset_gate; seed_stack
export GH_FILES_42='x.txt' GH_FILES_43='bin/calibctl' GH_FILES_44='bin/calibctl'
run 7 8 9
rc0 "(s4)"
grep -qx 'rebase pr=42 onto=- from=-' "$GH_LOG" && pass_msg "(s4) 42 takes the independent rebase (onto=-)" || fail_msg "(s4) 42 rebase line wrong: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
grep -q '^gh pr checks 42 .*--watch' "$GH_LOG" && fail_msg "(s4) watched 42" || pass_msg "(s4) no --watch for 42"
grep -q '^STACK: pr=#42 ' <<<"$ERR" && fail_msg "(s4) 42 stacked" || pass_msg "(s4) no STACK line for 42"
has_line 'LOOP: issue=#7 pr=#42 outcome=merged sha=abc42' && pass_msg "(s4) 42 merged" || fail_msg "(s4) 42 not merged: $OUT"
no_stack_left "(s4)"

# ---------------------------------------------------------------------------
scenario "(s5) wall exhausted: the first member defers, its successors are un-stacked"
reset_gate; seed_stack; export_shared
export FAKE_REBASE_42=done FAKE_REBASE_43=done FAKE_REBASE_44=done
PIPELINE_MERGE_LOOP_WALL_SECS=0 run 7 8 9
rc0 "(s5)"
has_line 'LOOP: issue=#7 pr=#42 outcome=deferred' && pass_msg "(s5) 42 deferred" || fail_msg "(s5) 42 not deferred: $OUT"
grep -qx "rebase pr=43 onto=$BASE_SHA from=$H42" "$GH_LOG" && pass_msg "(s5) 43 un-stacked from 42's head" || fail_msg "(s5) 43 un-stack missing: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
grep -qx "rebase pr=44 onto=$BASE_SHA from=$H43" "$GH_LOG" && pass_msg "(s5) 44 un-stacked from 43's head" || fail_msg "(s5) 44 un-stack missing: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
grep -q '^UNSTACK: pr=#43 ' <<<"$ERR" && grep -q '^UNSTACK: pr=#44 ' <<<"$ERR" && pass_msg "(s5) stderr UNSTACK for 43 and 44" || fail_msg "(s5) UNSTACK lines missing: $ERR"
has_line 'LOOP: issue=#8 pr=#43 outcome=deferred' && has_line 'LOOP: issue=#9 pr=#44 outcome=deferred' && pass_msg "(s5) 43 and 44 deferred" || fail_msg "(s5) not deferred: $OUT"
grep -q '^gh pr merge' "$GH_LOG" && fail_msg "(s5) gh pr merge called" || pass_msg "(s5) no gh pr merge"
no_stack_left "(s5)"
unset FAKE_REBASE_42 FAKE_REBASE_43 FAKE_REBASE_44

# ---------------------------------------------------------------------------
# plain <P> — P took the rebase that finds its own base, and no --onto.
plain() {
  [ "$(grep "^rebase pr=$1 " "$GH_LOG")" = "rebase pr=$1 onto=- from=-" ] && ! grep -q "^STACK: pr=#$1 " <<<"$ERR"
}
scenario "(s6) a PR into next and one into the base branch share a file: neither is stacked"
reset_gate; seed_stack; export_shared; export GH_FILES_44=''
export GH_BASE_42=next FAKE_REBASE_42=done FAKE_REBASE_43=done
run 7 8
rc0 "(s6)"
plain 42 && pass_msg "(s6) 42 (next) finds its own base" || fail_msg "(s6) 42 rebase wrong: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
plain 43 && pass_msg "(s6) 43 (base) is not put on 42's head" || fail_msg "(s6) 43 rebase wrong: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
no_stack_left "(s6)"

scenario "(s7) two PRs into the base branch and one into next share a file: only the two are stacked"
reset_gate; seed_stack; export_shared
unset GH_BASE_42; export GH_BASE_43=next FAKE_REBASE_44=done
run 7 8 9
rc0 "(s7)"
grep -qx "rebase pr=42 onto=$BASE_SHA from=-" "$GH_LOG" && grep -qx "rebase pr=44 onto=$H42 from=-" "$GH_LOG" && pass_msg "(s7) 42 onto origin/evolve, 44 onto 42's head" || fail_msg "(s7) stack wrong: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
plain 43 && pass_msg "(s7) 43 (next) finds its own base" || fail_msg "(s7) 43 rebase wrong: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
no_stack_left "(s7)"

scenario "(s8) two PRs into next share a file: neither is put on origin/<base>"
reset_gate; seed_stack; export_shared
export GH_BASE_42=next
run 7 8
rc0 "(s8)"
plain 42 && plain 43 && pass_msg "(s8) both find their own base" || fail_msg "(s8) rebase wrong: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"

scenario "(s9) the target cannot be read: the worktree's record decides, without one the base branch"
reset_gate; seed_stack; export_shared
export GH_BASE_42='' GH_BASE_43='' GH_BASE_44=''
REC="$PROJ/.claude/worktrees/wt-7-a/.claude"; mkdir -p "$REC"; echo next > "$REC/base-branch"
run 7 8 9
rc0 "(s9)"
plain 42 && pass_msg "(s9) 42 (recorded next) finds its own base" || fail_msg "(s9) 42 rebase wrong: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
grep -qx "rebase pr=44 onto=$H43 from=-" "$GH_LOG" && pass_msg "(s9) 43 and 44 are stacked as before" || fail_msg "(s9) stack wrong: $(grep '^rebase' "$GH_LOG" | tr '\n' ';')"
rm -f "$REC/base-branch"
unset GH_BASE_42 GH_BASE_43 GH_BASE_44 FAKE_REBASE_42 FAKE_REBASE_43 FAKE_REBASE_44 GH_FILES_42 GH_FILES_43 GH_FILES_44

# ---------------------------------------------------------------------------
scenario "(s10) the real rebase script: the PR into next takes on next's commits and none of the base branch's"
reset_gate; seed_stack; export_shared; export GH_FILES_44='' GH_BASE_42=next
for b in next evolve; do
  git -C "$TMP/seed" checkout -q -B "tip-$b" "$BASE_SHA"
  echo "$b" > "$TMP/seed/$b.txt"; git -C "$TMP/seed" add "$b.txt"
  git -C "$TMP/seed" commit -q -m "later on $b"
  git -C "$TMP/seed" push -q "$TMP/origin.git" "HEAD:$b" 2>/dev/null
done
# The real script refuses a main checkout, so these two become worktrees of a clone.
git clone -q "$TMP/origin.git" "$TMP/clone" 2>/dev/null
for spec in 7:a 8:b; do
  n=${spec%%:*}; x=${spec#*:}; wt="$PROJ/.claude/worktrees/wt-$n-$x"
  git -C "$TMP/clone" fetch -q "$wt" "feature/$x:feature/$x"
  rm -rf "$wt"; git -C "$TMP/clone" worktree add -q "$wt" "feature/$x"
done
cp "$TMP/scripts/fullsend-merge-rebase.sh" "$TMP/fake-rebase.sh"
cp "$ROOT/scripts/fullsend-merge-rebase.sh" "$TMP/scripts/fullsend-merge-rebase.sh"
run 7 8
rc0 "(s10)"
cp "$TMP/fake-rebase.sh" "$TMP/scripts/fullsend-merge-rebase.sh"
GOT=$(git -C "$TMP/origin.git" log --format=%s feature/a 2>/dev/null | tr '\n' ',')
[ "$GOT" = "own 7,later on next,base," ] && pass_msg "(s10) 42 is pushed on top of next alone" || fail_msg "(s10) 42's history: ${GOT:-not pushed}"
GOT=$(git -C "$TMP/origin.git" log --format=%s feature/b 2>/dev/null | tr '\n' ',')
[ "$GOT" = "own 8,later on evolve,base," ] && pass_msg "(s10) 43 is pushed on top of the base branch alone" || fail_msg "(s10) 43's history: ${GOT:-not pushed}"
unset GH_BASE_42 GH_FILES_42 GH_FILES_43 GH_FILES_44

# ---------------------------------------------------------------------------
scenario "(p) prose/config pins: repeated-needs-fix rule + DEFER_MAX example"
GATE_MD="$ROOT/skills/fullsend/references/auto-merge-gate.md"
grep -qF 'repeating its previous' "$GATE_MD" && fail_msg "(p) stale repeated files= rule still present" || pass_msg "(p) stale repeated files= rule gone"
grep -qF 'repeat=same-head' "$GATE_MD" && pass_msg "(p) Re-entry names repeat=same-head" || fail_msg "(p) repeat=same-head missing"
grep -qF 'PIPELINE_REBASE_FIX_MAX' "$GATE_MD" && pass_msg "(p) Re-entry names PIPELINE_REBASE_FIX_MAX" || fail_msg "(p) PIPELINE_REBASE_FIX_MAX missing"
grep -qF 'A second `needs-fix` for the same issue' "$GATE_MD" && fail_msg "(p) stale second-needs-fix rule still present" || pass_msg "(p) stale second-needs-fix rule gone"
grep -qF 'except `block-ci` (handed back) and `block-mergestate`/`block-mergeable`' "$GATE_MD" && pass_msg "(p) block-* routing names the settled merge-state tokens" || fail_msg "(p) block-* routing omits block-mergestate/block-mergeable"
grep -qF 'reason** except `block-ci`, the loop calls' "$GATE_MD" && fail_msg "(p) stale block-ci-only routing wording still present" || pass_msg "(p) stale block-ci-only routing wording gone"
grep -qF 'reason=dirty' "$GATE_MD" && pass_msg "(p) Re-entry names the reason=dirty token" || fail_msg "(p) reason=dirty token missing from Re-entry"
grep -qF 'LOOP: log=<path>' "$GATE_MD" && pass_msg "(p) LOOP text block names LOOP: log=<path>" || fail_msg "(p) LOOP: log=<path> missing from the LOOP text block"
grep -qE '^#PIPELINE_MERGE_LOOP_DEFER_MAX="3"' "$ROOT/pipeline.config.example" && pass_msg "(p) pipeline.config.example carries DEFER_MAX" || fail_msg "(p) DEFER_MAX example line missing"
grep -qE '^#PIPELINE_REBASE_FIX_MAX="3"' "$ROOT/pipeline.config.example" && pass_msg "(p) pipeline.config.example carries REBASE_FIX_MAX" || fail_msg "(p) REBASE_FIX_MAX example line missing"

echo ""
echo "  PASS: $PASS   FAIL: $FAIL"
[ "$FAIL" -eq 0 ]
