# project.sh — helpers for tests/test-next-gate.sh, which provides T, NEXT, FIX and the
# next_* helpers. Issue N has pull request N0: 7 has 70, 8 has 80.

# The plugin with a stub for the lock and a core that leaves a mark when it is called.
# on-core and after-core are what happens on GitHub just before and just after it.
PLUG="$T/plugin"; cp -a "$NEXT" "$PLUG"; S="$PLUG/scripts"
cp "$FIX/next-lock-stub.sh" "$S/next-lock.sh"
sed -i 's/^auto_merge_should_fire() {$/shipped_core() {/' "$S/_auto-merge-gate-core.sh"
cat >> "$S/_auto-merge-gate-core.sh" <<'CORE'
auto_merge_should_fire() {
  local rc
  echo "$1 $2" >> "$GATE_CASE/core.log"
  [ ! -f "$GATE_CASE/on-core" ] || D="$GATE_CASE" bash "$GATE_CASE/on-core" >&2
  shipped_core "$@"; rc=$?
  [ ! -f "$GATE_CASE/after-core" ] || D="$GATE_CASE" bash "$GATE_CASE/after-core" >&2
  return $rc
}
CORE

# gate_project <name>: sets D (case folder), P (project) and W (issue 7's worktree). Issue
# 7 is ready to merge; a case breaks one thing.
gate_project() {
  D="$T/$1"; P="$D/project"
  next_repo "$D"; next_gh_stub "$D"
  # The pull request's head is the branch on origin, unless a line of head-N says otherwise:
  # read by read a commit, `fork`, `unsaid` for a fork or not, or `fail` for a call that prints it and fails.
  mv "$D/bin/gh" "$D/bin/gh-rules"; cp "$FIX/gh-head.sh" "$D/bin/gh"; chmod +x "$D/bin/gh"
  # `sleep` is logged and not waited for; on-sleep is what happens in the meantime.
  { echo '#!/bin/bash'; printf 'D=%q\n' "$D"; echo 'echo "$1" >> "$D/sleep.log"; [ ! -f "$D/on-sleep" ] || . "$D/on-sleep"'; } > "$D/bin/sleep"
  chmod +x "$D/bin/sleep"
  config
  mkdir -p "$P/.claude"; echo '*' > "$P/.claude/.gitignore"
  ready 7; W="$P/.claude/worktrees/wt-7-x"
}
# config [line...]: the main checkout's pipeline.config, with these lines added.
config() {
  printf '%s\n' 'PIPELINE_REPO="acme/app"' 'PIPELINE_BASE_BRANCH="staging"' \
    'PIPELINE_WORKTREE_PREFIX="wt"' "$@" > "$P/pipeline.config"
}
# ready <issue>: a worktree with one pushed commit, and everything about it green.
ready() {
  local n="$1" w="$P/.claude/worktrees/wt-$1-x"
  git -C "$P" worktree add -q "$w" -b "feature/issue-$n" staging
  echo "$n" > "$w/file-$n.txt"; git -C "$w" add "file-$n.txt"
  git -C "$w" commit -qm "feat: issue $n" && git -C "$w" push -q -u origin HEAD
  next_gh_rule "$D" "issue view $n *--json state *" 0 '{"state":"OPEN"}'
  next_gh_rule "$D" "issue view $n *--json labels *" 0 '{"labels":[{"name":"pr-open"}]}'
  next_gh_rule "$D" "pr list *--head feature/issue-$n *" 0 "[{\"number\":${n}0}]"
  next_gh_rule "$D" "api repos/acme/app/pulls/${n}0/files *" 0 "[{\"status\":\"added\",\"filename\":\"file-$n.txt\"}]"
  next_gh_rule "$D" "pr view ${n}0 *--json files *" 0 "{\"files\":[{\"path\":\"file-$n.txt\"}]}"
  next_gh_rule "$D" "pr view ${n}0 *--json title *" 0 "{\"title\":\"feat: issue $n\"}"
  next_gh_rule "$D" "pr view ${n}0 *--json baseRefName *" 0 '{"baseRefName":"staging"}'
  lock "$n" 0 "LOCK=ok issue=#$n files=none"
  comments "$n" "OWNER:$(verdict Approved)"
  checks "$n" "$GREEN"
}
GREEN='[{"name":"tests","status":"COMPLETED","conclusion":"SUCCESS"}]'
# check <name> <conclusion, or empty while it runs>: one entry of the check list.
check() {
  jq -cn --arg n "$1" --arg c "$2" '{name: $n, status: (if $c == "" then "IN_PROGRESS" else "COMPLETED" end), conclusion: $c}'
}
# checks <issue> <check list> [merge state]
checks() {
  local rollup='"statusCheckRollup":'"$2" state='"mergeable":"MERGEABLE","mergeStateStatus":"'"${3:-CLEAN}"'"'
  next_gh_rule "$D" "pr view ${1}0 *--json statusCheckRollup*" 0 "{$rollup,$state}"
  next_gh_rule "$D" "pr view ${1}0 *--json mergeable,mergeStateStatus*" 0 "{$state}"
}
verdict() { printf '## PR Evaluation\n\n**Verdict:** %s\n' "$1"; }
# comments <issue> [<association>:<body>]...: the pull request's comments, oldest first.
comments() {
  local n="$1" c list='[]'; shift
  for c in "$@"; do
    list="$(jq -c --arg by "${c%%:*}" --arg b "${c#*:}" '. + [{id: "\(length)\(env.ID)", body: $b, authorAssociation: $by}]' <<<"$list")"
  done
  next_gh_rule "$D" "pr view ${n}0 *--json comments *" 0 "{\"comments\":$list}"
}
# lock <issue> <exit> <output>: what the stub answers.
lock() { printf '%s\n' "$2" "$3" > "$D/lock-$1"; }

# shell [VAR=value...] <script>: run it with bash as a caller would, in CWD (default the
# project), with the plugin's scripts folder as $S. Sets OUT, ERR and RC, and starts the
# logs again. A clean environment keeps the operator's PIPELINE_* out.
shell() {
  local vars=()
  while [[ "$1" =~ ^[A-Z_]+= ]]; do vars+=("$1"); shift; done
  : > "$D/core.log"; : > "$D/lock.log"; : > "$D/sleep.log"; : > "$D/gh.log"
  OUT="$(cd "${CWD:-$P}" && env -i PATH="$D/bin:$PATH" HOME="$HOME" GIT_CONFIG_GLOBAL=/dev/null \
    GIT_CONFIG_SYSTEM=/dev/null S="$S" GATE_CASE="$D" "${vars[@]}" bash -c "$1" 2>"$D/err")"; RC=$?
  ERR="$(cat "$D/err")"
}
# gate [VAR=value...]: one call as the merge scripts make it, for issue 7.
gate() { shell "$@" 'set -uo pipefail; source "$S/auto-merge-gate.sh"; X=$(auto_merge_should_fire 7 70); rc=$?; echo "$X"; exit $rc'; }
# blocked <token>: that token, status 1, a reason on stderr, and the core was not called.
blocked() {
  [ "$OUT" = "$1" ] && [ "$RC" -eq 1 ] && [ ! -s "$D/core.log" ] && [[ "$ERR" == *"[auto-merge-gate] pr=#70 $1: "* ]] \
    || { echo "    got $RC: $OUT / $ERR"; return 1; }
}
# core <token> <status>: the core was called once, and gave that.
core() {
  [ "$OUT" = "$1" ] && [ "$RC" -eq "$2" ] && [ "$(cat "$D/core.log")" = "7 70" ] \
    || { echo "    got $RC: $OUT / $ERR"; return 1; }
}
