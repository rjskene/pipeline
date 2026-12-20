#!/usr/bin/env bash
# exact-match-guard-sweep.sh — mechanical exact-match assertion guard sweep (issue #1200).
#
# WHY THIS EXISTS
# ---------------
# A plan that breaks an EXISTING exact-match assertion somewhere in the test tree
# must SAY SO. If the planner does not notice the assertion, the executor meets a
# contradiction mid-task — an unrelated test that was green before the change and
# is now red for a reason the plan never sanctioned — and has no legal way to tell
# an intended re-pin from a regression it just caused.
#
# Before #1200 there was no mechanical sweep at all (`grep -rn "assertEqual"
# skills/ scripts/` returned zero hits): each plan evaluator improvised its own
# grep, which produced the consumer's keyset-caught / literal-missed asymmetry.
# This helper replaces the improvisation with one deterministic scan, mirroring
# the mechanical-helper + skill-call-site structure of the #1059 README anchor
# guard. Call sites: `skills/evaluate-issue-plan/SKILL.md` Step 3 Phase 1 and
# `skills/plan-issue/SKILL.md` Step 4.
#
# #1420 — the sweep is now a PLAN-TIME DECLARATION aid, nothing more. It was born
# alongside the #881 two-agent PATH B lane, where an undeclared exact-match
# assertion was a hard stop: the implementer was forbidden to touch the locked
# suite the test-author had committed, so the contradiction had no legal
# resolution. That lane is gone and the single execute agent may edit any test the
# plan names, so the sweep's output feeds the plan's `**Test changes:**` section —
# plan-eval Revises when a hit the change WILL break is missing from it, and a hit
# the change does not break is advisory only.
#
# CONTRACT
# --------
#   Usage: exact-match-guard-sweep.sh [--all] [--against <file>]... [<test-path>...]
#   NEVER sources pipeline.config — the caller exports env.
#
#   Scope resolution, three tiers:
#     1. positional <test-path>... args (highest)
#     2. else $PIPELINE_TEST_ROOTS — shell word-split + glob-EXPANDED (globbing
#        ON, NOT `set -f`): a trailing-slash wildcard root such as
#        `subagents/*/testing/` must be pre-expanded into real dirs (#1182/#1183)
#     3. else default `tests/`
#   A root may be a directory (scanned recursively) or a single file.
#
#   Per-guard stdout line (one per hit, in scan order):
#     EXACT_MATCH_GUARD=<keyset|literal> FILE=<path> LINE=<n> \
#       SYMBOL=<Class.method|method|-> SUBJECT=<expr>
#     EXACT_MATCH_GUARD=needle FILE=<path> LINE=<n> SYMBOL=<fn|-> \
#       SUBJECT=<needle> IN=<against-file>          (only with --against)
#   Terminal stdout line (always emitted, always LAST, exactly one):
#     EXACT_MATCH_SWEEP=<ok|error> ROOTS=<n> FILES=<n> GUARDS=<n> \
#       REASON=<swept|no-test-root|no-test-files>
#
#   Detection (keyset is tested FIRST and wins — never a duplicate literal line
#   for the same FILE+LINE), applied to the assembled logical line:
#     keyset  <=> assertEqual\([[:space:]]*set\(  AND  ,[[:space:]]*\{
#     literal <=> NOT keyset AND assertEqual\(.+,[[:space:]]*(\[|\{)
#     `assertNotEqual(` does not contain the substring `assertEqual(` and is
#     therefore never matched.
#   Python bare assert and JS deep-equal (#1660), tried only when the line has
#   no `assertEqual(` (so no FILE+LINE is ever reported twice):
#     keyset  <=> ^\s*assert\s+set\(  AND  ==\s*\{
#     literal <=> ^\s*assert\s+<unquoted>  AND  ==\s*(\[|\{)   (assembled over `(`/`[`/`{`
#                 balance, up to 20 lines — route lists run long)
#     literal <=> deepStrictEqual( / deepEqual( whose 2nd arg opens `[`/`{`, or
#                 .toEqual( / .toStrictEqual( whose arg opens `[`/`{`
#
#   Needle kind (#1660) — ONLY when one or more `--against <file>` subjects are
#   given (the files a plan edits). Without `--against` it is off, so the no-arg
#   output is unchanged. Bash test files (`*.sh` or a bash/sh shebang) are
#   scanned; on a non-comment line that
#     (a) runs `grep` with an `F` flag or `-c`, or
#     (b) carries `== *"…"*` / `== *'…'*`, or
#     (c) begins with a call to a function defined in the same file,
#   every quoted literal (single-quoted verbatim; double-quoted only when free
#   of `$` and backticks; length >= 5) is a needle. A needle is reported once per
#   subject it occurs in: both sides flattened (whitespace runs collapsed, so a
#   needle matches across a line wrap) and case-folded (`grep -i` pins).
#   Deduped on FILE+LINE+needle+IN; a test file that is itself a subject is
#   skipped. `--against` with no value or a non-file argument exits 2.
#
#   Narrowing (#1710) — with `--against` and WITHOUT `--all`:
#     - Subject reference key: last two path components of the `./`-stripped
#       path when it contains a `/` (`plan-issue/SKILL.md`,
#       `scripts/post-plan.sh`), else the basename. A test file "references" a
#       subject when its text contains that key (case-sensitive `grep -F`).
#     - A needle for subject q prints only when its test file references q AND
#       the raw literal is not a bare single word (`^[A-Za-z]+$`) shorter than 8
#       chars — even in a subject-referencing test.
#     - A keyset/literal line prints only when its FILE references at least one
#       subject key.
#     - Every hit dropped by these rules is counted; when the count is nonzero
#       ONE stderr line is printed:
#         EXACT_MATCH_SUPPRESSED=<n> (rerun with --all for the full list)
#       Stdout line formats and the terminal summary are unchanged; GUARDS counts
#       emitted lines only.
#   `--all` disables narrowing (no-op without `--against`, so the no-arg output
#   is unchanged).
#
#   Consumer interface (e.g. plan-time phrase-pin coverage, #1735):
#   `--against <file>` yields needle lines (carrying `IN=<subject>`) and
#   keyset/literal lines (carrying NO `IN=`) from tests whose text contains the
#   subject key. `SUBJECT` is the original-case literal with whitespace runs
#   collapsed to `_` and truncated to 60 chars, while needle matching is
#   case-insensitive — so match a removed phrase case-insensitively on that
#   prefix, not by exact equality. A nonzero `EXACT_MATCH_SUPPRESSED=` on stderr
#   means bare words < 8 chars or non-referencing tests were hidden: rerun with
#   `--all` before concluding that no pin breaks.
#
#   Exit codes (fail loud — the #1182 lesson):
#     0  swept (GUARDS=0 is a real clean result)
#     2  usage
#     3  vacuous scope: no-test-root (zero roots resolved to an existing path)
#        or no-test-files (roots resolved but zero scannable files)
#   The sweep must NEVER exit 0 on a scope it could not prove anything about.
#   This deliberately DIVERGES from the always-exit-0 token contract the pipeline's
#   auto-merge gates use (scripts/auto-merge-gate.sh, check-capability-refusal.sh):
#   those ride their verdict on a token consumed by a parser, whereas this sweep's
#   caller is an LLM evaluator that must be FORCED to notice a vacuous run.
#
# KNOWN LIMITS (heuristic, not an AST)
# ------------------------------------
#   - Paren balancing ignores string/comment contents, so `assertEqual("a)b", …)`
#     can mis-assemble. Accepted: this is an evaluator-facing hint generator; a
#     false positive costs one line of attention and the 4-line assembly cap
#     bounds the blast radius.
#   - Reversed-argument keysets (`assertEqual({"a","b"}, set(result))`) are
#     reported as `literal`, not `keyset` — still surfaced, just less precisely.
#   - `assertDictEqual` / `assertListEqual` / `assertCountEqual` are OUT OF SCOPE
#     (#1200 names `assertEqual` only). Widening is a one-line follow-up.
#   - Needle literals are split on quotes naively: an escaped quote inside a
#     literal (`'\''`) mis-splits, and a pin continued onto the next physical
#     line with `\` is not joined. Bash helpers sourced without a `.sh` name or
#     a shebang are not scanned. Over-reporting is accepted: a quoted label
#     passed to a helper only hits if the label text also occurs in a subject.
#   - SELF-REFERENTIAL OUTPUT: run from this repo with the default root, the
#     sweep reports hits from the plugin's own fixtures (e.g.
#     `tests/test_command_mask.py` and the heredoc fixtures inside
#     `tests/test-exact-match-guard-sweep.sh`). Those are fixtures, not real
#     guards — do not read them as consumer findings. This holds for every form,
#     narrowed `--against` included: `tests/test-exact-match-guard-sweep.sh`
#     names `plan-issue/SKILL.md`, `evaluate-issue-plan/SKILL.md`,
#     `fullsend/SKILL.md`, `scripts/post-plan.sh` and the sweep itself, so its
#     24 heredoc-fixture keyset/literal lines still print under narrowed
#     `--against` for those subjects.
#   - Narrowing is a text match on the reference key: a test that reads a subject
#     through a computed path (`"$SKILLS/$name/SKILL.md"`) is hidden by default,
#     and a real single-word pin (`grep -qF -- 'Flagged'`) is dropped by the
#     bare-word rule. Both are counted in EXACT_MATCH_SUPPRESSED=; `--all` shows
#     them. Measured on this repo (#1710), default vs `--all`: plan-issue
#     114 vs 324, fullsend 113 vs 419, evaluate-issue-plan 77 vs 285,
#     scripts/post-plan.sh 27 vs 64.

