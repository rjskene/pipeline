#!/bin/bash
set -uo pipefail

# test-no-retired-hook-refs-tests.sh — tests-layer retired-hook prose guard (#1659).
#
# Issue #1418 retired two PreToolUse guard hooks; the deny rail is now the
# session's own permission mode (the auto-mode classifier plus the #1421
# PermissionRequest bridge) together with enforce-comment-trust.py. Sibling
# guards hold the docs, skills and scripts layers to that; this one holds the
# TESTS layer: no test comment may justify an assertion by naming a hook that
# no longer exists, because such a comment sends the next reader looking for a
# file that is not there.
#
# Scope: COMMENT lines (`^[[:space:]]*#`, shebang skipped) of every tests/*.sh
# not in EXEMPT. Fixture DATA that legitimately carries the stems (doctor and
# migrate residual-hook detection, etc.) is out of scope. Trailing `# ...`
# comments on code lines are not scanned — header/comment-block prose is the
# target.
#
# Static-only: reads tracked sources, runs nothing.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

# (a) The retired hook stems, assembled from fragments so this guard's own
# SOURCE never carries the token it forbids.
RETIRED=(
  "restrict""_paths"
  "block""_deletions"
)

# Files allowed to name the retired hooks in comments. Each entry must still
# contain a token (check (c)) so a cleaned-up file drops off the list.
EXEMPT=(
  test-hooks-removal-invariant.sh        # the #1418 removal invariant itself
  test-no-retired-hook-refs-skills.sh    # guard header names its subject
  test-doctor-skill-files-residual.sh    # fixtures exercise residual-hook detection
  test-doctor-stdin-guards.sh            # fixtures exercise residual-hook detection
  test-migrate-advisory-shared.sh        # legacy-subtree migration fixtures
  test-command-mask-unittest.sh          # past-tense history of the deleted runner
)

is_exempt() {
  local b="$1" e
  for e in "${EXEMPT[@]}"; do
    [ "$e" = "$b" ] && return 0
  done
  return 1
}

# comment_hits <file> — print "LINE: text" for comment lines naming a token.
comment_hits() {
  local f="$1" tok
  for tok in "${RETIRED[@]}"; do
    awk -v tok="$tok" 'NR > 1 && /^[[:space:]]*#/ && index($0, tok) { print NR ": " substr($0, 1, 140) }' "$f"
  done | sort -n -u
}

echo "=== (b) no tests/*.sh comment names a retired hook (EXEMPT aside) ==="
SCANNED=0
for f in "$ROOT"/tests/*.sh; do
  [ -f "$f" ] || continue
  b="$(basename "$f")"
  is_exempt "$b" && continue
  SCANNED=$((SCANNED + 1))
  HITS="$(comment_hits "$f")"
  if [ -n "$HITS" ]; then
    fail_msg "tests/$b names a retired hook in a comment — keep the rationale, change the attribution"
    printf '%s\n' "$HITS" | sed 's/^/    /'
  fi
done
if [ "$SCANNED" -gt 0 ]; then
  pass_msg "scanned $SCANNED non-exempt tests/*.sh file(s)"
else
  fail_msg "scanned 0 tests/*.sh files (the scan would be vacuous)"
fi

echo "=== (c) every EXEMPT entry exists and still names a retired hook ==="
for e in "${EXEMPT[@]}"; do
  f="$ROOT/tests/$e"
  if [ ! -f "$f" ]; then
    fail_msg "EXEMPT entry tests/$e does not exist (stale exemption)"
    continue
  fi
  found=0
  for tok in "${RETIRED[@]}"; do
    grep -qF -- "$tok" "$f" && found=1
  done
  if [ "$found" -eq 1 ]; then
    pass_msg "EXEMPT entry tests/$e still names a retired hook"
  else
    fail_msg "EXEMPT entry tests/$e no longer names a retired hook (stale exemption — drop it)"
  fi
done

echo "=== (d) control: the comment scan matches a synthetic line (not vacuous) ==="
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
for tok in "${RETIRED[@]}"; do
  printf '#!/bin/bash\n# the %s.py hook\n' "$tok" > "$TMP_DIR/synthetic.sh"
  if [ -n "$(comment_hits "$TMP_DIR/synthetic.sh")" ]; then
    pass_msg "synthetic comment naming '$tok' is detected"
  else
    fail_msg "synthetic comment naming '$tok' was NOT detected (scan is vacuous)"
  fi
done

echo ""
echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] || exit 1
exit 0
