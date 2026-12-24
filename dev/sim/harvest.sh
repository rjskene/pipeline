#!/usr/bin/env bash
# harvest.sh — turn a closed issue into a replay fixture, or push a fixture's base.
#
# Usage:
#   harvest.sh <issue> [--out <folder>] [--repo <owner/name>] [--base <branch>]
#   harvest.sh --push <fixture folder> --to <owner/name or git URL or path>
#
# Run it from a checkout of the repository. It never changes that checkout, apart from
# writing the default --out. Tests run in scratch clones in the temp folder, and a commit
# the checkout lacks is fetched into those. A patched base is made in one too.
#
# Harvest: finds the merged pull request into the base whose body has a line that starts
# with `Closes #<issue>`, runs the test files it changed on its base and on its merge
# commit, and writes the fixture folder.
#   --out    default dev/sim/replay/<issue>/ in the checkout. A folder that holds
#            something is a usage error: a person's judgement may be in it.
#   --repo   default the checkout's `origin`
#   --base   default staging
#   SIM_TEST_TIMEOUT   time limit of one test file, in seconds (default 600). The written
#                      reference-test.sh reads it too. A test that runs out has failed.
#
# Push: makes the fixture's BASE the target's branch `staging`, forced. When the fixture
# has a base.patch, `staging` is one commit on top of BASE that applies it, the same commit
# every time.
# The target is the checkout's own repository, and refused, when its address or path says
# so, when it is the checkout itself, or when it has a ref other than `staging` in common
# with the origin (same name, same commit): that is how a renamed repository shows.
#
# One result line on stdout, everything else on stderr:
#   HARVEST=ok issue=<n> pr=<m> base=<commit> failing=<k> unstated=<u>
#            k test files fail on the base; unstated.txt has u lines
#   HARVEST=rejected issue=<n> pr=<m> reason=no-test-file|tests-only|passes-on-base
#   HARVEST=refused issue=<n> reason=no-fix|many-fixes|gh-error|error
#   PUSH=ok base=<commit> to=<target>[ patched=<commit>]
#            patched is the commit on top of the base, for a fixture with a base.patch
#   PUSH=refused reason=same-repository|no-base|bad-patch|error
#            bad-patch: base.patch does not apply to the base
# `error` is any other failure; stderr says which. A merge commit that fails its own tests
# is no reason to refuse: h3.tsv shows it and stderr warns.
# Exit: 0 folder written or base pushed, 1 not, 2 usage.
#
# h3.tsv: <test file><tab><exit code on the base><tab><exit code on the merge commit>
#
# unstated.txt: <test file><tab><string>, for a person to judge. The quoted strings, as
# written, on the lines the fix added to a test file that fails on the base, when neither
# the issue's title nor its body has them. Left out:
#   - strings of fewer than four characters
#   - strings with no letter or digit outside a $variable, ${...} or $(...)
#   - strings on comment lines, and a string's second appearance in the same file
#   - words without quotes, here-documents, and strings that run over a line's end
# Quotes are paired from the left, line by line, so a string with quotes nested in $(...)
# comes out in pieces.

set -uo pipefail
export GIT_TERMINAL_PROMPT=0

usage() { sed -n '4,6p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
say() { echo "harvest: $*" >&2; }

ISSUE="" OUT="" REPO="" BRANCH=staging PUSH="" TO=""
while [ $# -gt 0 ]; do
  case "$1" in
    --out|--repo|--base|--push|--to)
      [ -n "${2:-}" ] || usage
      case "$1" in
        --out) OUT="$2" ;; --repo) REPO="$2" ;; --base) BRANCH="$2" ;;
        --push) PUSH="$2" ;; --to) TO="$2" ;;
      esac
      shift 2 ;;
    *) [ -z "$ISSUE" ] && [[ "$1" =~ ^[1-9][0-9]*$ ]] || usage
       ISSUE="$1"; shift ;;
  esac
done
TOP="$(git rev-parse --show-toplevel 2>/dev/null)" || { say "not in a checkout"; exit 2; }
ORIGIN="$(git remote get-url origin 2>/dev/null)"

