#!/bin/bash
# Tests for scripts/lib/repo-contract-setup.sh (#1629) — the shared, sourceable
# phase-3/4 primitives behind /pipeline:init, /pipeline:doctor --fix labels and
# /pipeline-lite:init: gitignore entry append + label-table upsert.
# Uses a PATH-shimmed gh that records every call (pattern: test-doctor-fix-labels.sh).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LIB="$SCRIPT_DIR/../scripts/lib/repo-contract-setup.sh"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

if [ ! -f "$LIB" ]; then
  echo "  FAIL: $LIB does not exist"
  echo "RESULT: 0 passed, 1 failed"
  exit 1
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"

# gh shim — logs "<name>|<color>|<description>|<repo>|<force>" per label create.
cat > "$TMP/bin/gh" <<'GH'
#!/bin/bash
case "$1 $2" in
  "label create")
    NAME="$3"; shift 3
    COLOR=""; DESC=""; REPO=""; FORCE=no
    while [ $# -gt 0 ]; do
      case "$1" in
        --color) COLOR="$2"; shift 2 ;;
        --description) DESC="$2"; shift 2 ;;
        --repo) REPO="$2"; shift 2 ;;
        --force) FORCE=yes; shift ;;
        *) shift ;;
      esac
    done
    echo "$NAME|$COLOR|$DESC|$REPO|$FORCE" >> "${SHIM_LOG:-/dev/null}"
    exit 0 ;;
  *) exit 0 ;;
esac
GH
chmod +x "$TMP/bin/gh"
export PATH="$TMP/bin:$PATH"

# ---------------------------------------------------------------------------
echo "Case 1: sourcing is side-effect free"
D="$TMP/c1"; mkdir -p "$D"
out=$(cd "$D" && bash -c 'source "$0"; echo "flags=$-"' "$LIB" 2>&1)
[ "$(printf '%s\n' "$out" | grep -vc '^flags=')" = "0" ] \
  && pass_msg "1: sourcing prints nothing" || fail_msg "1: sourcing printed: $out"
case "$(printf '%s\n' "$out" | grep '^flags=')" in
  *e*) fail_msg "1: lib enabled set -e" ;;
  *)   pass_msg "1: lib does not enable set -e" ;;
esac
[ -z "$(ls -A "$D")" ] && pass_msg "1: sourcing writes no files" || fail_msg "1: sourcing wrote files"
for fn in contract_ensure_gitignore_entry contract_gitignore_has_entry contract_seed_labels contract_expected_label_names resolve_label_name; do
  (source "$LIB"; declare -F "$fn" >/dev/null) && pass_msg "1: defines $fn" || fail_msg "1: missing $fn"
done

# ---------------------------------------------------------------------------
echo "Case 2: contract_ensure_gitignore_entry"
D="$TMP/c2"; mkdir -p "$D"
r1=$(cd "$D" && bash -c 'source "$0"; contract_ensure_gitignore_entry X' "$LIB")
r2=$(cd "$D" && bash -c 'source "$0"; contract_ensure_gitignore_entry X' "$LIB")
[ "$r1" = "appended" ] && pass_msg "2: first call reports appended" || fail_msg "2: first call reported '$r1'"
[ "$r2" = "present" ] && pass_msg "2: second call reports present" || fail_msg "2: second call reported '$r2'"
[ "$(cat "$D/.gitignore")" = "X" ] && [ "$(grep -cx X "$D/.gitignore")" = "1" ] \
  && pass_msg "2: appended exactly once" || fail_msg "2: .gitignore = $(cat "$D/.gitignore")"

D="$TMP/c2b"; mkdir -p "$D"; printf 'node_modules' > "$D/.gitignore"
(cd "$D" && bash -c 'source "$0"; contract_ensure_gitignore_entry X >/dev/null' "$LIB")
[ "$(cat "$D/.gitignore")" = "$(printf 'node_modules\nX')" ] \
  && pass_msg "2: newline guard when file lacks a trailing newline" \
  || fail_msg "2: no newline guard: $(od -c "$D/.gitignore" | head -3)"

D="$TMP/c2c"; mkdir -p "$D"; printf 'a\n/X\n' > "$D/.gitignore"
r=$(cd "$D" && bash -c 'source "$0"; contract_ensure_gitignore_entry X' "$LIB")
[ "$r" = "present" ] && [ "$(cat "$D/.gitignore")" = "$(printf 'a\n/X')" ] \
  && pass_msg "2: /X counts as already present" || fail_msg "2: /X not treated as present ($r)"

D="$TMP/c2d"; mkdir -p "$D"; printf 'a\n' > "$D/custom.ignore"
(cd "$D" && bash -c 'source "$0"; contract_ensure_gitignore_entry .claude/logs/ custom.ignore >/dev/null' "$LIB")
[ "$(cat "$D/custom.ignore")" = "$(printf 'a\n.claude/logs/')" ] \
  && pass_msg "2: optional file argument honored" || fail_msg "2: file arg ignored"

