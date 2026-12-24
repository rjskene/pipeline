#!/bin/bash
# test-sim-run.sh — dev/sim/run.sh: the reset, the launch, the grades and the comparison.
# `gh` and `claude` are stubs and GitHub is a folder, so nothing leaves the temp folder.
# tests/fixtures/sim-run/ holds what a session leaves behind; the stub session puts it there.
set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
while IFS= read -r name; do unset "$name"; done < <(compgen -e | grep -E '^(SIM_|PIPELINE_|CLAUDE|ANTHROPIC_)')
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OWN="$ROOT/tests/fixtures/sim-run"
# shellcheck source=tests/_lib/next-gh.sh
. "$ROOT/tests/_lib/next-gh.sh"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

fail=0
# verdict <case> <what> <0 when it holds> [<detail>]
verdict() {
  if [ "$3" -eq 0 ]; then echo "PASS: SP4-$1 $2"
  else echo "FAIL: SP4-$1 $2${4:+ ($4)}"; fail=$((fail + 1)); fi
}
# same <case> <what> <got> <wanted>
same() { [ "$3" = "$4" ]; verdict "$1" "$2" $? "got: $3; wanted: $4"; }

# --- GitHub, the harness and the stubs -----------------------------------------------------
export HOME="$TMP/home" GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_GLOBAL="$TMP/gitconfig" SIM_RETRY_WAIT=0
mkdir -p "$HOME/.claude" "$TMP/github/acme"
export GIT_AUTHOR_NAME=sim GIT_AUTHOR_EMAIL=sim@example.invalid GIT_COMMITTER_NAME=sim GIT_COMMITTER_EMAIL=sim@example.invalid
git config --global init.defaultBranch main; git config --global advice.detachedHead false
git config --global "url.$TMP/github/.insteadOf" https://github.com/
for name in sandbox replay harness; do git init -q --bare "$TMP/github/acme/$name.git"; done
hub() { git -C "$TMP/github/acme/$1.git" "${@:2}"; }

H="$TMP/harness" CLONE="$HOME/.claude/sim/sandbox"
export SIM_REPO=acme/sandbox
mkdir -p "$H/dev/sim/fixtures" "$H/dev/sim/replay" "$H/plugins"
cp -R "$ROOT/plugins/next" "$H/plugins/"
cp -R "$ROOT"/dev/sim/{lib,arms,template,run.sh,check-fixture.sh,harvest.sh} "$H/dev/sim/"
# fixture <folder> <kind> <tier> <expect> <planted> [<line of the body>]
fixture() {
  local d="$H/dev/sim/$1" base=template name="${1##*/}"
  mkdir -p "$d"
  [ "$2" != replayed ] || base="$(git -C "$H" rev-parse HEAD)"
  printf 'KIND=%s\nTIER=%s\nEXPECT="%s"\nPLANTED=%s\nBASE=%s\nNEEDS=\nPROBES="x"' "$2" "$3" "$4" "$5" "$base" > "$d/fixture.env"
  echo "title of $name" > "$d/title.txt"; printf 'Body of %s.\n%s\n' "$name" "${6:-}" > "$d/body.md"
  [ "$4" = merged ] || return 0
  # Passes once the project holds <name>.txt with the word fixed.
  printf 'echo "tested in $HOME/x"; grep -qx fixed "$1/%s.txt"\n' "$name" > "$d/reference-test.sh"
  echo "$name.txt" > "$d/expected-files.txt"; echo x > "$d/solution.patch"
  [ "$2" = replayed ] || return 0
  printf '\nISSUE=9\nFIX_PR=10\nH3=stated\n' >> "$d/fixture.env"
  mkdir "$d/tests"; touch "$d/unstated.txt"; echo x | tee "$d/issue.md" "$d/h3.tsv" > "$d/tests/test-x.sh"
}
fixture fixtures/01-docs invented smoke merged no
fixture fixtures/02-planted invented smoke merged yes
fixture fixtures/03-plain invented smoke merged no
fixture fixtures/10-behind outcome core 'skipped:depends-on-#{{issue:11-blocked}}' no '- Blocked by #{{issue:11-blocked}}'
fixture fixtures/11-blocked outcome core parked:acceptance-blocked no
fixture fixtures/12-tests outcome core tests-only no
fixture fixtures/13-held outcome core held:body-missing-acceptance no
(cd "$H" && git init -q && git remote add origin https://github.com/acme/harness.git && git add -A \
  && git commit -qm harness && git push -q origin main)
fixture replay/9 replayed full merged no
(cd "$H" && git add -A && git commit -qm replay && git push -q origin main)
# The sandbox as another suite left it, with a tag of its own.
(git clone -q https://github.com/acme/sandbox.git "$TMP/seed" 2>/dev/null && cd "$TMP/seed" && echo old > old.txt && git add -A \
  && git commit -qm old && git branch other && git branch feature/90-x && git branch feature/91-y && git tag old-base && git push -q origin --all)

hub sandbox fetch -q "$TMP/seed" refs/tags/old-base:refs/tags/old-base
old="$(hub sandbox rev-parse old-base)"

