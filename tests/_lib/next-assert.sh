# tests/_lib/next-assert.sh — case reporting for tests/test-next-*.sh. Source it.
#
#   next_check <id> <description> <command>   eval <command>; print the result
#   next_has <file>                           whether a file of cases is there and parses; a
#                                             failed case when not. Before each `source`,
#                                             which would only warn and leave cases out.
#   next_done                                 print the totals; non-zero on any failure
#
# <id> is `WP<n>-<k>`: line k of package n's list in the spec's section 11, with a
# letter when a line has several assertions (`WP4-2a`). Anything else (`-`) prints
# without an id. Output: `PASS: WP1-3a <description>` or `FAIL: ...`.
NEXT_PASS=0; NEXT_FAIL=0
next_check() {
  local id="$1 " verdict=PASS
  [ "$1" != - ] || id=""
  if eval "$3"; then NEXT_PASS=$((NEXT_PASS+1)); else verdict=FAIL; NEXT_FAIL=$((NEXT_FAIL+1)); fi
  echo "  $verdict: $id$2"
}
next_has() {
  bash -n "$1" 2>&1 || { next_check - "${1##*/} is there, and bash can read all of it" false; return 1; }
}
next_done() {
  echo "RESULT: $NEXT_PASS passed, $NEXT_FAIL failed"
  [ "$NEXT_FAIL" -eq 0 ] && [ "$NEXT_PASS" -gt 0 ]
}
