#!/bin/bash
# test-next-agent-guard — hooks/next-agent-guard.py in a scratch project (WP5 case 8).
# The commands are in tests/fixtures/next-wp5/cases-guard.psv, one row each, with the
# verdict for a stage agent; each is also run as the owner's session, which is never
# denied. Rows run eight at a time. No command is executed: the hook only reads it.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
TABLE="$REPO_ROOT/tests/fixtures/next-wp5/cases-guard.psv"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
source "$REPO_ROOT/tests/_lib/next-gh.sh"
T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'rm -rf "$T"' EXIT
unset CLAUDE_PLUGIN_ROOT CLAUDE_PROJECT_DIR $(compgen -e | grep '^PIPELINE_' || true)

next_repo "$T"; P="$T/project"
WT="$P/.claude/worktrees/wt-7-a"
{ git -C "$P" worktree add "$WT" -b feature/a origin/staging
  git -C "$P" worktree add "$P/.claude/worktrees/wt-8-b" -b feature/b origin/staging
  git -C "$P" worktree add "$P/.claude/worktrees/wt 9 c" -b feature/c origin/staging
  git -C "$P" worktree add "$T/outside" -b feature/outside origin/staging
  # A worktree on a base branch, as a wrong setup would leave it.
  git -C "$P" worktree add "$P/.claude/worktrees/on-base" -b next origin/staging; } >/dev/null 2>&1
mkdir "$WT/docs"
ln -s "$P" "$P/.claude/worktrees/link-to-main"; ln -s "$WT" "$T/link-to-wt"
printf 'PIPELINE_BASE_BRANCH="staging"\n' > "$P/pipeline.config"

# The input a PreToolUse hook gets from a subagent (seen in Claude Code 2.1.353): cwd is
# the session's folder, and transcript_path is the session's, not the agent's.
SESSION="$T/session"; mkdir -p "$SESSION/subagents"
# agent ID ROLE [LINE]: write the agent's transcript, with LINE as its prompt.
agent() {
  local line="${3-PN-DISPATCH v=1 role=$2 issue=7 attempt=1 task=implement worktree=$WT branch=feature/a base=staging model=opus effort=high reason=default}"
  jq -cn --arg p "$line"$'\nDo the work.' '{type:"user", message:{role:"user", content:$p}}' \
    > "$SESSION/subagents/agent-$1.jsonl"
}
# queued ID: put before the prompt what the harness writes there when messages were queued
# in the session that called the agent (seen in Claude Code 2.1.353). The decoys do not count.
queued() {
  local file="$SESSION/subagents/agent-$1.jsonl"
  { jq -cn '{type:"attachment", attachment:{type:"queued_command", isMeta:true, prompt:"PN-DISPATCH v=1 role=executor issue=8"}}'
    jq -cn '{type:"user", isMeta:true, message:{role:"user", content:"PN-DISPATCH v=1 role=executor issue=8"}}'
    cat "$file"; } > "$file.new" && mv "$file.new" "$file"
}
agent a1 executor; agent e1 pr-eval
# guard TYPE ID COMMAND [CWD] [PLUGIN]: sets OUT and RC. An empty TYPE is the owner.
guard() {
  local event
  event="$(jq -cn --arg t "$1" --arg i "$2" --arg c "$3" --arg d "${4:-$P}" --arg s "$SESSION.jsonl" \
    '{session_id:"s", transcript_path:$s, cwd:$d, hook_event_name:"PreToolUse", tool_name:"Bash",
      tool_input:{command:$c}} + (if $t == "" then {} else {agent_type:$t, agent_id:$i} end)')"
  OUT="$(cd "$P" && CLAUDE_PROJECT_DIR="$P" python3 "${5:-$NEXT}/hooks/next-agent-guard.py" <<<"$event" 2>&1)"; RC=$?
}
passes() { [ "$RC" -eq 0 ] && [ -z "$OUT" ]; }
denies() { [ "$RC" -eq 2 ] && [ "$(wc -l <<<"$OUT")" -eq 1 ] && [[ "$OUT" == "BLOCKED: "*"$1"* ]]; }

