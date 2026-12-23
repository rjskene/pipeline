#!/bin/bash
# next-lock.sh — the lock on an issue's acceptance tests, from the acceptance commit to
# the merge. The manifest is JSON in the issue's `## Acceptance tests` comment, and this
# script is its only reader and writer.
#
# Usage, with the issue's worktree as the working directory:
#   next-lock.sh record <issue> --cases <file|-> [--recheck]
#   next-lock.sh verify <issue>
#   next-lock.sh files <issue> [--kind acceptance|guard]
#
# record  Prints the text of the comment: the case table and the manifest. Posts nothing.
#         Locked are every file changed on the branch since it left the base, every file
#         a case names, and the guard files that are in the commit: the main checkout's
#         PIPELINE_NEXT_LOCK_PATHS (files or folders), REVIEW.md, and the project's
#         verify, verifier-* and run-* skill folders. A file that a case names has the
#         kind `acceptance`; every other one, a test helper too, is a `guard`, because
#         the test command cannot run it.
#         --recheck, after LOCK=recheck: the branch now holds the change itself too, so
#         the files of the last manifest take the place of those changed on the branch.
#         --cases is the acceptance agent's table, alone or inside its whole reply:
#
#           | Case | Mode | File | Test |
#           |---|---|---|---|
#           | A1 | fail-first | tests/test_cart.py | test_total_has_tax |
#           | A2 | regression | tests/test_cart.py | test_empty_cart |
#           | A3 | review | - | - |
#
#         Mode is fail-first, regression, review or blocked. File is a path from the
#         repository's root, `-` for review. A `|` in a cell is written `\|`. A blocked
#         case could not be made to fail for its reason; its Test cell says why.
#
# verify  Prints exactly one line; the reasons go to stderr:
#           LOCK=<ok|mismatch|recheck|error> issue=#N files=<csv|none>
#         It fetches the base branch, then compares both the working file and HEAD's file
#         with the manifest, by git blob, mode and type.
#           mismatch  the branch edited a locked file. Its own edit always wins over a
#                     recheck, in the same file and across files; files= lists those.
#           recheck   nothing was edited, but the base changed a locked file since
#                     base_sha. After a rebase the file may hold the locked content or
#                     what git merges by itself from the two. Where that is a conflict,
#                     it may hold either side whole; a mix written by hand cannot be told
#                     from an edit, so it is a mismatch.
#                     That merge needs git 2.38 or newer. It is one merge from base_sha to
#                     the base that the branch holds now. Two rebases without a record in
#                     between can give another text than that: with many repeated lines,
#                     or when the first one had a conflict. It then reads as a mismatch.
#           error     no manifest, a malformed one, or a failed git or gh call.
#         In files=, a space, a comma and a `%` in a path are written %20, %2C and %25.
#
# files   Prints the locked paths as they are, one per line; nothing for an empty list.
#
# The manifest comes from the last comment that opens with the heading, by an OWNER,
# MEMBER or COLLABORATOR; one for another issue number is passed over. If the last one is
# malformed that is an error: an older one is not used in its place.
#
# Exit: 0 ok, or printed; 1 mismatch; 2 usage error (no LOCK line); 3 recheck, or for
# record a blocked case; 4 error. Anything but 0 from record or files prints nothing on
# stdout.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  cat >&2 <<'USAGE'
Usage: next-lock.sh record <issue> --cases <file|-> [--recheck]
       next-lock.sh verify <issue>
       next-lock.sh files <issue> [--kind acceptance|guard]
USAGE
  exit 2
}

MODE="${1:-}" N="${2:-}" CASES="" RECHECK="" KIND=""
[[ "$MODE" =~ ^(record|verify|files)$ && "$N" =~ ^[1-9][0-9]{0,14}$ ]] || usage
shift 2
while [ $# -gt 0 ]; do
  case "$MODE $1" in
    "record --cases") [ -n "${2:-}" ] || usage; CASES="$2"; shift 2 ;;
    "record --recheck") RECHECK=1; shift ;;
    "files --kind") [[ "${2:-}" =~ ^(acceptance|guard)$ ]] || usage; KIND="$2"; shift 2 ;;
    *) usage ;;
  esac