set -uo pipefail

usage() {
  cat >&2 <<'EOF'
Usage: exact-match-guard-sweep.sh [--all] [--against <file>]... [<test-path>...]

Scans the resolved test roots for exact-match assertEqual guards and emits one
EXACT_MATCH_GUARD= line per hit plus a trailing EXACT_MATCH_SWEEP= summary.
--against <file> (repeatable) also reports bash literal pins (needles) whose
text occurs in <file>. With --against, hits are narrowed to tests that name a
subject (its last two path components, else its basename) and bare single-word
needles under 8 chars are dropped; the dropped count goes to stderr as
EXACT_MATCH_SUPPRESSED=<n>. --all disables both filters (no-op without --against).

Scope: positional <test-path>... > $PIPELINE_TEST_ROOTS (glob-expanded) > tests/
Exit:  0 swept | 2 usage | 3 vacuous scope (no-test-root / no-test-files)
EOF
}

ARGS=()
AGAINST=()
ALL=0
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 2
      ;;
    --all)
      ALL=1
      shift
      ;;
    --against)
      if [ $# -lt 2 ] || [ -z "$2" ]; then
        echo "ERROR: --against needs a file argument" >&2
        usage
        exit 2
      fi
      if [ ! -f "$2" ]; then
        echo "ERROR: --against file not found: $2" >&2
        usage
        exit 2
      fi
      AGAINST+=("$2")
      shift 2
      ;;
    --)
      shift
      while [ $# -gt 0 ]; do ARGS+=("$1"); shift; done
      ;;
    -*)
      echo "ERROR: unknown option: $1" >&2
      usage
      exit 2
      ;;
    *)
      ARGS+=("$1")
      shift
      ;;
  esac
