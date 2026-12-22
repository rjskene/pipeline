#!/bin/bash
# next-intake.sh — a run's first stage: which issues it takes, and which it leaves alone
# and why. A parked issue that the owner names again starts over from here.
#
# Usage: next-intake.sh [--resume] [<issue>...]
#   Without numbers: every open issue labelled `ready`; with --resume also those labelled
#   in-progress or pr-open. With numbers: those, whatever their stage; `ready` is not needed.
#
# Prints one line for each candidate, then the slate:
#   INTAKE: issue=#N state=<new|requeued|resumed|held|refused> reason=<token|none>
#   SLATE=<csv|none>
# Exit: 0, also for an empty slate; 1 GitHub could not be read (the list, or every one of
# the candidates) or the project is not set up, with no SLATE line; 2 usage error.
#
# The opener check comes first for every candidate. Until it has passed, nothing the
# opener wrote is read. A held issue keeps its labels. Reasons:
#   opener-untrusted   the opener has no write access; the check posts its comment and label
#   gh-error, not-found, pull-request, closed, merged
#   parked             labelled block-failed and not named
#   label-<key>        a label of contract/labels.psv that keeps an issue out of runs;
#                      label-manual-merge, of the current plugin; label-next-major
#   body-<token>       next-validate-issue-body.sh's token
#   requeue-<token>    the parked issue could not start over; stderr says why
#
# A named issue labelled block-failed is requeued: its open pull requests are closed; its
# branches, worktrees, run state and scratch folder are deleted; then block-failed becomes
# ready. The branches are found from the worktrees' folder names, so a worktree goes after
# its branch, and the label last: naming the issue again finishes a requeue that stopped.
# Anything that is not surely the issue's own holds the issue before a change is made.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

note() { echo "next-intake.sh: $*" >&2; }
die() { note "$1"; exit "${2:-1}"; }

resume=0; issues=()
declare -A seen=()
while [ $# -gt 0 ]; do
  case "$1" in
    --resume) resume=1 ;;
    *)
      n="${1#\#}"
      [[ "$n" =~ ^[1-9][0-9]{0,14}$ ]] || die "Usage: next-intake.sh [--resume] [<issue>...]" 2
      [ -n "${seen[$n]:-}" ] || { seen[$n]=1; issues+=("$n"); } ;;
  esac
  shift
done
named="${#issues[@]}"

# --- The main checkout and its config, loaded as usage-gate.sh does ----------------
root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  root="$(dirname "$common")"
fi
# A requeue deletes folders under $root, so it has to be the main checkout itself.
root="$(cd "${root:-$PWD}" 2>/dev/null && pwd -P)" && cd "$root" \
  && [ "$(git rev-parse --show-toplevel 2>/dev/null)" = "$root" ] \
  && [ "$(git rev-parse --path-format=absolute --git-dir)" = "$(git rev-parse --path-format=absolute --git-common-dir)" ] \
  || die "not the main checkout of a project: ${root:-$PWD}"
cfg="$root/pipeline.config"
if [ -f "$cfg" ]; then
  # Bash stops loading at a syntax error, and a renamed held label would be missed.
  bash -n "$cfg" 2>/dev/null || die "$cfg has a syntax error"
  # `declare -px NAME` prints a re-runnable export of the caller's value.
  preset=""
  while IFS= read -r name; do
    preset+="$(declare -px "$name")"$'\n'
  done < <(compgen -e | grep '^PIPELINE_' || true)
  set +u -a
  # shellcheck disable=SC1090
  . "$cfg" >/dev/null 2>&1 </dev/null || true
  set -u +a
  eval "$preset"
fi
export PIPELINE_PROJECT_ROOT="$root" GIT_TERMINAL_PROMPT=0
repo="${PIPELINE_REPO:-}"; base="${PIPELINE_BASE_BRANCH:-}"; prefix="${PIPELINE_WORKTREE_PREFIX:-wt}"
[ -n "$repo" ] && [ -n "$base" ] || die "PIPELINE_REPO or PIPELINE_BASE_BRANCH is not set in $cfg"