done
[ "$MODE" != record ] || [ -n "$CASES" ] || usage

note() { echo "next-lock.sh: $*" >&2; }
# Never call this inside $( ): the LOCK line would be captured.
fail() {
  note "$@"
  [ "$MODE" != verify ] || echo "LOCK=error issue=#$N files=none"
  exit 4
}

tmp="$(mktemp -d)" || fail "no temporary folder"
trap 'rm -rf "$tmp"' EXIT
if [ "$MODE" = record ]; then
  cat -- "$CASES" > "$tmp/cases" || fail "the case table could not be read: $CASES"
fi

# --- The project and its config, found and loaded as usage-gate.sh does ---------
root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  root="$(dirname "$common")"
fi
cfg="${root:-$PWD}/pipeline.config"
if [ -f "$cfg" ]; then
  # Bash stops loading at a syntax error, and guard files would silently go unlocked.
  bash -n "$cfg" 2>/dev/null || fail "$cfg has a syntax error"
  # `declare -px NAME` prints a re-runnable export of the caller's value.
  preset=""
  while IFS= read -r name; do
    preset+="$(declare -px "$name")"$'\n'
  done < <(compgen -e | grep '^PIPELINE_' || true)
  set +u -a
  # shellcheck disable=SC1090
  . "$cfg" >/dev/null 2>&1 </dev/null || true
  set -u +a
  eval "$preset"
fi

# A path is a path: without this, git reads one that starts with `:` as a pattern.
export GIT_LITERAL_PATHSPECS=1

top="$(git rev-parse --show-toplevel 2>/dev/null)" && cd -- "$top" && top="$(pwd -P)" \
  || fail "not in a git worktree"

# --- The manifest ---------------------------------------------------------------
# valid: whether the input is a manifest of issue $n. A manifest without modes is read
# too; HEAD's mode then stands in for the locked one.
JQ_VALID='
def hex: type == "string" and test("^[0-9a-f]{40}([0-9a-f]{24})?\\z");
def path: type == "string" and (test("(^|/)\\.{0,2}(/|\\z)") | not)
  and (explode | all(.[]; . >= 32 and . != 127));
def valid: try (
  .v == 1 and .issue == $n and (.base_sha | hex) and (.acceptance_sha | hex)
  and (.files | type) == "array" and (.cases | type) == "array"
  and all(.files[]; (.path | path) and (.blob | hex) and (.kind | IN("acceptance", "guard"))
    and (.mode | IN(null, "100644", "100755", "120000")))
  and ([.files[].path] | length == (unique | length))
  and ([.files[] | select(.kind == "acceptance").path] as $named
    | all(.cases[]; (.id | type) == "string" and (.mode == "review" or
        ((.mode | IN("fail-first", "regression")) and (.path | IN($named[]))))))
) catch false;'

# load_manifest: sets MANIFEST.
load_manifest() {
  local json
  [ -n "${PIPELINE_REPO:-}" ] || fail "PIPELINE_REPO is not set"
  json="$(bash "$SELF_DIR/filter-trusted-comments.sh" --json "$N" 2>"$tmp/err" </dev/null)" \
    || fail "the comments of issue #$N could not be read: $(tail -n 1 "$tmp/err")"
  MANIFEST="$(jq -c --argjson n "$N" "$JQ_VALID"'
    [.comments | sort_by(.createdAt // "")[] | .body // "" | gsub("\r"; "")
      | select(test("^\\s*## Acceptance tests[ \\t]*(\\n|\\z)"))
      | split("\n```json\n") | if length == 2 then .[1] else "" end
      | split("\n```") | if length > 1 then .[0] else "" end
      | try fromjson catch null
      | select((type == "object" and (.issue | type) == "number" and .issue != $n) | not)]
    | if length == 0 then "none" else last | if valid then . else "malformed" end end
  ' <<<"$json" 2>"$tmp/err")" || fail "the comments could not be parsed: $(tail -n 1 "$tmp/err")"
  case "$MANIFEST" in
    \{*) ;;
    '"none"') fail "issue #$N has no manifest by a trusted author" ;;
    *) fail "the last manifest of issue #$N is malformed" ;;
  esac
}

