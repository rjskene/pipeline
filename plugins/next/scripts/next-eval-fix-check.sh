#!/bin/bash
# next-eval-fix-check.sh — did pr-eval keep its own fixes within its allowance: at most
# three files, none of them locked? The agent guard runs it before a pr-eval commit, and
# next-post-eval.sh runs it again, which is the enforcement.
#
# Usage, with the issue's worktree as the working directory:
#   next-eval-fix-check.sh <issue>
#
# Prints one line:
#   EVALFIX=<none|ok|over|locked>
#     none    no file changed since the dispatch
#     ok      one to three files, none locked
#     over    more than three files
#     locked  a file that next-lock.sh lists, of either kind; reported before `over`,
#             because committing fewer files would not repair it
#   For over and locked, stderr names the files.
# Exit: 0 none or ok; 1 over or locked; 2 usage error; 3 it cannot tell. With 2 and 3
# nothing is on stdout and stderr says why: a caller treats that as a no.
#
# It compares with the pull request's head when pr-eval was dispatched: the field
# eval_dispatch_head, a full commit id, of .claude/scratch/pipeline-next/issue-<N>.json
# under the main checkout. A file counts when its committed, staged or working content
# differs from that commit's; an untracked file does not, because no commit takes it in.
# A rename counts as two files, the old path and the new one. A change that was undone
# again does not count.
#
# After a rebase, an amend or a merge since the dispatch, commits of others would count
# as the evaluator's, so it cannot tell. A new dispatch, with its new head, repairs that.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MAX_FILES=3

[ $# -eq 1 ] && [[ "$1" =~ ^[1-9][0-9]*$ ]] || { echo "Usage: next-eval-fix-check.sh <issue>" >&2; exit 2; }
issue="$1"
cannot() { echo "next-eval-fix-check.sh: $*" >&2; exit 3; }

top="$(git rev-parse --show-toplevel 2>/dev/null)" && cd -- "$top" || cannot "not in a git worktree"
root="${PIPELINE_PROJECT_ROOT:-$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")}"

# --- The dispatch head -------------------------------------------------------------
file="$root/.claude/scratch/pipeline-next/issue-$issue.json"
[ -f "$file" ] || cannot "no issue file: $file"
start="$(jq -r '.eval_dispatch_head // "" | strings' "$file" 2>/dev/null)" || cannot "not JSON: $file"
# A full id only: a name such as HEAD would move along with the commits it must count.
[[ "$start" =~ ^([0-9a-f]{40}|[0-9a-f]{64})$ ]] || cannot "no commit id in eval_dispatch_head of $file"
git cat-file -e "$start^{commit}" 2>/dev/null || cannot "git does not know the dispatch head $start"
git merge-base --is-ancestor "$start" HEAD 2>/dev/null \
  || cannot "HEAD does not descend from the dispatch head $start: the branch was rebased, amended or reset"
merges="$(git rev-list --merges "$start..HEAD")" || cannot "git could not list the commits since $start"
[ -z "$merges" ] || cannot "the branch took in a merge since the dispatch head $start"

# --- The files changed since then --------------------------------------------------
tmp="$(mktemp -d)" || cannot "no temporary folder"
trap 'rm -rf "$tmp"' EXIT
# The index and the working tree each on its own: a file can be staged with one content
# and hold another. Both include what is committed.
for where in --cached --; do
  git --no-optional-locks diff --name-only -z --no-renames --no-relative "$start" "$where" \
    >> "$tmp/changed" 2>"$tmp/err" || cannot "git diff failed: $(tail -n 1 "$tmp/err")"
done
declare -A changed=()
while IFS= read -r -d '' path; do changed["$path"]=1; done < "$tmp/changed"
if [ "${#changed[@]}" -eq 0 ]; then echo "EVALFIX=none"; exit 0; fi

bash "$SELF_DIR/next-lock.sh" files "$issue" > "$tmp/locked" 2>"$tmp/err" </dev/null \
  || cannot "next-lock.sh could not list the locked files: $(tail -n 1 "$tmp/err")"
locked=()
while IFS= read -r path || [ -n "$path" ]; do
  [ -z "$path" ] || [ -z "${changed["$path"]:-}" ] || locked+=("$path")
done < "$tmp/locked"

if [ "${#locked[@]}" -gt 0 ]; then
  { echo "Locked files changed since the dispatch:"; printf '  %s\n' "${locked[@]}"; } >&2
  echo "EVALFIX=locked"; exit 1
elif [ "${#changed[@]}" -gt "$MAX_FILES" ]; then
  { echo "${#changed[@]} files changed since the dispatch; at most $MAX_FILES may:"; printf '  %s\n' "${!changed[@]}"; } >&2
  echo "EVALFIX=over"; exit 1
fi
echo "EVALFIX=ok"
