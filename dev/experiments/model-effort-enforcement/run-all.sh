#!/usr/bin/env bash
# All cells: 4 sessions of 9 dispatches in each, half of them with user settings, 4 at a time.
# Usage: run-all.sh <new folder outside any repository>
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; mkdir -p "$1"; top="$(cd "$1" && pwd)"
for n in 1 2; do for table in default user; do for cond in fresh long compacted; do for mech in M1 M2 M3 M4 M5; do
  echo "$mech $cond $table $top/$mech-$cond-$table-$n"
done; done; done; done | xargs -P 4 -L 1 "$here/run-session.sh"
