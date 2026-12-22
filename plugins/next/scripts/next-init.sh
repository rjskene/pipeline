#!/bin/bash
# next-init.sh — set a project up for pipeline-next. Run by /pipeline-next:init.
#
# The skill asks the owner; this script takes the answers as flags and records them.
# It never prompts. Phases, one line each:
#   NEXT: <phase> status=<ok|created|skip|fail> detail=<msg>
#   branches   create the base branch on GitHub from main when it is missing
#   config     create pipeline.config, or add only the settings it lacks
#   gitignore  ignore pipeline.config and the runtime folders under .claude/
#   labels     create or update the labels of contract/labels.psv
#   verify     remind the owner to run /verify once and commit the skill it records
#
# Files written: pipeline.config and .gitignore, nothing under .claude/. On GitHub:
# one ref creation and the labels; nothing is moved, forced or deleted.
# A setting pipeline.config already has is never changed. Safe to run twice.
# Exit: 0 ok, 1 a phase failed, 2 usage error or not the main checkout.
set -uo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LABELS_PSV="$SELF_DIR/../contract/labels.psv"
# shellcheck disable=SC1091
source "$SELF_DIR/lib/repo-contract-setup.sh"

RELEASE_BRANCH="main"
VERIFY_SKILL=".claude/skills/verify/SKILL.md"
GITIGNORE_ENTRIES=(pipeline.config .claude/worktrees/ .claude/scratch/ .claude/logs/)

usage() {
  cat <<'USAGE'
Usage: next-init.sh [flag <value>]...
  --base <branch>            base branch for pull requests (default: staging)
  --prefix <name>            worktree folder prefix (default: wt)
  --install-cmd <cmd>        installs dependencies in a new worktree
  --seed-cmd <cmd>           seeds a database in a new worktree
  --test-cmd <cmd>           the test command
  --browser-surface <bool>   true or false; true needs --browser-test-cmd
  --browser-test-cmd <cmd>   runs the browser suite
  --browser-ci-check <name>  the CI check that runs the browser suite
  --acceptance-cmd <cmd>     runs only the files given; {files} marks where they go
  --check-cmd <cmd>          fast extra check, run after the acceptance tests pass
  --lock-paths <paths>       guard files to lock, separated by spaces
  --help
An empty value is the same as leaving the flag out. A setting that is already in
pipeline.config keeps its value.
USAGE
}
die() { echo "next-init: $1" >&2; exit 2; }

# The answers, by setting name.
declare -A ANSWER=()
while [ $# -gt 0 ]; do
  case "$1" in
    --base)             key=PIPELINE_BASE_BRANCH ;;
    --prefix)           key=PIPELINE_WORKTREE_PREFIX ;;
    --install-cmd)      key=PIPELINE_INSTALL_CMD ;;
    --seed-cmd)         key=PIPELINE_SEED_CMD ;;
    --test-cmd)         key=PIPELINE_TEST_CMD ;;
    --browser-surface)  key=PIPELINE_NEXT_BROWSER_SURFACE ;;
    --browser-test-cmd) key=PIPELINE_NEXT_BROWSER_TEST_CMD ;;
    --browser-ci-check) key=PIPELINE_NEXT_BROWSER_CI_CHECK ;;
    --acceptance-cmd)   key=PIPELINE_NEXT_ACCEPTANCE_CMD ;;
    --check-cmd)        key=PIPELINE_NEXT_CHECK_CMD ;;
    --lock-paths)       key=PIPELINE_NEXT_LOCK_PATHS ;;
    --help|-h) usage; exit 0 ;;
    *) usage >&2; die "unknown flag: $1" ;;
  esac
  [ $# -ge 2 ] || { usage >&2; die "$1 needs a value"; }
  if [ -n "$2" ]; then ANSWER[$key]="$2"; else unset "ANSWER[$key]"; fi
  shift 2
done

# Worktrees get a copy of the main checkout's pipeline.config, so a config written in
# one of them would be lost.
TOP="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not in a git repository"
cd "$TOP" || die "cannot enter $TOP"
git_dir="$(cd "$(git rev-parse --git-dir)" && pwd -P)"
common_dir="$(cd "$(git rev-parse --git-common-dir)" && pwd -P)"
[ "$git_dir" = "$common_dir" ] || die "this is a linked worktree; run init in the main checkout"

rc=0
# One line per phase, whatever the message holds.
say() {
  printf 'NEXT: %s status=%s detail=%s\n' "$1" "$2" "$(printf '%s' "$3" | tr '\n\r\t' '   ')"
  [ "$2" != fail ] || rc=1
}

# --- pipeline.config, read ----------------------------------------------------
CONFIG="$TOP/pipeline.config"
# Only the file counts here. A value left in the environment, perhaps by another
# project, must not pass for one the file has.
# shellcheck disable=SC2086
unset ${!PIPELINE_@}

# load_config <file>: read its PIPELINE_* settings into CFG. The file is sourced, in a
# subshell, because that is how every other script reads it. Fails when the file does
# not parse or ends the shell early.
declare -A CFG=()
load_config() {
  local k v
  CFG=()
  bash -n "$1" 2>/dev/null || return 1
  while IFS= read -r -d '' k && IFS= read -r -d '' v; do CFG[$k]="$v"; done < <(
    set +u
    # shellcheck disable=SC1090
    . "$1" >/dev/null 2>&1 </dev/null
    for k in "${!PIPELINE_@}"; do
      [ -z "${!k+x}" ] || printf '%s\0%s\0' "$k" "${!k}"
    done
    printf 'END\0\0'
  )
  [ -n "${CFG[END]+x}" ]
}

if [ -e "$CONFIG" ] && ! load_config "$CONFIG"; then
  say config fail "pipeline.config cannot be read as shell; fix it and run init again (nothing was changed)"
  exit 1
fi

# The value in force after this run: the file's, else the answer, else the default.
effective() { printf '%s' "${CFG[$1]-${ANSWER[$1]:-${2:-}}}"; }

if [ "${ANSWER[PIPELINE_NEXT_BROWSER_SURFACE]+x}" ]; then
  case "${ANSWER[PIPELINE_NEXT_BROWSER_SURFACE]}" in
    false) ;;
    true) [ -n "$(effective PIPELINE_NEXT_BROWSER_TEST_CMD)" ] \
            || die "--browser-surface true needs --browser-test-cmd, or a non-empty PIPELINE_NEXT_BROWSER_TEST_CMD in pipeline.config" ;;
    *) die "--browser-surface takes true or false" ;;
  esac