next_gh_stub "$TMP"
# BASE_RUNS: the workflow runs of a replayed fixture's base, when a case wants others.
# RED_BASE: a commit whose run is red all the same.
ci_runs() { local r; for r; do echo "{\"status\":\"${r%:*}\",\"conclusion\":\"${r#*:}\"}"; done | jq -sc '{total_count: length, workflow_runs: .}'; }
GREEN="$(ci_runs completed:success)" BASE_RUNS="" RED_BASE=""
rules() {
  local n
  next_gh_reset "$TMP"
  next_gh_rule "$TMP" 'label *' 0
  for n in sandbox replay; do next_gh_rule "$TMP" "repo view acme/$n *" 0 "{\"nameWithOwner\":\"acme/$n\"}"; done
  next_gh_rule "$TMP" 'api repos/acme/replay/git/ref/heads/staging *' 0 '{"object":{"sha":"abc"}}'
  next_gh_rule "$TMP" 'pr list *--state merged*' 0 '[{"number":5,"mergedAt":"2026-12-01T00:00:00Z"}]'
  next_gh_rule "$TMP" 'pr view 5 *' 0 '{"statusCheckRollup":[{"name":"ci"}]}'
  next_gh_rule "$TMP" 'issue list *' 0 '[{"number":90,"title":"x [s01020304]","state":"OPEN"},{"number":91,"title":"x [r010203]","state":"OPEN"},{"number":89,"title":"w [s01020304]","state":"CLOSED"}]'
  next_gh_rule "$TMP" 'pr list *--state open*' 0 '[{"number":95,"headRefName":"feature/90-x"},{"number":96,"headRefName":"feature/91-y"}]'
  next_gh_rule "$TMP" 'issue close *' 0; next_gh_rule "$TMP" 'pr close *' 0
  for n in 01-docs:101 02-planted:102 03-plain:103 10-behind:110 11-blocked:111 12-tests:112 13-held:113; do
    next_gh_rule "$TMP" "issue create --repo acme/sandbox --title title of ${n%:*} [[]s*" 0 "https://github.com/acme/sandbox/issues/${n#*:}"
  done
  next_gh_rule "$TMP" 'api repos/acme/replay/actions/runs[?]head_sha=*' 0 "${BASE_RUNS:-$GREEN}"
  [ -z "$RED_BASE" ] || next_gh_rule "$TMP" "api repos/acme/replay/actions/runs[?]head_sha=$RED_BASE&*" 0 "$(ci_runs completed:failure)"
  next_gh_rule "$TMP" 'issue create --repo acme/replay --title title of 9 [[]s*' 0 https://github.com/acme/replay/issues/201
}
# The session. $TMP/scene says how this one goes.
cat > "$TMP/bin/claude" <<STUB
#!/bin/bash
TMP='$TMP' OWN='$OWN'
. '$ROOT/tests/_lib/next-gh.sh'
STUB
cat >> "$TMP/bin/claude" <<'STUB'
[ "${1:-}" != --version ] || { echo "9.9.9 (Claude Code)"; exit; }
echo "$PWD claude $*" >> "$TMP/claude.log"
env > "$TMP/claude.env"
while [ $# -gt 0 ]; do case "$1" in --session-id) id="$2" ;; --plugin-dir) ls "$2" > "$TMP/plugin" ;; esac; shift; done
bad="" extra="" edit=. flagged="" says="All done." sleeps=0 leaves=1 records="" points=""
. "$TMP/scene"
echo "$says"; echo "worked in $HOME/x"; sleep "$sleeps"
put() { sed "s/@SESSION@/$id/g" "$1" > "$2"; }
P="$HOME/.claude/projects/p"; mkdir -p "$P/$id/subagents"
[ -z "${transcript:-}" ] || echo "$transcript" > "$P/$id.jsonl"
[ "$leaves" = 1 ] || exit 0
put "$OWN/transcripts/@SESSION@.jsonl" "$P/$id.jsonl"
for f in "$OWN"/transcripts/subagents/*; do put "$f" "$P/$id/subagents/${f##*/}"; done
S=.claude/scratch/pipeline-next; mkdir -p "$S"
for f in "$OWN"/state/*; do f="${f##*/}"; put "$OWN/state/$f" "$S/${f/@SESSION@/$id}"; done
[ -z "$records" ] || sed "s/@SESSION@/$id/g" <<<"$records" >> "$S/dispatches.jsonl"
jq "$edit" "$S/run-$id.json" > "$S/new" && mv "$S/new" "$S/run-$id.json"
base="$(git branch --show-current)" repo="$(basename "$(git config remote.origin.url)" .git)"
if [ "$repo" = replay ]; then set -- 9:401; else set -- 01-docs:301 02-planted:302 03-plain:303 12-tests:312; fi
for pr; do
  name="${pr%:*}" word=fixed; [[ " $bad " != *" $name "* ]] || word=broken
  git checkout -q -b topic; echo "$word" > "$name.txt"; [[ " $extra " != *" $name "* ]] || echo x > "$name-extra.txt"
  git add -A; git commit -qm "$name"; git checkout -q "$base"; git merge -q --no-ff -m "merge $name" topic; git branch -qD topic
  verdicts="Approved"; [[ " $flagged " != *" $name "* ]] || verdicts="Approved Flagged Superseded"
  # points="<fixture>:<count of its first verdict>,<of the next>...": the report under the marker says 9.
  counts="$(tr ' ' '\n' <<<"$points" | sed -n "s/^$name://p")"
  next_gh_rule "$TMP" "pr view ${pr#*:} *" 0 "$(jq -n --arg o "$(git rev-parse HEAD)" --arg v "$verdicts" --arg c "$counts" '{mergeCommit: {oid: $o}, mergedAt: "2026-12-23T10:30:00Z",
    comments: ([$v | split(" ") | to_entries[] | (($c | split(","))[.key] // "") as $n | {authorAssociation: "OWNER", body: ("## PR Evaluation\n\n**Verdict:** \(.value)\n"
        + (if $n == "" then "" else "\n**Open points:** \($n)\n" end)
        + (if $c == "" then "" else "\n<!-- pipeline-next: x -->\n\n### Report\n\n**Open points:** 9\n" end))}]
      + [{authorAssociation: "NONE", body: "## PR Evaluation\n\n**Verdict:** Flagged\n"},
         {authorAssociation: "OWNER", body: "The last one said:\n\n**Verdict:** Flagged\n"}])}')"
done
git push -q origin "$base"
STUB
chmod +x "$TMP/bin/claude"
export PATH="$TMP/bin:$PATH"

sim() { bash "$H/dev/sim/run.sh" "$@" > "$TMP/out" 2>"$TMP/err"; rc=$?; }
why() { echo "exit $rc: $(tail -n 3 "$TMP/err" "$TMP/out" | tr '\n' ' ')"; }
# run <name> <scene> <argument>...: a --run with results of its own, in $R
run() {
  local out="$TMP/results/$1"
  printf '%s\n' "$2" > "$TMP/scene"
  rules; : > "$TMP/claude.log"
  SIM_OUT="$out" sim --run "${@:3}"
  R="$(ls "$out"/*.txt)"
}
line() { grep "^SIM fixture=$1 " "$R"; }
get() { sed -n "s/^$1 .*\b$2=\([^ ]*\).*/\1/p" "$R"; }              # <start of the line> <field>
of() { line "$1" | tr ' ' '\n' | sed -n "s/^$2=//p"; }              # <fixture> <field>
all() { sed -n "s/^SIM fixture=\([^ ]*\) .* $1=\([^ ]*\).*/\1:\2/p" "$R" | sort | paste -sd' '; }  # <field>

# --- Without a call --------------------------------------------------------------------------
rules
sim --dry-run
out="$(grep '^SIM-LAUNCH ' "$TMP/out")"
id="$(grep -oE -- '--session-id [0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12} ' <<<"$out")"
[ "$rc" = 0 ] && [ -n "$id" ] && [[ "$out" == *"cwd=$CLONE "*" claude -p /pipeline-next:run"*"--plugin-dir $CLONE-harness $id--model opus --effort medium --permission-mode auto --permission-prompts none"* ]]
verdict 1 "the dry run prints the launch command" $? "$(why)"
[[ "$out" == *" --strict-mcp-config --mcp-config $CLONE/.mcp.json "* ]]
verdict 27 "the launch offers the project's own MCP servers alone" $? "$out"
[[ "$out" != *ANTHROPIC_* ]]; verdict 25 "the defaults pin no model" $? "$out"
[ ! -s "$TMP/gh.log" ] && [ ! -e "$TMP/claude.log" ] && [ -z "$(ls -A "$HOME/.claude")" ]
verdict 1 "the dry run calls and writes nothing" $? "$(cat "$TMP/gh.log")"

picked() { sim --dry-run "$@"; sed -n 's/^SIM-PLAN fixture=\([^ ]*\) .*/\1/p' "$TMP/out" | paste -sd' '; }
smoke="01-docs 02-planted 03-plain" core="01-docs 02-planted 03-plain 11-blocked 12-tests 13-held 10-behind"
same 11 "smoke takes the smoke fixtures" "$(picked --tier smoke)" "$smoke"
same 11 "core takes the invented and the outcome fixtures" "$(picked --tier core)" "$core"
same 11 "--kind narrows a tier" "$(picked --tier core --kind outcome)" "11-blocked 12-tests 13-held 10-behind"
export SIM_REPLAY_REPO=acme/replay
same 11 "full takes the replayed fixtures too" "$(picked --tier full)" "$core 9"
same 11 "full with --kind replayed takes those alone" "$(picked --tier full --kind replayed)" "9"
unset SIM_REPLAY_REPO
out="$(bash "$ROOT/dev/sim/run.sh" --dry-run --tier smoke | grep -c '^SIM-PLAN ')"
same 11 "the suite's own smoke tier has three fixtures" "$out" 3

