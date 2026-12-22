# cases-step.sh — next-step.sh. Sourced by tests/test-next-run.sh, which sets T, P, NEXT and FIX.
# The cases are in step/part-*.sh. They drive whole runs, so the parts go side by side, four at a
# time and the longest first, each in a scratch project of its own; what they print comes in order.
echo "== next-step.sh"
step_part() { # <file>
  T="$T/parts/$(basename "$1" .sh)" NEXT_PASS=0 NEXT_FAIL=0
  next_repo "$T/step"; next_gh_stub "$T/step"; P="$T/step/project"
  source "$FIX/step/lib.sh"
  source "$1"
  echo "$NEXT_PASS $NEXT_FAIL" > "$T/counts"
}
# shellcheck disable=SC2012
for part in $(ls -S "$FIX"/step/part-*.sh); do
  while [ "$(jobs -rp | wc -l)" -ge 4 ]; do wait -n; done
  mkdir -p "$T/parts/$(basename "$part" .sh)"
  (step_part "$part") > "$T/parts/$(basename "$part" .sh)/out" 2>&1 &
done
wait
for part in "$FIX"/step/part-*.sh; do
  part="$T/parts/$(basename "$part" .sh)"
  cat "$part/out"
  # A part that did not get to its end counts as a failure.
  read -r passed failed < "$part/counts" || { passed=0 failed=1; echo "  FAIL: $(basename "$part") did not finish"; }
  NEXT_PASS=$((NEXT_PASS + passed)) NEXT_FAIL=$((NEXT_FAIL + failed))
done
STRAYED="$(cat "$T"/parts/*/step/strayed 2>/dev/null)"; [ -z "$STRAYED" ] || sed 's/^/    /' <<<"$STRAYED"
next_check - "every played agent was given a worktree of the scratch project" '[ -z "$STRAYED" ]'