fi
BASE="$(effective PIPELINE_BASE_BRANCH staging)"
PREFIX="$(effective PIPELINE_WORKTREE_PREFIX wt)"
{ [[ "$BASE" != -* ]] && git check-ref-format "refs/heads/$BASE"; } || die "PIPELINE_BASE_BRANCH is not a branch name: '$BASE'"
[[ "$PREFIX" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "PIPELINE_WORKTREE_PREFIX is not usable in a folder name: '$PREFIX'"

REPO="$(effective PIPELINE_REPO)"
[ -n "$REPO" ] || REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null)" || REPO=""
NO_REPO="gh cannot tell which GitHub repository this is; check 'gh auth status' and the remote"

# --- branches -----------------------------------------------------------------
# Prints the commit at the head of a branch on GitHub; fails when there is none.
branch_sha() { gh api "repos/$REPO/git/ref/heads/$1" --jq .object.sha 2>/dev/null; }

if [ -z "$REPO" ]; then
  say branches fail "$NO_REPO"
elif [ "$BASE" = "$RELEASE_BRANCH" ]; then
  say branches skip "the base branch is $RELEASE_BRANCH"
elif branch_sha "$BASE" >/dev/null; then
  say branches ok "$BASE exists on $REPO"
elif ! main_sha="$(branch_sha "$RELEASE_BRANCH")" || [ -z "$main_sha" ]; then
  say branches fail "cannot read $RELEASE_BRANCH on $REPO, so $BASE was not created"
# This call only creates a ref. GitHub refuses it when the branch already exists.
elif err="$(gh api -X POST "repos/$REPO/git/refs" -f "ref=refs/heads/$BASE" -f "sha=$main_sha" 2>&1 >/dev/null)"; then
  say branches created "$BASE created on $REPO from $RELEASE_BRANCH"
else
  say branches fail "could not create $BASE on $REPO: $err"
fi

# --- config, write ------------------------------------------------------------
# assignment <key> <value>: a line that gives back exactly <value> when sourced and
# runs none of it. Plain quotes where they are enough: some hooks read the file without
# a shell and only strip one pair of quotes.
assignment() {
  if [[ "$2" == *[[:cntrl:]]* ]]; then printf '%s=%q\n' "$1" "$2"
  elif [[ "$2" != *[\$\`\\\"]* ]]; then printf '%s="%s"\n' "$1" "$2"
  elif [[ "$2" != *\'* ]]; then printf "%s='%s'\n" "$1" "$2"
  else printf '%s=%q\n' "$1" "$2"; fi
}

# write_config <key>...: add these settings to pipeline.config, each with its effective
# value. They go before the last `set +a`, if any, because a setting below it is not
# exported. The new text is checked before it replaces the old.
write_config() {
  local tmp k last="" ok=1
  tmp="$(mktemp)" || return 1
  if [ -e "$CONFIG" ]; then last="$(grep -n '^set +a' "$CONFIG" | tail -1 | cut -d: -f1)"; fi
  {
    if [ -n "$last" ]; then head -n "$((last - 1))" "$CONFIG"
    elif [ -e "$CONFIG" ]; then
      cat "$CONFIG"
      [ -z "$(tail -c1 "$CONFIG")" ] || echo
    else
      echo "# pipeline.config — generated by /pipeline-next:init. For this machine only; git-ignored."
      echo "# Every setting must stay between the two set lines, which export them."
      echo "set -a"
    fi
    for k in "$@"; do assignment "$k" "${NEW[$k]}"; done
    if [ -n "$last" ]; then tail -n "+$last" "$CONFIG"
    elif [ ! -e "$CONFIG" ]; then echo "set +a"; fi
  } > "$tmp"
  # In a subshell: CFG must go on holding what the project's own file says.
  (load_config "$tmp" || exit 1
   for k in "$@"; do [ "${CFG[$k]-}" = "${NEW[$k]}" ] || exit 1; done) || ok=0
  # Copy the text, not the file, so that permissions and a symlink survive.
  [ "$ok" = 0 ] || cat "$tmp" > "$CONFIG" || ok=0
  rm -f "$tmp"
  [ "$ok" = 1 ]
}

# setup-worktree.sh stops on an unset install or seed command, so these two are
# recorded even when empty.
declare -A NEW=(
  [PIPELINE_REPO]="$REPO"
  [PIPELINE_BASE_BRANCH]="$BASE"
  [PIPELINE_WORKTREE_PREFIX]="$PREFIX"
  [PIPELINE_INSTALL_CMD]=""
  [PIPELINE_SEED_CMD]=""
)
for k in "${!ANSWER[@]}"; do NEW[$k]="${ANSWER[$k]}"; done
add=() kept=""
for k in PIPELINE_REPO PIPELINE_BASE_BRANCH PIPELINE_WORKTREE_PREFIX PIPELINE_INSTALL_CMD \
         PIPELINE_SEED_CMD PIPELINE_TEST_CMD PIPELINE_NEXT_BROWSER_SURFACE \
         PIPELINE_NEXT_BROWSER_TEST_CMD PIPELINE_NEXT_BROWSER_CI_CHECK \
         PIPELINE_NEXT_ACCEPTANCE_CMD PIPELINE_NEXT_CHECK_CMD PIPELINE_NEXT_LOCK_PATHS; do
  [ "${NEW[$k]+x}" ] || continue
  if [ -z "${CFG[$k]+x}" ]; then add+=("$k")
  elif [ "${ANSWER[$k]+x}" ] && [ "${CFG[$k]}" != "${ANSWER[$k]}" ]; then
    kept+="; kept $k=${CFG[$k]} (the answer was: ${ANSWER[$k]})"
  fi
done

if [ -z "$REPO" ]; then
  say config fail "$NO_REPO"
elif [ -e "$CONFIG" ] && [ -z "${CFG[PIPELINE_REPO]-unset}" ]; then
  say config fail "PIPELINE_REPO is empty in pipeline.config; set it to $REPO and run init again"
elif [ "${#add[@]}" = 0 ]; then
  say config ok "nothing to add$kept"
else
  status=created; [ ! -e "$CONFIG" ] || status=ok
  if write_config "${add[@]}"; then say config "$status" "added ${add[*]}$kept"
  else say config fail "could not add ${add[*]} to pipeline.config"; fi
fi

# --- gitignore ----------------------------------------------------------------
added=() missing=()
for entry in "${GITIGNORE_ENTRIES[@]}"; do
  if [ "$(contract_ensure_gitignore_entry "$entry" 2>/dev/null)" = appended ]; then added+=("$entry"); fi
  contract_gitignore_has_entry "$entry" || missing+=("$entry")
done
if [ "${#missing[@]}" -gt 0 ]; then say gitignore fail "could not add ${missing[*]} to .gitignore"
elif [ "${#added[@]}" -gt 0 ]; then say gitignore created "added ${added[*]}"
else say gitignore ok "all ${#GITIGNORE_ENTRIES[@]} entries present"; fi

# --- labels -------------------------------------------------------------------
# contract_seed_labels takes the project's own label names from these variables.
for k in EXCLUDED LATER HUMAN BRAINSTORM; do
  k="PIPELINE_LABELS_$k"
  [ -z "${CFG[$k]-}" ] || printf -v "$k" '%s' "${CFG[$k]}"
done
if [ -z "$REPO" ]; then
  say labels fail "$NO_REPO"
else
  log="$(mktemp)"
  if contract_seed_labels "$REPO" < "$LABELS_PSV" > "$log" 2>&1 && [ "$CONTRACT_SEEDED_COUNT" -gt 0 ]; then
    say labels ok "$CONTRACT_SEEDED_COUNT labels created or updated on $REPO"
  else
    say labels fail "${CONTRACT_SEED_FAILED:-all} of ${CONTRACT_SEEDED_COUNT:-the} labels failed on $REPO: $(grep -v '^Seeded ' "$log" | tail -1)"
  fi
  rm -f "$log"
fi

# --- verify -------------------------------------------------------------------
if git ls-files --error-unmatch "$VERIFY_SKILL" >/dev/null 2>&1; then
  say verify ok "$VERIFY_SKILL is in the repository"
else
  say verify skip "owner: run the built-in /verify once in the main checkout, then commit $VERIFY_SKILL"
fi
exit "$rc"
