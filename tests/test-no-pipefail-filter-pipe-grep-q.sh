#!/usr/bin/env bash
# Regression guard (#1657, widened by #1701): no file that runs under pipefail
# may pipe ANY producer into `grep -q`, in any spelling of it (`_scan` lists them).
#
# `PRODUCER | grep -q NEEDLE` races under pipefail: grep -q exits on the first
# match, and when the producer still has writes pending (more than one write,
# or input larger than the pipe buffer) it dies on SIGPIPE. The pipeline then
# exits 141, so a positive assertion fails spuriously and a negative assertion
# passes when it should fail. The fix is a here-string (no writer process):
#   grep -qF NEEDLE <<<"$V"                       # was: echo "$V" | grep -qF NEEDLE
#   out="$(cmd)" && grep -qF NEEDLE <<<"$out"     # was: cmd | grep -qF NEEDLE
# Pattern table, empty-input caveat and allow-file rules: see
# docs/operational-notes.md section 18.
#
# Scope: tests/test*.sh, tests/_lib/*.sh, scripts/*.sh, scripts/lib/*.sh,
# dev/sim/fixtures/*/reference-test.sh, dev/sim/replay/*/reference-test.sh (where
# dev/sim/harvest.sh writes its test). A file
# is in scope when a non-comment line sets pipefail; sourced libs
# (tests/_lib/*, scripts/_*.sh, scripts/lib/*) are always in scope because they
# run under the caller's pipefail. Elsewhere the pipeline status is grep -q's
# own, so the SIGPIPE is harmless.
#
# Allow file (shrink-only): tests/pipefail-pipe-grep-q.allow, entries
# `<repo-relative-path>:<fixed substring of the offending line>`, each block
# opened by a `#` WHY line. Only needle/regex DATA lines qualify, never a live
# pipeline. An entry matching no hit fails as STALE.
#
# Overrides (fixture runs): PIPEFAIL_GREP_Q_ROOT (repo root),
# PIPEFAIL_GREP_Q_ALLOW (allow file).
#
# This file must not contain the idiom it bans (it is itself in the Case A
# scan), so all scanning is done in awk and the decoys build the pipe from
# parts.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="${PIPEFAIL_GREP_Q_ROOT:-$SCRIPT_DIR/..}"
ALLOW="${PIPEFAIL_GREP_Q_ALLOW:-$SCRIPT_DIR/pipefail-pipe-grep-q.allow}"
[ -f "$ALLOW" ] || ALLOW=/dev/null

PASS=0; FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS+1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL+1)); }

# _scan <f> <name> <always> <withtext>: print `name:line` (plus `:text` when
# <withtext> is 1) for every non-comment line piping into a quiet grep, but only
# when a non-comment line of <f> sets pipefail or <always> is 1. Quiet is -q,
# --quiet or --silent, also inside a bundle (-Eq) and behind other options and
# their values. The command may be egrep or fgrep, have a path or `command` in
# front, and the pipe may be the one that takes stderr along. A value ends at a
# `)`, or `[ "$(a | grep -c x)" -eq 2 ]` would count as quiet. `grep -m1` alone
# leaves early too and is not looked for.
_scan() {
  awk -v name="$2" -v always="$3" -v withtext="$4" '
    BEGIN {
      sp = "[[:space:]]+"; word = "[^[:space:]|;&()]+"
      cmd = "(command" sp ")?([^[:space:]|;&()]*/)?[ef]?grep"
      option = "-" word "(" sp "[^-[:space:]|;&()][^[:space:]|;&()]*)?"
      quiet = "(-[A-Za-z]*q[A-Za-z]*|--quiet|--silent)([[:space:];&|)]|$)"
      re = "(^|[^|])[|]&?[[:space:]]*" cmd "(" sp option ")*" sp quiet
    }
    /^[[:space:]]*#/ { next }
    { lines[NR] = $0 }
    /(^|[[:space:];])set[[:space:]].*pipefail/ { pf = 1 }
    END {
      if (!pf && always != 1) exit 0
      for (i = 1; i <= NR; i++) {
        if ((i in lines) && lines[i] ~ re)
          print name ":" i (withtext == 1 ? ":" lines[i] : "")
      }
    }
  ' "$1"
}

# scan_file <f> [<name>]: pipefail-gated scan of one file, `name:line` hits.
scan_file() { _scan "$1" "${2:-$(basename "$1")}" 0 0; }

