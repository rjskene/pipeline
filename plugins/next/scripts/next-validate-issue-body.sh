#!/bin/bash
# next-validate-issue-body.sh — accept or refuse an issue body by the contract in
# contract/issue-body.md. The authoring skills run it before an issue is written, and
# the run's intake runs it again on the body GitHub returns.
#
# Usage: next-validate-issue-body.sh [--draft|--cases] [<file>|-]
#   Reads the file; standard input with `-` or without a file.
#   --draft  accept a body without a case: a bug that still waits for its reproduction.
#            Never pass it at intake.
#   --cases  judge nothing: print the ids of the cases as the run reads them, one per line
#
# Prints one line on stdout:
#   BODY=ok
#   BODY=invalid reason=<token>     the first problem; stderr names every one
# Tokens:
#   empty-body           nothing but blank lines
#   missing-<section>    context, scope, acceptance, affected-areas or notes is not there
#   duplicate-<section>  the section is there twice
#   empty-<section>      the section holds no text (an HTML comment is no text)
#   no-case              the Acceptance section holds no case
#   case-heading         a level-3 heading there is not `### A<n>: <title>` or `### A<n> (review): <title>`,
#                        with one space after the number signs; or a case stands where the
#                        run does not look: indented, under another heading level, as bold
#                        text, or in another section; or the run would count other cases
#                        than these, see "Cases" below
#   case-number          the cases do not count A1, A2, A3 without a gap or a repeat
#   case-given, case-when, case-expected   a case lacks that field, or the field is empty
#   affected-path        a line under Affected areas from which the run reads no path, or not
#                        every file name: see "Affected areas" below
#   placeholder          a `<...>` of the template is not filled in
# Exit: 0 ok, 1 invalid, 2 usage error or unreadable input (no BODY= line).
#
# Cases: next-post-eval.sh takes out code fences, but no HTML comments. So the run counts a case
# heading in a comment, and a heading or a code fence in a comment can hide the cases below it.
# This script reads the body the same way too, and refuses it when the two give other cases or
# other (review) marks. A comment that changes neither may hold what it likes.
#
# Affected areas: a file name is a word with an extension that _extract-body-paths.sh knows,
# or with a slash and the path of a file of the project. The run reads the names with that
# script's bp_body_paths, and this script asks it too:
#   - Each line: the run must read every file name on it, as it is written or completed from
#     the project's files, and it must be one path from the project's root. So a name is
#     refused with a line number, in quotes, bold or a link, joined to another name or to
#     text behind it, with { } < > , ; : | or \ in it, with [ or ? behind it, or without a
#     slash and with punctuation behind it (README.md,). And the run drops a line with never,
#     or with not behind do, does, must, should or will, if touch, change, edit, modify,
#     alter or rewrite follows, also inside longer words such as whenever or unaltered.
#   - A name needs ./ before it when the author may mean another file or no file: one that
#     the project lacks and that starts with a mark such as _ @ + or $, or holds a second
#     extension (lib/a.js/b.ts); one without a slash that follows a path in the same item
#     (src/a.py, b.py), unless the project has it in its top folder and not beside that path;
#     one without a slash below a folder, after a folder and a colon, or in a drawn tree; and
#     a path below a folder that it does not start with, when it may start there.
#   - An item without a file name is refused unless it is None, or a single word without
#     marks, or starts with what the run passes over (see contract/issue-body.md): a folder,
#     a pattern, a word with another extension, one of the names in LONE_FILE_RE, or a name
#     that is in code marks or that the project has. A path without an extension, or a name
#     in code marks, needs punctuation before any text.
#   - An indented line below an item is part of it, and needs no name.
#   - A word of more than 1000 characters is refused.
#   - The whole body: the run must read no more and no less than from those lines. It reads
#     more or less with a file name in a comment there, a second "Affected areas" or a
#     "Files to change" anywhere, a level-1 heading in the section, or text beside its
#     heading or in the next one that says not to change something.
# Not judged, though the run may read them as paths: a word with :// or --flag=, a json()
# call such as res.json() if the project has no file res.json, bare extensions (.ts/.tsx),
# and the products in PRODUCTS as a word of their own, unless one is first in its item, in
# code marks or a file of the project. Not seen: that a name holds a space, that letters or
# digits are joined to its front, or that it is meant from a folder named in another item.
#
# Headings, fields and placeholders inside a code fence or an HTML comment do not count, but see
# "Cases" for a comment that the run reads otherwise.
# Section and field names match in any case; CRLF line endings are fine.
set -uo pipefail
# shellcheck source=scripts/_extract-body-paths.sh
. "$(dirname "${BASH_SOURCE[0]}")/_extract-body-paths.sh"

