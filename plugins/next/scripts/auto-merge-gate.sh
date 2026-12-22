#!/bin/bash
# auto-merge-gate.sh — pipeline-next's merge gate: its own checks first, then the copied
# gate (_auto-merge-gate-core.sh). The copied merge scripts source this file and call
#
#   auto_merge_should_fire <issue> <pr>
#
# Prints one token and returns 0 only for `green`. The checks, in order:
#   1. next-lock.sh verify, in the issue's worktree: block-lock-mismatch,
#      block-lock-recheck or block-lock-error. No worktree is block-lock-error: the lock
#      compares files, and without them nothing is proven. So is a worktree whose HEAD is
#      not the branch's commit on origin: the merge would take files the lock did not see.
#      So is a pull request from a fork, whose branch can have the same name. One whose
#      head is still another commit, or cannot be read, after PIPELINE_MERGEABILITY_POLL_MAX
#      reads is block-ci, which callers wait on: GitHub shows a push late.
#   2. The last evaluation comment, the one the core reads, is by an OWNER, MEMBER or
#      COLLABORATOR: block-verdict-untrusted. There is none: no-verdict. The comments cannot
#      be read in three tries: block-ci, as for the head, because that says nothing about
#      the verdict and callers try again.
#   3. The pull request's head has a check or a status: block-no-ci. An empty list is read
#      again, PIPELINE_MERGEABILITY_POLL_MAX (12) reads in total,
#      PIPELINE_MERGEABILITY_POLL_SECS (5) apart.
#   4. With PIPELINE_NEXT_BROWSER_SURFACE=true and PIPELINE_NEXT_BROWSER_CI_CHECK set, that
#      check has the conclusion SUCCESS: block-browser-ci. While it can still get there,
#      because it or another check has not finished: block-ci, which callers wait on.
# Any other failed gh, git or lock call blocks with its check's token. When nothing blocks, the
# core decides, and its token, stderr and status are passed on. After its green the branch,
# the head and the comment are read once more; if one changed, check 1 or 2 blocks.
# A blocking check gives its reason on stderr.
#
# Not checked here: whether the verdict was given for this very commit. A rebase without a
# conflict keeps it (spec 6.8), and whoever sends an agent that can commit withdraws it
# first, with next-post-eval.sh --supersede.
#
# Run as a script it takes the same two arguments.

