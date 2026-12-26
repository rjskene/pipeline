#!/bin/bash
# scripts/check-config-untouched.sh — did the live pipeline.config change while
# an agent ran? The file is ignored by git, so `git status` never shows a write
# to it (#1267). The caller takes a snapshot before the dispatch and checks
# after it. There is no mode that writes or restores the config: the operator
# may have made the change.
#
# Usage:
#   check-config-untouched.sh snapshot <main-repo-dir> <snapshot-file>
#   check-config-untouched.sh check    <main-repo-dir> <snapshot-file> [--issue <N>]
#
# snapshot copies <main-repo-dir>/pipeline.config to <snapshot-file>, readable
# by its owner only; with no config it writes <snapshot-file>.absent. One line:
#   CONFIG=captured DIR=<dir> STATE=present|absent
#   CONFIG=error DIR=<dir> REASON=snapshot-failed
# check prints one verdict as its first line:
#   CONFIG=ok DIR=<dir> [ISSUE=<N>]
#   CONFIG=changed DIR=<dir> [ISSUE=<N>] KIND=edited|created|removed
#   CONFIG=error DIR=<dir> [ISSUE=<N>] REASON=missing-snapshot|unreadable
# After KIND=edited and KIND=created come the changed lines, `< ` before and
# `> ` now. The bytes decide, not the time stamp.
#
# Exit: 0 with every verdict, 2 on a usage error.
set -uo pipefail
umask 077

usage() {
  [ -n "${1:-}" ] && echo "check-config-untouched: $1" >&2
  echo "Usage: check-config-untouched.sh snapshot <main-repo-dir> <snapshot-file>" >&2
  echo "       check-config-untouched.sh check <main-repo-dir> <snapshot-file> [--issue <N>]" >&2
  exit 2
}

mode="${1:-}"
case "$mode" in
  snapshot|check) ;;
  *) usage "unknown mode: ${mode:-<none>}" ;;
esac
dir="${2:-}"
snap="${3:-}"
case "$dir" in ''|-*) usage "no main repo dir" ;; esac
case "$snap" in ''|-*) usage "no snapshot file" ;; esac
shift 3

issue=""
while [ $# -gt 0 ]; do
  case "$mode:$1" in
    check:--issue)
      issue="${2:-}"
      case "$issue" in ''|*[!0-9]*) usage "--issue takes a number" ;; esac
      shift 2
      ;;
    *) usage "unknown option: $1" ;;
  esac
done

config="$dir/pipeline.config"
where="DIR=$dir${issue:+ ISSUE=$issue}"

if [ "$mode" = snapshot ]; then
  mkdir -p "$(dirname "$snap")" 2>/dev/null
  # Gone first: an older snapshot must not outlive a failed one, and a new file
  # takes the umask above.
  rm -f "$snap" "$snap.absent"
  if [ -e "$config" ]; then
    state=present
    cp "$config" "$snap" 2>/dev/null
  else
    state=absent
    : 2>/dev/null > "$snap.absent"
  fi
  if [ $? = 0 ]; then
    echo "CONFIG=captured $where STATE=$state"
  else
    rm -f "$snap" "$snap.absent"
    echo "CONFIG=error $where REASON=snapshot-failed"
  fi
  exit 0
fi

if [ -e "$snap" ]; then
  if [ ! -e "$config" ]; then
    echo "CONFIG=changed $where KIND=removed"
    exit 0
  fi
  cmp -s "$snap" "$config"
  case $? in
    0) echo "CONFIG=ok $where" ;;
    1)
      echo "CONFIG=changed $where KIND=edited"
      diff -a "$snap" "$config" | grep -a '^[<>] '
      ;;
    *) echo "CONFIG=error $where REASON=unreadable" ;;
  esac
elif [ -e "$snap.absent" ]; then
  if [ -e "$config" ]; then
    echo "CONFIG=changed $where KIND=created"
    sed 's/^/> /' "$config"
  else
    echo "CONFIG=ok $where"
  fi
else
  echo "CONFIG=error $where REASON=missing-snapshot"
fi
exit 0