# rows GROUP: run the group's rows both ways. BAD_AGENT and BAD_OWNER list the rows
# with another verdict; N counts them.
rows() {
  local group want place text cmd cwd
  N=0; rm -rf "$T/rows"; mkdir "$T/rows"
  while IFS='|' read -r group place want text cmd; do
    [ "$group" = "$1" ] || continue
    N=$((N+1)); cmd="${cmd//@WT@/$WT}"; cmd="${cmd//@MAIN@/$P}"; cmd="${cmd//@TMP@/$T}"; cmd="${cmd//@NL@/$'\n'}"
    case "$place" in main) cwd="$P" ;; wt) cwd="$WT" ;; *) cwd="$P/.claude/worktrees/$place" ;; esac
    {
      guard pipeline-next:executor a1 "$cmd" "$cwd"
      if [ "$want" = deny ]; then denies "$text"; else passes; fi \
        || printf '    [%s] %s -> rc=%s %s\n' "$place" "$cmd" "$RC" "$OUT" > "$T/rows/$N.agent"
      guard "" "" "$cmd" "$cwd"
      passes || printf '    [%s] %s -> rc=%s %s\n' "$place" "$cmd" "$RC" "$OUT" > "$T/rows/$N.owner"
    } &
    [ $((N % 8)) -ne 0 ] || wait
  done < <(grep -v '^#' "$TABLE")
  wait
  BAD_AGENT="$(cat "$T"/rows/*.agent 2>/dev/null)"; BAD_OWNER="$(cat "$T"/rows/*.owner 2>/dev/null)"
}
group() { # ID NAME DESCRIPTION
  rows "$2"; printf '%s' "${BAD_AGENT:+$BAD_AGENT$'\n'}"
  next_check "$1" "$3" '[ $N -gt 0 ] && [ -z "$BAD_AGENT" ]'
  [ "$2" = ordinary ] || { printf '%s' "${BAD_OWNER:+$BAD_OWNER$'\n'}"
    next_check "$1" "the same from the owner's session is not denied: $2" '[ $N -gt 0 ] && [ -z "$BAD_OWNER" ]'; }
}
group WP5-8a outside "a stage agent may not change git state outside the project's worktrees"
group WP5-8b base "a stage agent may not commit or push on the base branch"
group WP5-8c everything "a stage agent may not stage everything"
group WP5-8d lifecycle "a stage agent may not merge, close an issue or change a label"
group WP5-8e ordinary "a stage agent's ordinary work passes"

# --- the project's git hooks ------------------------------------------------------------
skips() { guard pipeline-next:executor a1 "cd $WT && $1"; }
skips 'git commit --no-verify -m x'; next_check ON4-1 "git commit --no-verify is denied, with the right way" 'denies "fix what the hook reports"'
skips 'git commit -n -m x'; next_check ON4-2 "git commit -n is denied" 'denies "fix what the hook reports"'
skips 'git commit -nm x'; next_check ON4-2 "... also joined to another option" 'denies "fix what the hook reports"'
skips 'git commit --no-veri -m x'; next_check ON4-1 "... and the long one cut short, which git takes" 'denies "fix what the hook reports"'
skips 'git commit -m "say -n"'; next_check ON4-3 "a message that says -n passes" passes
skips 'git commit -m "no --no-verify here" -- a.txt'; next_check ON4-3 "... and one that says --no-verify" passes
skips 'git commit -m x --no-edit'; next_check ON4-3 "another option that starts with --no- passes" passes
skips 'git push --no-verify origin HEAD:feature/a'; next_check ON4-4 "git push --no-verify is denied" 'denies "without --no-verify"'
skips 'git push --force-with-lease origin HEAD:feature/a'; next_check ON4-5 "git push --force-with-lease passes" passes
skips 'git push -n origin HEAD:feature/a'; next_check ON4-5 "git push -n, a dry run, passes" passes
guard "" "" "cd $WT && git commit --no-verify -m x"; next_check ON4-5 "the owner's session may" passes

# --- whom it binds ----------------------------------------------------------------------
MERGE='gh pr merge 5 --merge'
for type in general-purpose Explore pipeline:stage-executor my-pipeline-next:executor; do
  guard "$type" h1 "$MERGE"
  next_check WP5-8f "another agent passes: $type" passes
done
guard pipeline-next:acceptance-author a1 "$MERGE"
next_check WP5-8f "every pipeline-next agent is bound" 'denies merge'