# scratch <folder> <objects folder>: an empty clone that borrows another one's commits
scratch() { git init -q "$1" >&2 && echo "$2" > "$1/.git/objects/info/alternates"; }
own_objects() { git rev-parse --path-format=absolute --git-path objects; }

# --- push ------------------------------------------------------------------------

# repo_name <address or path>: the same text for every spelling of one repository
repo_name() {
  local n="${1#file://}"
  [ -d "$n" ] || [ ! -d "$n.git" ] || n="$n.git"
  if [ -d "$n" ]; then
    n="$(git -C "$n" rev-parse --path-format=absolute --git-common-dir)" && realpath "$n"
    return
  fi
  n="${n,,}"; n="${n#*://}"; n="${n#*@}"; n="${n/://}"; n="${n%/}"
  printf '%s\n' "${n%.git}"
}

# same_repository <address>: 0 yes, 1 no, 2 cannot tell
same_repository() {
  local name here there
  name="$(repo_name "$1")"
  [ "$name" != "$(repo_name "$TOP")" ] || return 0
  [ -n "$ORIGIN" ] || return 1
  [ "$name" != "$(cd "$TOP" && repo_name "$ORIGIN")" ] || return 0
  there="$(git ls-remote -- "$1" 'refs/*')" && here="$(git -C "$TOP" ls-remote origin 'refs/*')" || return 2
  [ -n "$(comm -12 <(sort <<<"$there") <(sort <<<"$here") | grep -v 'refs/heads/staging$')" ]
}

