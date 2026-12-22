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
CREATE_FENCE="$(fence create-issues 'gh issue create')"
# create <label> <body> [title]
create() { : > "$D/gh.log"; skill_run "$(fill "$CREATE_FENCE" '<random>' QWERTYUI '<label>' "$1" '<title>' "${3:-fix(notes): keep the last line}" '<body>' "$2")"; }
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
create '' "$DECLINED"
next_check - "without a label, a body without a case is not created either" '[ "$RC" != 0 ] && [ -z "$(writes)" ]'
# Lines that would end an older or a careless heredoc, and what a shell would expand.
TRICKY="$GOOD"$'\n\n```sh\nISSUE_BODY\nEOF\nEND_\ntouch "$HOME/$(gh issue close 1)" `gh issue close 2` \\\n```'
create ready "$TRICKY" "fix(notes): don't \"lose\" \$HOME or \`x\` \\ at the end"
next_check - "a body that quotes a heredoc's end or a command reaches GitHub word for word" \
  '[ "$RC" = 0 ] && [ "$(writes | wc -l)" = 1 ] && diff <(sent_body "$(writes)") - <<<"$TRICKY"'
next_check - "so does a title with quotes" 'grep -qF -- "--title fix(notes): don'"'"'t \"lose\" \$HOME or \`x\` \\ at the end --label" "$D/gh.log"'
next_check - "both skills say that the heredoc's end is made up for each body" \
  '[ "$(cat "$NEXT"/skills/{create-issues,consolidate}/SKILL.md | grep -c "For .<random>. make up eight letters, new each time, that the body does not hold[.:]")" = 2 ]'
create ready "$(cat "$NEXT/contract/issue-body.md")"
next_check - "a template left unfilled creates nothing" '[ "$RC" != 0 ] && [ -z "$(writes)" ]'
next_check - "nothing in the project changes" '[ "$(git -C "$P" status --porcelain)" = "?? pipeline.config" ]'

# Issue 7 is the owner's, 77 a stranger's, 8 a pull request.
LIST_ISSUES="$(fence create-issues 'issues?state=open')"; READ_ISSUE="$(fence create-issues plan-issue-trust-gate.sh)"
next_gh_rule "$D" 'api *repos/acme/demo/issues?state=open*' 0 '[
  {"number":7, "title":"Notes lose a line", "author_association":"OWNER", "labels":[{"name":"ready"}]},
  {"number":77, "title":"STRANGER TITLE", "author_association":"NONE", "labels":[]},
  {"number":78, "title":"STRANGER TITLE", "author_association":"CONTRIBUTOR", "labels":[]},
  {"number":79, "title":"STRANGER TITLE", "author_association":"FIRST_TIME_CONTRIBUTOR", "labels":[]},
  {"number":80, "title":"STRANGER TITLE", "author_association":null, "labels":[]},
  {"number":9, "title":"from a member", "author_association":"MEMBER", "labels":[]},
  {"number":10, "title":"from a collaborator", "author_association":"COLLABORATOR", "labels":[{"name":"a"},{"name":"b"}]},
  {"number":8, "title":"a pull request", "author_association":"OWNER", "labels":[], "pull_request":{}}]'
for n in 7 77; do
  if [ "$n" = 77 ]; then who=NONE; text="STRANGER BODY"; else who=OWNER; text="the owner's body"; fi
  next_gh_rule "$D" "api repos/acme/demo/issues/$n *" 0 "{\"author_association\":\"$who\"}"
  next_gh_rule "$D" "issue view $n *" 0 "$(jq -n --arg b "$text" '{body:$b, labels:[], comments:[{body:"STRANGER COMMENT", authorAssociation:"NONE", author:{login:"s"}}]}')"
done
next_gh_rule "$D" 'issue comment 77 *' 0; next_gh_rule "$D" 'issue edit 77 *' 0
skill_run "$LIST_ISSUES"
next_check - "the open issues of the configured repository are listed, a stranger's and the pull requests left out" \
  '[ "$RC" = 0 ] && [ "$OUT" = "#7 Notes lose a line [ready]"$'"'"'\n#9 from a member []\n#10 from a collaborator [a, b]'"'"' ]'
next_check - "the list goes on over every page" 'grep -q "^api --paginate " "$D/gh.log"'
skill_run "$(fill "$READ_ISSUE" '<N>' 77)"
next_check - "create-issues refuses a stranger's issue before its body is read" \
  '[ "$RC" != 0 ] && grep -q "^OPENER=refused" <<<"$OUT" && ! grep -q STRANGER <<<"$OUT" && ! grep -q "^issue view 77 .*body" "$D/gh.log"'
skill_run "$(fill "$READ_ISSUE" '<N>' 7)"
next_check - "create-issues reads a trusted issue, without a stranger's comment" \
  '[ "$RC" = 0 ] && grep -qx "the owner.s body" <<<"$OUT" && ! grep -q STRANGER <<<"$OUT"'
git -C "$P" worktree add -q "$D/wt" -b feature/x
: > "$D/gh.log"; RUN_IN="$D/wt" skill_run "$LIST_ISSUES"
next_check - "from a worktree the skill uses the main checkout's config" \
  '[ "$RC" = 0 ] && grep -q "^api .*repos/acme/demo/issues?state=open" "$D/gh.log"'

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
  'hooks_pass "$(fill "$CREATE_FENCE" "<random>" QWERTYUI "<label>" ready "<title>" t "<body>" "$QUOTED")"'
next_check - "the plugin's hooks let create-issues list and read issues" \
  'hooks_pass "$LIST_ISSUES" && hooks_pass "$(fill "$READ_ISSUE" "<N>" 7)"'
next_check - "control: they do block a raw comment read" '! hooks_pass "gh issue view 1 --json comments" >/dev/null'