# --- a heredoc whose end has the ) of its substitution on the same line -------------------
for end in MSG-1 MSG.1 EOF; do
  guard pipeline-next:executor a1 "git commit -m \"\$(cat <<'$end'"$'\nx\n'"$end)\" && git push origin HEAD:staging" "$WT"
  next_check WP5-8b "a push to the base after a heredoc that ends in $end) is denied" 'denies "never main or staging"'
  guard pipeline-next:executor a1 "git commit -m \"\$(cat <<'$end'"$'\ngit push origin HEAD:staging\n'"$end)\"" "$WT"
  next_check WP5-8e "the same text within it passes" passes
done

# --- the dispatch line ------------------------------------------------------------------
agent n1 executor "Do the work."
guard pipeline-next:executor n1 'git commit -m x' "$WT"
next_check WP5-8g "without a dispatch line a commit in a worktree passes" passes
guard pipeline-next:executor missing 'git commit -m x'
next_check WP5-8g "without a transcript a commit in the main checkout is still denied" 'denies "cd <your worktree>"'
agent x1 executor "PN-DISPATCH v=1 role=executor issue=9 worktree=$P/.claude/worktrees/wt 9 c branch=feature/c base=next model=opus"
guard pipeline-next:executor x1 'git push origin HEAD:next' "$P/.claude/worktrees/wt 9 c"
next_check WP5-8g "the base named on the dispatch line is protected, and a path with spaces is read" 'denies "never main or next or staging"'
guard pipeline-next:executor x1 "cd '$P/.claude/worktrees/wt 9 c' && git add a && git commit -m x"
next_check WP5-8g "a quoted worktree path with spaces passes" passes
queued x1
guard pipeline-next:executor x1 'git push origin HEAD:next' "$P/.claude/worktrees/wt 9 c"
next_check WP5-8g "queued messages before the prompt: the base on the dispatch line is still protected" 'denies "never main or next or staging"'
guard pipeline-next:executor x1 'git commit -m x' "$WT"
next_check WP5-8g "and a commit in another issue's worktree is still denied" 'denies "names no folder"'
guard pipeline-next:executor x1 'git commit -m x' "$P/.claude/worktrees/wt 9 c"
next_check WP5-8g "and one in its own worktree passes" passes

# --- the fix check ----------------------------------------------------------------------
PLUG="$T/plugin with space"; mkdir -p "$PLUG"; cp -a "$NEXT/." "$PLUG/"; rm -f "$PLUG/scripts/next-eval-fix-check.sh"
COMMIT="cd $WT && git commit -m 'fix: typo'"
guard pipeline-next:pr-eval e1 "$COMMIT" "$P" "$PLUG"
next_check WP5-8h "a pr-eval commit passes when the plugin has no fix check" passes
# fix_check OUTPUT [RC]: the stub; it also records its argument and folder.
fix_check() {
  printf '#!/bin/bash\necho "$* $PWD" > %q\nprintf "%%s\\n" %q\nexit %s\n' "$T/called" "$1" "${2:-0}" \
    > "$PLUG/scripts/next-eval-fix-check.sh"
  rm -f "$T/called"; guard pipeline-next:pr-eval e1 "${3:-$COMMIT}" "$P" "$PLUG"
}
fix_check EVALFIX=over
next_check WP5-8h "a pr-eval commit is denied when the fix check prints over" 'denies EVALFIX=over'
next_check WP5-8h "the fix check gets the issue and runs in the worktree" '[ "$(cat "$T/called")" = "7 $WT" ]'
fix_check EVALFIX=locked;    next_check WP5-8h "locked denies" 'denies EVALFIX=locked'
fix_check EVALFIX=none;      next_check WP5-8h "none allows" passes
fix_check EVALFIX=ok;        next_check WP5-8h "ok allows" passes
fix_check EVALFIX=ok 1;      next_check WP5-8h "ok with a non-zero exit denies" 'denies "exit 1"'
fix_check "";                next_check WP5-8h "no output denies" 'denies "fix check"'
agent e2 pr-eval; queued e2; fix_check EVALFIX=ok; guard pipeline-next:pr-eval e2 "$COMMIT" "$P" "$PLUG"
next_check WP5-8h "ok allows with queued messages before the prompt" passes
fix_check EVALFIX=okay;      next_check WP5-8h "any other output denies" 'denies EVALFIX=okay'
fix_check EVALFIX=ok 0 "cd $WT && git add a.txt && git commit -m x"
next_check WP5-8h "a pr-eval commit in the call that stages is denied, for the check cannot see it" 'denies "in the next" && [ ! -e "$T/called" ]'
fix_check EVALFIX=ok 0 "cd $WT && git commit -m x a.txt"
next_check WP5-8h "a pr-eval commit that names files is denied" 'denies "without file names"'
fix_check EVALFIX=ok 0 "cd $WT && git commit -F - << 'EOF' 2>&1"$'\nfix: a\nEOF'
next_check WP5-8h "a pr-eval commit with a heredoc message is not read as naming files" passes
fix_check EVALFIX=over 0 "cd $WT && git add a.txt && git status"
next_check WP5-8h "pr-eval may stage by name; only the commit is checked" 'passes && [ ! -e "$T/called" ]'
fix_check EVALFIX=over; guard pipeline-next:executor a1 "$COMMIT" "$P" "$PLUG"
next_check WP5-8h "an executor's commit is not checked" passes
agent n2 pr-eval "Evaluate."; guard pipeline-next:pr-eval n2 "$COMMIT" "$P" "$PLUG"
next_check WP5-8h "a pr-eval commit without a dispatch line is denied, for the check cannot run" 'denies PN-DISPATCH'

