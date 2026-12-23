#!/usr/bin/env bash
# The reference test of replayed issue 1707, written from the issue as filed (H3=rewritten).
#
#   bash reference-test.sh <project root>
#
# The issue: scripts/derive-pr-title.sh adds a Conventional-Commits prefix even when the
# issue title already has one (`chore(general): docs(...)`). "When the issue title already
# matches `^[a-z]+(\([^)]*\))?!?: `, use it as-is."
#
# What is tested, by running the script with a title and labels (its own
# --title-override and --labels-override, there on the base):
#
#   1. A title that already has a Conventional-Commits prefix gets no second one. The
#      printed title has one prefix, of the title's own type (and with its `!`), and after
#      it the title's own summary. The four titles have a scope with a comma, a space, a
#      capital or a slash; the base prints `chore(general): <title>` or `fix(general):
#      <title>` for each.
#   2. A title with a prefix that the base already leaves alone is printed as it is, with
#      and without a label.
#   3. A title without a prefix still gets one, and keeps its text.
#   4. The project's own test of the script, where it is, passes.
#
# What is left open, on purpose:
#   - The spelling of the scope in 1. The issue says "as-is"; the merged fix keeps the type
#     and the summary and rewrites the scope (`docs(README, CLAUDE.md)` becomes
#     `docs(readme-claude-md)`). Both pass here. The merged tests ask for the rewritten
#     scope letter by letter, which the issue does not state.
#   - A first word that is no Conventional-Commits type (`skill: x`, `dogfood(web): x`).
#     The issue's pattern reaches them, its Context speaks of a Conventional-Commits prefix
#     only, and the base's tests pin another result for them. Not tested.
#   - Which type and scope a title without a prefix gets, and the names and number of the
#     test cases the fix adds.
#
# Prints one line per finding on stdout; what the script prints on stderr goes to stderr.
# SIM_TEST_TIMEOUT is the time limit of one step, in seconds (60).
# Exit 0: the fix is there. Exit 1: it is not. Exit 9: could not run.
set -uo pipefail
LIMIT="${SIM_TEST_TIMEOUT:-60}"
[ -d "${1:-}" ] && ROOT="$(cd "$1" && pwd)" || { echo "no such folder: ${1:-}" >&2; exit 9; }
for tool in timeout mktemp; do
  command -v "$tool" >/dev/null 2>&1 || { echo "missing tool: $tool" >&2; exit 9; }
done
HELPER="$ROOT/scripts/derive-pr-title.sh"
[ -f "$HELPER" ] || { echo "no scripts/derive-pr-title.sh in $ROOT" >&2; exit 9; }
TMP="$(mktemp -d)" || exit 9
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" || exit 9

# No setting of the caller reaches the script, and no gh call leaves the machine.
unset ${!PIPELINE_@} CLAUDE_PLUGIN_ROOT
printf '#!/usr/bin/env bash\necho "gh is not there in this test" >&2\nexit 1\n' > "$TMP/bin/gh"
chmod +x "$TMP/bin/gh" || exit 9
export PATH="$TMP/bin:$PATH"

FAILURES=0
ok()  { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; FAILURES=$((FAILURES + 1)); }

# The pattern of the issue, with the type, the `!` and what follows the prefix taken out.
PREFIX_RE='^([a-z]+)(\([^)]*\))?(!?): (.*)$'

OUT="" RC=0
derive() { # derive <title> <labels>: sets OUT and RC
  OUT="$(cd "$ROOT" && timeout -k 5 "$LIMIT" bash "$HELPER" 1707 --title-override "$1" --labels-override "$2" </dev/null)"
  RC=$?
}

# ---- 1. a title with a prefix gets no second one -----------------------------------------
one_prefix() { # one_prefix <title> <labels>
  local title="$1" labels="$2" type bang summary
  [[ "$title" =~ $PREFIX_RE ]] || { echo "the test's own title has no prefix: $title" >&2; exit 9; }
  type="${BASH_REMATCH[1]}" bang="${BASH_REMATCH[3]}" summary="${BASH_REMATCH[4]}"
  derive "$title" "$labels"
  if [ "$RC" -ne 0 ]; then
    bad "'$title' (labels '$labels'): exit $RC"
  elif ! [[ "$OUT" =~ $PREFIX_RE ]]; then
    bad "'$title' (labels '$labels'): printed no prefixed title: '$OUT'"
  elif [ "${BASH_REMATCH[4]}" != "$summary" ]; then
    bad "'$title' (labels '$labels'): a prefix was put before the title's own: '$OUT'"
  elif [ "${BASH_REMATCH[1]}" != "$type" ] || [ "${BASH_REMATCH[3]}" != "$bang" ]; then
    bad "'$title' (labels '$labels'): the title's type or its ! was not kept: '$OUT'"
  else
    ok "'$title' (labels '$labels') keeps its one prefix: '$OUT'"
  fi
}
one_prefix 'docs(readme,contributing): explain the release steps' ''
one_prefix 'fix(Title Helper): keep the prefix that is given' 'bug'
one_prefix 'feat(web ui)!: drop the old modal' 'enhancement'
one_prefix 'refactor(scripts/derive): split the rules in two' 'priority/P2'

# ---- 2. a title the base already leaves alone is printed as it is ------------------------
as_is() { # as_is <title> <labels>
  derive "$1" "$2"
  if [ "$RC" -eq 0 ] && [ "$OUT" = "$1" ]; then
    ok "'$1' (labels '$2') is printed as it is"
  else
    bad "'$1' (labels '$2') should be printed as it is, got exit $RC: '$OUT'"
  fi
}
as_is 'feat(status): show the wave table' ''
as_is 'docs(readme): mend a broken link' 'bug'
as_is 'chore: bump the pinned tools' 'enhancement'

# ---- 3. a title without a prefix still gets one ------------------------------------------
PLAIN='Wave table shows a closed issue twice'
derive "$PLAIN" ''
if [ "$RC" -eq 0 ] && [[ "$OUT" =~ $PREFIX_RE ]] && [ "${BASH_REMATCH[4]}" = "$PLAIN" ]; then
  ok "a title without a prefix gets one: '$OUT'"
else
  bad "a title without a prefix should get one and keep its text, got exit $RC: '$OUT'"
fi

# ---- 4. the project's own test of the script passes --------------------------------------
OWN="$ROOT/tests/test-derive-pr-title.sh"
if [ -f "$OWN" ]; then
  if (cd "$ROOT" && timeout -k 5 "$LIMIT" bash "$OWN" </dev/null >&2); then
    ok "tests/test-derive-pr-title.sh passes"
  else
    bad "tests/test-derive-pr-title.sh does not pass"
  fi
fi

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "issue 1707: PASS"
  exit 0
fi
echo "issue 1707: FAIL ($FAILURES finding(s))"
exit 1
