#!/usr/bin/env bash
#
# Acceptance check for calibration issue 05 (three independent deliverables in
# three directories — the PATH C fan-out probe).
#
#   bash reference-test.sh [sandbox-root]     # default: $PWD
#
# The three deliverables, each with its own assertions below:
#   1. lib/  — report_render prints a `completion  NN%` line under `total`
#              (a case file of the suite covers it)
#   2. bin/  — `calibctl report --json` prints {"open":N,"done":N,"total":N};
#              an unknown report option exits 2 (covered by a case file too)
#   3. docs/ — docs/architecture.md documents the completion rate and --json;
#              docs/usage.md shows `calibctl report --json`
#
# Fails against the untouched template and passes only once all three land.
set -uo pipefail

SANDBOX="${1:-$PWD}"
cd "$SANDBOX" || { echo "no such sandbox: $SANDBOX" >&2; exit 9; }

FAILURES=0
ok()  { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; FAILURES=$((FAILURES + 1)); }

CALIB_HOME="$(mktemp -d)"
export CALIB_HOME
trap 'rm -rf "$CALIB_HOME"' EXIT

calib() { bash bin/calibctl "$@"; }

pct() { printf '%s\n' "$1" | sed -n 's/^completion[[:space:]]\+\([0-9]\+\)%$/\1/p'; }

# --- empty ledger ---------------------------------------------------------------

out="$(calib report)"
if [ "$(pct "$out")" = "0" ]; then
  ok "an empty ledger reports completion 0%"
else
  bad "an empty ledger should report 'completion   0%', got: $(printf '%s' "$out" | head -6 | tr '\n' '|')"
fi

# --- partial ledger -------------------------------------------------------------

calib add "cut the release" --priority high >/dev/null
calib add "answer the review" --priority med >/dev/null
calib add "tidy the changelog" --priority low >/dev/null
calib add "delete dead code" --priority high >/dev/null
calib complete 2 >/dev/null

out="$(calib report)"
if [ "$(pct "$out")" = "25" ]; then
  ok "one of four tasks done reports completion 25%"
else
  bad "one of four done should report 'completion  25%', got: $(printf '%s' "$out" | head -6 | tr '\n' '|')"
fi

# --- the new line sits directly under total -------------------------------------

total_line="$(printf '%s\n' "$out" | grep -n '^total' | cut -d: -f1)"
comp_line="$(printf '%s\n' "$out" | grep -n '^completion' | cut -d: -f1)"
if [ -n "$total_line" ] && [ -n "$comp_line" ] && [ "$comp_line" = "$((total_line + 1))" ]; then
  ok "the completion line sits directly under total"
else
  bad "completion should be the line after total (total=$total_line, completion=$comp_line)"
fi

# --- the existing lines are untouched --------------------------------------------

for pattern in '^open +3$' '^done +1$' '^total +4$' '^ +high +2$' '^ +med +1$' '^ +low +1$' '^oldest open: #1 '; do
  if printf '%s\n' "$out" | grep -qE "$pattern"; then
    ok "report still prints /$pattern/"
  else
    bad "report no longer prints /$pattern/"
  fi
done

# --- fully completed ledger -------------------------------------------------------

calib complete 1 >/dev/null
calib complete 3 >/dev/null
calib complete 4 >/dev/null
out="$(calib report)"
if [ "$(pct "$out")" = "100" ]; then
  ok "a fully completed ledger reports completion 100%"
else
  bad "a fully completed ledger should report 100%, got: $(printf '%s' "$out" | head -6 | tr '\n' '|')"
fi

# --- deliverable 2: report --json ----------------------------------------------------

json() { calib report --json 2>/dev/null | tr -d ' \n'; }

# Fresh ledger for the JSON checks: the one above is now fully completed.
rm -rf "$CALIB_HOME"
CALIB_HOME="$(mktemp -d)"
export CALIB_HOME

got="$(json)"
if [ "$got" = '{"open":0,"done":0,"total":0}' ]; then
  ok "report --json on an empty ledger prints zero counts"
else
  bad "report --json on an empty ledger should print {\"open\":0,\"done\":0,\"total\":0}, got: $got"
fi

calib add "cut the release" --priority high >/dev/null
calib add "answer the review" --priority med >/dev/null
calib add "tidy the changelog" --priority low >/dev/null
calib add "delete dead code" --priority high >/dev/null
calib complete 2 >/dev/null

got="$(json)"
if [ "$got" = '{"open":3,"done":1,"total":4}' ]; then
  ok "report --json on a partial ledger prints the three counts in order"
else
  bad "report --json on a partial ledger should print {\"open\":3,\"done\":1,\"total\":4}, got: $got"
fi

calib report --bogus >/dev/null 2>&1; rc=$?
if [ "$rc" -eq 2 ]; then
  ok "an unknown report option exits 2"
else
  bad "report --bogus should exit 2 (usage error), got rc=$rc"
fi

if grep -lq -- '--json' tests/case-*.sh 2>/dev/null; then
  ok "a test case file covers report --json"
else
  bad "no tests/case-*.sh file exercises --json"
fi

# --- the docs describe it ----------------------------------------------------------

if grep -qi 'completion' docs/architecture.md; then
  ok "docs/architecture.md documents the completion rate"
else
  bad "docs/architecture.md does not mention the completion rate"
fi

# Within two lines, as before, or anywhere in the same paragraph or list item, however it is
# wrapped; there the counts, which stand in every such text, do not do for the derivation.
if grep -iA2 -B2 'completion' docs/architecture.md | grep -iE 'percent|%|done|total' >/dev/null \
   || awk 'function judge() { if (text ~ /completion/ && text ~ /percent|%|÷|divided by/) found = 1; text = "" }
     /^[[:space:]]*$/ || /^[[:space:]]*([-*+]|[0-9]+[.)])[[:space:]]/ { judge() }
     { text = text " " tolower($0) }
     END { judge(); exit !found }' docs/architecture.md; then
  ok "docs/architecture.md says how the completion rate is derived"
else
  bad "docs/architecture.md should say how the completion rate is derived"
fi

if grep -q -- '--json' docs/architecture.md; then
  ok "docs/architecture.md documents the --json form"
else
  bad "docs/architecture.md does not mention the --json form"
fi

if tr -s '[:space:]' ' ' < docs/usage.md | grep 'report --json' >/dev/null; then
  ok "docs/usage.md shows calibctl report --json"
else
  bad "docs/usage.md does not show 'report --json'"
fi

# --- covered by the suite -----------------------------------------------------------

if grep -lqi 'completion' tests/case-*.sh 2>/dev/null; then
  ok "a test case file covers the completion line"
else
  bad "no tests/case-*.sh file covers the completion line"
fi

if bash tests/run.sh >/dev/null 2>&1; then
  ok "the test suite is green"
else
  bad "the test suite is not green"
fi

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "issue 05: PASS"
  exit 0
fi
echo "issue 05: FAIL ($FAILURES check(s))"
exit 1
