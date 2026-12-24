# sandbox.sh — the sandbox repositories: whether they may be written to, their clones, the
# reset and the issues. Sourced by run.sh.
#
# Only what is the suite's own is closed or deleted on GitHub: issues whose title ends in a run
# tag, and pull requests and branches named feature/<number of such an issue>-. The sandbox
# repository is shared with the calibration suite. The base branch is moved without asking.
BASE_TAG=sim-base
TAG_RE=' \[s[0-9]{8}\]$'
RUN_TAG="[s$(date -u +%d%H%M%S)]"

no_repo() { abort_run no-repo; say "$1 is not on GitHub, or this account cannot see it"; exit 1; }
plain_name() { # <address>: owner/name in lower case
  local n="${1,,}"
  n="${n%/}" n="${n%.git}" n="${n//://}"
  printf '%s' "$n" | grep -oE '[^/]+/[^/]+$'
}
# guard_local <owner/name>: refuses the repository this checkout is of, without a call.
guard_local() {
  local own config
  config="$(git -C "$TOP" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)/../pipeline.config"
  for own in "$(plain_name "$(git -C "$TOP" remote get-url origin 2>/dev/null)")" "${PIPELINE_REPO:-}" \
    "$(sed -n 's/^\(export \)\{0,1\}PIPELINE_REPO=["'\'']\{0,1\}\([^"'\'' ]*\).*/\2/p' "$config" 2>/dev/null | tail -n 1)"; do
    [ "${1,,}" != "${own,,}" ] || die "$1 is this checkout's own repository, not a sandbox; nothing was changed"
  done
}
# guard <owner/name>: the same, also for an old name of that repository. No such repository: abort.
guard() {
  local name
  guard_local "$1"
  if ! name="$(gh repo view "$1" --json nameWithOwner --jq .nameWithOwner 2>"$WORK/err" </dev/null)"; then
    grep -qiE 'could not resolve|not found' "$WORK/err" && return 1
    die "$1 could not be looked up: $(tail -n 1 "$WORK/err")"
  fi
  guard_local "$name"
}

# use_repo <owner/name> <clone> <base branch>: the repository the functions below work on.
use_repo() {
  REPO="$1" CLONE="$2" BASE="$3"
  STATE="$CLONE/.claude/scratch/pipeline-next"
  guard "$REPO" || no_repo "$REPO"
  open_clone
}
in_clone() { git -C "$CLONE" "$@"; }
# open_clone: makes the clone. One that this suite did not make is left alone: a reset deletes
# everything in it.
open_clone() {
  [ -e "$CLONE" ] || new_clone
  [ "$(in_clone config --local --get sim.clone 2>/dev/null)" = true ] \
    && [ "$(plain_name "$(in_clone config --local --get remote.origin.url)")" = "${REPO,,}" ] \
    || die "$CLONE is not the suite's clone of $REPO; set SIM_DIR to another folder"
}
# new_clone: an empty clone in the place of the old one, whose objects and reflogs hold what
# earlier runs merged.
new_clone() {
  local path
  if [ -e "$CLONE" ]; then
    while IFS= read -r path; do rm -rf -- "$path"; done < <(in_clone worktree list --porcelain | sed -n 's/^worktree //p')
    rm -rf -- "$CLONE"
  fi
  mkdir -p "$(dirname "$CLONE")" && git init -q -b "$BASE" "$CLONE" && in_clone config sim.clone true \
    && in_clone config maintenance.auto false && in_clone remote add origin "https://github.com/$REPO.git" \
    && in_clone config remote.origin.tagOpt --no-tags || die "$CLONE could not be made"
}
# fill_clone: a new clone with the base branch checked out. The branches that GitHub has besides
# it now are shut out, also from later fetches: they hold solutions of these issues. Those that
# the run pushes come in. No tag does.
fill_clone() {
  local head
  new_clone
  in_clone ls-remote --heads origin > "$WORK/heads" || die "the branches of $REPO could not be listed"
  while read -r _ head; do
    [ "$head" = "refs/heads/$BASE" ] || in_clone config --add remote.origin.fetch "^$head" || die "$CLONE could not be made"
  done < "$WORK/heads"
  in_clone fetch -q origin || die "$REPO could not be fetched"
  in_clone checkout -q -B "$BASE" "origin/$BASE" && in_clone remote set-head origin "$BASE" >/dev/null || die "$REPO has no branch $BASE"
}
# tagged: the commit of sim-base on GitHub, fetched. Nothing when there is no such tag.
tagged() {
  local ref
  ref="$(in_clone ls-remote origin "refs/tags/$BASE_TAG")" || die "the tags of $REPO could not be listed"
  [ -n "$ref" ] || return 0
  in_clone fetch -q origin "refs/tags/$BASE_TAG" && in_clone rev-parse 'FETCH_HEAD^{commit}' || die "$BASE_TAG of $REPO could not be fetched"
}
is_root() { [ "$(in_clone rev-list --count "$1")" = 1 ]; }

# sweep: the issues, pull requests and branches that earlier runs left on GitHub.
sweep() {
  local n state head
  local -A ours=()
  gh issue list --repo "$REPO" --state all --limit 5000 --json number,title,state </dev/null > "$WORK/issues" \
    || die "the issues of $REPO could not be listed"
  while read -r n state; do ours[$n]="$state"; done \
    < <(jq -r --arg re "$TAG_RE" '.[] | select(.title | test($re)) | "\(.number) \(.state)"' "$WORK/issues")
  gh pr list --repo "$REPO" --state open --limit 1000 --json number,headRefName </dev/null > "$WORK/prs" \
    || die "the pull requests of $REPO could not be listed"
  while read -r n head; do
    [[ "$head" =~ ^feature/([0-9]+)- ]] && [ -n "${ours[${BASH_REMATCH[1]}]:-}" ] || continue
    gh pr close "$n" --repo "$REPO" >/dev/null </dev/null || die "the pull request #$n could not be closed"
  done < <(jq -r '.[] | "\(.number) \(.headRefName)"' "$WORK/prs")
  in_clone ls-remote --heads origin 'refs/heads/feature/*' > "$WORK/heads" || die "the branches of $REPO could not be listed"
  while read -r _ head; do
    [[ "$head" =~ ^refs/heads/feature/([0-9]+)- ]] && [ -n "${ours[${BASH_REMATCH[1]}]:-}" ] || continue
    in_clone push -q origin --delete "$head" || die "the branch $head could not be deleted"
  done < "$WORK/heads"
  for n in "${!ours[@]}"; do
    [ "${ours[$n]}" = OPEN ] || continue
    gh issue close "$n" --repo "$REPO" --reason "not planned" >/dev/null </dev/null || die "the issue #$n could not be closed"
  done
}

# write_settings <pipeline.config to start from>: the clone's own two files, which git ignores
# there whatever the project says: a commit of the run must never pick them up. The second one
# keeps the instructions of whoever runs the suite out of the session and its agents.
write_settings() {
  local own="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
  printf '%s\n' /pipeline.config /.claude/settings.local.json > "$CLONE/.git/info/exclude" || die "cannot write in $CLONE"
  awk -v repo="$REPO" -v arm="$WORK/arm" '
    /^PIPELINE_REPO=/ { printf "PIPELINE_REPO=\"%s\"\n", repo; next }
    /^set \+a/ { while ((getline line < arm) > 0) print line }
    { print }' "$1" > "$CLONE/pipeline.config" \
    && mkdir -p "$CLONE/.claude" && jq --arg own "$own" '.claudeMdExcludes = [$own + "/CLAUDE.md", $own + "/rules/**"]' \
      "$SIM/template/claude-settings.local.json" > "$CLONE/.claude/settings.local.json" \
    || die "the settings could not be written into $CLONE"
  [ -z "$(in_clone status --porcelain)" ] || die "the clone is not clean with its settings: $(in_clone status --porcelain | head -n 3)"
}

reset_sandbox() {
  local at
  at="$(tagged)" || exit 1
  [ -n "$at" ] || die "$REPO has no tag $BASE_TAG; run --bootstrap first"
  is_root "$at" || die "$BASE_TAG of $REPO has older commits below it, which hold solutions; run --bootstrap first"
  sweep
  in_clone push -q --force origin "$at:refs/heads/$BASE" || die "$BASE of $REPO could not be put back"
  fill_clone
  write_settings "$SIM/template/pipeline.config"
}
# base_ci <fixture>: waits until every workflow run of the clone's commit has ended, and is 0 when
# they are green. Anything else ends this fixture's run: a session on a red base measures the base.
base_ci() {
  local head runs state began seen="" now
  head="$(in_clone rev-parse HEAD)" began="$(date +%s)"
  while :; do
    # A read that fails counts as no run.
    runs="$(gh api "repos/$REPO/actions/runs?head_sha=$head&per_page=100" </dev/null 2>/dev/null)" || runs=""
    state="$(jq -r '[.workflow_runs[] | if .status != "completed" then "pending"
        elif .conclusion | IN("success", "skipped", "neutral") then "green" else "red" end]
      | if length == 0 then "none" elif index("pending") then "pending" elif index("red") then "red" else "green" end' \
      <<<"$runs" 2>/dev/null)" || state=none
    now=$(($(date +%s) - began))
    case "${state:=none}" in
      none) ;;
      *) seen="${seen:-$now}" ;;&
      green) emit "SIM-NOTE base_ci=green fixture=$1 commit=${head:0:12} seen_after=$seen green_after=$now"; return 0 ;;
      red) abort_run base-ci-red "$1"; return 1 ;;
    esac
    [ "$now" -lt "$SIM_BASE_CI_WAIT" ] || { abort_run "base-ci-$state" "$1"; return 1; }
    sleep "${SIM_RETRY_WAIT:-10}"
  done
}
# reset_replay <fixture>: 1 when its base is not green, and then the run has its SIM-ABORT.
reset_replay() {
  local out try
  sweep
  # harvest.sh takes its repository from the current folder.
  out="$(cd "$TOP" && bash "$SIM/harvest.sh" --push "${DIR[$1]}" --to "$REPO")" || die "the base of $1 was not pushed: $out"
  fill_clone
  write_settings "$SIM/lib/replay.config"
  base_ci "$1" || return 1
  # In a new repository only the pushed base can show that there is CI, and pipeline-next starts
  # no run without. The check appears a little after the push. A run without it says so itself.
  for try in {1..12}; do
    (cd "$CLONE" && clean bash "$NEXT/scripts/next-doctor.sh" --only ci </dev/null 9>&-) >/dev/null 2>&1 && return
    [ "$try" = 12 ] || sleep "${SIM_RETRY_WAIT:-10}"
  done
}