push() {
  local base url="$TO" patch when tree patched
  b() { git -C "$T/base" "$@"; }
  refused() { echo "PUSH=refused reason=$1"; exit 1; }
  [ -f "$PUSH/fixture.env" ] || { say "no fixture.env in $PUSH"; exit 2; }
  base="$(sed -n 's/^BASE="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' "$PUSH/fixture.env")"
  if [[ "$TO" =~ ^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$ ]] && [ ! -d "$TO" ] && [ ! -d "$TO.git" ]; then
    url="https://github.com/$TO.git"
  fi
  url="$(git ls-remote --get-url -- "$url")" || refused error
  # git reads a path from the checkout's top, the check below from the current folder.
  [[ "$url" == /* || "${url%%/*}" == *:* ]] || url="$PWD/$url"
  same_repository "$url"
  case $? in 0) refused same-repository ;; 2) refused error ;; esac
  [[ "$base" =~ ^[0-9a-f]{40}$ ]] && git cat-file -e "$base^{commit}" 2>/dev/null || refused no-base
  if [ ! -e "$PUSH/base.patch" ]; then
    git push -q --force -- "$url" "$base:refs/heads/staging" >&2 || refused error
    echo "PUSH=ok base=$base to=$TO"
    exit 0
  fi
  T="$(mktemp -d)" && trap 'rm -rf "$T"' EXIT && patch="$(realpath "$PUSH/base.patch")" \
    && scratch "$T/base" "$(own_objects)" && b read-tree "$base" || refused error
  b apply --cached --whitespace=nowarn "$patch" >&2 || refused bad-patch
  # Whoever works on the base can read this commit, so it says nothing of a suite.
  when="$(b show -s --format=%cI "$base")" && tree="$(b write-tree)" \
    && patched="$(GIT_AUTHOR_NAME=ci GIT_AUTHOR_EMAIL=ci@example.invalid GIT_AUTHOR_DATE="$when" \
      GIT_COMMITTER_NAME=ci GIT_COMMITTER_EMAIL=ci@example.invalid GIT_COMMITTER_DATE="$when" \
      b commit-tree -p "$base" -m "chore: fixes that later commits made" "$tree")" \
    && b push -q --force -- "$url" "$patched:refs/heads/staging" >&2 || refused error
  echo "PUSH=ok base=$base to=$TO patched=$patched"
  exit 0
}

if [ -n "$PUSH$TO" ]; then
  [ -n "$PUSH" ] && [ -n "$TO" ] && [ -z "$ISSUE$OUT$REPO" ] || usage
  push
fi

# --- harvest ---------------------------------------------------------------------

[ -n "$ISSUE" ] || usage
SOURCE="$ORIGIN"
if [ -n "$REPO" ]; then
  SOURCE="https://github.com/$REPO.git"
else
  # The address as written: get-url has applied the user's insteadOf.
  REPO="$(git config --get remote.origin.url)"; REPO="${REPO%/}"; REPO="${REPO%.git}"
  [[ "$REPO" =~ [:/]([^:/]+/[^:/]+)$ ]] || { say "no owner/name in the origin's address; give --repo"; exit 2; }
  REPO="${BASH_REMATCH[1]}"
fi
OUT="${OUT:-$TOP/dev/sim/replay/$ISSUE}"
if [ -e "$OUT" ] && [ -n "$(ls -A "$OUT")" ]; then say "$OUT holds something"; exit 2; fi

refused() { echo "HARVEST=refused issue=$ISSUE reason=$1"; exit 1; }
rejected() { echo "HARVEST=rejected issue=$ISSUE pr=$PR reason=$1"; exit 1; }
T="$(mktemp -d)" && trap 'rm -rf "$T"' EXIT || refused error

# The search is loose; the line that counts is matched here.
prs="$(gh pr list --repo "$REPO" --state merged --base "$BRANCH" --limit 1000 \
  --search "\"Closes #$ISSUE\" in:body" --json number,body,baseRefName,mergeCommit)" || refused gh-error
fix="$(jq -r --arg n "$ISSUE" --arg base "$BRANCH" '.[] | select(.baseRefName == $base)
  | select(.body // "" | test("(^|\n)Closes #" + $n + "([^0-9]|$)"))
  | "\(.number) \(.mergeCommit.oid)"' <<<"$prs")" || refused gh-error
case "$fix" in "") refused no-fix ;; *$'\n'*) refused many-fixes ;; esac
PR="${fix% *}" MERGE="${fix#* }"
issue="$(gh issue view "$ISSUE" --repo "$REPO" --json title,body)" || refused gh-error

at() { git -C "$1" -c advice.detachedHead=false checkout -q --detach "$2" >&2; }

scratch "$T/merge" "$(own_objects)" || refused error
m() { git -C "$T/merge" --literal-pathspecs "$@"; }
m cat-file -e "$MERGE^1^{commit}" 2>/dev/null || m fetch -q --no-tags "$SOURCE" "$MERGE" >&2 || refused error
BASE="$(m rev-parse --verify "$MERGE^1^{commit}")" || refused error
at "$T/merge" "$MERGE" && scratch "$T/base" "$T/merge/.git/objects" && at "$T/base" "$BASE" || refused error

m diff-tree -r -z --name-only --no-renames "$BASE" "$MERGE" > "$T/files" || refused error
mapfile -d '' files < "$T/files"
tests=() merged=()
for f in "${files[@]}"; do
  case "$f" in tests/*) tests+=("$f") ;; *) continue ;; esac
  if [ -e "$T/merge/$f" ] || [ -L "$T/merge/$f" ]; then merged+=("$f"); fi
done
[ ${#tests[@]} -gt 0 ] || rejected no-test-file
[ ${#tests[@]} -lt ${#files[@]} ] || rejected tests-only

F="$T/fixture"
mkdir -p "$F/tests" || refused error
if [ ${#merged[@]} -gt 0 ]; then
  tar -C "$T/merge" -cf - -- "${merged[@]}" | tar -C "$F" -xf - || refused error
fi
cat > "$F/reference-test.sh" <<'REFERENCE'
#!/usr/bin/env bash
# The reference test of a replayed issue, written by dev/sim/harvest.sh.
#
#   bash reference-test.sh <project root>
#
# Copies the merged test files (tests/, beside this script) over the project's and runs
# each tests/test*.sh of them. Prints <test file><tab><exit code> for each; their own
# output goes to stderr. SIM_TEST_TIMEOUT is the time limit of one, in seconds (600).
# Exit 0: all pass. Exit 1: one fails or runs out of time. Exit 9: could not run.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
LIMIT="${SIM_TEST_TIMEOUT:-600}"
[ -d "${1:-}" ] && ROOT="$(cd "$1" && pwd)" || { echo "no such folder: ${1:-}" >&2; exit 9; }
timeout "$LIMIT" true || exit 9
mkdir -p "$ROOT/tests" && cp -a --remove-destination "$HERE/tests/." "$ROOT/tests/" && cd "$ROOT" || exit 9
# As scripts/run-test-suite.sh does: no setting of the caller reaches a test.
unset ${!PIPELINE_@} CLAUDE_PLUGIN_ROOT

rc=0
for t in "$HERE"/tests/test*.sh; do
  [ -f "$t" ] || continue
  t="tests/${t##*/}"
  timeout -k 10 "$LIMIT" bash "$ROOT/$t" </dev/null >&2; code=$?
  printf '%s\t%s\n' "$t" "$code"
  [ "$code" -eq 0 ] || rc=1
done
exit "$rc"
REFERENCE

say "running the merged tests on the base $BASE"
bash "$F/reference-test.sh" "$T/base" > "$T/on-base"
case $? in 0) rejected passes-on-base ;; 1) ;; *) refused error ;; esac
say "running them on the merge commit $MERGE"
bash "$F/reference-test.sh" "$T/merge" > "$T/on-merge"
case $? in 0) ;; 1) say "WARNING: the merge commit fails its own tests; see h3.tsv" ;; *) refused error ;; esac
paste "$T/on-base" <(cut -f2 "$T/on-merge") > "$F/h3.tsv" || refused error

