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

# The three values stand in one block that names --status, as words of their own: `--all`,
# `total` and `reopen` do not count. Or they are in different blocks that name it, and then
# each has to stand there as a value, because "all completed tasks" is an ordinary phrase:
# behind --status, marked, in a cell or at the head of an item, beside another value
# ("open or all", "open|all"), or as what shows something ("all shows every task").
if awk 'BEGIN { RS = ""; split("open done all", value, " "); any = "(open|done|all)"
    no = "[^a-z0-9_-]"; mark = "[`\"\047*]"; verb = " (shows|lists|prints|displays|returns|means|includes|selects) " }
  /--status/ {
    block = " " $0 " "; gsub(/[[:space:]]+/, " ", block); text = tolower(block); words = 0
    for (i in value) {
      v = value[i]
      if (block ~ ("[^a-zA-Z0-9_-]" v "[^a-zA-Z0-9_-]")) words++
      if (text ~ ("--status[ =][<`\"\047*]*" v no) || text ~ (mark v mark) \
          || text ~ ("[|] ?" v " ?[|]") || text ~ (" [-*+] " v " ?[:=(-]") \
          || text ~ (no any "( or |[|/])" v no) || text ~ (no v "( or |[|/])" any no) \
          || text ~ (no v verb)) found[i] = 1
    }
    if (words == 3) whole = 1
  }
  END { exit !(whole || (found[1] && found[2] && found[3])) }' docs/usage.md; then
  ok "docs/usage.md documents --status open|done|all"
else
  bad "docs/usage.md should document '--status open|done|all'"
fi

# On one line, as before, or in one paragraph in words that leave no doubt: "the default is
# `--status open`", "`--status` defaults to `open`", "`open` is the default", "`open`
# (default)", "by default `list` shows only open tasks". `open` as the first of the values
# (`open|done|all`) is not one of them, nor is one of these behind a not. Not seen: other words, spread over lines, and a page
# that says this and keeps the old claim beside it.
if grep -iE -- '--status[[:space:]]+open' docs/usage.md | grep -i 'default' >/dev/null \
   || awk 'BEGIN { RS = ""; word = "([a-z/_.-]+ )?"; shows = "(shows|lists|prints|displays|returns)" }
  {
    text = tolower($0) " "; gsub(/[`"*\\]/, "", text); gsub(/[[:space:]]+/, " ", text)
    if (text !~ /--status/) next
    gsub(/(^| )(not|never|no longer) [a-z]+/, " -", text)
    if (text ~ /defaults?( value| status)?( is| to|:) (--status[ =])?open[^a-z0-9_|-]/ \
        || text ~ /\(default:? (--status[ =])?open\)/ \
        || text ~ /[^a-z0-9_|-]open( is|,)? \(?(the )?default[^a-z]/ \
        || text ~ ("by default,? (" word word word "(" shows "( you)? (only|just)|(only|just) " shows ")|((bin/)?calibctl )?(list |it )?(only|just))( the| your)? open ")) said = 1
  }
  END { exit !said }' docs/usage.md; then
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