# file_issues <fixture>...: in this order, so that a named fixture has its number.
file_issues() {
  local name other body url numbers=()
  for name in "$@"; do
    body="$(cat "${DIR[$name]}/body.md")"
    for other in $(named_by "$name"); do
      body="${body//"{{issue:$other}}"/"${ISSUE[$other]}"}"
      EXPECT[$name]="${EXPECT[$name]//"{{issue:$other}}"/"${ISSUE[$other]}"}"
    done
    url="$(gh issue create --repo "$REPO" --title "$(cat "${DIR[$name]}/title.txt") $RUN_TAG" --body "$body" --label ready </dev/null)" \
      && [[ "$url" =~ /issues/([0-9]+)$ ]] || die "the issue of $name could not be filed: $url"
    ISSUE[$name]="${BASH_REMATCH[1]}"
    numbers+=("${ISSUE[$name]}")
  done
  emit "SIM-ISSUES ${numbers[*]}"
}

# --- Setting a repository up --------------------------------------------------------------

setup_plugin() { (cd "$CLONE" && clean bash "$NEXT/scripts/$1" </dev/null 9>&-) || die "$1 found a problem in $REPO"; }

bootstrap() {
  : > "$WORK/arm"
  use_repo "$SIM_REPO" "$SIM_DIR" main
  local at tree
  fill_clone
  in_clone rm -rq --ignore-unmatch . && cp -R "$SIM/template/." "$CLONE/" \
    && rm -f -- "$CLONE/pipeline.config" "$CLONE/claude-settings.local.json" && in_clone add -A || die "the project could not be copied into $CLONE"
  # One commit without a parent: what is below it, an agent can read. Its message says nothing
  # of a suite, for the same reason.
  tree="$(in_clone write-tree)" && at="$(tagged)" || die "the project could not be committed"
  if [ -z "$at" ] || ! is_root "$at" || [ "$(in_clone rev-parse "$at^{tree}")" != "$tree" ]; then
    at="$(in_clone commit-tree "$tree" -m "feat: calibctl, a small task ledger")" || die "the project could not be committed"
  fi
  in_clone reset -q --hard "$at" || die "the project could not be committed"
  write_settings "$SIM/template/pipeline.config"
  setup_plugin next-init.sh
  [ -z "$(in_clone status --porcelain)" ] || die "next-init.sh changed the project; dev/sim/template/ lacks: $(in_clone diff | grep '^+[^+]')"
  in_clone push -q --force origin "$at:refs/heads/main" "$at:refs/tags/$BASE_TAG" \
    || die "$BASE_TAG could not be pushed"
  setup_plugin next-doctor.sh
  emit "SIM-NOTE bootstrap=done repository=$REPO $BASE_TAG=$at"
}

bootstrap_replay() {
  [ -n "$SIM_REPLAY_REPO" ] || usage "--bootstrap --replay needs SIM_REPLAY_REPO"
  local first="" dir
  : > "$WORK/arm"
  if ! guard "$SIM_REPLAY_REPO"; then
    [ "$CREATE" = 1 ] || no_repo "$SIM_REPLAY_REPO"
    gh repo create "$SIM_REPLAY_REPO" --private </dev/null || die "$SIM_REPLAY_REPO could not be created"
  fi
  for dir in "$SIM"/replay/*/; do [ ! -d "$dir" ] || { dir="${dir%/}"; first="${dir##*/}"; DIR[$first]="$dir"; break; }; done
  if [ -z "$first" ]; then emit "SIM-NOTE bootstrap=no-fixture repository=$SIM_REPLAY_REPO"; return; fi
  use_repo "$SIM_REPLAY_REPO" "$SIM_DIR-replay" staging
  reset_replay "$first" || return 1
  setup_plugin next-init.sh
  setup_plugin next-doctor.sh
  emit "SIM-NOTE bootstrap=done repository=$REPO base=$(in_clone rev-parse HEAD)"
}