done

# --- Scope resolution (three tiers) -----------------------------------------
if [ "${#ARGS[@]}" -ge 1 ]; then
  TEST_PATHS=("${ARGS[@]}")
elif [ -n "${PIPELINE_TEST_ROOTS:-}" ]; then
  # Intentionally unquoted: word-split AND glob-expand (globbing stays ON).
  # shellcheck disable=SC2206
  TEST_PATHS=( $PIPELINE_TEST_ROOTS )
else
  TEST_PATHS=("tests/")
fi

emit_summary() {
  # emit_summary <ok|error> <roots> <files> <guards> <reason>
  printf 'EXACT_MATCH_SWEEP=%s ROOTS=%s FILES=%s GUARDS=%s REASON=%s\n' \
    "$1" "$2" "$3" "$4" "$5"
}

# --- Enumerate candidate files ----------------------------------------------
ROOTS_RESOLVED=0
CANDIDATES=()
declare -A SEEN=()

for root in "${TEST_PATHS[@]}"; do
  [ -n "$root" ] || continue
  [ -e "$root" ] || continue
  ROOTS_RESOLVED=$((ROOTS_RESOLVED + 1))
  if [ -d "$root" ]; then
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      if [ -z "${SEEN[$f]:-}" ]; then
        SEEN[$f]=1
        CANDIDATES+=("$f")
      fi
    done < <(find "$root" -type f -not -path '*/.git/*' -not -path '*/__pycache__/*' 2>/dev/null | LC_ALL=C sort)
  else
    if [ -z "${SEEN[$root]:-}" ]; then
      SEEN[$root]=1
      CANDIDATES+=("$root")
    fi
  fi