usage() { echo "Usage: next-validate-issue-body.sh [--draft|--cases] [<file>|-]" >&2; exit 2; }

draft=0; list=0; src=""
while [ $# -gt 0 ]; do
  case "$1" in
    --draft) draft=1 ;;
    --cases) list=1 ;;
    -?*) usage ;;
    *) [ -z "$src" ] && [ -n "$1" ] || usage; src="$1" ;;
  esac
  shift
done
if [ "${src:--}" = - ]; then
  body="$(cat)" || exit 2
elif [ ! -f "$src" ] || ! body="$(cat -- "$src")"; then
  echo "next-validate-issue-body.sh: cannot read $src" >&2
  exit 2
fi

SECTIONS=(context scope acceptance affected-areas notes)
FIELDS=(given when expected)
problems=()
problem() { problems+=("$1"); echo "$1: $2" >&2; }

seen=" "; filled=" "      # sections found, and those that hold text
section=""                # the section the current line is in
cases=0                   # case headings so far
declare -A own=() run=()  # by case id: test or review, as read here and as the run reads it
case_id=""; field=""      # the case and the field the current line is in
fields=" "                # the fields of that case that hold text
in_comment=0; fence=""
section_problems=(); case_problems=(); reader_problems=(); placeholders=()

# has_text <line>: more than blanks and the marks of a list, a rule or emphasis.
has_text() { [ -n "${1//[-*+_[:space:]]/}" ]; }

mark_text() {
  has_text "$1" || return 0
  [ -z "$section" ] || filled+="$section "
  [ -z "$field" ] || fields+="$field "
}

close_case() {
  local f
  [ -n "$case_id" ] || return 0
  for f in "${FIELDS[@]}"; do
    [[ "$fields" == *" $f "* ]] || case_problems+=("case-$f|$case_id has no text for ${f}")
  done
  case_id=""; field=""; fields=" "
}

