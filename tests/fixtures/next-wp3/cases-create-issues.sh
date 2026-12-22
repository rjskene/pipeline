# cases-create-issues.sh — the create-issues skill. Sourced by tests/test-next-authoring.sh,
# which provides the helpers.
echo "== create-issues"
CREATE="$NEXT/skills/create-issues/SKILL.md"

next_check WP3-2 "create-issues denies Edit, Write and NotebookEdit in the turn that invokes it" \
  '[ "$(front "$CREATE" disallowed-tools | tr -d " " | tr , "\n" | sort | xargs)" = "Edit NotebookEdit Write" ]'
next_check - "create-issues allows none of them, and states read-only as text for the rest of the session" \
  '! grep -qE "\b(Edit|Write|NotebookEdit)\b" <<<"$(front "$CREATE" allowed-tools)" && grep -q "^\*\*Read-only, for the whole session" "$CREATE"'

skill_case create
next_gh_rule "$D" 'issue create *' 0 'https://github.com/acme/demo/issues/41'
next_gh_rule "$D" 'issue list *' 0 '[{"number":7,"title":"t","labels":[]}]'
CREATE_FENCE="$(fence create-issues 'gh issue create')"
# create <label> <body>
create() { : > "$D/gh.log"; skill_run "$(fill "$CREATE_FENCE" '<label>' "$1" '<title>' 'fix(notes): keep the last line' '<body>' "$2")"; }
DECLINED="$(cat "$FIX/body-bug-declined.md")"

create needs-repro "$DECLINED"
next_check WP3-3a "a bug whose reproduction is declined is created with needs-repro and not ready" \
  '[ "$RC" = 0 ] && grep -q "issues/41" <<<"$OUT" && [ "$(writes | wc -l)" = 1 ] && grep -q -- "--repo acme/demo .*--label needs-repro --body-file" "$D/gh.log" && ! grep -qw ready "$D/gh.log"'
next_check - "the created body is the one the skill was given, an apostrophe and all" \
  'diff <(sent_body "$(writes)") "$FIX/body-bug-declined.md"'
create ready "$DECLINED"
next_check WP3-3b "the same body cannot be created as ready" \
  '[ "$RC" != 0 ] && grep -qx "BODY=invalid reason=no-case" <<<"$OUT" && [ -z "$(writes)" ]'
# The label table is what tells the skill which label a declined bug gets.
next_check WP3-3c "the skill's text gives a declined or failed reproduction needs-repro, never ready" \
  'grep -F "declines, or it fails, the issue gets \`needs-repro\`, never \`ready\`" "$CREATE" >/dev/null'

create ready "$GOOD"
next_check - "an accepted issue is created as ready, with every case in its body" \
  '[ "$RC" = 0 ] && grep -q -- "--label ready " "$D/gh.log" && diff <(sent_body "$(writes)") "$FIX/body-good.md"'
create ready "$(cat "$NEXT/contract/issue-body.md")"
next_check - "a template left unfilled creates nothing" '[ "$RC" != 0 ] && [ -z "$(writes)" ]'
next_check - "nothing in the project changes" '[ "$(git -C "$P" status --porcelain)" = "?? pipeline.config" ]'

skill_run "$(fence create-issues 'gh issue list')"
next_check - "the open issues are listed from the configured repository" \
  '[ "$RC" = 0 ] && grep -q "^issue list --repo acme/demo --state open" "$D/gh.log"'
git -C "$P" worktree add -q "$D/wt" -b feature/x
: > "$D/gh.log"; RUN_IN="$D/wt" skill_run "$(fence create-issues 'gh issue list')"
next_check - "from a worktree the skill uses the main checkout's config" \
  '[ "$RC" = 0 ] && grep -q "^issue list --repo acme/demo " "$D/gh.log"'

# The plugin's own hooks see the command first. A body may quote what they block.
QUOTED="$GOOD"$'\n\nIt doesn\'t work: `gh issue view 1 --json comments`, `npm test`, `gh pr create --base main`, "x\nbash tests/test-a.sh'
printf 'PIPELINE_TEST_CMD="npm test"\n' >> "$P/pipeline.config"
# hooks_pass <commands>: every registered PreToolUse hook lets them through.
hooks_pass() {
  local event cmd
  event="$(jq -cn --arg c "$(fill "$1" '${CLAUDE_PLUGIN_ROOT}' "$PLUG")" '{hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$c}}')"
  while IFS= read -r cmd; do
    (cd "$P" && CLAUDE_PROJECT_DIR="$P" CLAUDE_PLUGIN_ROOT="$PLUG" bash -c "$cmd" <<<"$event") >"$D/hook.out" 2>&1 \
      || { echo "    $cmd: $(head -1 "$D/hook.out")"; return 1; }
  done < <(jq -r '.hooks.PreToolUse[].hooks[].command' "$PLUG/hooks/hooks.json")
}
next_check - "the plugin's hooks let the create command through, whatever the body quotes" \
  'hooks_pass "$(fill "$CREATE_FENCE" "<label>" ready "<title>" t "<body>" "$QUOTED")"'
next_check - "control: they do block a raw comment read" '! hooks_pass "gh issue view 1 --json comments" >/dev/null'
next_check - "the plugin's hooks let every command of the repro and consolidate skills through" \
  '(for c in "$READ_FENCE" "$ROLE_FENCE" "$READY_FENCE" "$LIST_FENCE" "$GROUP_FENCE" "$CLOSE_FENCE"; do
      [ -n "$c" ] && hooks_pass "$(fill "$c" "<N>" 12 "<numbers>" "21 22" "<sources>" "21 22" "<body>" "$QUOTED")" || exit 1; done)'