done

if [ "$ROOTS_RESOLVED" -eq 0 ]; then
  emit_summary error 0 0 0 no-test-root
  exit 3
fi

# Keep only non-empty TEXT files (binaries are skipped: `grep -I` treats a binary
# file as containing no matching data, and an empty file matches nothing).
TEXT_FILES=()
if [ "${#CANDIDATES[@]}" -gt 0 ]; then
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    TEXT_FILES+=("$f")
  done < <(printf '%s\0' "${CANDIDATES[@]}" | LC_ALL=C xargs -0 grep -lI . -- 2>/dev/null)
fi

if [ "${#TEXT_FILES[@]}" -eq 0 ]; then
  emit_summary error "$ROOTS_RESOLVED" 0 0 no-test-files
  exit 3
fi

# --- Scan --------------------------------------------------------------------
# Logical-line assembly: from the first `assertEqual(` on a physical line, count
# `(` minus `)`; while the balance is > 0 pull in up to 4 further lines. Consumed
# lines are NOT rescanned (a call is never double-reported), but class/def
# markers on them are still recorded for symbol tracking. LINE= is always the
# physical line number of the `assertEqual(`.
AWK_PROG='
function bal3(s,   i, n, c, b) {
  b = 0; n = length(s)
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1)
    if (c == "(" || c == "[" || c == "{") b++
    else if (c == ")" || c == "]" || c == "}") b--
  }
  return b
}
function topcomma(rest,   i, n, ch, d) {
  # index of the first top-level comma in an arg list, or -1 at its close.
  d = 0; n = length(rest)
  for (i = 1; i <= n; i++) {
    ch = substr(rest, i, 1)
    if (ch == "(" || ch == "[" || ch == "{") d++
    else if (ch == ")" || ch == "]" || ch == "}") { if (d == 0) return -1; d-- }
    else if (ch == "," && d == 0) return i
  }
  return -1
}
function emit(kind, startline, subj) {
  printf "EXACT_MATCH_GUARD=%s FILE=%s LINE=%d SYMBOL=%s SUBJECT=%s\n", \
    kind, curfile, startline, symbol_now(), subj
}
function assemble(first, cap,   nxt, extra, b) {
  # Pull continuation lines while (/[/{ stay open; consumed lines are tracked
  # for symbols but never rescanned.
  b = first; extra = 0
  while (bal3(b) > 0 && extra < cap) {
    if ((getline nxt) <= 0) break
    if (FILENAME != curfile) break
    extra++
    track(nxt, FNR)
    b = b " " nxt
  }
  return b
}
function bal_of(s,   i, n, c, b) {
  b = 0; n = length(s)
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1)
    if (c == "(") b++
    else if (c == ")") b--
  }
  return b
}
function norm(t) {
  gsub(/^[ \t\r]+/, "", t)
  gsub(/[ \t\r]+$/, "", t)
  gsub(/[ \t\r]+/, "_", t)
  if (t == "") return "-"
  if (length(t) > 60) t = substr(t, 1, 60)
  return t
}
function subject_of(s,   rest, i, n, ch, d, cut) {
  # s starts at "assertEqual(" (12 chars); walk the arg list for the top-level comma.
  rest = substr(s, 13)
  d = 0; cut = -1; n = length(rest)
  for (i = 1; i <= n; i++) {
    ch = substr(rest, i, 1)
    if (ch == "(" || ch == "[" || ch == "{") d++
    else if (ch == ")" || ch == "]" || ch == "}") { if (d == 0) break; d-- }
    else if (ch == "," && d == 0) { cut = i; break }
  }
  if (cut < 0) return "-"
  return norm(substr(rest, 1, cut - 1))
}
function ident(line, kw,   pre, s) {
  pre = "^[ \t]*" kw "[ \t]+"
  if (match(line, pre "[A-Za-z_][A-Za-z0-9_]*") == 0) return ""
  s = substr(line, RSTART, RLENGTH)
  sub(pre, "", s)
  return s
}
function track(line, ln,   s) {
  s = ident(line, "class")
  if (s != "") { cls = s; clsline = ln }
  s = ident(line, "def")
  if (s != "") { fn = s; fnline = ln }
}
function symbol_now() {
  if (cls != "" && fn != "" && clsline < fnline) return cls "." fn
  if (fn != "") return fn
  if (cls != "") return cls
  return "-"
}
function other_pins(   startline, buf, subj, q, rest, c, tok, k) {
  startline = FNR
  # A quoted first operand is a bash `assert "<label>" …` helper, not Python.
  if ($0 ~ /^[ \t]*assert[ \t]+[^ \t"\047]/) {
    buf = assemble($0, 20)
    if (buf !~ /==[[:space:]]*(\[|\{)/) return
    subj = buf; sub(/^[ \t]*assert[ \t]+/, "", subj)
    q = index(subj, "=="); subj = norm(substr(subj, 1, q - 1))
    if (buf ~ /^[ \t]*assert[ \t]+set\(/ && buf ~ /==[[:space:]]*\{/) emit("keyset", startline, subj)
    else emit("literal", startline, subj)
    return
  }
  tok = ""
  if (index($0, "deepStrictEqual(")) tok = "deepStrictEqual("
  else if (index($0, "deepEqual(")) tok = "deepEqual("
  if (tok != "") {
    buf = assemble(substr($0, index($0, tok)), 4)
    rest = substr(buf, length(tok) + 1)
    c = topcomma(rest)
    if (c < 0) return
    if (substr(rest, c + 1) ~ /^[[:space:]]*(\[|\{)/) emit("literal", startline, norm(substr(rest, 1, c - 1)))
    return
  }
  if (match($0, /\.to(Strict)?Equal\([[:space:]]*(\[|\{)/)) {
    subj = substr($0, 1, RSTART - 1)
    k = index(subj, "expect(")
    if (k > 0) { subj = substr(subj, k + 7); sub(/\)[[:space:]]*$/, "", subj) }
    emit("literal", startline, norm(subj))
  }
}
BEGIN { curfile = ""; cls = ""; clsline = 0; fn = ""; fnline = 0 }
{
  if (FILENAME != curfile) {
    curfile = FILENAME; cls = ""; clsline = 0; fn = ""; fnline = 0
  }
  track($0, FNR)
  p = index($0, "assertEqual(")
  if (p == 0) { other_pins(); next }
  startline = FNR
  buf = substr($0, p)
  bal = bal_of(buf)
  extra = 0
  while (bal > 0 && extra < 4) {
    if ((getline nxt) <= 0) break
    if (FILENAME != curfile) break
    extra++
    track(nxt, FNR)
    buf = buf " " nxt
    bal = bal_of(buf)
  }
  kind = ""
  if (buf ~ /assertEqual\([[:space:]]*set\(/ && buf ~ /,[[:space:]]*\{/) kind = "keyset"
  else if (buf ~ /assertEqual\(.+,[[:space:]]*(\[|\{)/) kind = "literal"
  if (kind != "")
    printf "EXACT_MATCH_GUARD=%s FILE=%s LINE=%d SYMBOL=%s SUBJECT=%s\n", \
      kind, curfile, startline, symbol_now(), subject_of(buf)
}
'

GUARD_OUT=$(printf '%s\0' "${TEXT_FILES[@]}" | xargs -0 awk "$AWK_PROG" 2>/dev/null)

# --- Needle pass (#1660, only with --against) --------------------------------
# Second awk program over the bash test files. Subjects are passed newline-
# separated through the environment and loaded (flattened + case-folded) in
# BEGIN; the same-file function table is built per file with a getline pre-read.
NEEDLE_PROG='
function flat(t) {
  gsub(/[ \t\r\n]+/, " ", t)
  gsub(/^ /, "", t); gsub(/ $/, "", t)
  return tolower(t)
}
function norm(t) {
  gsub(/^[ \t\r]+/, "", t)
  gsub(/[ \t\r]+$/, "", t)
  gsub(/[ \t\r]+/, "_", t)
  if (t == "") return "-"
  if (length(t) > 60) t = substr(t, 1, 60)
  return t
}
function defname(line,   s) {
  if (match(line, /^[ \t]*function[ \t]+[A-Za-z_][A-Za-z0-9_:.-]*/)) {
    s = substr(line, RSTART, RLENGTH); sub(/^[ \t]*function[ \t]+/, "", s); return s
  }
  if (match(line, /^[ \t]*[A-Za-z_][A-Za-z0-9_:.-]*[ \t]*\(\)/)) {
    s = substr(line, RSTART, RLENGTH); sub(/^[ \t]+/, "", s); sub(/[ \t]*\(\)$/, "", s); return s
  }
  return ""
}
function load_funcs(path,   l, d, q) {
  split("", funcs); split("", refs)
  while ((getline l < path) > 0) {
    d = defname(l); if (d != "") funcs[d] = 1
    for (q = 1; q <= ns; q++) if (skey[q] != "" && index(l, skey[q])) refs[q] = 1
  }
  close(path)
}
function triggered(line,   t, g, rest, w) {
  # (b) == *"..."* / == *'"'"'...'"'"'*
  if (line ~ /==[ \t]*\*["'"'"']/) return 1
  # (a) grep with an F flag or -c
  t = line
  while (match(t, /(^|[^A-Za-z0-9_.-])grep[ \t]/)) {
    rest = substr(t, RSTART + RLENGTH)
    if (rest ~ /^([^|;&]*[ \t])?(-[A-Za-z]*[Fc][A-Za-z]*|--fixed-strings|--count)([ \t]|$)/) return 1
    t = rest
  }
  # (c) a leading call to a function defined in this file
  w = line
  sub(/^[ \t]*(if[ \t]+|![ \t]+)*/, "", w)
  if (match(w, /^[A-Za-z_][A-Za-z0-9_:.-]*/)) {
    g = substr(w, 1, RLENGTH)
    if ((g in funcs) && substr(w, RLENGTH + 1, 2) != "()") return 1
  }
  return 0
}
BEGIN {
  ns = split(ENVIRON["EMG_SUBJECTS"], sname, "\n")
  split(ENVIRON["EMG_KEYS"], skey, "\n")
  allmode = (ENVIRON["EMG_ALL"] == "1")
  supp = 0
  for (i = 1; i <= ns; i++) {
    txt = ""
    while ((getline l < sname[i]) > 0) txt = txt " " l
    close(sname[i])
    stext[i] = flat(txt)
  }
  curfile = ""
}
{
  if (FILENAME != curfile) { curfile = FILENAME; fn = ""; load_funcs(FILENAME) }
  d = defname($0)
  if (d != "") fn = d
  if ($0 ~ /^}/) { fnclose = 1 } else { fnclose = 0 }
  if ($0 ~ /^[ \t]*#/) { if (fnclose) fn = ""; next }
  if (!triggered($0)) { if (fnclose) fn = ""; next }
  s = $0; n = length(s); i = 1
  while (i <= n) {
    c = substr(s, i, 1)
    if (c == "\047") {
      j = index(substr(s, i + 1), "\047")
      if (j == 0) break
      lit = substr(s, i + 1, j - 1); ok = 1; i = i + j + 1
    } else if (c == "\"") {
      lit = ""; ok = 1; k = i + 1; closed = 0
      while (k <= n) {
        ch = substr(s, k, 1)
        if (ch == "\\") { lit = lit substr(s, k, 2); k += 2; continue }
        if (ch == "\"") { closed = 1; break }
        lit = lit ch; k++
      }
      if (!closed) break
      if (lit ~ /[$`]/) ok = 0
      i = k + 1
    } else { i++; continue }
    if (!ok || length(lit) < 5) continue
    fl = flat(lit)
    if (length(fl) < 5) continue
    for (q = 1; q <= ns; q++) {
      if (index(stext[q], fl) == 0) continue
      key = FILENAME SUBSEP FNR SUBSEP lit SUBSEP sname[q]
      if (key in seen) continue
      seen[key] = 1
      if (!allmode && (!(q in refs) || (lit ~ /^[A-Za-z]+$/ && length(lit) < 8))) { supp++; continue }
      printf "EXACT_MATCH_GUARD=needle FILE=%s LINE=%d SYMBOL=%s SUBJECT=%s IN=%s\n", \
        FILENAME, FNR, (fn == "" ? "-" : fn), norm(lit), sname[q]
    }
  }
  if (fnclose) fn = ""
}
END { printf "EMG_SUPPRESSED=%d\n", supp }
'

SUPPRESSED=0
if [ "${#AGAINST[@]}" -gt 0 ]; then
  # Subject reference key: last two path components of the `./`-stripped path
  # when it contains a `/` (`plan-issue/SKILL.md`, `scripts/post-plan.sh`), else
  # the basename. A test "references" a subject when its text contains the key.
  KEYS=()
  for a in "${AGAINST[@]}"; do
    k="${a#./}"
    case "$k" in
      */*) k="$(basename -- "$(dirname -- "$k")")/$(basename -- "$k")" ;;
      *) k="$(basename -- "$k")" ;;
    esac
    KEYS+=("$k")
  done

  # Keyset/literal narrowing: keep a line only when its FILE references at least
  # one subject key (unless --all).
  if [ "$ALL" -ne 1 ] && [ -n "$GUARD_OUT" ]; then
    declare -A REF_FILE=()
    KEY_ARGS=()
    for k in "${KEYS[@]}"; do KEY_ARGS+=(-e "$k"); done
    while IFS= read -r f; do
      [ -n "$f" ] && REF_FILE[$f]=1
    done < <(printf '%s\0' "${TEXT_FILES[@]}" | LC_ALL=C xargs -0 grep -lF "${KEY_ARGS[@]}" -- 2>/dev/null)
    KEPT=""
    while IFS= read -r gl; do
      [ -n "$gl" ] || continue
      gf="${gl#* FILE=}"; gf="${gf%% LINE=*}"
      if [ -n "${REF_FILE[$gf]:-}" ]; then
        KEPT="${KEPT:+$KEPT
}$gl"
      else
        SUPPRESSED=$((SUPPRESSED + 1))
      fi
    done <<< "$GUARD_OUT"
    GUARD_OUT="$KEPT"
  fi

  declare -A SUBJ_REAL=()
  for a in "${AGAINST[@]}"; do
    SUBJ_REAL[$(realpath -- "$a")]=1
  done
  NEEDLE_FILES=()
  for f in "${TEXT_FILES[@]}"; do
    [ -z "${SUBJ_REAL[$(realpath -- "$f")]:-}" ] || continue
    case "$f" in
      *.sh) NEEDLE_FILES+=("$f") ;;
      *) _gq="$(head -1 -- "$f" 2>/dev/null)" && grep -qE '^#!.*[/ ](ba)?sh([[:space:]]|$)' <<<"$_gq" && NEEDLE_FILES+=("$f") ;;
    esac
  done
  if [ "${#NEEDLE_FILES[@]}" -gt 0 ]; then
    NEEDLE_OUT=$(printf '%s\0' "${NEEDLE_FILES[@]}" \
      | EMG_SUBJECTS="$(printf '%s\n' "${AGAINST[@]}")" EMG_KEYS="$(printf '%s\n' "${KEYS[@]}")" \
        EMG_ALL="$ALL" xargs -0 awk "$NEEDLE_PROG" 2>/dev/null)
    # xargs may run several awk processes: sum every EMG_SUPPRESSED= line.
    while IFS= read -r sl; do
      SUPPRESSED=$((SUPPRESSED + ${sl#EMG_SUPPRESSED=}))
    done < <(printf '%s\n' "$NEEDLE_OUT" | grep '^EMG_SUPPRESSED=' || true)
    NEEDLE_OUT=$(printf '%s\n' "$NEEDLE_OUT" | grep -v '^EMG_SUPPRESSED=' || true)
    if [ -n "$NEEDLE_OUT" ]; then
      GUARD_OUT="${GUARD_OUT:+$GUARD_OUT
}$NEEDLE_OUT"
    fi
  fi
fi

GUARDS=0
if [ -n "$GUARD_OUT" ]; then
  printf '%s\n' "$GUARD_OUT"
  GUARDS=$(printf '%s\n' "$GUARD_OUT" | grep -c '^EXACT_MATCH_GUARD=')
fi

if [ "$SUPPRESSED" -gt 0 ]; then
  echo "EXACT_MATCH_SUPPRESSED=$SUPPRESSED (rerun with --all for the full list)" >&2
fi

emit_summary ok "$ROOTS_RESOLVED" "${#TEXT_FILES[@]}" "$GUARDS" swept
exit 0