# outside_fences, read_as_run: how next-post-eval.sh finds the cases of an issue, line for line,
# but for the name of the array. The tests compare the two.
outside_fences() {
  awk '
    { bare = $0; sub(/^[ \t]*([-*+][ \t]+)?/, "", bare) }
    fence != "" { if (index(bare, fence) == 1 && bare !~ ("[^ \t" substr(fence, 1, 1) "]")) fence = ""; next }
    bare ~ /^(```|~~~)/ {
      mark = substr(bare, 1, 1); n = 0
      while (substr(bare, n + 1, 1) == mark) n++
      # A backtick later on the line makes it inline code.
      if (mark == "~" || index(substr(bare, n + 1), "`") == 0) { fence = substr(bare, 1, n); next }
    }
    { print }'
}
trim() { REPLY="${1#"${1%%[![:space:]]*}"}"; REPLY="${REPLY%"${REPLY##*[![:space:]]}"}"; }
read_as_run() {
  local section="" line id mark
  while IFS= read -r line; do
    if [[ "$line" =~ ^##?[[:space:]]+(.*)$ ]]; then
      trim "${BASH_REMATCH[1]%%#*}"; section="${REPLY,,}"
    elif [ "$section" = acceptance ] && [[ "$line" =~ ^\#{3,6}[[:space:]]+(A[1-9][0-9]*)([^0-9A-Za-z].*)?$ ]]; then
      id="${BASH_REMATCH[1]}"; mark="test"
      [[ "${BASH_REMATCH[2]:-}" != " (review)"* ]] || mark=review
      [ "${run[$id]:-}" = test ] || run[$id]="$mark"
    fi
  done < <(tr -d '\r' <<<"$body" | outside_fences)
}

if [ "$list" = 1 ]; then
  read_as_run
  [ "${#run[@]}" = 0 ] || printf '%s\n' "${!run[@]}" | sort -V
  exit 0
fi

# judge_cases: names the cases that the run reads otherwise than this script.
judge_cases() {
  local id
  read_as_run
  while IFS= read -r id; do
    [ -n "$id" ] || continue
    case "${own[$id]:-none} ${run[$id]:-none}" in
      test\ test|review\ review) ;;
      none\ *) reader_problems+=("case-heading|the run also counts $id, from a heading that is no case here, as one in an HTML comment: take it out") ;;
      *\ none) reader_problems+=("case-heading|the run does not find $id: a heading or a code fence before it, in an HTML comment or a numbered list, is in the way") ;;
      *) reader_problems+=("case-heading|the run reads $id as a ${run[$id]} case, from a second heading in an HTML comment: take it out") ;;
    esac
  done < <(printf '%s\n' "${!own[@]}" "${!run[@]}" | sort -u -V)
}

# closes_below: the paragraph that $line is in holds a `-->` further down.
closes_below() {
  local i
  for ((i = at + 1; i < ${#lines[@]}; i++)); do
    [ -n "${lines[i]//[[:space:]]/}" ] || return 1
    [[ "${lines[i]}" != *'-->'* ]] || return 0
  done
  return 1
}

# strip_comments: take the HTML comments out of $line. One that starts a line runs on to
# its end marker, wherever that is. One further in ends in the same paragraph; without an
# end marker there, or in a code span, the open marker is text.
strip_comments() {
  local rest="$line" out="" before ticks
  if [ "$in_comment" = 1 ]; then
    [[ "$rest" == *'-->'* ]] || { line=""; return; }
    rest="${rest#*-->}"; in_comment=0
  fi
  while [[ "$rest" == *'<!--'* ]]; do
    before="${rest%%<!--*}"; rest="${rest#*<!--}"
    if [[ "$rest" == *'-->'* ]]; then
      out+="$before"; rest="${rest#*-->}"
    else
      out+="$before"; ticks="${out//[^\`]/}"
      if ! has_text "$out" || { [ $((${#ticks} % 2)) = 0 ] && closes_below; }; then
        in_comment=1; rest=""
      else
        out+="<!--"
      fi
    fi
  done
  line="$out$rest"
}

BULLET='(([-*+]|[0-9]+[.)])[[:space:]]+)?'
FENCE_RE="^[[:space:]]*$BULLET"'(```+|~~~+)(.*)$'
HEADING_RE='^(#{1,2})[[:space:]]+(.*)$'
CASE_RE='^### A([0-9]+)( \(review\))?(:.*[^[:space:]].*)$'
FIELD_RE="^[[:space:]]*$BULLET"'[*_]*(given|when|expected)[*_]*:[*_]*(.*)$'
# What was meant as a case and is not one. In Acceptance: a heading or bold text that
# starts with an id, and a line that starts with an id and a colon; in a list only with
# the mark, because `- A1: 12` may be a cell. Elsewhere: a heading like that of a case.
STRAY_RE="^[[:space:]]*$BULLET"'((#+[[:space:]]*[*_]*|\*\*|__)A[0-9]+([^[:alnum:]]|$)|A[0-9]+[[:space:]]*\(review\)[[:space:]]*:)|^[[:space:]]*A[0-9]+[[:space:]]*:'
ELSEWHERE_RE='^[[:space:]]*#+[[:space:]]*A[0-9]+[[:space:]]*(\(review\))?[[:space:]]*:'
# A whole value in angle brackets that reads as words, not as a tag, a link or an image.
# Nor as an object that a program printed: <Response [200]>, <class 'int'>.
NOT="][<>=\"'\`"
PLACEHOLDER_RE="(^|:[*_]*|[-*+])[[:space:]]*<([[:alpha:]][^$NOT/]* [^$NOT]*[^$NOT/]|path|file|number|title|action|result)>\\.?[[:space:]]*\$|blocked by #<[[:alpha:]]+>"

# --- Affected areas ---
EXT="${FILE_EXT_RE%\$}"
NAME_RE="${EXT}(\$|[^[:alnum:].]|\\.(\$|[^[:alpha:]]|L[0-9]))"
PRODUCTS='(node|next|nuxt|vue|react|ember|d3|three|p5|chart|express|discord|moment|alpine)\.js'
# Words with an extension that are no file name: a URL, a flag, a call, a bare extension.
NO_NAME_RE="^[^[:alnum:]]*([[:alpha:]]+://|--[[:alnum:]-]+=)|^([[:punct:]]*(\\.(test|spec|stories|d|min))?${EXT})+[[:punct:]]*\$"
CALL_RE='^([^/]*|.*\))\.json\('
# A path on its own, without the marks around it.
PATH_RE='^[_(]*(.*[^_,.;:)])[_,.;:)]*$'
# A line of a drawn tree.
TREE_RE=$'^[[:space:]|]*[|+`]--|├|└'
# Marks around a name; any other word with one of [ ] * ? is a pattern.
MARKUP_RE="^\\(?(\\*\\*[^/]|\\[[^]]*(\$|\\][^/.]))|\\]\\(|^[^*]*${EXT}[[?]|${EXT}[^[:alnum:]]*[]*]"
NONE_RE='^[Nn](one|ONE)([^[:alnum:]]|$)'
LONE_FILE_RE='^(Makefile|Dockerfile|Jenkinsfile|Gemfile|Procfile|Rakefile|Justfile|LICENSE|CODEOWNERS|CHANGELOG|README)$'
affected_problems=()
affected_lines=()         # the section's lines, without comments
affected_paths=""         # what the run reads from them
items=0                   # how many items there were
folder=""; near=""        # the folder that the item names, and that of its last path
label=""                  # the folder that a colon follows, at once or at the item's end

# in_tree <path>: a file of the project. tree_has <path>: a file or a folder of it.
in_tree() { [[ $'\n'"$BP_TREE_INDEX"$'\n' == *$'\n'"$1"$'\n'* ]]; }
tree_has() { [[ $'\n'"$BP_TREE_INDEX"$'\n' == *$'\n'"$1"[/$'\n']* ]]; }

# judge_affected: names what the run does not read from the lines, or reads from elsewhere.
judge_affected() {
  local line name problem negated whole
  bp_tree_index >/dev/null     # once, for every reading below
  affected_paths="$(printf '%s\n' "## Affected areas" "${affected_lines[@]}")"
  affected_paths="$(bp_body_paths "$affected_paths")"
  for line in "${affected_lines[@]}"; do
    problem=""; negated=""
    if [[ "$line" == *[Nn][OoEe\'][TtVv]* ]] && [ -z "$(bp_drop_negated_lines <<<"$line" 2>/dev/null)" ]; then
      negated="the run drops a line that says not to touch, change or edit something"
    fi
    judge_item "$line"
    [ -z "$problem" ] || affected_problems+=("affected-path|$problem: $line")
  done
  whole="$(bp_body_paths "$body")"
  while IFS= read -r name; do
    [ -z "$name" ] || affected_problems+=("affected-path|the run does not read $name: the section's heading, a comment or a line that starts with ## is in the way")
  done < <(comm -13 <(sort -u <<<"$whole") <(sort -u <<<"$affected_paths"))
  while IFS= read -r name; do
    [ -z "$name" ] || affected_problems+=("affected-path|the run also reads $name, from a comment, another Affected areas or Files to change, or below a heading that says not to change something")
  done < <(comm -23 <(sort -u <<<"$whole") <(sort -u <<<"$affected_paths"))
}

# read_by_run <path>: as it is written, or completed: when one file of the project ends with it.
read_by_run() {
  local at=$'\n'"$affected_paths"$'\n'
  [[ "$at" == *$'\n'"$1"$'\n'* || ( "$1" == */* && "$at" == *"/$1"$'\n'* ) ]]
}

# judge_item <line>: sets $problem. It compares bytes, so that no locale makes a difference.
judge_item() {
  local LC_ALL=C item below=0 word words named=0 first="" name above=""
  [[ "$1" =~ ^[[:space:]]*$BULLET(\[[ xX]\][[:space:]]+)?(.*)$ ]]; item="${BASH_REMATCH[4]}"
  if [[ "$item" =~ $EXT\`[[:alnum:]] ]]; then problem="text is joined to a file name"; return; fi
  read -ra words <<<"${item//\`/}"
  [[ "$1" != [[:space:]]* || "$items" = 0 ]] || below=1
  if [ "$below" = 0 ]; then
    items=$((items + 1)); folder=""; near=""; first="${words[0]-}"
    [[ "$first" =~ ^[*_]*(.*[^*_,.\;:])[*_,.\;:]*$ ]] && first="${BASH_REMATCH[1]}"
    first="${first#./}"
    if [[ "$first" == */* ]]; then
      label=""
      [[ "$first" == *[][*?]* || "$first" =~ \.[[:alnum:]]+$ ]] || in_tree "$first" || folder="${first%/}/"
    elif [ -n "$first" ] && tree_has "$first" && ! in_tree "$first"; then
      label=""; folder="$first/"
    elif [ -n "$label" ]; then
      folder="$label"; above="$label"
    fi
    near="$folder"
    [ -z "$folder" ] || [[ "${words[0]-}" != *: ]] || label="$folder"
  fi
  for word in "${words[@]+"${words[@]}"}"; do
    if [ "${#word}" -gt 1000 ]; then problem="'${word:0:40}...' is too long for a path"; return; fi
    name=""; [[ "$word" =~ $PATH_RE ]] && name="${BASH_REMATCH[1]#./}"
    if [[ "$name" =~ ^[[:alnum:]_@.-][^][*?,\;:\"\'\<\>{}|]*/$ ]] \
      && { [[ ! "$name" =~ ${EXT}/$ || "$name" == *.js/ ]] || tree_has "${name%/}"; }; then
      folder="$name"; near="$name"
      [[ "$word" != *: ]] || label="$name"
    elif [[ "$word" =~ $NAME_RE ]]; then
      judge_name "$word" "$1"
      [ -z "$problem" ] || return 0
    elif [[ "$word" == */* && ! "$word" =~ $NO_NAME_RE ]]; then
      judge_other "$word"
      [ -z "$problem" ] || return 0
    fi
    first=""
  done
  [ "$below" = 1 ] || { label="$above"; [[ ! "$item" =~ :[*_\`]*[[:space:]]*$ ]] || label="$folder"; }
  [ "$below" = 0 ] && [ "$named" = 0 ] && [[ ! "$item" =~ $NONE_RE ]] || return 0
  problem="$negated"
  [ -n "$problem" ] || passed_over "$item" || problem="no path is read"
}

# judge_other <word>: with another extension, or none, a path is read when the project has it.
judge_other() {
  local path="$1"
  [[ "$path" =~ ^[^[:alnum:]_.@+]*(.*)$ ]]; path="${BASH_REMATCH[1]#./}"
  [[ "$path" =~ ^(.*[[:alnum:]])(:[0-9]|#L[0-9]) ]] && path="${BASH_REMATCH[1]}"
  [[ "$path" =~ ^(.*[[:alnum:]])[^[:alnum:]/]*$ ]] && path="${BASH_REMATCH[1]}"
  if ! in_tree "$path"; then
    if tree_has "$path"; then folder="$path/"; near="$folder"
    elif [[ "$path" == */* ]]; then near="${path%/*}/"
    fi
    return 0
  fi
  near="${path%/*}/"
  if [ -n "$negated" ]; then problem="$negated"
  elif read_by_run "$path"; then named=1
  else problem="the run does not read '$1', write the bare path on a line of its own, or leave it out if that file will not change"
  fi
}

# judge_name <word> <line>: sets $problem, or $named when the run reads the file name.
judge_name() {
  local word="$1" name lead tail bare=0 at from="$near"
  [[ ! "$word" =~ $NO_NAME_RE ]] || return 0
  if [[ "$word" =~ $CALL_RE ]]; then at="${BASH_REMATCH[1]}.json"; in_tree "${at#(}" || return 0; fi
  [[ ! "$word" =~ ^([^]]*)\]\(https?:// || "${BASH_REMATCH[1]}" =~ $NAME_RE ]] || return 0
  if [[ "$word" == *[][*?]* ]]; then
    [[ "$word" =~ $MARKUP_RE ]] || return 0
    problem="the run does not read '$word', write the bare path"; return
  fi
  # The marks that the run takes off a word, and what is left.
  [[ "$word" =~ ^([_\(]*)(.*[^_,.\;:\)])([_,.\;:\)]*)$ ]]
  lead="${BASH_REMATCH[1]}"; name="${BASH_REMATCH[2]}"; tail="${BASH_REMATCH[3]}"
  [[ "$name" != ./* ]] || { bare=1; name="${name#./}"; }
  if [[ -z "$first" && "${name,,}" =~ ^$PRODUCTS$ && "$2" != *"\`$name"* ]] && ! in_tree "$name"; then return 0; fi
  if [ -n "$negated" ]; then problem="$negated"; return; fi
  if ! read_by_run "$name"; then
    problem="the run does not read '$word', write the bare path on a line of its own, or leave it out if that file will not change"; return
  fi
  named=1
  [[ "$name" != */* ]] || near="${name%/*}/"
  if [[ "$lead" == *_* && "$tail" != *_* ]]; then problem="the run reads '$name' from '$word', write ./$word"; return; fi
  if ! in_tree "$name"; then
    # Bytes C2, C3 97, C3 B7, E2, E3 80, EF and F0 start a sign, not a letter.
    # shellcheck disable=SC2101  # a class beside a range of bytes
    if [ "$bare" = 0 ] && [[ "$name" != [$'\x80'-$'\xff'.[:alnum:]]* \
      || "$name" == @($'\xc2'|$'\xc3\x97'|$'\xc3\xb7'|$'\xe2'|$'\xe3\x80'|$'\xef'|$'\xf0')* ]] \
      && ! { [[ "$name" == */* ]] && tree_has "${name%%/*}"; }; then
      problem="'$word' starts with a mark, write the bare path, or ./ before a name that starts so"; return
    fi
    at="${name,,}"; at="${at//@(node|next|nuxt|vue|react|ember|d3|three|p5|chart|express|discord|moment|alpine).js\//x/}"
    if [[ "$name" =~ //|(^|/)\.\.?\.?/|[]{}\<\>\"\|\\,\;:]|^[^/]*=|^[^\(]*\) ]] \
      || { [ "$bare" = 0 ] && [[ "$at" =~ ${EXT}[^[:alnum:].] ]]; }; then
      problem="'$word' is not one path from the project's root, write one, or ./ before it if it is, or leave it out if that file will not change"; return
    fi
  fi
  [ "$bare" = 0 ] || return 0
  # Another file may be meant: from the folder of the item or of the path before the name.
  if [[ "$name" == */* ]]; then
    at="${name%%/*}"
    [ "$below" = 1 ] && [ -n "$folder" ] && [[ "$name" != "$folder"* ]] \
      && { tree_has "$folder$at" || ! tree_has "$at"; } || return 0
  elif [[ ! "$2" =~ $TREE_RE ]]; then
    [ -n "$from" ] || return 0
    [ -n "$folder" ] && [ "$below$label" != 0 ] || ! in_tree "$name" || in_tree "$from$name" || return 0
  fi
  problem="write '$name' with its path from the project's root, ./$name if that is it, or leave it out if that file will not change"
}

# passed_over <item>: it is one word, or starts with a name that the run passes over.
passed_over() {
  local name note="" marked=0
  [ -n "${1//[\`[:space:]]/}" ] || return 1
  if [[ "$1" =~ ^\`([^\`]+)\`(.*)$ ]]; then
    marked=1; name="${BASH_REMATCH[1]}"; note="${BASH_REMATCH[2]}"
  else
    [[ "$1" =~ ^([^[:space:]]+)(.*)$ ]] || return 1
    name="${BASH_REMATCH[1]}"; note="${BASH_REMATCH[2]}"
    # Punctuation at the end of the name belongs to the note.
    [[ "$name" =~ ^(.*[^,.\;:])([,.\;:]+)$ ]] && { name="${BASH_REMATCH[1]}"; note="${BASH_REMATCH[2]}$note"; }
  fi
  note="${note#"${note%%[![:space:]]*}"}"
  [[ ! "$name" =~ [[:space:]:#\"\'\<\>\|{}=()] && ! "$name" =~ ^\*\*[^/] ]] || return 1
  # A folder, a pattern, an extension the run does not know, a file by its name.
  [[ ! "$name" =~ /$|[][*?]|[^.]\.[[:alpha:]][[:alnum:]]*$|$LONE_FILE_RE || "$name" == [ei].[ge] ]] || return 0
  ! in_tree "$name" || return 0
  [[ "$note" =~ ^[[:alnum:]] ]] && return 1
  [[ -z "$note" || "$note" == . || "$marked" = 1 || "$name" == */* || "$name" == .* ]]
}

shopt -s nocasematch extglob
mapfile -t lines <<<"$body"
for ((at = 0; at < ${#lines[@]}; at++)); do
  line="${lines[at]%$'\r'}"
  if [ -n "$fence" ]; then
    trimmed="${line//[[:space:]]/}"
    if [[ "$trimmed" == "$fence"* ]] && [ -z "${trimmed//${fence:0:1}/}" ]; then
      fence=""
    else
      mark_text "$line"
      [ "$section" != affected-areas ] || ! has_text "$line" || affected_lines+=("$line")
    fi
    continue
  fi
  strip_comments
  if [[ "$line" =~ $FENCE_RE ]] && [[ "${BASH_REMATCH[3]}" == '~'* || "${BASH_REMATCH[4]}" != *'`'* ]]; then
    fence="${BASH_REMATCH[3]}"
    continue
  fi
  if [ "$section" != acceptance ]; then stray="$ELSEWHERE_RE"; else stray="$STRAY_RE"; fi
  if [[ "$line" =~ $stray ]] && ! { [ "$section" = acceptance ] && [[ "$line" =~ ^###[[:space:]] ]]; }; then
    case_problems+=("case-heading|not where a case is read: $line")
  fi
  if [[ "$line" =~ $HEADING_RE ]]; then
    level="${BASH_REMATCH[1]}"; name="${BASH_REMATCH[2]}"
    close_case
    [ "$section$level" != affected-areas# ] || affected_problems+=("affected-path|the run does not end the section at: $line")
    section=""
    [ "$level" = '##' ] || continue
    [[ "$name" =~ ^(.*[^#[:space:]])[[:space:]#]*$ ]] && name="${BASH_REMATCH[1]}"
    case "$name" in
      context) section=context ;;
      scope) section=scope ;;
      acceptance) section=acceptance ;;
      'affected areas') section=affected-areas ;;
      notes) section=notes ;;
      *) continue ;;
    esac
    [[ "$seen" != *" $section "* ]] || section_problems+=("duplicate-$section|the section is there twice")
    seen+="$section "
    continue
  fi
  if [ -n "$section" ] && [[ "$line" =~ $PLACEHOLDER_RE && "$line" != *'<details '* ]]; then
    placeholders+=("placeholder|not filled in: $line")
  fi
  if [ "$section" = affected-areas ] && has_text "$line"; then affected_lines+=("$line"); fi
  if [ "$section" = acceptance ]; then
    if [[ "$line" =~ ^###[[:space:]] ]]; then
      close_case
      # The id and the mark are read by other scripts, so their case counts.
      shopt -u nocasematch
      if [[ "${line%"${line##*[![:space:]]}"}" =~ $CASE_RE ]]; then
        cases=$((cases + 1)); case_id="A${BASH_REMATCH[1]}"
        own[$case_id]="test"; [ -z "${BASH_REMATCH[2]}" ] || own[$case_id]=review
        [ -n "${BASH_REMATCH[2]}" ] || [[ "$line" != *'(review)'*([[:space:]]) ]] \
          || case_problems+=("case-heading|(review) stands before the colon: $line")
        [ "$case_id" = "A$cases" ] || case_problems+=("case-number|$case_id stands where A$cases belongs")
      else
        case_problems+=("case-heading|not a case heading: $line")
      fi
      shopt -s nocasematch
      filled+="acceptance "
      continue
    fi
    if [ -n "$case_id" ] && [[ "$line" =~ $FIELD_RE ]]; then
      line="${BASH_REMATCH[4]}"
      case "${BASH_REMATCH[3]}" in given) field=given ;; when) field=when ;; *) field=expected ;; esac
    fi
  fi
  mark_text "$line"
done
close_case
shopt -u nocasematch
# A heading or a number that is wrong is named already.
[[ " ${case_problems[*]-}" == *' case-'@(heading|number)'|'* ]] || judge_cases
[ "${#affected_lines[@]}" = 0 ] || judge_affected

# --- The verdict: structure first, then the cases, then what was left unfilled ------
if [ -z "${body//[[:space:]]/}" ]; then
  problem empty-body "the body is empty"
else
  for name in "${SECTIONS[@]}"; do
    [[ "$seen" == *" $name "* ]] || problem "missing-$name" "the section is not there"
  done
  for name in "${section_problems[@]+"${section_problems[@]}"}"; do problem "${name%%|*}" "${name#*|}"; done
  for name in "${SECTIONS[@]}"; do
    [[ "$seen" == *" $name "* && "$filled" != *" $name "* ]] || continue
    # Without --draft an Acceptance section without text is reported as no-case.
    [ "$name" = acceptance ] && [ "$draft" = 0 ] || problem "empty-$name" "the section holds no text"
  done
  if [ "$cases" = 0 ] && [ "$draft" = 0 ] && [ "${#case_problems[@]}" = 0 ] && [[ "$seen" == *" acceptance "* ]]; then
    problem no-case "the Acceptance section holds no case"
  fi
  for name in "${case_problems[@]+"${case_problems[@]}"}" "${reader_problems[@]+"${reader_problems[@]}"}" "${placeholders[@]+"${placeholders[@]}"}" \
    "${affected_problems[@]+"${affected_problems[@]}"}"; do
    problem "${name%%|*}" "${name#*|}"
  done
fi

if [ "${#problems[@]}" -gt 0 ]; then
  echo "BODY=invalid reason=${problems[0]}"
  exit 1
fi
echo "BODY=ok"