(cd "$D" && bash -c 'source "$0"; contract_gitignore_has_entry .claude/logs/ custom.ignore' "$LIB") \
  && pass_msg "2: has_entry true for present entry" || fail_msg "2: has_entry false for present entry"
(cd "$D" && bash -c 'source "$0"; contract_gitignore_has_entry nope custom.ignore' "$LIB") \
  && fail_msg "2: has_entry true for absent entry" || pass_msg "2: has_entry false for absent entry"

# ---------------------------------------------------------------------------
ROWS='# comment row
plan-pending|plan-pending|C2E0C6|Plan posted, awaiting review

EXCLUDED|excluded|E4E669|Excluded from pipeline
LATER|later|D4C5F9|Deferred
HUMAN|human|F9D0C4|Needs human in the loop
BRAINSTORM|brainstorm|FEF2C0|Non-actionable discussion/exploration
NEXT|next|FBCA04|Routes work onto the next branch'

seed() {  # seed <dir> [env...]
  local d="$1"; shift
  : > "$d/shim.log"
  ( cd "$d" && printf '%s\n' "$ROWS" | env "$@" SHIM_LOG="$d/shim.log" \
      bash -c 'source "$0"; contract_seed_labels owner/repo; rc=$?; echo "count=$CONTRACT_SEEDED_COUNT rc=$rc"' "$LIB" ) > "$d/out" 2>&1
}

echo "Case 3: contract_seed_labels defaults"
D="$TMP/c3"; mkdir -p "$D"
seed "$D" -u PIPELINE_LABELS_EXCLUDED -u PIPELINE_LABELS_LATER -u PIPELINE_LABELS_HUMAN -u PIPELINE_LABELS_BRAINSTORM -u PIPELINE_NEXT_LABEL
[ "$(wc -l < "$D/shim.log" | tr -d ' ')" = "6" ] && pass_msg "3: one create per row (comments/blanks skipped)" \
  || { fail_msg "3: got $(wc -l < "$D/shim.log") creates"; sed 's/^/    /' "$D/shim.log"; }
grep -Fxq "plan-pending|C2E0C6|Plan posted, awaiting review|owner/repo|yes" "$D/shim.log" \
  && pass_msg "3: name/color/description/--repo/--force passed" || fail_msg "3: wrong gh args"
grep -Fxq "Seeded 6 labels on owner/repo (idempotent — safe to re-run)." "$D/out" \
  && pass_msg "3: prints the seeded count" || { fail_msg "3: no Seeded line"; sed 's/^/    /' "$D/out"; }
grep -Fxq "count=6 rc=0" "$D/out" && pass_msg "3: CONTRACT_SEEDED_COUNT=6, rc 0" || fail_msg "3: $(tail -1 "$D/out")"

echo "Case 4: overrides honored (incl. |-split multi-name)"
D="$TMP/c4"; mkdir -p "$D"
seed "$D" PIPELINE_LABELS_EXCLUDED="skip|evolve" PIPELINE_LABELS_LATER=defer PIPELINE_LABELS_HUMAN=needs-human \
  PIPELINE_LABELS_BRAINSTORM=ideation PIPELINE_NEXT_LABEL=next-major
for n in skip evolve defer needs-human ideation next-major; do
  grep -q "^$n|" "$D/shim.log" && pass_msg "4: override seeded: $n" || fail_msg "4: missing override $n"
done
for n in excluded later human brainstorm next; do
  grep -q "^$n|" "$D/shim.log" && fail_msg "4: default leaked: $n" || pass_msg "4: default suppressed: $n"
done
grep -q '^skip|evolve|' "$D/shim.log" && fail_msg "4: literal 'skip|evolve' seeded" || pass_msg "4: no literal 'skip|evolve' name"
grep -Fq "Seeded 7 labels on owner/repo" "$D/out" && pass_msg "4: count counts names (7)" \
  || fail_msg "4: wrong count: $(grep Seeded "$D/out")"

echo "Case 5: contract_expected_label_names"
D="$TMP/c5"; mkdir -p "$D"
names=$(cd "$D" && printf '%s\n' "$ROWS" | env -u PIPELINE_LABELS_LATER -u PIPELINE_LABELS_HUMAN -u PIPELINE_LABELS_BRAINSTORM -u PIPELINE_NEXT_LABEL PIPELINE_LABELS_EXCLUDED="a|b" \
  bash -c 'source "$0"; contract_expected_label_names' "$LIB")
[ "$names" = "$(printf 'plan-pending\na\nb\nlater\nhuman\nbrainstorm\nnext')" ] \
  && pass_msg "5: resolved names, one per line" || fail_msg "5: got: $(echo $names)"
[ ! -s "$D/shim.log" ] 2>/dev/null && pass_msg "5: no gh calls" || fail_msg "5: gh called"

echo
echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