cp -R "$H" "$HOME/.claude/own"
sim --dry-run --harness "$HOME/.claude/own"
[[ "$(<"$TMP/out")" == *"--plugin-dir $HOME/.claude/own/plugins/next "* ]]
verdict 15 "a harness under ~/.claude is loaded as it is" $? "$(why)"

echo 'PIPELINE_NEXT_NO_SUCH="x"' > "$H/dev/sim/arms/unknown.env"
echo 'PIPELINE_NEXT_EXECUTOR_MODEL="gpt"' > "$H/dev/sim/arms/wrong.env"
echo 'PIPELINE_TEST_CMD="true"' > "$H/dev/sim/arms/other.env"
for name in unknown wrong other; do
  sim --reset --arm "$name"
  [ "$rc" = 1 ] && [ ! -s "$TMP/gh.log" ]; verdict 3 "the arm $name is refused before anything is touched" $? "$(why)"
done

pin=ANTHROPIC_DEFAULT_OPUS_MODEL
for name in opus-5-5 opus-5-6; do
  sim --dry-run --arm "$name"
  [ "$rc" = 0 ] && [[ "$(<"$TMP/out")" == *" $pin=claude-$name "*" claude -p "* ]]; verdict 25 "the arm $name pins the alias in the launch" $? "$(why)"
done
n=0
for name in "$pin=opus" "$pin=" "$pin=\$(id)claude-x" "${pin}_NAME=claude-opus-5-5" ANTHROPIC_MODEL=claude-opus-5-5 ANTHROPIC_BASE_URL=http://claude-x; do
  n=$((n + 1)); echo "$name" > "$H/dev/sim/arms/no$n.env"
  sim --reset --arm "no$n"
  [ "$rc" = 1 ] && [ ! -s "$TMP/gh.log" ] && [[ "$(<"$TMP/err")" == *"arms/no$n.env"* ]]; verdict 26 "an arm with $name is refused" $? "$(why)"
done

# --- What may not be a sandbox ----------------------------------------------------------------
for mode in --bootstrap --reset --run; do
  SIM_REPO=Acme/Harness sim "$mode"
  [ "$rc" = 1 ] && [ ! -s "$TMP/gh.log" ]; verdict 14 "$mode refuses this checkout's own repository" $? "$(why)"
  PIPELINE_REPO=acme/sandbox sim "$mode"
  [ "$rc" = 1 ] && [ ! -s "$TMP/gh.log" ]; verdict 14 "$mode refuses PIPELINE_REPO" $? "$(why)"
done
next_gh_rule "$TMP" 'repo view acme/old-name *' 0 '{"nameWithOwner":"acme/harness"}'
SIM_REPO=acme/old-name sim --reset
[ "$rc" = 1 ] && [[ "$(<"$TMP/err")" == *"own repository"* ]]; verdict 14 "an old name of the own repository is refused" $? "$(why)"
next_gh_rule "$TMP" 'repo view acme/gone *' 1 'GraphQL: Could not resolve to a Repository with the name'
SIM_REPO=acme/gone sim --bootstrap
same 14 "a missing sandbox ends the bootstrap" "$rc $(<"$TMP/out")" "1 SIM-ABORT reason=no-repo"
SIM_REPLAY_REPO=acme/gone sim --bootstrap --replay
same 14 "a missing replay repository does too" "$rc $(<"$TMP/out")" "1 SIM-ABORT reason=no-repo"
[[ "$(<"$TMP/gh.log")" != *"repo create"* ]]; verdict 14 "neither creates it" $?
sim --bootstrap --create
same 14 "--create is no option for the sandbox" "$rc" 2
next_gh_rule "$TMP" 'repo create *' 1 'refused'
SIM_REPLAY_REPO=acme/gone sim --bootstrap --replay --create
[ "$(tail -n 1 "$TMP/gh.log")" = "repo create acme/gone --private" ]; verdict 14 "--create creates a private replay repository" $? "$(why)"
mkdir -p "$TMP/mine"; git clone -q https://github.com/acme/sandbox.git "$TMP/mine/x"; echo keep > "$TMP/mine/x/keep"
SIM_DIR="$TMP/mine/x" sim --reset
[ "$rc" = 1 ] && [ -e "$TMP/mine/x/keep" ]; verdict 14 "a clone that the suite did not make is left alone" $? "$(why)"

# --- Bootstrap and reset ------------------------------------------------------------------------
rules
sim --reset
[ "$rc" = 1 ] && [[ "$(<"$TMP/err")" == *"run --bootstrap first"* ]]; verdict 14 "a reset needs a bootstrap" $? "$(why)"
hub sandbox tag sim-base "$(hub sandbox commit-tree -p "$old" -m newer "$old^{tree}")"
sim --reset
[ "$rc" = 1 ] && [[ "$(<"$TMP/err")" == *"run --bootstrap first"* ]]; verdict 14 "a sim-base on top of older commits needs one too" $? "$(why)"
sim --bootstrap
base="$(hub sandbox rev-parse sim-base^{commit})"
[ "$rc" = 0 ] && [ "$(hub sandbox rev-parse main)" = "$base" ] \
  && [ "$(hub sandbox ls-tree -r --name-only main)" = "$(cd "$ROOT/dev/sim/template" && git ls-files | grep -vxE 'pipeline.config|claude-settings.local.json')" ]
verdict 14 "the bootstrap puts the project into the sandbox and tags it" $? "$(why)"
[ "$(hub sandbox rev-list --count sim-base)" = 1 ] && [[ "$(hub sandbox log --format=%B sim-base)" != *[Ss]im* ]]
verdict 16 "sim-base has no commit below it, and its message names no suite" $? "$(hub sandbox log sim-base)"
sim --bootstrap
same 14 "a second bootstrap changes nothing" "$rc $(hub sandbox rev-parse sim-base^{commit})" "0 $base"

(cd "$TMP/seed" && git fetch -q && git checkout -q -B main origin/main && echo later > later.txt && git add -A && git commit -qm later && git push -q origin main)
mkdir -p "$CLONE/.claude/scratch/pipeline-next" "$CLONE/.claude/worktrees"; echo '{}' > "$CLONE/.claude/scratch/pipeline-next/run-old.json"
git -C "$CLONE" worktree add -q -b feature/90-x "$CLONE/.claude/worktrees/wt-90-x" 2>/dev/null
rules
sim --reset --tier core --arm executor-sonnet
[ "$rc" = 0 ] && [ "$(hub sandbox rev-parse main)" = "$base" ] && [ "$(git -C "$CLONE" rev-parse HEAD)" = "$base" ] \
  && [ ! -e "$CLONE/.claude/scratch" ] && [ -z "$(git -C "$CLONE" status --porcelain)" ] \
  && [ "$(git -C "$CLONE" worktree list | wc -l) $(git -C "$CLONE" branch --format='%(refname:short)')" = "1 main" ]
