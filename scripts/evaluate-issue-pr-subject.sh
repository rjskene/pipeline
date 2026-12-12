#!/usr/bin/env bash
# evaluate-issue-pr-subject.sh — evaluate-issue-pr's PRE-EXISTING list check:
# is <test-file> a SUBJECT test of any touched path? Read-only.
#
# Tighter than run-test-suite.sh --changed-only selection (which over-selects
# on purpose): a bare top-level `<dir>/` (e.g. `scripts/`) never matches, and
# `#` comment lines are ignored, so an unrelated test that merely names a
# sibling under the same top-level dir is not claimed as a subject.
set -uo pipefail

usage() {
  cat <<'USAGE'
Usage: evaluate-issue-pr-subject.sh <test-file> <touched-path>...

Prints one line:
  SUBJECT=yes MATCH=<touched-path>:<needle>   (rc 0)
  SUBJECT=no                                  (rc 1)
A test is a subject of a touched path when a non-comment line (first
non-blank char is not `#`) contains, as a fixed string, any of:
  - the full path            scripts/foo.sh
  - the basename             foo.sh
  - an ancestor glob         scripts/*   (also matches hooks/*.py)
  - an ancestor directory    <a>/<b>/    only when it has >=2 components
A bare top-level directory (`scripts/`) never matches. Usage error: rc 2.
USAGE
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
esac
if [ "$#" -lt 2 ]; then usage >&2; exit 2; fi
TEST_FILE="$1"; shift
if [ ! -f "$TEST_FILE" ]; then
  echo "evaluate-issue-pr-subject: no such test file: $TEST_FILE" >&2
  exit 2
fi

# Non-comment content only.
CONTENT="$(grep -v -E '^[[:space:]]*#' "$TEST_FILE" || true)"

for path in "$@"; do
  path="${path#./}"
  needles=("$path" "${path##*/}")
  dir="$path"
  while [ "${dir%/*}" != "$dir" ]; do
    dir="${dir%/*}"
    needles+=("$dir/*")
    case "$dir" in */*) needles+=("$dir/") ;; esac
  done
  for n in "${needles[@]}"; do
    [ -n "$n" ] || continue
    if printf '%s\n' "$CONTENT" | grep -qF -- "$n"; then
      echo "SUBJECT=yes MATCH=$path:$n"
      exit 0
    fi
  done
done
echo "SUBJECT=no"
exit 1