# run_guard <root> <allow>: print every un-allowed hit under <root> and every
# STALE allow entry; rc 1 on either.
run_guard() {
  local root="$1" allow="$2" f rel always out hits=""
  for f in "$root"/tests/test*.sh "$root"/tests/_lib/*.sh \
           "$root"/scripts/*.sh "$root"/scripts/lib/*.sh \
           "$root"/dev/sim/fixtures/*/reference-test.sh \
           "$root"/dev/sim/replay/*/reference-test.sh; do
    [ -f "$f" ] || continue
    rel="${f#"$root"/}"
    case "$rel" in
      tests/_lib/*|scripts/_*|scripts/lib/*) always=1 ;;
      *) always=0 ;;
    esac
    out="$(_scan "$f" "$rel" "$always" 1)"
    [ -n "$out" ] && hits="${hits}${out}"$'\n'
  done
  awk -v allowfile="$allow" '
    FILENAME == allowfile {
      line = $0; sub(/[[:space:]]+$/, "", line)
      if (line == "") { in_block = 0; next }
      if (line ~ /^[[:space:]]*#/) { in_block = 1; next }
      if (!in_block) { print "UNJUSTIFIED: " allowfile ":" FNR ": " line " (entry block needs a # WHY line first)"; bad = 1 }
      i = index(line, ":")
      ne++; e_raw[ne] = line; e_ln[ne] = FNR
      e_path[ne] = i ? substr(line, 1, i - 1) : line
      e_sub[ne] = i ? substr(line, i + 1) : ""
      next
    }
    $0 == "" { next }
    {
      i = index($0, ":"); rel = substr($0, 1, i - 1); rest = substr($0, i + 1)
      j = index(rest, ":"); text = substr(rest, j + 1)
      hit = 0
      for (e = 1; e <= ne; e++)
        if (e_path[e] == rel && e_sub[e] != "" && index(text, e_sub[e]) > 0) { hit = 1; used[e] = 1 }
      if (!hit) { print $0; bad = 1 }
    }
    END {
      for (e = 1; e <= ne; e++)
        if (!used[e]) { print "STALE: " allowfile ":" e_ln[e] ": " e_raw[e] " (matches no hit; delete it)"; bad = 1 }
      exit bad ? 1 : 0
    }
  ' "$allow" - <<<"$hits"
}

# --- Case A: zero hits across the corpus -----------------------------------
if out="$(run_guard "$ROOT" "$ALLOW")"; then
  pass_msg "A: no pipefail file pipes a producer into grep -q"
else
  fail_msg "A: SIGPIPE-prone pipe into grep -q under pipefail (capture, then here-string; see docs/operational-notes.md section 18):"
  printf '%s\n' "$out" | sed 's/^/        /'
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

# expect_flag <case> <want> <body-line>: a pipefail decoy whose line 3 is
# <body-line> must scan to exactly <want>.
expect_flag() {
  local id="$1" want="$2" body="$3" got
  printf '#!/usr/bin/env bash\nset -uo pipefail\n%s\n' "$body" > "$TMP/test-decoy-$id.sh"
  got="$(scan_file "$TMP/test-decoy-$id.sh")"
  if [ "$got" = "$want" ]; then
    pass_msg "$id: scan of '$body' -> '${want:-<none>}'"
  else
    fail_msg "$id: scan of '$body' expected '${want:-<none>}', got '$got'"
  fi
}

# B4: echo "$V" producer -> flagged.
expect_flag B4 "test-decoy-B4.sh:3" "if echo \"\$V\" $bar grep -qF y; then :; fi"
# B5: printf '%s\n' "$V" producer -> flagged.
expect_flag B5 "test-decoy-B5.sh:3" "if printf '%s\\n' \"\$V\" $bar grep -qF y; then :; fi"
# B6: command producer -> flagged.
expect_flag B6 "test-decoy-B6.sh:3" "if git x $bar grep -qF y; then :; fi"
# B7: q in a later option, and --quiet -> both flagged.
expect_flag B7 "test-decoy-B7.sh:3" "a $bar grep -F -q y"
expect_flag B7q "test-decoy-B7q.sh:3" "a $bar grep --quiet y"
# B8: `||` is not a pipe -> not flagged.
expect_flag B8 "" "a $bar$bar grep -q x f"
# B12: continuation line opening with the pipe -> flagged.
expect_flag B12 "test-decoy-B12.sh:3" "  $bar grep -qE x \\"

# B14: the other spellings of a quiet grep -> flagged.
b14() { expect_flag "B14-$1" "test-decoy-B14-$1.sh:3" "$2"; }
b14 egrep "a $bar egrep -q y"
b14 fgrep "a $bar fgrep -q y"
b14 silent "a $bar grep --silent y"
b14 command "a $bar command grep -q y"
b14 path "a $bar /usr/bin/grep -q y"
b14 value "a $bar grep -m 1 -q y"
b14 long-value "a $bar grep --color=never -q y"
b14 pattern "a $bar grep -e y -q"
b14 number "a $bar grep -A2 -q y"
b14 stderr "a $bar& grep -q y"
# B15: what only looks like one -> not flagged.
expect_flag B15-next-command "" "a $bar grep -c y; grep -q y f"
expect_flag B15-other-command "" "a $bar mygrep -q y"
expect_flag B15-eq "" "[ \"\$(a $bar grep -c x)\" -eq 2 ]"

# B9: a sourced lib without its own pipefail is flagged (runs under the
# caller's pipefail): tests/_lib/*.sh and scripts/_*.sh.
R9="$TMP/root9"; mkdir -p "$R9/tests/_lib" "$R9/scripts"
printf '#!/usr/bin/env bash\nlib() { echo "$1" %s grep -qF y; }\n' "$bar" > "$R9/tests/_lib/decoy.sh"
printf '#!/usr/bin/env bash\nlib2() { echo "$1" %s grep -qF y; }\n' "$bar" > "$R9/scripts/_decoy.sh"
out="$(run_guard "$R9" /dev/null)"
if grep -qF 'tests/_lib/decoy.sh:2' <<<"$out" && grep -qF 'scripts/_decoy.sh:2' <<<"$out"; then
  pass_msg "B9: sourced libs without pipefail are scanned"
else
  fail_msg "B9: sourced-lib decoys not flagged (got: '$out')"
fi

# B10: an allow entry suppresses its line.
R10="$TMP/root10"; mkdir -p "$R10/tests"
printf '#!/usr/bin/env bash\nset -uo pipefail\nNEEDLE='"'"'x %s grep -q y'"'"'\n' "$bar" > "$R10/tests/test-needle.sh"
printf '# WHY: needle data, not a live pipe.\ntests/test-needle.sh:NEEDLE=%sx %s grep -q y\n' "'" "$bar" > "$TMP/allow10"
if run_guard "$R10" /dev/null >/dev/null; then
  fail_msg "B10: needle line not flagged without its allow entry (vacuous)"
elif out="$(run_guard "$R10" "$TMP/allow10")"; then
  pass_msg "B10: allow-listed needle line is suppressed"
else
  fail_msg "B10: allow-listed needle line still reported (got: '$out')"
fi

# B11: an allow entry matching nothing fails as STALE.
R11="$TMP/root11"; mkdir -p "$R11/tests"
printf '#!/usr/bin/env bash\nset -uo pipefail\n:\n' > "$R11/tests/test-clean.sh"
printf '# WHY: stale.\ntests/test-clean.sh:no such line\n' > "$TMP/allow11"
if out="$(run_guard "$R11" "$TMP/allow11")"; then
  fail_msg "B11: unmatched allow entry not reported (rc 0, got: '$out')"
elif grep -qF 'STALE:' <<<"$out"; then
  pass_msg "B11: unmatched allow entry fails as STALE"
else
  fail_msg "B11: unmatched allow entry failed without STALE (got: '$out')"
fi

# B13: a reference test of the simulation suite is scanned, invented or replayed.
R13="$TMP/root13"
for d in fixtures/99-made-up replay/99; do
  mkdir -p "$R13/dev/sim/$d"
  printf '#!/usr/bin/env bash\nset -uo pipefail\nif printf x %s grep -q x; then :; fi\n' "$bar" > "$R13/dev/sim/$d/reference-test.sh"
done
out="$(run_guard "$R13" /dev/null)"
for d in fixtures/99-made-up replay/99; do
  if grep -qF "dev/sim/$d/reference-test.sh:3:" <<<"$out"; then
    pass_msg "B13: the reference test in dev/sim/${d%/*}/ is scanned"
  else
    fail_msg "B13: the reference test in dev/sim/${d%/*}/ is not flagged (got: '$out')"
  fi
done

echo "Tests: $((PASS+FAIL))  Pass: $PASS  Fail: $FAIL"
[ "$FAIL" -eq 0 ]