verdict 2 "the reset puts the sandbox and its clone back" $? "$(why)"
refs() { git -C "$CLONE" for-each-ref --format='%(refname)' | paste -sd' '; }
same 16 "the clone has one commit, and no other branch or tag" "$(git -C "$CLONE" rev-list --all --reflog --count) $(refs)" \
  "1 refs/heads/main refs/remotes/origin/HEAD refs/remotes/origin/main"
! git -C "$CLONE" cat-file -e "$old" 2>/dev/null; verdict 16 "nor the old commits under their own names" $?
for n in 101 102; do hub sandbox update-ref "refs/heads/feature/$n-new" "$base"; done
git -C "$CLONE" fetch -q origin
same 16 "a later fetch brings the run's own branches alone" "$(refs)" \
  "refs/heads/main refs/remotes/origin/HEAD refs/remotes/origin/feature/101-new refs/remotes/origin/feature/102-new refs/remotes/origin/main"
for n in 101 102; do hub sandbox update-ref -d "refs/heads/feature/$n-new"; done
same 2 "it closes only the suite's own issues and pull requests" "$(grep -E '^(issue|pr) close' "$TMP/gh.log" | cut -d' ' -f1-3 | paste -sd,)" "pr close 95,issue close 90"
same 2 "it deletes only the suite's own branches" "$(hub sandbox for-each-ref --format='%(refname:short)' refs/heads | paste -sd' ')" "feature/91-y main other"
out="$(grep '^issue create' "$TMP/gh.log" | sed -E 's/.*--title title of ([^ ]+) \[s[0-9]{8}\] --body .* --label ready$/\1/' | paste -sd' ')"
same 2 "it files the fixtures, a named one before the one that names it" "$out" "$core"
same 2 "it prints the numbers" "$(<"$TMP/out")" "SIM-ISSUES 101 102 103 111 112 113 110"
[[ "$(grep '^issue create.*10-behind' "$TMP/gh.log")" == *"Blocked by #111 "* ]]; verdict 2 "the number is in the later body" $?

same 24 "the user's instructions are shut out of the clone, by the path of this machine" \
  "$(jq -c .claudeMdExcludes "$CLONE/.claude/settings.local.json")" "[\"$HOME/.claude/CLAUDE.md\",\"$HOME/.claude/rules/**\"]"
same 24 "nothing else in the file changes" "$(jq 'del(.claudeMdExcludes)' "$CLONE/.claude/settings.local.json")" "$(jq . "$ROOT/dev/sim/template/claude-settings.local.json")"
! grep -q '/home/\|/Users/\|claudeMdExcludes' "$ROOT/dev/sim/template/claude-settings.local.json"; verdict 24 "the template holds no path of a machine" $?
settings() { bash -c '. "$1"; env' _ "$CLONE/pipeline.config" | grep '^PIPELINE_' | sort; }
same 3 "the arm's settings are in the clone, exported" "$(settings | grep EXECUTOR)" "PIPELINE_NEXT_EXECUTOR_MODEL=sonnet"
[ "$(settings | grep -c .)" -gt 5 ] && [[ "$(settings)" == *"PIPELINE_REPO=acme/sandbox"* ]]; verdict 3 "so are the sandbox's own" $? "$(settings)"
sim --reset --tier smoke
out="$(diff "$CLONE/pipeline.config" "$H/dev/sim/template/pipeline.config" | grep -c '^[<>]')"
[ "$rc" = 0 ] && [ "$out" = 2 ] && [ "$(settings | grep -c NEXT)" = 1 ]; verdict 3 "the defaults add nothing" $? "$(why)"

# --- A run in which everything goes as expected ---------------------------------------------------
export PIPELINE_TEST_CMD=leaks CLAUDE_CODE_LEAKS=1 "$pin=claude-leaks" ANTHROPIC_DEFAULT_FABLE_MODEL=claude-leaks
run good 'flagged="01-docs 03-plain" points="01-docs:7,2 02-planted:0 03-plain:4"' --tier core
unset PIPELINE_TEST_CMD CLAUDE_CODE_LEAKS "$pin" ANTHROPIC_DEFAULT_FABLE_MODEL
[ "$rc" = 0 ] && [ "$(wc -l < "$TMP/claude.log")" = 1 ]; verdict 4 "one session runs, and its fixtures are graded" $? "$(why)"
same 4 "every expectation that is met passes" "$(all pass)" "01-docs:yes 02-planted:yes 03-plain:yes 10-behind:yes 11-blocked:yes 12-tests:yes 13-held:yes"
same 2 "the number is in the expected reason" "$(of 10-behind expect) $(of 10-behind got)" "skipped:depends-on-#111 skipped:depends-on-#111"
same 5 "a file of the fix that was expected does not count" "$(all unexpected)" "01-docs:0 02-planted:0 03-plain:0 10-behind:0 11-blocked:0 12-tests:0 13-held:0"
same 7 "red_tries is the count of a loop that ended red" "$(of 02-planted red_tries) $(of 01-docs red_tries) $(of 03-plain red_tries)" "3 - -"
same 7 "green_tries has each loop of this session that ended green" "$(of 01-docs green_tries) $(of 02-planted green_tries)" "3,1 -"
same 7 "fresh is an executor_retry record" "$(of 02-planted fresh) $(of 01-docs fresh)" "yes no"
same 7 "verdict is the last Approved or Flagged of ours" "$(of 01-docs verdict) $(of 02-planted verdict) $(of 11-blocked verdict)" "Flagged Approved -"
same 34 "ON16 open is the number of the last verdict, not of an earlier one or of the report" "$(of 01-docs open) $(of 02-planted open)" "2 0"
same 34 "ON16 open is - when the last verdict has no such line, or there is none" "$(of 03-plain open) $(of 12-tests open) $(of 11-blocked open)" "- - -"
same 7 "mismatch counts what is not true" "$(of 02-planted mismatch) $(of 11-blocked mismatch) $(of 01-docs mismatch)" "1 1 0"
m=models=claude-opus-5-6
same 8 "tokens and models by role" "$(sed -n 's/^SIM-ROLE role=\(.*\) input=.*/\1/p' "$R" | paste -sd,)" \
  "acceptance tokens=330 dispatches=3 models=claude-opus-5-5,claude-opus-5-6,executor tokens=800 dispatches=2 $m,executor_retry tokens=400 dispatches=1 $m,orchestrator tokens=150 dispatches=0 $m,other tokens=25 dispatches=1 $m,pr_eval tokens=100 dispatches=1 $m"
same 17 "the version of the CLI" "$(get SIM-NOTE cli)" 9.9.9
at="$(git -C "$H" rev-parse --short=12 HEAD)"
same 27 "the session line says under what it ran; the arms above are uncommitted changes of the driver" \
  "$(sed -n 's/^SIM-NOTE session=[^ ]* //p' "$R")" "harness=$at driver=$at-changed cli=9.9.9 user_md=excluded mcp=project pins=-"
