#!/bin/bash
# Stand-in for next-check.sh (WP5). Answers <dir>/check (green, red or error), <dir>
# being two folders up from the plugin copy's scripts, and notes each check it ran.
D="$(cd "$(dirname "$0")/../.." && pwd)"
if [ "$1" = --uncommitted ]; then
  git -C "$2" status --porcelain --untracked-files=all; exit
fi
echo "$*" >> "$D/check.log"
answer="$(cat "$D/check")"
echo "CHECK=$answer issue=#$1 head=$(git -C "$2" rev-parse HEAD) log=/tmp/a log"
case "$answer" in green) exit 0 ;; red) exit 1 ;; *) exit 2 ;; esac