jq -r .title <<<"$issue" > "$F/title.txt" && jq -j '.body // ""' <<<"$issue" > "$F/issue.md" \
  && cp "$F/issue.md" "$F/body.md" && printf '%s\n' "${files[@]}" > "$F/expected-files.txt" \
  && m diff-tree -r -p --binary --full-index --no-renames --no-ext-diff --no-textconv "$BASE" "$MERGE" > "$F/solution.patch" \
  && cat > "$F/fixture.env" <<ENV || refused error
KIND=replayed
TIER=full
EXPECT=merged
PLANTED=no
BASE=$BASE
NEEDS=
PROBES="issue $ISSUE as filed, graded by the merged tests of pull request $PR"
ISSUE=$ISSUE
FIX_PR=$PR
H3=unjudged
ENV

# Reads a diff of one test file; arguments: the file's path, then the issue's files.
UNSTATED='
import re, sys
path, *issue = sys.argv[1:]
issue = [open(f).read() for f in issue]
seen, in_hunk = set(), False
for line in sys.stdin:
    if line.startswith("@@"):
        in_hunk = True
    elif in_hunk and line[0] == "+" and not line[1:].lstrip().startswith("#"):
        for m in re.finditer(r"\"((?:[^\"\\]|\\.)*)\"|\x27([^\x27]*)\x27", line[1:]):
            s = m[1] if m[1] is not None else m[2]
            fixed = re.sub(r"\$(\w+|\{[^}]*\}|\([^)]*\)|\W)", "", s)
            if len(s) >= 4 and re.search(r"[^\W_]", fixed) and s not in seen and not any(s in t for t in issue):
                seen.add(s)
                print(path, s, sep="\t")
'
failing=0
: > "$F/unstated.txt"
while IFS=$'\t' read -r t code _; do
  [ "$code" != 0 ] || continue
  failing=$((failing+1))
  m diff-tree -r -p --no-renames --no-ext-diff --no-textconv "$BASE" "$MERGE" -- "$t" \
    | python3 -X utf8 -c "$UNSTATED" "$t" "$F/title.txt" "$F/issue.md" >> "$F/unstated.txt" || refused error
done < "$F/h3.tsv"

mkdir -p "$(dirname "$OUT")" && { [ ! -d "$OUT" ] || rmdir "$OUT"; } && mv "$F" "$OUT" || refused error
echo "HARVEST=ok issue=$ISSUE pr=$PR base=$BASE failing=$failing unstated=$(wc -l < "$OUT/unstated.txt")"