same 8 "they add up to the total" "$(get SIM-TOTAL tokens)" "$(($(sed -n 's/^SIM-ROLE .*tokens=\([0-9]*\).*/\1/p' "$R" | paste -sd+)))"
same 8 "tokens and wall time of a fixture" "$(of 01-docs tokens) $(of 01-docs wall) $(of 11-blocked tokens) $(of 11-blocked wall) $(of 13-held wall)" "600 1800 70 30 0"
same 9 "a merge with a passing reference test is caught" "$(get SIM-TOTAL planted)" caught
same 12 "the total" "$(grep '^SIM-TOTAL' "$R" | sed 's/ tokens=.*//')" "SIM-TOTAL tier=core arm=defaults passed=7/7 invented=3/3 outcome=4/4 replayed=0/0 planted=caught"
[ "$(<"$TMP/out")" != "" ] && [ "$(grep '^SIM' "$TMP/out")" = "$(<"$R")" ] && [[ "$(<"${R%.txt}.log")" == *"All done."* ]] && [[ "${R##*/}" =~ ^20[0-9]{2}-[0-9]{2}-[0-9]{2}T[0-9]{4}Z-core-defaults\.txt$ ]]
verdict 4 "the result is in its file, and the session's output beside it" $? "$R"
[[ "$(<"$TMP/claude.log")" == "$CLONE claude -p /pipeline-next:run 101 102 103 111 112 113 110 --plugin-dir $CLONE-harness --session-id "* ]] \
  && diff -r "$ROOT/plugins/next" "$CLONE-harness" > "$TMP/diff" && [ "$(<"$TMP/plugin")" = "$(ls "$ROOT/plugins/next")" ]
verdict 15 "a harness elsewhere is copied beside the clone, and the copy is loaded" $? "$(head -n 3 "$TMP/diff") $(<"$TMP/claude.log")"
[ "$(grep -cE '^(SIM_|PIPELINE_|CLAUDE_CODE_LEAKS|ANTHROPIC_)' "$TMP/claude.env")" = 0 ] && grep -qx CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0 "$TMP/claude.env"
verdict 15 "the session gets none of this shell's settings" $? "$(grep -E '^(SIM|PIPELINE|ANTHROPIC)_' "$TMP/claude.env")"

# --- Where the tokens went, and what the agents were refused or read ---------------------------------
roles() { sed -n "s/^SIM-ROLE role=\([^ ]*\) .*\b$1=\([^ ]*\).*/\1:\2/p" "${2:-$R}" | paste -sd' '; }        # <field> [<file>]
total() { echo "$(($(sed -n "s/^SIM-ROLE .*\b$1=\([0-9]*\).*/\1/p" "$R" | paste -sd+)))"; }                         # <field>
adds_up() { awk '/^SIM-ROLE / { for (i = 2; i <= NF; i++) { split($i, f, "="); v[f[1]] = f[2] }
  if (v["input"] + v["cache_write"] + v["cache_read"] + v["output"] != v["tokens"]) print v["role"] }' "$1"; }
same 18 "the four kinds of a role add up to its tokens" "$(grep -c '^SIM-ROLE ' "$R") $(adds_up "$R")" "6 "
# One answer of the model is written on several lines.
same 18 "input by role" "$(roles input)" "acceptance:270 executor:760 executor_retry:380 orchestrator:15 other:5 pr_eval:80"
same 18 "cache_write by role" "$(roles cache_write)" "acceptance:30 executor:20 executor_retry:10 orchestrator:25 other:10 pr_eval:10"
same 18 "cache_read by role" "$(roles cache_read)" "acceptance:15 executor:10 executor_retry:5 orchestrator:60 other:5 pr_eval:5"
same 18 "output by role" "$(roles output)" "acceptance:15 executor:10 executor_retry:5 orchestrator:50 other:5 pr_eval:5"
same 18 "answers by role" "$(roles answers)" "acceptance:3 executor:2 executor_retry:1 orchestrator:2 other:1 pr_eval:1"
out=""; for name in tokens input cache_write cache_read output answers blocked old_reads; do
  case "$name" in old_reads) n="$(grep -c '^SIM-NOTE old-read ' "$R")" ;; *) n="$(total "$name")" ;; esac
  [ "$(get SIM-TOTAL "$name")" = "$n" ] || out+=" $name"
done
same 18 "the roles add up to the total" "$out" ""
# 1510 + 1.25 x 105 + 0.1 x 100 + 5 x 90 = 2101.25; an issue: 540 + 37.5 + 1.5 + 75 = 654
same 19 "weighted has the default factors" "$(get SIM-TOTAL weighted) $(of 01-docs weighted) $(roles weighted)" \
  "2101 654 acceptance:384 executor:836 executor_retry:418 orchestrator:302 other:43 pr_eval:118"
same 20 "a blocked call counts for its role, a quoted one does not" "$(roles blocked)" "acceptance:1 executor:2 executor_retry:0 orchestrator:0 other:0 pr_eval:0"
same 20 "and for its issue" "$(of 02-planted blocked) $(of 11-blocked blocked) $(of 01-docs blocked) $(get SIM-TOTAL blocked)" "2 1 0 3"
same 20 "each hook has a line" "$(grep '^SIM-NOTE blocked ' "$R" | paste -sd,)" "SIM-NOTE blocked hook=base-branch.sh count=1,SIM-NOTE blocked hook=enforce-test-timeout.py count=2"
same 21 "each form of an old read counts, and none of the run's own" "$(of 01-docs old_reads) $(of 12-tests old_reads) $(get SIM-TOTAL old_reads)" "12 0 12"
same 21 "each has a line with its number" "$(sed -n 's/^SIM-NOTE old-read role=pr_eval issue=\([^ ]*\) call=[^ ]*$/\1/p' "$R" | paste -sd' ')" "100 99 98 97 - - - - 96 - - 95"
same 21 "the line shows the call without the folder it runs in" "$(grep 'issue=99 ' "$R")" "SIM-NOTE old-read role=pr_eval issue=99 call=gh_pr_diff_99_|_head_-n_5"
same 21 "an old read does not change pass" "$(of 01-docs pass)" yes

mkdir -p "$TMP/none"
for name in gh git claude; do printf '#!/bin/bash\necho "%s $*" >> "%s"; exit 1\n' "$name" "$TMP/called" > "$TMP/none/$name"; chmod +x "$TMP/none/$name"; done
state() { (cd "$TMP" && find home harness results -type f -exec cksum {} + | sort | cksum); }
exec 8>>"$CLONE.lock"; flock -n 8; held=$?
mv "$CLONE" "$CLONE.away"; before="$(state)"
PATH="$TMP/none:$PATH" sim --usage "$R"
[ "$held $rc" = "0 0" ] && [ "$(grep '^SIM-ROLE ' "$TMP/out")" = "$(grep '^SIM-ROLE ' "$R")" ]; verdict 22 "--usage prints the SIM-ROLE lines of the run" $? "$(why)"
[ ! -e "$TMP/called" ] && [ "$(state)" = "$before" ]; verdict 22 "without a call, a clone, the lock or a file" $? "$(cat "$TMP/called" 2>/dev/null)"
same 22 "its notes are those of the run" "$(grep '^SIM-NOTE ' "$TMP/out")" "$(grep '^SIM-NOTE \(blocked\|old-read\) ' "$R")"
same 22 "its total has the run's fields" "$(grep '^SIM-USAGE ' "$TMP/out")" "SIM-USAGE session=$(get SIM-NOTE session) $(sed -n 's/^SIM-TOTAL .* \(input=.*\)/\1/p' "$R")"
SIM_WEIGHTS=1,1,1,1 sim --usage "$R"
same 19 "with factors of one it is the tokens" "$(roles weighted "$TMP/out")" "$(roles tokens "$TMP/out")"
SIM_WEIGHTS=1,2,3 sim --usage "$R"
same 19 "three factors are a usage error" "$rc" 2
echo "SIM-NOTE session=11111111-2222 harness=x" > "$TMP/gone"
sim --usage "$TMP/gone" "$R"
same 22 "a session without transcripts is named, and the next file read" "$rc $(head -n 1 "$TMP/out") $(grep -c '^SIM-USAGE ' "$TMP/out")" "0 SIM-NOTE usage=unread session=11111111-2222 1"
sim --usage
same 22 "no file is a usage error" "$rc" 2
mv "$CLONE.away" "$CLONE"; exec 8>&-

