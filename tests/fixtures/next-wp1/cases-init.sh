# cases-init.sh — next-init.sh cases. Sourced by tests/test-next-setup.sh, which
# provides $T, $NEXT, next_check and the scratch-repository and `gh` stub helpers.
echo "== next-init.sh"
INIT="$NEXT/scripts/next-init.sh"
INIT_LABELS="$NEXT/contract/labels.psv"

# init_case <name>: a fresh project in $D and $P, with a gh that knows the repository
# acme/demo, its branches main and staging, and accepts every label.
init_case() {
  D="$T/init-$1"; P="$D/project"
  next_repo "$D"
  next_gh_stub "$D"
  next_gh_rule "$D" 'repo view*' 0 '{"nameWithOwner":"acme/demo"}'
  next_gh_rule "$D" 'api repos/acme/demo/git/ref/heads/main*' 0 '{"object":{"sha":"aaa111"}}'
  next_gh_rule "$D" 'api repos/acme/demo/git/ref/heads/staging*' 0 '{"object":{"sha":"bbb222"}}'
  next_gh_rule "$D" 'label create *' 0
}
# init_run [flag...]: run init in $P; output in $D/out, exit code in $RC.
init_run() {
  (cd "$P" && PATH="$D/bin:$PATH" bash "$INIT" "$@") > "$D/out" 2>&1 </dev/null
  RC=$?
}
# init_says <phase> <status> [text]: a line of the last run, optionally holding <text>.
init_says() { grep "^NEXT: $1 status=$2 detail=." "$D/out" | grep -F -- "${3:-}" >/dev/null; }
# init_value <key>: what a script that sources the config gets, marked at both ends so
# that a trailing newline counts. `unset` when the key is absent.
init_value() {
  (cd "$P" && env -u "$1" bash -c '. ./pipeline.config; [ -n "${!1+x}" ] && printf "<%s>" "${!1}" || printf unset' _ "$1")
}
# init_values <key>...: the same for several keys, without the PIPELINE_ prefix.
init_values() { local k; for k in "$@"; do init_value "PIPELINE_$k"; done; }
# init_state: every file of the project outside .git, with its content hash.
init_state() { (cd "$P" && find . -path ./.git -prune -o -type f -exec sha256sum {} + | sort -k2); }

# --- a fresh project ---------------------------------------------------------
init_case fresh
init_run
next_check - "init in a fresh project exits 0 and prints no fail line" \
  '[ "$RC" = 0 ] && init_says branches ok && init_says config created && init_says gitignore created && init_says labels ok && ! grep -q status=fail "$D/out"'

# The expected calls come straight from the label file, not through the plugin's reader.
awk -F'|' '!/^#/ && NF {print "label create " $2 " --repo acme/demo --color " $3 " --description " $4 " --force"}' \
  "$INIT_LABELS" | sort > "$D/want-labels"
next_check WP1-5a "every label of the plugin's file is seeded by name, color and description, and nothing else" \
  '[ -s "$D/want-labels" ] && diff "$D/want-labels" <(grep "^label " "$D/gh.log" | sort)'
next_check - "the label file holds the labels the spec names, each description at most 100 characters" \
  'diff <(printf "%s\n" ready needs-repro needs-consolidation in-progress pr-open merged block-failed excluded later human brainstorm priority/P{0,1,2,3} | sort) \
        <(grep -v "^#" "$INIT_LABELS" | cut -d"|" -f2 | sort) \
     && awk -F"|" "!/^#/ && (NF != 4 || length(\$4) > 100) {bad=1} END {exit bad}" "$INIT_LABELS"'
next_check WP1-5b "nothing is written under .claude/ in the project" \
  '[ "$RC" = 0 ] && [ ! -e "$P/.claude" ]'
next_check - "only pipeline.config and .gitignore are added to the project" \
  'diff <(printf "%s\n" "!! pipeline.config" "?? .gitignore" | sort) <(git -C "$P" status --porcelain --ignored | sort)'