tmp="$(mktemp -d)" || die "no temporary folder"
trap 'rm -rf "$tmp"' EXIT
gh_read() { gh "$@" 2>"$tmp/err" </dev/null; }
last_error() { tail -n 1 "$tmp/err" 2>/dev/null; }

# --- The labels that hold an issue: "<reason> <label name>" --------------------------
# shellcheck source=/dev/null
source "$SELF_DIR/lib/repo-contract-setup.sh"
HOLDS=()
hold_label() { # <reason> <names, separated by |>
  local name; local -a names
  IFS='|' read -r -a names <<<"$2"
  for name in "${names[@]}"; do [ -z "$name" ] || HOLDS+=("$1 $name"); done
}
held_rows=0
while IFS='|' read -r key default _; do
  case "$key" in
    HUMAN|EXCLUDED|LATER|BRAINSTORM|needs-repro|needs-consolidation)
      hold_label "label-${key,,}" "$(resolve_label_name "$key" "$default")"; held_rows=$((held_rows + 1)) ;;
  esac
done < "$SELF_DIR/../contract/labels.psv"
[ "$held_rows" -eq 6 ] || die "contract/labels.psv lacks a label that keeps issues out of runs"
hold_label label-manual-merge manual-merge
hold_label label-next-major "$(resolve_label_name NEXT next)|next-major-release"

# has_label <name>: whether the issue at hand carries it. GitHub ignores the case.
LABELS=""
has_label() { grep -qixF -- "$1" <<<"$LABELS"; }