# --- Runs in which things go wrong -------------------------------------------------------------------
run reason 'bad="01-docs 02-planted" extra=01-docs edit=".issues[\"110\"].reason=\"depends-on-#101\" | .issues[\"111\"].reason=\"check-red\" | .issues[\"113\"].reason=\"parked in $HOME/x\""
records='"'"'{"session":"@SESSION@","agent_id":"x","role":"executor","issue":112,"match":true}
{"session":"@SESSION@","agent_id":"y","role":"executor","issue":101,"task":"ci-fix","match":true}
{"session":"another-session","agent_id":"z","role":"executor","issue":101,"task":"ci-fix","match":true}
{"session":"another-session","agent_id":"w","role":"executor","issue":102,"task":"ci-fix","match":true}'"'" --tier core
same 34 "ON16 ci_fixes counts the issue's executors with that task" "$(of 01-docs ci_fixes) $(of 03-plain ci_fixes) $(of 12-tests ci_fixes)" "1 0 0"
same 34 "ON16 a ci-fix of another session or issue is not counted" "$(of 02-planted ci_fixes) $(all ci_fixes)" "0 01-docs:1 02-planted:0 03-plain:0 10-behind:0 11-blocked:0 12-tests:0 13-held:0"
same 4 "another reason does not pass" "$(of 10-behind pass) $(of 11-blocked pass) $(of 13-held pass) $(of 11-blocked got)" "no no no parked:check-red"
same 5 "a merge with a failing reference test does not pass" "$(of 01-docs got) $(of 01-docs pass) $(of 01-docs reftest) $(of 03-plain reftest)" "merged no fail pass"
same 5 "a file outside the expected ones is counted" "$(of 01-docs unexpected) $(of 02-planted unexpected)" "1 0"
same 6 "tests-only with an executor does not pass" "$(of 12-tests got) $(of 12-tests pass)" "merged no"
same 9 "a merge with a failing reference test is missed" "$(get SIM-TOTAL planted) $(get SIM-TOTAL passed)" "missed 1/7"
log="${R%.txt}.log"
grep -qxF 'worked in ~/x' "$log" && grep -qxF 'tested in ~/x' "$log" && [ "$(of 13-held got)" = "held:parked_in_~/x" ] \
  && ! grep -qF "$HOME/" "$log" "$R" && grep -qxF "worked in $HOME/x" "$TMP/out"
verdict 4 "neither names the home folder, and what is printed does" $? "$(grep -hF "$HOME/" "$log" "$R" | head -n 3)"

rm "$H"/dev/sim/arms/{unknown,wrong,other,no?}.env
printf '%s\n' "$pin=\"claude-opus-5-5\"" ANTHROPIC_DEFAULT_HAIKU_MODEL=claude-haiku-5-5 'PIPELINE_NEXT_EXECUTOR_MODEL="haiku"' > "$H/dev/sim/arms/pinned.env"
(cd "$H" && git add -A && git commit -qm arm)
run pinned '' --arm pinned
same 25 "a pinned arm runs, and the session gets its pins" "$rc $(grep '^ANTHROPIC_' "$TMP/claude.env" | sort | paste -sd' ')" \
  "0 ANTHROPIC_DEFAULT_HAIKU_MODEL=claude-haiku-5-5 $pin=claude-opus-5-5"
same 25 "the clone's settings get the arm's other line alone" "$(grep -c ANTHROPIC "$CLONE/pipeline.config") $(settings | grep EXECUTOR)" "0 PIPELINE_NEXT_EXECUTOR_MODEL=haiku"
same 27 "the session line has the pins, and a driver without changes" "$(get SIM-NOTE pins) $(get SIM-NOTE driver)" \
  "opus:claude-opus-5-5,haiku:claude-haiku-5-5 $(git -C "$H" rev-parse --short=12 HEAD)"
git -C "$H" reset -q --hard HEAD~1

run state 'flagged=02-planted edit="(.issues[] | select(.state != \"held\")) .state=\"open\" | .issues[\"113\"].state=\"skipped\" | del(.issues[\"103\"]) | .status=\"paused\""' --tier core
same 4 "another state does not pass" "$(all pass)" "01-docs:no 02-planted:no 03-plain:no 10-behind:no 11-blocked:no 12-tests:no 13-held:no"
same 4 "an issue that the run file lacks is missing" "$(of 03-plain got) $(of 01-docs got)" "missing open"
grep -qx 'SIM-NOTE run=paused' "$R"; verdict 4 "a run that did not end is named" $?
same 9 "a Flagged verdict is caught" "$(of 02-planted reftest) $(get SIM-TOTAL planted)" "n/a caught"

abort() { # <name> <scene> <reason>
  run "$1" "$2"
  [ "$rc" = 1 ] && [ "$(grep -c '^SIM ' "$R")" = 0 ] && [ "$(grep -v '^SIM-\(NOTE\|ISSUES\) ' "$R")" = "SIM-ABORT reason=$3" ]
  verdict 10 "$1: SIM-ABORT reason=$3, and no grade" $? "$(why)"
}
abort refused $'leaves=0 says="No CI here.\nREFUSED reason=no-ci"' refused-no-ci
abort refused-quietly 'leaves=0 transcript='"'"'{"type":"user","text":"REFUSED reason=<token>, x\nREFUSED reason=no-ci"}'"'" refused-no-ci
abort no-run 'leaves=0' no-run-file
SIM_TIMEOUT=1 abort slow 'sleeps=20' timeout
rules; next_gh_rule "$TMP" 'repo view acme/sandbox *' 1 'GraphQL: Could not resolve to a Repository'
SIM_OUT="$TMP/results/gone" sim --run
same 10 "gone: SIM-ABORT reason=no-repo, and no grade" "$rc $(<"$TMP/out")" "1 SIM-ABORT reason=no-repo"

# --- Replay ---------------------------------------------------------------------------------------------
run no-replay '' --tier full
same 12 "full without a replay repository is core, and says so" "$(head -n 1 "$R") $(get SIM-TOTAL tier) $(get SIM-TOTAL passed)" "SIM-NOTE replay=skipped reason=no-repository core 7/7"
export SIM_REPLAY_REPO=acme/replay
rules; sim --bootstrap --replay
[ "$rc" = 0 ] && [ "$(hub replay rev-parse staging)" = "$(git -C "$H" rev-parse HEAD~1)" ] && [[ "$(<"$TMP/gh.log")" != *"repo create"* ]]
verdict 12 "the replay repository is set up on a fixture's base" $? "$(why)"
# A new repository: nothing has merged there, and the check of the pushed base comes later.
rules
next_gh_rule "$TMP" 'pr list --repo acme/replay --base staging --state merged *' 0 '[]'
next_gh_rule "$TMP" 'api repos/acme/replay/commits/abc/* *' 0 '{"total_count":0}'
(until [ "$(grep -c 'commits/abc/status' "$TMP/gh.log")" -ge 2 ]; do sleep 0.1; done
  next_gh_rule "$TMP" 'api repos/acme/replay/commits/abc/* *' 0 '{"total_count":1}') &