next_check - "the last line tells the owner to run /verify in the main checkout and commit the skill" \
  'tail -1 "$D/out" | grep "^NEXT: verify " | grep "/verify" | grep "main checkout" | grep -F ".claude/skills/verify/SKILL.md" >/dev/null'
next_check - "the config has the defaults, and the install and seed commands though empty" \
  '[ "$(init_values REPO BASE_BRANCH WORKTREE_PREFIX INSTALL_CMD SEED_CMD TEST_CMD)" = "<acme/demo><staging><wt><><>unset" ]'
next_check - "all four paths are git-ignored" \
  '(cd "$P" && for f in pipeline.config .claude/worktrees/x .claude/scratch/x .claude/logs/x; do git check-ignore -q "$f" || exit 1; done)'

# Doctor passes that config, which has no test command, and fails on it without any one
# of the five settings. doc_run and doc_line are in cases-doctor.sh.
mkdir -p "$D/home"; cp "$P/pipeline.config" "$D/orig"; DOC_BAD=""
doc_run -- --only config; { [ $RC -eq 0 ] && doc_line config ok; } || DOC_BAD+=" as-written"
for k in REPO BASE_BRANCH WORKTREE_PREFIX INSTALL_CMD SEED_CMD; do
  grep -v "^PIPELINE_$k=" "$D/orig" > "$P/pipeline.config"; doc_run -- --only config
  { [ $RC -eq 1 ] && grep -q "^CHECK: config status=fail detail=not set in .*: PIPELINE_$k\$" <<<"$OUT"; } || DOC_BAD+=" $k"
done
cp "$D/orig" "$P/pipeline.config"
next_check - "doctor fails on a config that lacks a setting a copy needs" '[ -z "$DOC_BAD" ] || { echo "    wrong for:$DOC_BAD"; false; }'

init_state > "$D/before"
init_run
next_check - "a second run exits 0 and changes no file" \
  '[ "$RC" = 0 ] && init_says config ok && init_says gitignore ok && diff "$D/before" <(init_state)'

# The copied worktree script sources the config under `set -u`.
(cd "$P" && bash "$NEXT/scripts/setup-worktree.sh" --base staging feature/x 7) > "$D/wt.out" 2>&1; WT_RC=$?
next_check - "setup-worktree.sh works with the config init wrote" \
  '[ "$WT_RC" = 0 ] && [ -f "$P/.claude/worktrees/wt-7-x/pipeline.config" ] || { cat "$D/wt.out"; false; }'

# --- linked worktree, not a repository ----------------------------------------
: > "$D/gh.log"
MAIN_P="$P"; WT="$P/.claude/worktrees/wt-7-x"; rm -f "$WT/pipeline.config"
P="$WT"; init_run; P="$MAIN_P"
next_check - "a linked worktree is refused: exit 2, no file, no gh call" \
  '[ "$RC" = 2 ] && [ ! -e "$WT/pipeline.config" ] && [ ! -e "$WT/.gitignore" ] && [ ! -s "$D/gh.log" ] && grep -q "main checkout" "$D/out"'
mkdir -p "$D/plain"; P="$D/plain"; init_run; P="$MAIN_P"
next_check - "a folder that is not a git repository is refused with exit 2" \
  '[ "$RC" = 2 ] && [ -z "$(ls -A "$D/plain")" ]'

# --- existing config ----------------------------------------------------------
init_case kept
printf '%s\n' '# mine' 'PIPELINE_REPO="acme/demo"' 'PIPELINE_BASE_BRANCH="main"  # trunk' \
  "PIPELINE_TEST_CMD='make test'" 'PIPELINE_SEED_CMD="make seed"' > "$P/pipeline.config"