# --- Files as git sees them: "<mode> <blob>", or "absent" -------------------------
declare -A AT=()
# read_tree <key> <commit>: sets AT["<key>:<path>"] for each of PATHS that is there.
read_tree() {
  local meta path
  [ "${#PATHS[@]}" -gt 0 ] || return 0
  git ls-tree -z "$2" -- "${PATHS[@]}" > "$tmp/tree" 2>"$tmp/err" || return 1
  while IFS=$'\t' read -r -d '' meta path; do
    AT["$1:$path"]="${meta%% *} ${meta##* }"
  done < "$tmp/tree"
}
filemode="$(git config --type=bool core.fileMode)" || filemode=true
# working <path> <mode>: sets STATE to the working file's. <mode> stands in for the
# executable bit where the file system does not keep one.
working() {
  local dir=. mode=100644 blob
  STATE=absent
  [[ "$1" != */* ]] || dir="${1%/*}"
  # Behind a folder that became a symlink are other files, whatever they contain.
  [ "$(cd -P -- "./$dir" 2>/dev/null && pwd)/${1##*/}" = "$top/$1" ] || return 0
  if [ -L "$1" ]; then
    mode=120000
    blob="$(readlink -n -- "$1" | git hash-object --stdin)" || return 1
  elif [ -f "$1" ]; then
    [ ! -x "$1" ] || mode=100755
    [ "$filemode" = true ] || [[ "$2" != 100* ]] || mode="$2"
    blob="$(git hash-object -- "$1" 2>"$tmp/err")" || return 1
  else
    return 0
  fi
  STATE="$mode $blob"
}

# fetch_base: sets TIP, the base branch's newest commit, and FORK, where HEAD left it.
# It must be fresh: when merges are stacked, HEAD already holds commits that reached the
# base a moment ago. --refmap= leaves origin/<base> alone, so that worktrees that check at
# the same time do not fight over that ref.
fetch_base() {
  [ -n "${PIPELINE_BASE_BRANCH:-}" ] || fail "PIPELINE_BASE_BRANCH is not set"
  GIT_TERMINAL_PROMPT=0 git fetch -q --no-tags --refmap= origin \
    "refs/heads/$PIPELINE_BASE_BRANCH" </dev/null 2>"$tmp/err" \
    || fail "the base branch could not be fetched: $(tail -n 1 "$tmp/err")"
  TIP="$(git rev-parse -q --verify 'FETCH_HEAD^{commit}')" && FORK="$(git merge-base HEAD "$TIP")" \
    || fail "HEAD and $PIPELINE_BASE_BRANCH have no common commit"
}

# --- files ------------------------------------------------------------------------
# files_of <kind>: the manifest's paths of that kind, or all for an empty one.
files_of() { jq -r --arg kind "$1" '.files[] | select($kind == "" or .kind == $kind).path' <<<"$MANIFEST"; }
files() {
  load_manifest
  files_of "$KIND" || fail "the manifest could not be read"
}

# --- verify -----------------------------------------------------------------------
# commit_of <file> [<parent>]: prints a commit that holds $path alone, as <file>, or
# nothing when <file> is `absent`. The fixed author and date give the same commit each time.
commit_of() {
  local tree
  rm -f "$tmp/index"
  tree="$({ [ "$1" = absent ] || printf '%s 0\t%s\0' "$1" "$path"; } \
    | GIT_INDEX_FILE="$tmp/index" git update-index -z --index-info 2>"$tmp/err" \
    && GIT_INDEX_FILE="$tmp/index" git write-tree 2>"$tmp/err")" || return 1
  GIT_AUTHOR_NAME=next-lock GIT_AUTHOR_EMAIL=next-lock@localhost GIT_AUTHOR_DATE='@0 +0000' \
    GIT_COMMITTER_NAME=next-lock GIT_COMMITTER_EMAIL=next-lock@localhost \
    GIT_COMMITTER_DATE='@0 +0000' \
    git commit-tree ${2:+-p "$2"} -m next-lock "$tree" </dev/null 2>"$tmp/err"
}
# merged <old> <locked> <base>: sets MERGED to what git makes of the two changes to $path,
# or to the base's version when they conflict. Returns 1 when git failed. The merge is the
# one `git rebase` does: `git merge-file` compares lines in another way, and can report a
# conflict where a rebase has none.
merged() {
  local root ours theirs tree
  MERGED="$3"
  [ "$2" != "$1" ] || return 0
  root="$(commit_of "$1")" && ours="$(commit_of "$3" "$root")" \
    && theirs="$(commit_of "$2" "$root")" || return 1
  tree="$(git merge-tree --write-tree --no-messages "$ours" "$theirs" 2>"$tmp/err")"
  case $? in 0) ;; 1) return 0 ;; *) return 1 ;; esac
  MERGED=absent
  git ls-tree -z "$tree" -- "$path" > "$tmp/tree" 2>"$tmp/err" || return 1
  while IFS=$'\t' read -r -d '' root _; do MERGED="${root%% *} ${root##* }"; done < "$tmp/tree"
}
join_csv() {
  local path out=""
  for path in "$@"; do
    path="${path//%/%25}"; path="${path// /%20}"; out+=",${path//,/%2C}"
  done
  echo "${out#,}"
}
verify() {
  local old list path blob mode want head here tip i
  local -a wants=() edited=() changed=()
  load_manifest
  fetch_base
  old="$(jq -r .base_sha <<<"$MANIFEST")"
  # Joined by hand because @tsv would double a backslash; the mode is last because it
  # may be empty. valid has refused tabs and newlines.
  list="$(jq -r '.files[] | "\(.path)\t\(.blob)\t\(.mode // "")"' <<<"$MANIFEST")" \
    || fail "the manifest could not be read"
  while IFS=$'\t' read -r path blob mode; do
    [ -z "$path" ] || { PATHS+=("$path"); wants+=("$mode $blob"); }
  done <<<"$list"
  read_tree head HEAD && read_tree old "$old" && read_tree fork "$FORK" && read_tree tip "$TIP" \
    || fail "git could not read the locked files: $(tail -n 1 "$tmp/err")"

  for i in "${!PATHS[@]}"; do
    path="${PATHS[i]}" want="${wants[i]}"
    head="${AT["head:$path"]:-absent}" here="${AT["fork:$path"]:-absent}"
    tip="${AT["tip:$path"]:-absent}" old="${AT["old:$path"]:-absent}"
    [ "${want%% *}" ] || want="${head%% *}$want"
    working "$path" "${want%% *}" || fail "$path could not be read: $(tail -n 1 "$tmp/err")"
    if [ "$head" = "$want" ] && [ "$STATE" = "$want" ]; then
      [ "$tip" = "$old" ] || changed+=("$path")
      continue
    fi
    # The branch holds a base that changed the file: allow what the rebase makes of it.
    MERGED="$want"
    if [ "$here" != "$old" ]; then
      merged "$old" "$want" "$here" || fail "$path could not be merged: $(tail -n 1 "$tmp/err")"
    fi
    if [[ "$head" != "$want" && "$head" != "$MERGED" ]]; then
      edited+=("$path"); note "$path: the committed file is not the locked one"
    elif [[ "$STATE" != "$want" && "$STATE" != "$MERGED" ]]; then
      edited+=("$path"); note "$path: the working file is not the locked one"
    else
      changed+=("$path")
    fi
  done

  if [ "${#edited[@]}" -gt 0 ]; then
    echo "LOCK=mismatch issue=#$N files=$(join_csv "${edited[@]}")"; exit 1
  elif [ "${#changed[@]}" -gt 0 ]; then
    echo "LOCK=recheck issue=#$N files=$(join_csv "${changed[@]}")"; exit 3
  fi
  echo "LOCK=ok issue=#$N files=none"
}

# --- record -----------------------------------------------------------------------
trim() { REPLY="${1#"${1%%[![:space:]]*}"}"; REPLY="${REPLY%"${REPLY##*[![:space:]]}"}"; }
# parse_cases: reads the table. Sets ROWS (as given), CASE_LINES (tab-separated), NAMED
# (the paths) and FAIL_FIRST; exits 3 on a blocked case.
declare -A NAMED=()
parse_cases() {
  local line bare in=0 i id mode path test blocked=""
  local -a cells=()
  local -A seen=()
  ROWS="" CASE_LINES="" FAIL_FIRST=""
  while IFS= read -r line || [ -n "$line" ]; do
    trim "$line"; line="$REPLY"
    bare="${line//[[:space:]]/}"
    if [ "${bare,,}" = "|case|mode|file|test|" ]; then
      [ "$in" -eq 0 ] || fail "more than one case table"
      in=1; continue
    fi
    [ "$in" -eq 1 ] || continue
    [[ "$line" == \|* ]] || { in=2; continue; }
    [[ "$bare" =~ ^[-:|]+$ && -z "$ROWS" ]] && continue
    [[ "$line" == \|*\| && "$line" != *[[:cntrl:]]* ]] || fail "not a table row: $line"
    line="${line#|}"; line="${line%|}"
    IFS='|' read -r -a cells <<<"${line//\\|/$'\x01'}"
    [ "${#cells[@]}" -eq 4 ] || fail "a row needs four cells: |$line|"
    for i in 0 1 2 3; do
      trim "${cells[i]//$'\x01'/|}"
      [[ ! "$REPLY" =~ ^\`([^\`]+)\`$ ]] || REPLY="${BASH_REMATCH[1]}"
      cells[i]="$REPLY"
      [ -n "$REPLY" ] || fail "an empty cell: |$line|"
    done
    id="${cells[0]}" mode="${cells[1]}" path="${cells[2]#./}" test="${cells[3]}"
    [[ "$id" =~ ^A[1-9][0-9]*$ ]] || fail "not a case number: $id"
    [ -z "${seen[$id]:-}" ] || fail "case $id is in the table twice"
    seen[$id]=1
    case "$mode" in
      fail-first|regression)
        [ "$path" != - ] && [ "$test" != - ] || fail "case $id names no file or no test"
        [ "$mode" != fail-first ] || FAIL_FIRST=1
        NAMED["$path"]=1 ;;
      review)
        [ "$path" = - ] || fail "case $id is a review case and names a file"
        path=""; [ "$test" != - ] || test="" ;;
      blocked) blocked+="${blocked:+; }$id: $test" ;;
      *) fail "case $id has an unknown mode: $mode" ;;
    esac
    ROWS+="|$line|"$'\n'
    CASE_LINES+="$id"$'\t'"$mode"$'\t'"$path"$'\t'"$test"$'\n'
  done < "$tmp/cases"
  [ -n "$ROWS" ] || fail "no case table with the header | Case | Mode | File | Test |"
  [ -z "$blocked" ] || { note "blocked: $blocked"; exit 3; }
}
# lock_tree <path>: locks HEAD's files at or under the path. Returns 1 when none is there.
lock_tree() {
  local path
  git ls-tree -r -z --name-only HEAD -- "$1" > "$tmp/tree" 2>"$tmp/err" \
    || fail "git could not list $1: $(tail -n 1 "$tmp/err")"
  [ -s "$tmp/tree" ] || return 1
  while IFS= read -r -d '' path; do LOCKED["$path"]=1; done < "$tmp/tree"
}
declare -A LOCKED=()
record() {
  local head list path entry kind lines="" manifest
  local -a entries=()
  parse_cases
  head="$(git rev-parse -q --verify 'HEAD^{commit}')" || fail "the branch has no commit"
  if [ -n "$RECHECK" ]; then
    load_manifest
    list="$(files_of "")" || fail "the manifest could not be read"
    while IFS= read -r path; do
      [ -z "$path" ] || lock_tree "$path" \
        || note "no longer locked, because the commit does not have it: $path"
    done <<<"$list"
  fi
  fetch_base
  if [ -z "$RECHECK" ]; then
    git diff-tree -r -z --name-only --no-renames --diff-filter=d "$FORK" "$head" > "$tmp/tree" \
      || fail "git could not list the acceptance commit"
    [ -s "$tmp/tree" ] || [ -z "$FAIL_FIRST" ] || fail "there is no acceptance commit"
    while IFS= read -r -d '' path; do LOCKED["$path"]=1; done < "$tmp/tree"
  fi
  for path in "${!NAMED[@]}"; do LOCKED["$path"]=1; done

  read -r -d '' -a entries <<<"${PIPELINE_NEXT_LOCK_PATHS:-}" || true
  for entry in "${entries[@]}"; do
    path="${entry#./}"; path="${path%"${path##*[!/]}"}"
    [ -n "$path" ] && lock_tree "$path" \
      || note "not locked, because the commit does not have it: $entry (PIPELINE_NEXT_LOCK_PATHS)"
  done
  lock_tree REVIEW.md || true
  git ls-tree -r -z --name-only HEAD -- .claude/skills/ > "$tmp/tree" || fail "git could not list the skills"
  while IFS= read -r -d '' path; do
    case "$path/" in
      .claude/skills/verify/*|.claude/skills/verifier-*/*|.claude/skills/run-*/*) LOCKED["$path"]=1 ;;
    esac
  done < "$tmp/tree"

  # The keys are checked before they go through a list with one path per line.
  for path in "${!LOCKED[@]}"; do
    [[ "$path" != *[[:cntrl:]]* ]] || fail "a locked path has a control character: ${path@Q}"
  done
  PATHS=()
  if [ "${#LOCKED[@]}" -gt 0 ]; then
    mapfile -t PATHS < <(printf '%s\n' "${!LOCKED[@]}" | LC_ALL=C sort)
  fi
  read_tree head "$head" || fail "git could not read the locked files: $(tail -n 1 "$tmp/err")"
  for path in "${PATHS[@]}"; do
    entry="${AT["head:$path"]:-absent}"
    [[ "$entry" =~ ^(100|120) ]] || fail "not a file in the commit: $path"
    working "$path" "${entry%% *}" && [ "$STATE" = "$entry" ] \
      || fail "the working file is not the committed one: $path"
    kind=guard; [ -z "${NAMED["$path"]:-}" ] || kind=acceptance
    lines+="$path"$'\t'"$kind"$'\t'"${entry// /$'\t'}"$'\n'
  done

  manifest="$(jq -cn --argjson n "$N" --arg base "$FORK" --arg head "$head" \
    --arg files "$lines" --arg cases "$CASE_LINES" "$JQ_VALID"'
    def rows: split("\n") | map(select(. != "") | split("\t"));
    {v: 1, issue: $n, base_sha: $base, acceptance_sha: $head,
     files: ($files | rows | map({path: .[0], blob: .[3], mode: .[2], kind: .[1]}) | sort_by(.kind)),
     cases: ($cases | rows | map({id: .[0], mode: .[1], path: .[2], test: .[3]}))}
    | if valid then . else error("not a valid manifest") end' 2>"$tmp/err")" \
    || fail "the manifest could not be built: $(tail -n 1 "$tmp/err")"
  # jq replaces bytes that are not UTF-8, and the lock would then never match.
  [ "$(jq -r '.files[].path' <<<"$manifest" | LC_ALL=C sort)" = "$(printf '%s\n' "${PATHS[@]}")" ] \
    || fail "a locked path is not valid UTF-8"

  printf '%s\n' "## Acceptance tests" "" "| Case | Mode | File | Test |" "|---|---|---|---|" \
    "$ROWS" "The files below are locked until the merge." "" '```json' "$manifest" '```'
}

PATHS=()
"$MODE"