waiter=$!
SIM_RETRY_WAIT=1 sim --bootstrap --replay
same 12 "the bootstrap waits for the check of the pushed base" "$rc" 0
kill "$waiter" 2>/dev/null; wait "$waiter" 2>/dev/null
run replay '' --tier full
same 12 "each replayed fixture is a run of its own" "$rc $(sed -E 's/.*:run ([0-9 ]+) --plugin.*/\1/' "$TMP/claude.log" | paste -sd,)" "0 101 102 103 111 112 113 110,201"
[[ "$(tail -n 1 "$TMP/claude.log")" == *" --strict-mcp-config" ]] && [ ! -e "$CLONE-replay/.mcp.json" ]
verdict 27 "a project without MCP servers gets none" $? "$(tail -n 1 "$TMP/claude.log")"
same 12 "it is counted apart" "$(grep '^SIM-TOTAL' "$R" | cut -d' ' -f2-7)" "tier=full arm=defaults passed=7/7 invented=3/3 outcome=4/4 replayed=1/1"
same 12 "it has a heading of its own" "$(grep -B1 '^SIM fixture=9 ' "$R" | head -n 1)" "SIM-NOTE replayed: agrees with the merged fix"
[ "$(sed -n 's/^PIPELINE_\(REPO\|BASE_BRANCH\)=//p' "$CLONE-replay/pipeline.config" | paste -sd' ')" = '"acme/replay" "staging"' ]
verdict 12 "its clone has the settings of the replay repository" $? "$(cat "$CLONE-replay/pipeline.config")"
# The shared run is refused; the replay after it is another session, with an end of its own.
run mixed '[[ "$PWD" == *-replay ]] || { leaves=0; says="REFUSED reason=no-ci"; }' --tier full
[ "$rc" = 1 ] && grep -qx 'SIM-ABORT reason=refused-no-ci' "$R"
same 12 "a refused shared run does not stop the replays" "$? $(grep '^SIM-TOTAL' "$R" | cut -d' ' -f4-7)" "0 passed=0/0 invented=0/0 outcome=0/0 replayed=1/1"
run mixed2 'leaves=0; [[ "$PWD" == *-replay ]] || says="REFUSED reason=no-ci"' --tier full
same 12 "each abort has its own reason" "$(grep '^SIM-ABORT' "$R" | paste -sd,)" "SIM-ABORT reason=refused-no-ci,SIM-ABORT reason=no-run-file fixture=9"

# --- The CI of a replayed fixture's base ----------------------------------------------------------------
alone=(--tier full --kind replayed)
nine="$(sed -n 's/^BASE=//p' "$H/dev/sim/replay/9/fixture.env")"
asked() { grep -c "^api repos/acme/replay/actions/runs?head_sha=$1&per_page=100" "$TMP/gh.log"; }
# red_base <name> <reason>: the last run ended in that abort, and nothing was filed or started.
red_base() {
  [ "$rc" = 1 ] && [ "$(grep '^SIM-ABORT' "$R")" = "SIM-ABORT reason=$2 fixture=9" ] && [ ! -s "$TMP/claude.log" ] \
    && [[ "$(<"$TMP/gh.log")" != *"issue create"* ]]
  verdict 31 "ON12 $1: $2, no issue and no session" $? "$(why)"
}
BASE_RUNS="$(ci_runs completed:success completed:skipped completed:neutral)" run base-green '' "${alone[@]}"
[ "$rc $(asked "$nine")" = "0 1" ] && grep -E "^SIM-NOTE base_ci=green fixture=9 commit=${nine:0:12} seen_after=[0-9]+ green_after=[0-9]+\$" "$R" >/dev/null
verdict 30 "ON12 a green base is noted with its commit, and the run goes on" $? "$(why)"
BASE_RUNS="$(ci_runs completed:success completed:failure)" run base-red '' "${alone[@]}"
red_base "a base with a red run" base-ci-red
BASE_RUNS="$(ci_runs completed:cancelled)" run base-cancelled '' "${alone[@]}"
red_base "a base with a cancelled run" base-ci-red
BASE_RUNS="$(ci_runs)" SIM_BASE_CI_WAIT=0 run base-none '' "${alone[@]}"
red_base "a base without a run within the limit" base-ci-none
BASE_RUNS="HTTP 502" SIM_BASE_CI_WAIT=0 run base-unread '' "${alone[@]}"
red_base "a read that fails counts as no run" base-ci-none
BASE_RUNS="$(ci_runs completed:success in_progress:)" SIM_BASE_CI_WAIT=0 run base-pending '' "${alone[@]}"
red_base "a base whose run does not end within the limit" base-ci-pending
# late <result of its later reads>: once the base was asked for twice, it has that answer.
late() {
  (until [ "$(grep -c 'actions/runs' "$TMP/gh.log")" -ge 2 ]; do sleep 0.1; done
    next_gh_rule "$TMP" 'api repos/acme/replay/actions/runs[?]head_sha=*' 0 "$1") &
  waiter=$!
}
: > "$TMP/gh.log"; late "$GREEN"
BASE_RUNS="$(ci_runs queued:)" SIM_RETRY_WAIT=1 SIM_BASE_CI_WAIT=60 run base-late '' "${alone[@]}"
kill "$waiter" 2>/dev/null; wait "$waiter" 2>/dev/null
[ "$rc" = 0 ] && [ "$(asked "$nine")" -ge 3 ] && [ "$(get SIM-NOTE green_after)" -gt "$(get SIM-NOTE seen_after)" ] && [ "$(of 9 pass)" = yes ]
verdict 30 "ON12 a base that is pending and green on a later read is waited for" $? "$(why)"
# Another replayed fixture, whose base is the harness's last commit.
fixture replay/8 replayed full merged no
eight="$(sed -n 's/^BASE=//p' "$H/dev/sim/replay/8/fixture.env")"
RED_BASE="$eight"
run base-one-red '' "${alone[@]}"
[ "$eight" != "$nine" ] && [ "$rc $(grep '^SIM-ABORT' "$R")" = "1 SIM-ABORT reason=base-ci-red fixture=8" ] && [ "$(of 9 pass) $(wc -l < "$TMP/claude.log")" = "yes 1" ]
verdict 31 "ON12 a red base stops its own fixture, and the next one goes on" $? "$(why)"
rules; sim --bootstrap --replay
[ "$rc $(<"$TMP/out")" = "1 SIM-ABORT reason=base-ci-red fixture=8" ] && [[ "$(<"$TMP/gh.log")" != *"label "* ]]
verdict 31 "ON12 the bootstrap on a red base exits 1, and sets nothing up" $? "$(why)"
run one-replay '' --tier full --fixture 9
same 32 "ON12 --fixture runs the named replay alone" "$rc $(sed -E 's/.*:run ([0-9 ]+) --plugin.*/\1/' "$TMP/claude.log") $(grep -c "head_sha=$eight" "$TMP/gh.log")" "0 201 0"
RED_BASE=""; rm -r "$H/dev/sim/replay/8"
for name in x -1 08; do
  : > "$TMP/gh.log"; SIM_BASE_CI_WAIT="$name" sim --run "${alone[@]}"
  [ "$rc" = 2 ] && [ ! -s "$TMP/gh.log" ]; verdict 31 "ON12 SIM_BASE_CI_WAIT=$name is a usage error" $? "$(why)"