printf 'PIPELINE_LOGS_ENABLED=1' >> "$P/pipeline.config"   # no newline at the end of the file
cp "$P/pipeline.config" "$D/orig"
init_run --base staging --test-cmd 'npm test' --install-cmd 'npm ci' --check-cmd 'npm run lint'
next_check - "an existing config keeps its text, and only missing keys are appended" \
  '[ "$RC" = 0 ] && cmp -n "$(stat -c %s "$D/orig")" "$D/orig" "$P/pipeline.config" \
     && [ "$(init_values BASE_BRANCH TEST_CMD SEED_CMD LOGS_ENABLED WORKTREE_PREFIX INSTALL_CMD NEXT_CHECK_CMD)" = "<main><make test><make seed><1><wt><npm ci><npm run lint>" ]'
next_check - "an answer that differs from the file is reported with the kept value" \
  'init_says config ok "kept PIPELINE_TEST_CMD=make test" && init_says config ok "kept PIPELINE_BASE_BRANCH=main"'
next_check - "the kept base branch is the one the branches phase uses" \
  'init_says branches skip main && ! grep -q "heads/staging" "$D/gh.log"'

init_case autoexport
printf '%s\n' 'set -a' 'PIPELINE_REPO="acme/demo"' 'set +a  # stop' > "$P/pipeline.config"
init_run --test-cmd 'npm test'
next_check - "keys go before the closing set +a, so child processes still get them" \
  '[ "$RC" = 0 ] && [ "$(tail -1 "$P/pipeline.config")" = "set +a  # stop" ] && [ "$(cd "$P" && bash -c ". ./pipeline.config; printenv PIPELINE_TEST_CMD")" = "npm test" ]'

init_case broken
printf '%s\n' 'PIPELINE_REPO="acme/demo' > "$P/pipeline.config"; cp "$P/pipeline.config" "$D/orig"
init_run
next_check - "a config that does not parse is reported and left alone, and nothing is written with gh" \
  '[ "$RC" = 1 ] && init_says config fail && cmp "$D/orig" "$P/pipeline.config" && ! grep -qE "^label|POST" "$D/gh.log"'

# --- values -------------------------------------------------------------------
init_case quoting
V1='a "b" $(touch pwned1) `touch pwned2` $HOME \ \\ \n {files} #x'
V2="it's \"both\" \$(touch pwned3) \`touch pwned4\` \\ \$'x' !"
V3=$'two\nlines\t\n'
init_run --test-cmd "$V1" --acceptance-cmd "$V2" --check-cmd "$V3" --lock-paths "scripts/check.sh pytest.ini" \
  --install-cmd "$V2" --seed-cmd "$V1" --browser-surface true --browser-test-cmd "$V2" --browser-ci-check "e2e / chrome (18)" --prefix pn
next_check - "sourcing the config gives back every value exactly" \
  '[ "$RC" = 0 ] && [ "$(init_values TEST_CMD SEED_CMD)" = "<$V1><$V1>" ] \
     && [ "$(init_values NEXT_ACCEPTANCE_CMD INSTALL_CMD NEXT_BROWSER_TEST_CMD)" = "<$V2><$V2><$V2>" ] \
     && [ "$(init_values NEXT_CHECK_CMD)" = "<$V3>" ] \
     && [ "$(init_values NEXT_LOCK_PATHS NEXT_BROWSER_SURFACE NEXT_BROWSER_CI_CHECK WORKTREE_PREFIX)" = "<scripts/check.sh pytest.ini><true><e2e / chrome (18)><pn>" ]'
next_check - "no part of a value is executed, by init or by sourcing" \
  '[ -s "$P/pipeline.config" ] && [ -z "$(find "$D" -name "pwned*")" ]'
cp "$P/pipeline.config" "$D/orig" 2>/dev/null
init_run --test-cmd "$V1" --check-cmd "$V3"
next_check - "the same answers again change nothing and are not reported as kept" \
  '[ "$RC" = 0 ] && cmp "$D/orig" "$P/pipeline.config" && init_says config ok && ! grep -q kept "$D/out"'

# --- label overrides ------------------------------------------------------------
init_case override
printf '%s\n' 'PIPELINE_LABELS_LATER="deferred|icebox"' "PIPELINE_LABELS_HUMAN='needs owner'" > "$P/pipeline.config"
init_run
next_check - "label names overridden in pipeline.config are the ones seeded" \
  '[ "$RC" = 0 ] && [ "$(grep -cE "^label create (deferred|icebox|needs owner|excluded) --repo" "$D/gh.log")" = 4 ] && ! grep -qE "^label create (later|human) " "$D/gh.log"'

