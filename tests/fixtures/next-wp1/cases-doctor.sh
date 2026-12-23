# cases-doctor.sh — next-doctor.sh (WP1 cases 3 and 4, and its other checks).
# Sourced by tests/test-next-setup.sh, which provides T, NEXT, HOME and the helpers.
# Each group starts from a project where every check is ok and breaks one thing.

DOC_RUN='[{"__typename":"CheckRun","name":"ci"}]'
# doc_project <name>: sets D (case folder) and P (project).
doc_project() {
  D="$T/doctor-$1"; P="$D/project"
  next_repo "$D"; next_gh_stub "$D"
  # Each group has its own home folder, so user settings do not leak between them.
  mkdir -p "$D/home/.claude" "$P/.claude/skills/verify"
  echo "verify" > "$P/.claude/skills/verify/SKILL.md"
  echo "review" > "$P/REVIEW.md"
  printf '%s\n' 'PIPELINE_REPO="acme/app"' 'PIPELINE_BASE_BRANCH="staging"' \
    'PIPELINE_WORKTREE_PREFIX="wt"' 'PIPELINE_INSTALL_CMD=""' 'PIPELINE_SEED_CMD=""' > "$P/pipeline.config"
  doc_claude "2.1.292 (Claude Code)"
  doc_gh "gh version 2.73.0 (2025-05-19)"
  next_gh_rule "$D" 'pr list *' 0 '[{"number":7,"mergedAt":"2026-12-01T00:00:00Z"}]'
  doc_pr '*' "$DOC_RUN"
}
# doc_claude <output> [rc]: what the stubbed `claude` prints.
doc_claude() {
  printf '#!/bin/bash\necho %q\nexit %s\n' "$1" "${2:-0}" > "$D/bin/claude"
  chmod +x "$D/bin/claude"
}
# doc_gh <output> [rc]: what the stubbed `gh --version` prints; with an rc, on stderr.
doc_gh() { next_gh_rule "$D" '--version' "${2:-0}" "$1"; }
# doc_prs <list json>: forget the gh rules and answer the version and the pull request list.
doc_prs() { next_gh_reset "$D"; doc_gh "gh version 2.73.0 (2025-05-19)"; next_gh_rule "$D" 'pr list *' 0 "$1"; }
# doc_pr <number pattern> <rollup json>: the checks of matching pull requests.
doc_pr() { next_gh_rule "$D" "pr view $1 *" 0 "{\"statusCheckRollup\":$2}"; }
# doc_head <check runs> <statuses>: the checks of the base branch's head commit.
doc_head() {
  next_gh_rule "$D" 'api repos/acme/app/git/ref/heads/staging *' 0 '{"object":{"sha":"abc123"}}'
  next_gh_rule "$D" 'api repos/acme/app/commits/abc123/check-runs *' 0 "{\"total_count\":$1}"
  next_gh_rule "$D" 'api repos/acme/app/commits/abc123/status *' 0 "{\"total_count\":$2}"
}
# doc_enable <file> <plugin>=<true|false>...: write a settings file.
doc_enable() {
  local f="$1" pair json='{}'; shift
  for pair in "$@"; do
    json="$(jq -c --arg k "${pair%=*}" --argjson v "${pair##*=}" '.enabledPlugins[$k]=$v' <<<"$json")"
  done
  printf '%s\n' "$json" > "$f"
}
# doc_run [VAR=value...] [-- <doctor args>]: sets OUT, ERR and RC. DOC_CWD overrides
# the folder. A clean environment keeps the operator's PIPELINE_* and CLAUDE_* out.
doc_run() {
  local vars=()
  while [ $# -gt 0 ] && [ "$1" != -- ]; do vars+=("$1"); shift; done
  [ $# -eq 0 ] || shift
  OUT="$(cd "${DOC_CWD:-$P}" && env -i PATH="$D/bin:$PATH" HOME="$D/home" "${vars[@]}" \
    bash "$NEXT/scripts/next-doctor.sh" "$@" 2>"$D/err")"; RC=$?
  ERR="$(cat "$D/err")"
}
doc_line() { grep -q "^CHECK: $1 status=$2 detail=.*${3:-}" <<<"$OUT"; }
doc_count() { [ "$(grep -c "status=$1 " <<<"$OUT")" -eq "$2" ]; }
# Contents and times of everything the script could touch.
doc_snapshot() {
  (cd "$D" && find project home -type f -exec sha256sum {} + | sort
   find project home -printf '%p %T@ %m\n' | sort)
}

echo "== next-doctor.sh"

doc_project healthy
before="$(doc_snapshot)"
doc_run
next_check - "a healthy project: ten ok lines and nothing else, exit 0" \
  '[ $RC -eq 0 ] && doc_count ok 10 && [ "$(wc -l <<<"$OUT")" -eq 10 ] && [ -z "$ERR" ]'
next_check - "the script writes nothing in the project or the home folder" \
  '[ $RC -eq 0 ] && [ "$before" = "$(doc_snapshot)" ]'
next_check - "every gh call is a read" \
  '[ -s "$D/gh.log" ] && ! grep -Evq "^(pr list|pr view|api repos/|--version$)" "$D/gh.log" && ! grep -Eq -- "(-X|--method|-f|-F|--input)( |$)" "$D/gh.log"'

# --- config
git -C "$P" worktree add -q "$D/wt" 2>/dev/null
DOC_CWD="$D/wt" doc_run
next_check - "run from a worktree: the main checkout's config and files are used" '[ $RC -eq 0 ] && doc_count ok 10'
mkdir -p "$P/sub"
DOC_CWD="$P/sub" doc_run
next_check - "run from a subfolder: same" '[ $RC -eq 0 ] && doc_count ok 10'
sed -i '/^PIPELINE_BASE_BRANCH=/d' "$P/pipeline.config"; doc_run
next_check - "no base branch in the config: config fails and names only it, ci fails too" \
  '[ $RC -eq 1 ] && doc_line config fail PIPELINE_BASE_BRANCH && ! doc_line config fail PIPELINE_REPO && doc_line ci fail'
printf 'PIPELINE_REPO="acme/app"\nPIPELINE_BASE_BRANCH="staging"\nif [\n' > "$P/pipeline.config"; doc_run
next_check - "a config with a syntax error: config fails and says so" '[ $RC -eq 1 ] && doc_line config fail "syntax error"'
for line in 'exit 0' 'exit 3' 'exec true'; do
  printf 'PIPELINE_REPO="acme/app"\nPIPELINE_BASE_BRANCH="staging"\n%s\n' "$line" > "$P/pipeline.config"; doc_run
  next_check - "a config with '$line' in it: config fails, and the other checks still print" \
    '[ $RC -eq 1 ] && doc_line config fail "ends the shell" && [ "$(wc -l <<<"$OUT")" -eq 10 ]'
done
rm "$P/pipeline.config"; doc_run
next_check - "no config file: config fails" '[ $RC -eq 1 ] && doc_line config fail "pipeline.config"'

# --- browser
doc_project browser
echo 'PIPELINE_NEXT_BROWSER_SURFACE="true"' >> "$P/pipeline.config"; doc_run
next_check WP1-3a "a browser surface with no browser command: browser fails, non-zero exit" \
  '[ $RC -ne 0 ] && doc_line browser fail PIPELINE_NEXT_BROWSER_TEST_CMD && doc_count fail 1'
doc_run PIPELINE_NEXT_BROWSER_SURFACE=false
next_check - "an exported setting wins over the config file" '[ $RC -eq 0 ] && doc_line browser ok'
echo 'PIPELINE_NEXT_BROWSER_TEST_CMD="npx playwright test"' >> "$P/pipeline.config"; doc_run
next_check - "a browser surface with a command: ok" '[ $RC -eq 0 ] && doc_line browser ok'

# --- verify_skill, review_md
doc_project files
rm "$P/REVIEW.md" "$P/.claude/skills/verify/SKILL.md"; doc_run
next_check WP1-3b "no verify skill and no REVIEW.md: exactly two warnings, exit 0" \
  '[ $RC -eq 0 ] && doc_count warn 2 && doc_count fail 0 && doc_line verify_skill warn /verify && doc_line review_md warn REVIEW.md'

# --- ci
doc_project ci
# Listed out of merge order. Number 1 merged longest ago, so it is the sixth.
six='[{"number":1,"mergedAt":"2026-01-01T00:00:00Z"},{"number":6,"mergedAt":"2026-06-01T00:00:00Z"},
  {"number":2,"mergedAt":"2026-02-01T00:00:00Z"},{"number":3,"mergedAt":"2026-03-01T00:00:00Z"},
  {"number":4,"mergedAt":"2026-04-01T00:00:00Z"},{"number":5,"mergedAt":"2026-05-01T00:00:00Z"}]'
doc_prs "$six"; doc_pr '*' '[]'; doc_pr 1 "$DOC_RUN"; doc_head 1 1; doc_run
next_check WP1-4a "none of the last five merged PRs has a check: ci fails, non-zero exit" \
  '[ $RC -ne 0 ] && doc_line ci fail && ! doc_line ci fail "could not be read" && doc_count fail 1'
next_check - "the pull requests are asked for by repository, base branch and merged state" \
  'grep "^pr list " "$D/gh.log" | grep -- "--repo acme/app" | grep -- "--base staging" | grep -- "--state merged" >/dev/null'
doc_prs '[]'; doc_head 0 0; doc_run
next_check WP1-4b "no PR merged and no check on the base head: ci fails, non-zero exit" \
  '[ $RC -ne 0 ] && doc_line ci fail && ! doc_line ci fail "could not be read" && doc_count fail 1'
doc_prs "$six"; doc_pr '*' '[]'; doc_pr 2 "$DOC_RUN"; doc_run
next_check WP1-4c "one of the last five merged PRs has a check: ci ok" '[ $RC -eq 0 ] && doc_line ci ok'
doc_prs "$six"; doc_pr '*' '[]'; doc_pr 2 '[{"__typename":"StatusContext","context":"ci/build"}]'; doc_run
next_check - "one has a commit status and no check run: ci ok" '[ $RC -eq 0 ] && doc_line ci ok'
doc_prs '[]'; doc_head 1 0; doc_run
next_check WP1-4d "no PR merged and a check on the base head: ci ok" '[ $RC -eq 0 ] && doc_line ci ok'
doc_prs '[]'; doc_head 0 1; doc_run
next_check - "no PR merged and a commit status on the base head: ci ok" '[ $RC -eq 0 ] && doc_line ci ok'

next_gh_reset "$D"; next_gh_rule "$D" 'pr list *' 1 $'HTTP 401\nBad credentials'; doc_run
next_check - "the PR list cannot be read: ci fails and says so on one line" \
  '[ $RC -eq 1 ] && doc_line ci fail "could not be read.*HTTP 401 Bad credentials" && [ "$(wc -l <<<"$OUT")" -eq 10 ]'
doc_prs "$six"; doc_pr '*' '[]'; next_gh_rule "$D" 'pr view 4 *' 1 'HTTP 502'; doc_run
next_check - "one PR's checks cannot be read and the others have none: could not be read" \
  '[ $RC -eq 1 ] && doc_line ci fail "could not be read.*HTTP 502"'
doc_pr 2 "$DOC_RUN"; doc_run
next_check - "one PR's checks cannot be read and another has a check: ci ok" '[ $RC -eq 0 ] && doc_line ci ok'
doc_prs '[]'; doc_head 0 0; next_gh_rule "$D" '*/status *' 1 'HTTP 502'; doc_run
next_check - "the base head's statuses cannot be read: could not be read" \
  '[ $RC -eq 1 ] && doc_line ci fail "could not be read.*HTTP 502"'

# --- plugins
doc_project plugins
user="$D/home/.claude/settings.json"; proj="$P/.claude/settings.json"; loc="$P/.claude/settings.local.json"
doc_enable "$user" pipeline@some-market=true; doc_enable "$proj" pipeline-next@other=true; doc_run
next_check - "both plugins enabled, in different files and marketplaces: plugins fails and names both" \
  '[ $RC -eq 1 ] && doc_line plugins fail "pipeline@some-market.*pipeline-next@other"'
doc_enable "$loc" pipeline@some-market=false; doc_run
next_check - "the local settings file turns one off: ok" '[ $RC -eq 0 ] && doc_line plugins ok'
doc_enable "$user" pipeline@some-market=false; doc_enable "$loc" pipeline@some-market=true; doc_run
next_check - "the local settings file turns one on: plugins fails" '[ $RC -eq 1 ] && doc_line plugins fail'
rm "$loc"; doc_enable "$user" pipeline-lite@m=true my-pipeline@m=true; doc_run
next_check - "other plugins with similar names do not count" '[ $RC -eq 0 ] && doc_line plugins ok'
for bad in '{ "enabledPlugins": ' '[]' '{"enabledPlugins":["pipeline@m"]}' ''; do
  printf '%s' "$bad" > "$loc"; doc_run
  next_check - "malformed local settings (${bad:-empty file}): warn and name the file" \
    '[ $RC -eq 0 ] && doc_line plugins warn settings.local.json && doc_count ok 9'
done
doc_enable "$user" pipeline@m=true; doc_run
next_check - "a malformed file does not hide that the others enable both: plugins fails and names it" \
  '[ $RC -eq 1 ] && doc_line plugins fail settings.local.json'

# --- claude_version
doc_project version
for v in 2.1.291 2.1.99 1.9.999 2.0.500; do
  doc_claude "$v (Claude Code)"; doc_run
  next_check - "Claude Code $v: warn" '[ $RC -eq 0 ] && doc_line claude_version warn "$v"'
done
for v in 2.1.293 2.1.1000 2.2.0 2.10.0 3.0.0; do
  doc_claude "$v (Claude Code)"; doc_run
  next_check - "Claude Code $v: ok" '[ $RC -eq 0 ] && doc_line claude_version ok "$v"'
done
doc_claude "no version here"; doc_run
next_check - "no version in the output: warn" '[ $RC -eq 0 ] && doc_line claude_version warn "could not be read"'
doc_claude "9.9.9" 1; doc_run
next_check - "claude --version fails: warn" '[ $RC -eq 0 ] && doc_line claude_version warn "could not be read"'

# --- git_version
doc_project git
# doc_git <output>: what `git --version` prints; every other call goes to the real git.
doc_git() {
  printf '#!/bin/bash\n[ "$*" != --version ] || { echo %q; exit 0; }\nexec %q "$@"\n' "$1" "$(command -v git)" > "$D/bin/git"
  chmod +x "$D/bin/git"
}
for v in 2.37.9 2.9.5 1.99.0; do
  doc_git "git version $v"; doc_run
  next_check - "git $v: warn" '[ $RC -eq 0 ] && doc_line git_version warn "${v%.*} is older than 2.38"'
done
for v in 2.38.0 2.43.0 2.100.1 3.0.0 "2.39.5 (Apple Git-154)"; do
  doc_git "git version $v"; doc_run
  next_check - "git $v: ok" '[ $RC -eq 0 ] && doc_line git_version ok'
done
doc_git "no version here"; doc_run
next_check - "no version from git: warn" '[ $RC -eq 0 ] && doc_line git_version warn "could not be read"'

# --- gh_version
doc_project gh
for v in 2.72.9 2.13.0 2.9.5 1.14.0; do
  doc_gh "gh version $v (2025-01-01)"; doc_run
  next_check "ON10-$v" "gh $v: warn, exit 0" \
    '[ $RC -eq 0 ] && doc_count warn 1 && doc_line gh_version warn "gh ${v%.*} is older than 2.73: below 2.13 .*, below 2.50 .*, below 2.73 "'
done
for v in 2.73.0 2.91.0 2.100.1 3.0.0; do
  doc_gh "gh version $v (2025-01-01)"; doc_run
  next_check "ON10-$v" "gh $v: ok" '[ $RC -eq 0 ] && doc_line gh_version ok "gh ${v%.*}$"'
done
doc_gh "no version here"; doc_run
next_check ON10-none "no version from gh: warn" '[ $RC -eq 0 ] && doc_line gh_version warn "could not be read"'
doc_gh "gh: broken" 1; doc_run
next_check ON10-fails "gh --version fails and prints nothing on stdout: warn" \
  '[ $RC -eq 0 ] && doc_line gh_version warn "could not be read"'
: > "$D/gh.log"; doc_run -- --only gh_version
next_check ON10-only "--only gh_version asks gh for its version and nothing else" \
  '[ $RC -eq 0 ] && [ "$(wc -l <<<"$OUT")" -eq 1 ] && [ "$(cat "$D/gh.log")" = --version ]'

# --- env_overrides
doc_project env
doc_run CLAUDE_CODE_EFFORT_LEVEL=high CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1
next_check - "two override variables set: warn and name only those two" \
  '[ $RC -eq 0 ] && doc_line env_overrides warn "CLAUDE_CODE_EFFORT_LEVEL.*CLAUDE_CODE_SUBAGENT_MODEL_FORCE" && ! grep -Eq "SUBAGENT_MODEL([^_]|$)" <<<"$OUT"'
doc_run CLAUDE_CODE_SUBAGENT_MODEL=opus
next_check - "the third one set: warn" \
  '[ $RC -eq 0 ] && grep -Eq "env_overrides status=warn .*SUBAGENT_MODEL([^_]|$)" <<<"$OUT"'

# --- arguments
doc_project only
rm "$P/REVIEW.md"; doc_prs '[]'; doc_head 0 0; doc_run -- --only review_md
next_check - "--only prints that check alone and its exit code ignores the others" \
  '[ $RC -eq 0 ] && [ "$(wc -l <<<"$OUT")" -eq 1 ] && doc_line review_md warn && [ ! -s "$D/gh.log" ]'
doc_run -- --only ci
next_check - "--only ci with no check: one failing line, exit 1" \
  '[ $RC -eq 1 ] && [ "$(wc -l <<<"$OUT")" -eq 1 ] && doc_line ci fail'
for args in "--only nope" "--only" "--fix"; do
  # shellcheck disable=SC2086
  doc_run -- $args
  next_check - "usage error ($args): exit 2, usage shown, no check line" \
    '[ $RC -eq 2 ] && [ -z "$OUT" ] && grep -q "^Usage: next-doctor.sh" <<<"$ERR"'
done