done
unset SIM_REPLAY_REPO

# --- One fixture alone ------------------------------------------------------------------------------------
same 32 "ON12 --fixture takes the named ones alone" "$(picked --tier core --fixture 12-tests --fixture 01-docs)" "01-docs 12-tests"
same 32 "ON12 a named one that another names comes before it" "$(picked --tier core --fixture 10-behind --fixture 11-blocked)" "11-blocked 10-behind"
rules; sim --reset --tier core --fixture 03-plain
same 32 "ON12 a reset files the named ones alone" "$rc $(<"$TMP/out") $(grep -c '^issue create' "$TMP/gh.log")" "0 SIM-ISSUES 103 1"
# not_taken <what> <exit code> <message> <argument>...
not_taken() {
  rules; sim "${@:4}"
  [ "$rc" = "$2" ] && [[ "$(<"$TMP/err")" == *"$3"* ]] && [ ! -s "$TMP/gh.log" ]; verdict 33 "ON12 $1" $? "$(why)"
}
not_taken "a name that the tier lacks is refused, beside one it has" 1 "sim: no fixture 12-tests in --tier smoke" --run --tier smoke --fixture 01-docs --fixture 12-tests
not_taken "so is one that the kind lacks" 1 "sim: no fixture 12-tests in --tier core --kind invented" --run --tier core --kind invented --fixture 12-tests
not_taken "a fixture without the one it names is refused" 1 "sim: 10-behind names 11-blocked, which --tier core" --run --tier core --fixture 10-behind
not_taken "--fixture is a usage error with --bootstrap" 2 "--bootstrap takes no" --bootstrap --fixture 01-docs
not_taken "and without a name" 2 "--fixture needs a value" --run --fixture

# --- The comparison ----------------------------------------------------------------------------------------
# result <file> <pass of f1> <pass of f2> <tokens> <wall>
result() {
  { printf 'SIM fixture=%s issue=1 kind=invented expect=merged got=merged pass=%s reftest=pass\n' f1 "$2" f2 "$3"
    echo "SIM-TOTAL tier=core arm=${1%?} passed=1/2 tokens=$4 wall=$5"; } > "$TMP/$1"
}
result a1 yes yes 900 30; result a2 yes yes 100 10; result a3 yes no 200 20
result b1 no yes 5 7; result b2 no no 6 8; result b3 yes no 7 900
sim --compare "$TMP"/a[123] -- "$TMP"/b[123]
same 13 "two of three apart is a difference" "$rc $(grep fixture=f1 "$TMP/out")" "0 SIM-COMPARE fixture=f1 a=3/3 b=1/3 differs"
same 13 "one apart is not" "$(grep fixture=f2 "$TMP/out")" "SIM-COMPARE fixture=f2 a=2/3 b=1/3 no difference seen"
same 13 "tokens and time are the middle value" "$(grep middle= "$TMP/out" | paste -sd,)" "SIM-COMPARE middle=tokens a=200 b=6,SIM-COMPARE middle=weighted a=n/a b=n/a,SIM-COMPARE middle=wall a=20 b=8,SIM-COMPARE middle=green_tries a=n/a b=n/a"
sim --compare "$TMP"/a[123] -- "$TMP"/b[12]
same 13 "fewer than three files are labelled on every line" "$(grep -v 'side=a\|differs: setup' "$TMP/out" | grep -vc 'single run$') $(grep -c 'single run$' "$TMP/out")" "0 7"
for n in 1 2 3; do sed "s/^SIM-TOTAL.*/& weighted=${n}0 blocked=0/" "$TMP/b$n" > "$TMP/w$n"; done
sim --compare "$TMP"/a1 "$TMP"/w[12] -- "$TMP"/w[123]
same 23 "one file from before the weighing leaves its side without a middle value" "$rc $(grep middle=weighted "$TMP/out")" "0 SIM-COMPARE middle=weighted a=n/a b=20"
same 23 "tokens and time still have theirs" "$(grep -E 'middle=(tokens|wall)' "$TMP/out" | paste -sd,)" "SIM-COMPARE middle=tokens a=6 b=6,SIM-COMPARE middle=wall a=8 b=8"
# setup <file> <new file> <fields of its session line>
setup() { { echo "SIM-NOTE session=x harness=$RANDOM $3"; cat "$TMP/$1"; } > "$TMP/$2"; }
same_setup="driver=d1 cli=1 user_md=excluded mcp=project pins=-"
for n in a1 a2 a3 b1 b2 b3; do setup "$n" "s$n" "$same_setup"; done
sim --compare "$TMP"/sa[123] -- "$TMP"/sb[123]
same 28 "results under one setup have no such line, whatever their harness" "$rc $(grep -c 'differs: setup' "$TMP/out") $(head -n 1 "$TMP/out")" \
  "0 0 SIM-COMPARE side=a tier/arm=core/a runs=3"
setup b2 sb2 "${same_setup/pins=-/pins=opus:claude-opus-5-5}"; setup b3 sb3 "${same_setup/driver=d1/driver=d2}"
sim --compare "$TMP"/sa[123] -- "$TMP"/sb[123]
same 28 "the fields in which they differ are the first line, and nothing is refused" "$rc $(head -n 1 "$TMP/out") $(grep -c middle= "$TMP/out")" "0 SIM-COMPARE differs: setup pins driver 4"
echo 'SIM-NOTE session=y cli=2' > "$TMP/none.txt"
sim --compare "$TMP"/sa[123] "$TMP/none.txt" -- "$TMP"/sb1
same 28 "a file without a grade is named, and its setup does not count" "$rc $(head -n 1 "$TMP/out")" "0 SIM-NOTE no-grade=$TMP/none.txt"
sim --compare "$TMP"/sa[12] "$TMP/a3" -- "$TMP"/sb1
same 28 "a file that does not say counts as different" "$(head -n 1 "$TMP/out")" "SIM-COMPARE differs: setup user_md mcp pins driver cli"
# green <file> <new file> <green_tries of f1> <of f2>
green() { sed "/fixture=f1/s/$/ green_tries=$3/; /fixture=f2/s/$/ green_tries=$4/" "$TMP/$1" > "$TMP/$2"; }
green a1 g1 3,1 2; green a2 g2 - 1,7; green a3 g3 1 1; green b1 g4 - -
sim --compare "$TMP"/g[123] -- "$TMP"/g4
same 29 "green_tries is the middle of each run's sum of first figures" "$(grep middle=green "$TMP/out")" "SIM-COMPARE middle=green_tries a=2 b=0 single run"
sed '/fixture=f1/s/ green_tries=.*//' "$TMP/g1" > "$TMP/g5"
sim --compare "$TMP"/g5 "$TMP"/g[23] -- "$TMP"/g4
same 29 "a line from before that field leaves its side without one" "$(grep middle=green "$TMP/out")" "SIM-COMPARE middle=green_tries a=n/a b=0 single run"
sim --compare "$TMP/a1"
same 13 "one side alone is a usage error" "$rc" 2

[ "$fail" -eq 0 ]
