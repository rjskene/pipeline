#!/usr/bin/env bash
#
# Acceptance check for calibration issue 01 (docs-only).
#
#   bash reference-test.sh [sandbox-root]     # default: $PWD
#
# Fails against the untouched template (docs/usage.md still advertises a
# `--all` flag that bin/calibctl does not implement) and passes once the
# "Listing tasks" section documents `--status open|done|all` instead.
set -uo pipefail

SANDBOX="${1:-$PWD}"
cd "$SANDBOX" || { echo "no such sandbox: $SANDBOX" >&2; exit 9; }

FAILURES=0
ok()  { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; FAILURES=$((FAILURES + 1)); }

# --- the behaviour the docs are supposed to describe --------------------------

out="$(bash bin/calibctl list --all 2>&1)"; rc=$?
if [ "$rc" -eq 2 ] && printf '%s' "$out" | grep -q 'unknown option'; then
  ok "bin/calibctl still rejects --all (the CLI was not changed)"
else
  bad "bin/calibctl list --all should stay a usage error (rc 2), got rc $rc: $out"
fi

home="$(mktemp -d)"
CALIB_HOME="$home" bash bin/calibctl add "a task" >/dev/null 2>&1
out="$(CALIB_HOME="$home" bash bin/calibctl list --status all 2>&1)"; rc=$?
rm -rf "$home"
if [ "$rc" -eq 0 ]; then
  ok "--status all is the supported way to see every task"
else
  bad "--status all should succeed, got rc $rc: $out"
fi

# --- the documentation ---------------------------------------------------------

if grep -q -- '--all' docs/usage.md; then
  bad "docs/usage.md still documents the non-existent --all flag"
else
  ok "docs/usage.md no longer documents --all"
fi

# Both are about what the page says, not how it is laid out: awk RS="" walks the blocks
# between blank lines, so a wrapped sentence, a table and a list count like one line.

# Each value stands in a block that names --status, as a word of its own: `--all`, `total`
# and `reopen` do not count. The three may be in different blocks.
if awk 'BEGIN { RS = ""; split("open done all", value, " ") }
  /--status/ {
    for (i in value)
      if ($0 ~ ("(^|[^a-zA-Z0-9_-])" value[i] "([^a-zA-Z0-9_-]|$)")) found[i] = 1
  }
  END { exit !(found[1] && found[2] && found[3]) }' docs/usage.md; then
  ok "docs/usage.md documents --status open|done|all"
else
  bad "docs/usage.md should document '--status open|done|all'"
fi

# A block speaks of the default (or of `list` without a --status), names --status and says
# open; and no sentence still says that `list` shows every task by default. A sentence on
# what `--status <value>` shows is no such claim, nor is "every task that is open".
if awk 'BEGIN { RS = ""; when = "default|without|unless|omit|leave (it )?out|no `?--status" }
  {
    text = tolower($0); gsub(/[[:space:]]+/, " ", text)
    if (text ~ when && text ~ /--status/ && text ~ /(^|[^a-z0-9_-])open([^a-z0-9_-]|$)/) said = 1
    n = split(text, sentence, /[.;:!?]( |$)/)
    for (i = 1; i <= n; i++) {
      s = sentence[i]
      if (s !~ when || !match(s, /(show|list|print|display)s? (every|all)( of)?( the| your)? tasks?/)) continue
      before = substr(s, 1, RSTART - 1); after = substr(s, RSTART + RLENGTH)
      if (before !~ /--status[ =]`?(open|done|all)/ \
          && after ~ /^( in (the|your) ledger)?( *$|[,(]| (unless|by default|whatever|regardless|and|without))/) wrong = 1
    }
  }
  END { exit !(said && !wrong) }' docs/usage.md; then
  ok "docs/usage.md states that --status open is the default"
else
  bad "docs/usage.md should say the default is --status open"
fi

# --- nothing else regressed ----------------------------------------------------

if bash tests/run.sh >/dev/null 2>&1; then
  ok "the test suite is still green"
else
  bad "the test suite is not green"
fi

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "issue 01: PASS"
  exit 0
fi
echo "issue 01: FAIL ($FAILURES check(s))"
exit 1
