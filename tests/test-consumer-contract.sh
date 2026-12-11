#!/usr/bin/env bash
# test-consumer-contract.sh — single-source + byte-equal guards for the
# consumer-repo contract (#1627).
#
# The contract's machine-readable sources live under shared/consumer-contract/:
#   labels.psv       — canonical label rows, read by scripts/doctor.sh
# This guard pins that each artifact has exactly ONE source of truth, so a
# future change cannot silently fork it.
#
# Hermetic: reads checked-in files only; no `gh` / network.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONTRACT_DIR="$REPO_ROOT/shared/consumer-contract"
LABELS="$CONTRACT_DIR/labels.psv"
DOCTOR="$REPO_ROOT/scripts/doctor.sh"

PASS=0; FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

# ---------------------------------------------------------------------------
# L1: labels.psv exists; every data row has exactly 4 `|` fields; 17 rows.
# ---------------------------------------------------------------------------
echo "L1: shared/consumer-contract/labels.psv shape"
if [ -f "$LABELS" ]; then
  pass_msg "L1: labels.psv present"
  rows=0; bad=0
  while IFS= read -r row; do
    case "$row" in ''|'#'*) continue ;; esac
    rows=$((rows + 1))
    nf="$(printf '%s' "$row" | awk -F'|' '{print NF}')"
    [ "$nf" = "4" ] || { bad=$((bad + 1)); echo "    bad row ($nf fields): $row"; }
  done < "$LABELS"
  [ "$bad" = "0" ] && pass_msg "L1: every row has 4 fields" \
    || fail_msg "L1: $bad row(s) without exactly 4 fields"
  [ "$rows" = "17" ] && pass_msg "L1: 17 label rows" \
    || fail_msg "L1: expected 17 label rows, got $rows"
else
  fail_msg "L1: labels.psv not found at $LABELS"
fi

# ---------------------------------------------------------------------------
# L2: doctor.sh carries no inline label rows and loads labels.psv.
# ---------------------------------------------------------------------------
echo "L2: doctor.sh reads the label table from labels.psv"
inline="$(grep -cE '^[[:space:]]*"[A-Za-z-]+\|[a-z-]+\|[0-9A-Fa-f]{6}\|' "$DOCTOR" || true)"
[ "$inline" = "0" ] && pass_msg "L2: no inline label rows in doctor.sh" \
  || fail_msg "L2: doctor.sh still has inline rows ($inline)"
grep -Fq 'shared/consumer-contract/labels.psv' "$DOCTOR" \
  && pass_msg "L2: doctor.sh references shared/consumer-contract/labels.psv" \
  || fail_msg "L2: doctor.sh does not reference shared/consumer-contract/labels.psv"

echo ""
echo "================================"
echo "  test-consumer-contract: PASS=$PASS FAIL=$FAIL"
echo "================================"
[ "$FAIL" -eq 0 ] || exit 1
