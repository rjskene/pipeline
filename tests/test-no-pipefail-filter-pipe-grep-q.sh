#!/usr/bin/env bash
# Regression guard (#1657): no test that sets pipefail may pipe a filtering
# `grep -v` into `grep -q`.
#
# `grep -v PAT FILE | grep -q NEEDLE` races under pipefail: grep -q exits on
# the first match, and when the producer still has writes pending (any input
# larger than the pipe buffer) it dies on SIGPIPE. The pipeline then exits 141,
# so a positive assertion fails spuriously and a negative assertion passes
# when it should fail. The fix is capture-then-here-string:
#   body="$(grep -vE PAT "$f")"; grep -qF NEEDLE <<<"$body"
#
# Files without pipefail are skipped by design: there the pipeline status is
# grep -q's own, so the SIGPIPE is harmless.
#
# This file must not contain the idiom it bans (it runs under pipefail and is
# itself in the Case A scan), so all scanning is done in awk and the decoys
# build the pipe from parts.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

PASS=0; FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS+1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL+1)); }

# scan_file <f>: print `basename:line` for every non-comment line carrying the
# banned idiom, but only when a non-comment line of <f> sets pipefail.
scan_file() {
  awk -v name="$(basename "$1")" '
    /^[[:space:]]*#/ { next }
    { lines[NR] = $0 }
    /(^|[[:space:];])set[[:space:]].*pipefail/ { pf = 1 }
    END {
      if (!pf) exit 0
      for (i = 1; i <= NR; i++) {
        if ((i in lines) && lines[i] ~ /grep[[:space:]]+-[A-Za-z]*v[A-Za-z]*[^|]*\|[[:space:]]*grep[[:space:]]+-[A-Za-z]*q/)
          print name ":" i
      }
    }
  ' "$1"
}

# --- Case A: zero hits across the test corpus ------------------------------
hits=""
for f in "$SCRIPT_DIR"/test*.sh; do
  [ -f "$f" ] || continue
  out="$(scan_file "$f")"
  [ -n "$out" ] && hits="${hits}${out}"$'\n'
done

if [ -z "$hits" ]; then
  pass_msg "A: no pipefail test pipes grep -v into grep -q"
else
  fail_msg "A: SIGPIPE-prone grep -v piped into grep -q under pipefail (capture, then here-string):"
  printf '%s' "$hits" | sed 's/^/        /'
fi

# --- Case B: non-vacuity ---------------------------------------------------
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

bar='|'

# B1: pipefail + pipe form -> flagged.
printf '#!/usr/bin/env bash\nset -uo pipefail\nif grep -vE x "$f" %s grep -qF y; then :; fi\n' "$bar" > "$TMP/test-decoy-pipe.sh"
out="$(scan_file "$TMP/test-decoy-pipe.sh")"
if [ "$out" = "test-decoy-pipe.sh:3" ]; then
  pass_msg "B1: pipe form under pipefail is flagged"
else
  fail_msg "B1: pipe form under pipefail not flagged (got: '$out')"
fi

# B2: pipefail + here-string form -> not flagged.
printf '#!/usr/bin/env bash\nset -uo pipefail\nbody="$(grep -vE x "$f")"\nif grep -qF y <<<"$body"; then :; fi\n' > "$TMP/test-decoy-herestring.sh"
out="$(scan_file "$TMP/test-decoy-herestring.sh")"
if [ -z "$out" ]; then
  pass_msg "B2: here-string form is not flagged"
else
  fail_msg "B2: here-string form wrongly flagged (got: '$out')"
fi

# B3: pipe form without pipefail -> not flagged.
printf '#!/usr/bin/env bash\nset -u\nif grep -vE x "$f" %s grep -qF y; then :; fi\n' "$bar" > "$TMP/test-decoy-nopipefail.sh"
out="$(scan_file "$TMP/test-decoy-nopipefail.sh")"
if [ -z "$out" ]; then
  pass_msg "B3: pipe form without pipefail is not flagged"
else
  fail_msg "B3: pipe form without pipefail wrongly flagged (got: '$out')"
fi

echo "Tests: $((PASS+FAIL))  Pass: $PASS  Fail: $FAIL"
[ "$FAIL" -eq 0 ]