# --- Requeue ------------------------------------------------------------------------
# requeue <issue>: 0, or 1 with the reason in WHY.
stop() { WHY="requeue-$1"; note "#$n: $2"; return 1; }
requeue() {
  local n="$1" trees="$root/.claude/worktrees" kind value path="" slug type branch found prs pr others label
  local -a paths=() branches=()
  local -A known=() tree_branch=() locked=() elsewhere=()
  [ ! -d "$trees" ] || trees="$(cd "$trees" && pwd -P)"

  # What there is: every round's worktree, and a folder that a stopped setup or removal left.
  git worktree list --porcelain > "$tmp/trees" 2>"$tmp/err" || { stop git-error "$(last_error)"; return; }
  while read -r kind value; do
    case "$kind" in
      worktree) path="$value"; own_tree "$path" && { paths+=("$path"); known["$path"]=1; } ;;
      branch) if own_tree "$path"; then tree_branch["$path"]="${value#refs/heads/}"; else elsewhere["${value#refs/heads/}"]=1; fi ;;
      locked) locked["$path"]=1 ;;
    esac
  done < "$tmp/trees"
  for path in "$trees/$prefix-$n-"*; do
    [ -e "$path" ] || [ -L "$path" ] || continue
    [ -n "${known["$path"]:-}" ] || paths+=("$path")
  done
  git ls-remote --heads origin > "$tmp/heads" 2>"$tmp/err" </dev/null || { stop git-error "origin: $(last_error)"; return; }
  sed -i 's#^[^\t]*\trefs/heads/##' "$tmp/heads"

  # Each one's branch. setup-worktree.sh names the folder after it: <prefix>-<N>-<slug>
  # for <type>/<slug>.
  for path in "${paths[@]}"; do
    slug="${path##*/"$prefix-$n-"}"
    [ -z "${locked["$path"]:-}" ] || { stop locked "the worktree is locked: $path"; return; }
    found=()
    for type in feature fix chore docs refactor test perf ci build revert; do
      branch="$type/$slug"
      if [ -n "${tree_branch["$path"]:-}" ]; then
        [ "${tree_branch["$path"]}" != "$branch" ] || found+=("$branch")
      elif [ -z "${elsewhere["$branch"]:-}" ] && { local_branch "$branch" || grep -qxF -- "$branch" "$tmp/heads"; }; then
        found+=("$branch")
      fi
    done
    if [ -n "${tree_branch["$path"]:-}" ] && [ "${#found[@]}" -eq 0 ]; then
      stop branch "$path is on ${tree_branch["$path"]}, which is not the branch it was made for"; return
    elif [ "${#found[@]}" -gt 1 ]; then
      stop branch "$path has no branch checked out, and its own may be any of: ${found[*]}"; return
    fi
    for branch in "${found[@]}"; do
      if [ "$branch" = "$base" ] || [ "$branch" = "${PIPELINE_NEXT_BRANCH:-next}" ]; then
        stop branch "$path is on $branch, a branch that pull requests go into"; return
      fi
      branches+=("$branch")
    done
  done

  # Its pull requests. A fork's branch may have the same name; that one is not the run's.
  prs="$(gh_read pr list --repo "$repo" --state open --limit 1000 \
    --json number,headRefName,isCrossRepository,body,closingIssuesReferences)" \
    || { stop gh-error "$(last_error)"; return; }
  prs="$(jq -r --arg n "$n" '
    ($ARGS.positional) as $own | .[] | select(.isCrossRepository | not)
    | if .headRefName | IN($own[]) then "own \(.number)"
      elif any(.closingIssuesReferences[]?; "\(.number)" == $n)
        or ((.body // "") | test("\\b(close[sd]?|fix(e[sd])?|resolve[sd]?):?[ \t]+#" + $n + "\\b"; "i"))
      then "other \(.number)" else empty end' --args "${branches[@]}" <<<"$prs" 2>"$tmp/err")" \
    || { stop gh-error "$(last_error)"; return; }
  others="$(sed -n 's/^other /#/p' <<<"$prs" | xargs)"
  [ -z "$others" ] || { stop open-pr "$others closes this issue and is from no worktree of it; close it or merge it first"; return; }

  # Nothing was changed up to here.
  for pr in $(sed -n 's/^own //p' <<<"$prs"); do
    gh_read pr close "$pr" --repo "$repo" \
      --comment "Closed by pipeline-next: issue #$n starts again from its acceptance stage." >/dev/null \
      || { stop gh-error "#$pr could not be closed: $(last_error)"; return; }
    note "#$n: closed pull request #$pr"
  done
  for branch in "${branches[@]}"; do
    if grep -qxF -- "$branch" "$tmp/heads"; then
      git push -q origin --delete "refs/heads/$branch" 2>"$tmp/err" </dev/null \
        || { stop git-error "$branch could not be deleted on origin: $(last_error)"; return; }
    fi
    # `git branch -D` refuses a branch that is checked out, and the worktree has to go last.
    for value in "refs/remotes/origin/$branch" "refs/heads/$branch"; do
      git show-ref --verify --quiet "$value" || continue
      git update-ref -d "$value" 2>"$tmp/err" || { stop git-error "$value could not be deleted: $(last_error)"; return; }
    done
    git config --remove-section "branch.$branch" 2>/dev/null
    note "#$n: deleted branch $branch"
  done
  for path in "${paths[@]}"; do
    # Where git does not know the folder, or an earlier removal stopped half way, the folder
    # goes first. Not `git worktree prune`: it would forget other issues' worktrees too.
    git worktree remove --force "$path" 2>/dev/null \
      || { rm -rf -- "$path" && { [ -z "${known["$path"]:-}" ] || git worktree remove --force "$path"; }; } 2>"$tmp/err" \
      || { stop git-error "$path could not be removed: $(last_error)"; return; }
    note "#$n: removed worktree $path"
  done
  rm -rf -- "$root/.claude/scratch/issue-$n" "$root/.claude/scratch/pipeline-next/issue-$n.json" \
    "$root/.claude/scratch/pipeline-next/check-$n.json" 2>"$tmp/err" \
    || { stop files "$(last_error)"; return; }

  for label in in-progress pr-open block-failed; do
    has_label "$label" || continue
    [[ "$(bash "$SELF_DIR/transition-issue.sh" "$n" --to ready --from "$label" --repo "$repo" 2>"$tmp/err" </dev/null)" == TRANSITION=ok\ * ]] \
      || { stop label "$label could not be changed to ready: $(last_error)"; return; }
  done
  # transition-issue.sh reports ok also when it could not read, and so left, the old label.
  LABELS="$(gh_read issue view "$n" --repo "$repo" --json labels --jq '.labels[].name')" && has_label ready \
    && ! has_label block-failed || { stop label "the label is still block-failed, or could not be read"; return; }
}
# Both use requeue's variables.
own_tree() { [[ "${1%/*}" = "$trees" && "${1##*/}" = "$prefix-$n-"?* ]]; }
local_branch() { git show-ref --verify --quiet "refs/heads/$1"; }

# --- One candidate --------------------------------------------------------------------
slate=(); unread=0
result() { # <issue> <state> <reason>
  echo "INTAKE: issue=#$1 state=$2 reason=$3"
  case "$2" in new|requeued|resumed) slate+=("$1") ;; esac
}
unreadable() { note "#$1: $3"; unread=$((unread + 1)); result "$1" held "$2"; }
take() {
  local n="$1" meta line json hold state
  # Read apart from the check, which takes a failed read for an untrusted opener and says so
  # on the issue.
  if ! meta="$(gh_read api "repos/$repo/issues/$n" --jq '"\(has("pull_request")) \(.author_association // "")"')"; then
    if grep -qE 'HTTP (404|410)' "$tmp/err"; then unreadable "$n" not-found "$(last_error)"
    else unreadable "$n" gh-error "$(last_error)"; fi
    return
  fi
  case "$meta" in
    "false "?*) ;;
    "true "*) result "$n" held pull-request; return ;;
    *) unreadable "$n" gh-error "GitHub did not say who the opener is"; return ;;
  esac
  line="$(bash "$SELF_DIR/plan-issue-trust-gate.sh" "$n" 2>"$tmp/err" </dev/null)"
  case "$? $line" in
    "0 OPENER=trusted "*) ;;
    "3 OPENER=refused "*) cat "$tmp/err" >&2; result "$n" refused opener-untrusted; return ;;
    *) unreadable "$n" gh-error "the opener check failed: $(last_error)"; return ;;
  esac

  if ! json="$(gh_read issue view "$n" --repo "$repo" --json state,labels,body)" \
    || ! state="$(jq -er .state <<<"$json" 2>"$tmp/err")" \
    || ! LABELS="$(jq -r '.labels[].name' <<<"$json" 2>"$tmp/err")"; then
    unreadable "$n" gh-error "$(last_error)"; return
  fi
  for hold in "${HOLDS[@]}"; do
    ! has_label "${hold#* }" || { result "$n" held "${hold%% *}"; return; }
  done
  [ "$state" = OPEN ] || { result "$n" held closed; return; }
  [ "$named" -gt 0 ] || ! has_label block-failed || { result "$n" held parked; return; }
  line="$(jq -r '.body // ""' <<<"$json" | bash "$SELF_DIR/next-validate-issue-body.sh" - 2>"$tmp/err")"
  if [ "$line" != BODY=ok ]; then
    sed "s/^/next-intake.sh: #$n: /" "$tmp/err" >&2
    [[ "$line" == "BODY=invalid reason="?* ]] || line="reason=unchecked"
    result "$n" held "body-${line##*reason=}"; return
  fi

  if has_label block-failed; then
    WHY=""
    if requeue "$n"; then result "$n" requeued none; else result "$n" held "$WHY"; fi
  elif has_label in-progress || has_label pr-open; then
    result "$n" resumed none
  elif has_label merged && ! has_label ready; then
    result "$n" held merged
  else
    result "$n" new none
  fi
}

# --- The candidates --------------------------------------------------------------------
if [ "$named" -eq 0 ]; then
  labels=(ready); [ "$resume" -eq 0 ] || labels+=(in-progress pr-open)
  for label in "${labels[@]}"; do
    gh_read issue list --repo "$repo" --state open --label "$label" --limit 1000 --json number --jq '.[].number' \
      >> "$tmp/list" || die "the issues labelled $label could not be listed: $(last_error)"
  done
  mapfile -t issues < <(sort -nu "$tmp/list")
fi
for n in "${issues[@]}"; do take "$n"; done
[ "${#issues[@]}" -eq 0 ] || [ "$unread" -lt "${#issues[@]}" ] || die "no issue could be read from GitHub"
csv="$(IFS=,; echo "${slate[*]}")"
echo "SLATE=${csv:-none}"
