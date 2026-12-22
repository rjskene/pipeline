# cases-step.sh — next-step.sh. Sourced by tests/test-next-run.sh, which sets T, P, NEXT and FIX.
# The cases are in step/part-*.sh. They drive whole runs, so the parts go side by side, four at a
# time and the longest first, each in a scratch project of its own; what they print comes in order.
# STEP_SLICE=k/n runs every n-th part from the k-th on, two at a time.
echo "== next-step.sh${STEP_SLICE:+, part $STEP_SLICE}"
# shellcheck disable=SC2012
mapfile -t STEP_PARTS < <(ls -S "$FIX"/step/part-*.sh)
STEP_JOBS=4
if [ -n "${STEP_SLICE:-}" ]; then
  STEP_JOBS=2
  mapfile -t STEP_PARTS < <(printf '%s\n' "${STEP_PARTS[@]}" | awk -v k="${STEP_SLICE%/*}" -v n="${STEP_SLICE#*/}" 'NR % n == k % n')
fi
next_check - "there are step cases to run, and as many files run a slice as there are slices" \
  '[ "${#STEP_PARTS[@]}" -gt 0 ] && [ -f "${STEP_PARTS[0]}" ] && { [ -z "${STEP_SLICE:-}" ] || [ "$(ls "$REPO_ROOT"/tests/test-next-run-step-*.sh | wc -l)" = "${STEP_SLICE#*/}" ]; }'
step_part() { # <file>
  T="$T/parts/$(basename "$1" .sh)" NEXT_PASS=0 NEXT_FAIL=0
  next_repo "$T/step"; next_gh_stub "$T/step"; P="$T/step/project"
  source "$FIX/step/lib.sh"
  # A part with a syntax error or a `return` in it would otherwise end early without a word.
  ENDED=""; source <(cat "$1"; printf '\nENDED=1\n')
  [ -z "$ENDED" ] || echo "$NEXT_PASS $NEXT_FAIL" > "$T/counts"
}
for part in "${STEP_PARTS[@]}"; do
  while [ "$(jobs -rp | wc -l)" -ge "$STEP_JOBS" ]; do wait -n; done
  mkdir -p "$T/parts/$(basename "$part" .sh)"
  (step_part "$part") > "$T/parts/$(basename "$part" .sh)/out" 2>&1 &
done
wait
for part in "${STEP_PARTS[@]}"; do
  part="$T/parts/$(basename "$part" .sh)"
  cat "$part/out"
  # A part that did not get to its end counts as a failure.
  read -r passed failed < "$part/counts" || { passed=0 failed=1; echo "  FAIL: $(basename "$part") did not finish"; }
  NEXT_PASS=$((NEXT_PASS + passed)) NEXT_FAIL=$((NEXT_FAIL + failed))
done
STRAYED="$(cat "$T"/parts/*/step/strayed 2>/dev/null)"; [ -z "$STRAYED" ] || sed 's/^/    /' <<<"$STRAYED"
next_check - "every played agent was given a worktree of the scratch project" '[ -z "$STRAYED" ]'