# --- branches -------------------------------------------------------------------
init_case nobase
next_gh_rule "$D" 'api repos/acme/demo/git/ref/heads/develop*' 1 'gh: Not Found (HTTP 404)'
next_gh_rule "$D" 'api -X POST repos/acme/demo/git/refs *' 0 '{}'
init_run --base develop
next_check - "a missing base branch is created from main's head, without force" \
  '[ "$RC" = 0 ] && init_says branches created develop && [ "$(init_values BASE_BRANCH)" = "<develop>" ] \
     && [ "$(grep -c -- "-X" "$D/gh.log")" = 1 ] && grep -qx "api -X POST repos/acme/demo/git/refs -f ref=refs/heads/develop -f sha=aaa111" "$D/gh.log"'

init_case nomain
next_gh_rule "$D" 'api repos/acme/demo/git/ref/heads/*' 1 'gh: Not Found (HTTP 404)'
init_run
next_check - "no main to branch from: branches fails, exit 1, nothing created" \
  '[ "$RC" = 1 ] && init_says branches fail && init_says labels ok && ! grep -q POST "$D/gh.log"'

# --- gh failures ----------------------------------------------------------------
init_case ghlabels
next_gh_rule "$D" 'label create merged *' 1 'HTTP 403: Resource not accessible'
init_run
next_check - "one refused label gives labels status=fail with gh's message, and exit 1" \
  '[ "$RC" = 1 ] && init_says labels fail "HTTP 403" && init_says config created'

init_case ghdown
next_gh_rule "$D" '*' 1 'gh: not logged in'
init_run
next_check - "gh failing altogether fails branches, config and labels, and exits 1" \
  '[ "$RC" = 1 ] && init_says branches fail && init_says config fail && init_says labels fail && [ ! -e "$P/pipeline.config" ]'

# --- usage ----------------------------------------------------------------------
init_case usage
USAGE_OK=1
for bad in "--nope" "--base" "--browser-surface maybe" "--base bad..name" "--prefix a/b"; do
  # shellcheck disable=SC2086
  init_run $bad; [ "$RC" = 2 ] && [ ! -e "$P/pipeline.config" ] || { USAGE_OK=0; echo "    exit $RC for: $bad"; }
done
next_check - "unknown flags, missing and invalid values are usage errors" '[ "$USAGE_OK" = 1 ]'
init_run --help
next_check - "--help lists every flag and exits 0" \
  '[ "$RC" = 0 ] && (for f in base prefix install-cmd seed-cmd test-cmd browser-surface browser-test-cmd browser-ci-check acceptance-cmd check-cmd lock-paths; do grep -q -- "--$f " "$D/out" || exit 1; done)'
printf '%s\n' 'PIPELINE_NEXT_BROWSER_TEST_CMD="npx playwright test"' > "$P/pipeline.config"
init_run --browser-surface true
next_check - "a browser surface is accepted when the file already has the command" \
  '[ "$RC" = 0 ] && [ "$(init_values NEXT_BROWSER_SURFACE)" = "<true>" ]'

# --- a browser surface before its suite exists ------------------------------------
init_case browser
init_run --browser-surface true
next_check - "a browser surface without a command is recorded, so that doctor can fail on it" \
  '[ "$RC" = 0 ] && [ "$(init_values NEXT_BROWSER_SURFACE)" = "<true>" ] \
     && [[ "$(cd "$P" && bash "$NEXT/scripts/next-doctor.sh" --only browser)" == *"status=fail"* ]]'
init_run --browser-test-cmd "npx playwright test"
next_check - "a later run adds the command" \
  '[ "$RC" = 0 ] && [ "$(init_values NEXT_BROWSER_SURFACE NEXT_BROWSER_TEST_CMD)" = "<true><npx playwright test>" ]'