# The guard with the shipped fix check and the shipped lock, on a real commit's files.
next_gh_stub "$T"
shipped() { PATH="$T/bin:$PATH" guard pipeline-next:pr-eval e1 "$COMMIT"; }
printf 'PIPELINE_REPO="acme/app"\nPIPELINE_BASE_BRANCH="staging"\n' > "$P/pipeline.config"
mkdir -p "$P/.claude/scratch/pipeline-next"; echo test > "$WT/test_a.py"
git -C "$WT" add test_a.py; git -C "$WT" commit -qm "test: a"
LOCK="$(cd "$WT" && printf '%s\n' '| Case | Mode | File | Test |' '|---|---|---|---|' '| A1 | regression | test_a.py | a |' \
  | PATH="$T/bin:$PATH" bash "$NEXT/scripts/next-lock.sh" record 7 --cases - 2>/dev/null)"
next_gh_rule "$T" 'issue view 7 --repo acme/app --json body,comments' 0 "$(jq -cn --arg b "$LOCK" \
  '{body:"", comments:[{body:$b, createdAt:"2026-12-01T00:00:00Z", author:{login:"o"}, authorAssociation:"OWNER"}]}')"
shipped
next_check WP5-8h "shipped fix check: denied while the issue file names no dispatch head" 'denies "fix check"'
jq -cn --arg h "$(git -C "$WT" rev-parse HEAD)" '{eval_dispatch_head:$h}' > "$P/.claude/scratch/pipeline-next/issue-7.json"
for f in 1 2 3; do echo x > "$WT/f$f"; git -C "$WT" add "f$f"; done; shipped
next_check WP5-8h "shipped fix check: three staged files pass" passes
echo x > "$WT/f4"; git -C "$WT" add f4; shipped
next_check WP5-8h "shipped fix check: a fourth is denied" 'denies EVALFIX=over'
git -C "$WT" reset -q; echo weaker >> "$WT/test_a.py"; git -C "$WT" add test_a.py; shipped
next_check WP5-8h "shipped fix check: a locked file is denied" 'denies EVALFIX=locked'
git -C "$WT" reset -q --hard

# --- events it cannot read --------------------------------------------------------------
raw() { OUT="$(cd "$P" && CLAUDE_PROJECT_DIR="$P" python3 "$NEXT/hooks/next-agent-guard.py" <<<"$1" 2>&1)"; RC=$?; }
for event in '' '{}' '[]' 'not json' '{"agent_type":"pipeline-next:executor","agent_id":"a1"}' \
  '{"agent_type":"pipeline-next:executor","agent_id":"a1","tool_input":{"command":5}}'; do
  raw "$event"; next_check WP5-8i "exit 0 and silent on: ${event:-no input}" passes
done
guard pipeline-next:executor a1 "echo 'unterminated && gh pr merge 5"
next_check WP5-8i "a command that cannot be parsed passes" passes

# --- the log ----------------------------------------------------------------------------
echo 'PIPELINE_LOGS_ENABLED="true"' >> "$P/pipeline.config"
guard pipeline-next:executor a1 "$MERGE"
next_check - "a denial is logged when the project has logs on" \
  '[ "$(jq -r .hook "$P/.claude/logs/hook-denials.jsonl")" = next-agent-guard ]'

next_done