# The body is a subshell, because the core defines a function of the same name: in the
# caller's shell it would replace this one, and the next call would skip the checks. The
# settings loaded here stay out of the caller's shell for the same reason.
auto_merge_should_fire() (
  set +e
  issue="${1:-}" pr="${2:-}"
  dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  block() { echo "[auto-merge-gate] pr=#$pr $1: $2" >&2; echo "$1"; }

  # The main checkout and its config, as in usage-gate.sh. The caller may hold settings it
  # did not export; they win too, and next-lock.sh gets them.
  root="${PIPELINE_PROJECT_ROOT:-}"
  if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
    root="$(dirname "$common")"
  fi
  root="${root:-$PWD}" preset=""
  for name in "${!PIPELINE_@}"; do
    preset+="export $name=$(printf '%q' "${!name-}")"$'\n'
  done
  if [ -f "$root/pipeline.config" ]; then
    set +u -a
    # shellcheck disable=SC1091
    . "$root/pipeline.config" >/dev/null 2>&1 </dev/null
    set +ea
  fi
  set -u
  eval "$preset"
  export PIPELINE_PROJECT_ROOT="${PIPELINE_PROJECT_ROOT:-$root}"

  # shellcheck source=/dev/null
  if ! source "$dir/_fullsend-resolve-pr.sh" || ! source "$dir/_auto-merge-gate-core.sh"; then
    block block-lock-error "the gate's own files could not be loaded"; return 1
  fi

  # 1. The lock.
  fullsend_resolve_pr "$issue"
  if [ -z "$PR_NUM" ] || [ "$PR_NUM" != "$pr" ]; then
    block block-lock-error "no worktree of issue #$issue is on this pull request's branch"; return 1
  fi
  # read_pr <field[,field]> <jq filter>: three tries; `unread` when all fail.
  read_pr() {
    local out try
    for try in 1 2 3; do
      if out="$(gh pr view "$pr" --repo "$PIPELINE_REPO" --json "$1" --jq "$2")"; then echo "$out"; return; fi
      [ "$try" = 3 ] || sleep "${PIPELINE_MERGEABILITY_POLL_SECS:-5}"
    done
    echo unread
  }
  pr_head() { read_pr isCrossRepository,headRefOid 'if .isCrossRepository == false then .headRefOid else "a fork" end'; }
  lock="$(cd "$WT" && bash "$dir/next-lock.sh" verify "$issue" </dev/null)"; rc=$?
  state=error
  if [[ "$lock" =~ ^LOCK=([a-z]+)\ issue=#"$issue"\ files=[^[:space:]]+$ ]]; then state="${BASH_REMATCH[1]}"; fi
  case "$state:$rc" in
    ok:0) ;;
    mismatch:*|recheck:*) block "block-lock-$state" "$lock"; return 1 ;;
    *) block block-lock-error "next-lock.sh exited $rc: ${lock:-no output}"; return 1 ;;
  esac
  head="$(git -C "$WT" rev-parse -q --verify HEAD)"
  on_origin() { # the branch there is at $head
    if ! remote="$(GIT_TERMINAL_PROMPT=0 git -C "$WT" ls-remote origin "refs/heads/$BR" </dev/null)"; then
      block block-lock-error "origin could not be read for $BR"; return 1
    elif [ -z "$head" ] || [ "$remote" != "$head"$'\t'"refs/heads/$BR" ]; then
      block block-lock-error "the worktree is at ${head:-no commit}, $BR on origin at ${remote%%$'\t'*}"; return 1
    fi
  }
  on_origin || return 1
  # The resolver goes by the branch's name, which a fork can use too. And the pull request's
  # head lags behind a push: until it is there, the checks listed are those of the old one.
  reads=0
  while :; do
    at="$(pr_head)"; reads=$((reads + 1))
    if [ "$at" = "$head" ]; then break; fi
    if [ "$at" = "a fork" ]; then
      block block-lock-error "pull request #$pr is from a fork"; return 1
    elif [ "$at" = unread ] || ! [ "$reads" -lt "${PIPELINE_MERGEABILITY_POLL_MAX:-12}" ]; then
      block block-ci "the worktree is at $head, the pull request still at ${at:-nothing}"; return 1
    fi
    sleep "${PIPELINE_MERGEABILITY_POLL_SECS:-5}"
  done

  # 2. The author of the verdict. The core's own filter picks the comment.
  last_eval() { read_pr comments "${_AMG_EVAL_JQ% | .body} | if . == null then \"none\" else {by: .authorAssociation, id, body} | tojson end"; }
  vetted="$(last_eval)" by="$vetted"
  case "$vetted" in '{'*) by="$(jq -r .by <<<"$vetted")" ;; esac
  case "$by" in
    OWNER|MEMBER|COLLABORATOR) ;;
    none) block no-verdict "no evaluation comment"; return 1 ;;
    unread) block block-ci "the comments could not be read"; return 1 ;;
    *) block block-verdict-untrusted "the last evaluation comment's author: ${by:-unknown}"; return 1 ;;
  esac

  # 3. Something checked the head. A failed read counts as an empty one.
  reads=0
  while :; do
    checks="$(gh pr view "$pr" --repo "$PIPELINE_REPO" --json statusCheckRollup --jq .statusCheckRollup)"
    reads=$((reads + 1))
    if jq -e 'type == "array" and length > 0' <<<"$checks" >/dev/null 2>&1; then break; fi
    if ! [ "$reads" -lt "${PIPELINE_MERGEABILITY_POLL_MAX:-12}" ]; then
      block block-no-ci "no check on the head after $reads reads"; return 1
    fi
    sleep "${PIPELINE_MERGEABILITY_POLL_SECS:-5}"
  done

  # 4. The browser suite. The last entry of a name is the one that counts, as in the core.
  if [ "${PIPELINE_NEXT_BROWSER_SURFACE:-false}" = true ] && [ -n "${PIPELINE_NEXT_BROWSER_CI_CHECK:-}" ]; then
    state="$(jq -r --arg name "$PIPELINE_NEXT_BROWSER_CI_CHECK" '
      def running: (.status // "COMPLETED") != "COMPLETED" or (.state | IN("PENDING", "EXPECTED"));
      ([.[] | select(.name == $name)] | last) as $check
      | if $check.conclusion == "SUCCESS" then "ok"
        elif ($check == null or ($check | running)) and any(.[]; running) then "running"
        else "conclusion \($check.conclusion // "none")" end' <<<"$checks")"
    case "$state" in
      ok) ;;
      running) block block-ci "$PIPELINE_NEXT_BROWSER_CI_CHECK has not finished"; return 1 ;;
      *) block block-browser-ci "$PIPELINE_NEXT_BROWSER_CI_CHECK: ${state:-unread}"; return 1 ;;
    esac
  fi

  # The core's function, sourced above; never without a verdict. It reads the pull request
  # by itself, so its green counts only for what was checked here: that comment says
  # Approved by the core's own rule and is still the last one, and neither the branch nor the
  # head has moved. The branch shows a push at once; a head that differs is only a late answer.
  token="$(NO_VERDICT=0; auto_merge_should_fire "$issue" "$pr")"; rc=$?
  if [ "$rc" -eq 0 ]; then
    said="$(jq -r .body <<<"$vetted" | grep -oE "$_AMG_VERDICT_RE" | head -n 1)"
    now="$(last_eval)"
    if [[ "$said" == *' Approved'* ]] && [ "$now" = unread ]; then
      block block-ci "the comments could not be read again while the gate ran"; return 1
    elif [[ "$said" != *' Approved'* ]] || [ "$now" != "$vetted" ]; then
      block block-verdict-untrusted "the last evaluation comment changed while the gate ran"; return 1
    fi
    on_origin || return 1
    at="$(pr_head)"
    if [ "$at" != "$head" ]; then
      block block-ci "the pull request went from $head to ${at:-nothing} while the gate ran"; return 1
    fi
  fi
  [ -z "$token" ] || echo "$token"
  return "$rc"
)

if [ "${BASH_SOURCE[0]}" = "$0" ]; then auto_merge_should_fire "$@"; fi
