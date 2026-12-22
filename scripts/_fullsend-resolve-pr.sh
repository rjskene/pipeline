# shellcheck shell=bash
# _fullsend-resolve-pr.sh — sourced by scripts/fullsend-*.sh. Defines:
#
#   fullsend_resolve_pr <N>          sets WT, BR, PR_NUM (+ PR_CANDIDATES,
#                                    PR_REFUSED) for issue <N>'s OPEN PR;
#                                    PR_REFUSED=1 on a refusal (below), else
#                                    empty — tells "refused" from "no PR"
#   fullsend_resolve_merged_pr <N>   sets WT, BR, PR_NUM for issue <N>'s latest
#                                    MERGED round PR (closed-issue re-entry)
#
# Derivation: EVERY registered worktree (`git worktree list`, from
# ${PIPELINE_PROJECT_ROOT:-$(pwd)}) named ${PIPELINE_WORKTREE_PREFIX:-wt}-<N>[-*], else
# the .claude/worktrees/ glob there (newest mtime first) -> that worktree's
# branch -> `gh pr list --head <branch>`. Never recalled from orchestrator context.
#
# MULTI-ROUND (#1680): an issue that ships in rounds has one worktree + branch per
# round, and the older rounds' branches are already merged. The resolver keys on
# "which round's branch has an OPEN PR", not on glob order:
#   exactly one open PR  -> WT/BR/PR_NUM from that round;
#   more than one        -> REFUSE (PR_REFUSED=1): PR_NUM, WT and BR empty, PR_CANDIDATES lists
#                           them, stderr names every candidate (callers emit their
#                           existing block-no-pr line, never a merge);
#   none                 -> WT/BR = newest worktree (diagnostics), PR_NUM empty.
# With more than one worktree, a failed `gh pr list` read is also a refusal: a
# missed open PR could otherwise make a different round look unique (PR_REFUSED=1).
# A single worktree issues exactly the pre-#1680 calls and yields the same values.
#
# FAIL-CLOSED: the `[ -n … ]` tests are the guards, not the commands' exit
# statuses. `git -C "" branch --show-current` exits 0 printing the CALLER's own
# branch, and `gh pr list --head ""` exits 0 returning the repo's newest open PR,
# so an empty WT or BR would otherwise name an unrelated PR. Empty WT => empty BR
# => empty PR_NUM; callers turn an empty PR_NUM into a visible block-* line.
#
# No top-level side effects — function definitions only.

# _fullsend_round_worktrees <N> — the issue's worktree paths, newest mtime first.
# Source: `git worktree list --porcelain` (the same from the main checkout and
# from inside any linked worktree), basename `<prefix>-<N>` or `<prefix>-<N>-*`.
# Only when git lists no match: the .claude/worktrees/ glob (standalone clones).
_fullsend_round_worktrees() {
  local root="${PIPELINE_PROJECT_ROOT:-$(pwd)}" p="${PIPELINE_WORKTREE_PREFIX:-wt}-$1" line
  local -a found=()
  while IFS= read -r line; do
    case "$line" in "worktree "*) line="${line#worktree }" ;; *) continue ;; esac
    case "${line##*/}" in "$p"|"$p"-*) [ -d "$line" ] && found+=("$line") ;; esac
  done < <(git -C "$root" worktree list --porcelain 2>/dev/null)
  if [ "${#found[@]}" -gt 0 ]; then
    ls -dt -- "${found[@]}"
  else
    ls -dt "$root/.claude/worktrees/$p-"* 2>/dev/null
  fi
}

# shellcheck disable=SC2034  # WT/BR/PR_NUM/PR_CANDIDATES/PR_REFUSED are this function's outputs
fullsend_resolve_pr() {
  local w b p rc n=0 err=0 first_wt="" first_br=""
  local -a hit_pr=() hit_wt=() hit_br=()
  WT=""; BR=""; PR_NUM=""; PR_CANDIDATES=""; PR_REFUSED=""
  while IFS= read -r w; do
    [ -n "$w" ] || continue
    n=$((n + 1))
    b=$(git -C "$w" branch --show-current)
    [ "$n" -eq 1 ] && { first_wt="$w"; first_br="$b"; }
    [ -n "$b" ] || continue
    p=$(gh pr list --repo "$PIPELINE_REPO" --head "$b" --json number --jq '.[0].number'); rc=$?
    [ "$rc" -eq 0 ] || err=1
    [ -n "$p" ] || continue
    # Two worktrees on one branch name the same PR: not ambiguous.
    case " ${hit_pr[*]} " in *" $p "*) continue ;; esac
    hit_pr+=("$p"); hit_wt+=("$w"); hit_br+=("$b")
  done < <(_fullsend_round_worktrees "$1")

  if [ "$n" -gt 1 ] && [ "$err" -ne 0 ]; then
    echo "fullsend_resolve_pr: issue #$1 has $n round worktrees and a gh pr list read failed — refusing to pick" >&2
    PR_REFUSED=1
    return 0
  fi
  case "${#hit_pr[@]}" in
    0) WT="$first_wt"; BR="$first_br" ;;
    1) WT="${hit_wt[0]}"; BR="${hit_br[0]}"; PR_NUM="${hit_pr[0]}" ;;
    *)
      local i
      for i in "${!hit_pr[@]}"; do
        PR_CANDIDATES="${PR_CANDIDATES:+$PR_CANDIDATES }#${hit_pr[$i]} (${hit_br[$i]})"
      done
      echo "fullsend_resolve_pr: issue #$1 has multiple open PRs: $PR_CANDIDATES — refusing to pick" >&2
      PR_REFUSED=1
      ;;
  esac
  return 0
}

# fullsend_resolve_merged_pr <N> — closed-issue re-entry: the issue's latest
# merged round PR. Same worktree loop, `--state merged`; the highest PR number
# wins (rounds merge in order). No worktree / no merged PR => all empty.
# shellcheck disable=SC2034  # WT/BR/PR_NUM are this function's outputs
fullsend_resolve_merged_pr() {
  local w b p
  WT=""; BR=""; PR_NUM=""
  while IFS= read -r w; do
    [ -n "$w" ] || continue
    b=$(git -C "$w" branch --show-current)
    [ -n "$b" ] || continue
    p=$(gh pr list --repo "$PIPELINE_REPO" --head "$b" --state merged --json number --jq '.[0].number')
    [[ "$p" =~ ^[0-9]+$ ]] || continue
    if [ -z "$PR_NUM" ] || [ "$p" -gt "$PR_NUM" ]; then
      WT="$w"; BR="$b"; PR_NUM="$p"
    fi
  done < <(_fullsend_round_worktrees "$1")
  return 0
}
