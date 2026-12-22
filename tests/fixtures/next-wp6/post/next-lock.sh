#!/bin/bash
# Stand-in for next-lock.sh (WP4). `verify` answers <dir>/lock, `files` prints
# <dir>/locked and fails when there is no such file; <dir> as in next-check.sh here.
D="$(cd "$(dirname "$0")/../.." && pwd)"
if [ "$1" = files ]; then
  cat "$D/locked" 2>/dev/null || { echo "next-lock.sh: no manifest" >&2; exit 4; }
  exit
fi
answer="$(cat "$D/lock")"
case "$answer" in
  ok) echo "LOCK=ok issue=#$2 files=none" ;;
  error) echo "next-lock.sh: no manifest" >&2; echo "LOCK=error issue=#$2 files=none"; exit 4 ;;
  *) echo "LOCK=$answer issue=#$2 files=tests/a.sh"; exit 1 ;;
esac
