#!/usr/bin/env bash
# Stand-in for the run loop's script. Prints WP8_FILL log steps, then three rounds of
# DISPATCH lines, then DONE. A round starts when the agents of the last one have stopped.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
state="$WP8_OUT/state"; mkdir -p "$state"
n=$(cat "$state/fill" 2>/dev/null || echo 0)
if [ "$n" -lt "$WP8_FILL" ]; then
  echo $((n + 1)) > "$state/fill"
  python3 "$here/fill.py" "$n"
  echo "WAIT reason=ci"
  exit 0
fi
round=$(cat "$state/round" 2>/dev/null || echo 0)
due=$((round * 3))
if [ "$(ls "$WP8_OUT"/stop-*.json 2>/dev/null | wc -l)" -lt "$due" ]; then
  echo "WAIT reason=agents"
  exit 0
fi
echo $((round + 1)) > "$state/round"

line() { # <agent> <role> <issue> <attempt> <task>
  local extra="" out
  case "$WP8_MECH" in
    M1) extra=" keyword=no"; [ "$3" != 102 ] || extra=" keyword=yes" ;;
    M2) out="$(bash "$here/next-resolve-role.sh" "${2^^}" "$3")"
        extra="$(sed -E 's/.* MODEL=([a-z]+) EFFORT=([a-z]+) REASON=([a-z-]+) .*/ model=\1 effort=\2 reason=\3/' <<<"$out")"
        out="$(bash "$here/next-resolve-role.sh" SEARCH "$3")"
        extra+="$(sed -E 's/.* MODEL=([a-z]+) EFFORT=([a-z]+) .*/ search_model=\1 search_effort=\2/' <<<"$out")" ;;
  esac
  echo "DISPATCH agent=pipeline-next:$1 PN-DISPATCH v=1 role=$2 issue=$3 attempt=$4 task=$5 worktree=$PWD/.claude/worktrees/issue-$3 branch=feature/issue-$3 base=main$extra"
}
case $round in
  0) line acceptance acceptance 101 1 acceptance
     line acceptance acceptance 102 1 acceptance
     line executor executor 103 1 implement ;;
  1) line executor executor 101 1 implement
     line executor executor 102 1 implement
     line executor executor_retry 103 2 implement ;;
  2) line pr-eval pr_eval 101 1 evaluate
     line pr-eval pr_eval 102 1 evaluate
     line executor executor 103 2 ci-fix ;;
  *) echo "DONE summary=3 issues merged" ;;
esac
