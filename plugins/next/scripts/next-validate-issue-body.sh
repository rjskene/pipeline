#!/bin/bash
# next-validate-issue-body.sh — accept or refuse an issue body by the contract in
# contract/issue-body.md. The authoring skills run it before an issue is written, and
# the run's intake runs it again on the body GitHub returns.
#
# Usage: next-validate-issue-body.sh [--draft] [<file>|-]
#   Reads the file; standard input with `-` or without a file.
#   --draft  accept a body without a case: a bug that still waits for its reproduction.
#            Never pass it at intake.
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
#                        text, or in another section
#   case-number          the cases do not count A1, A2, A3 without a gap or a repeat
#   case-given, case-when, case-expected   a case lacks that field, or the field is empty
#   affected-path        a line under Affected areas from which the run reads no path, or not
#                        every file name: see "Affected areas" below
#   placeholder          a `<...>` of the template is not filled in
# Exit: 0 ok, 1 invalid, 2 usage error or unreadable input (no BODY= line).
#
# Affected areas: _extract-body-paths.sh, with which the run reads them, is asked about each
# line, so a line passes when that script reads its file names, whatever stands around them.
# Refused are a line that starts with ##, a sentence without a path, a line that says not to
# change a file, and a file name (one with an extension that script knows) that it loses or
# misreads:
#   - with a line number, in quotes, in bold or in a link
#   - without a slash and with a colon, comma, full stop or bracket right after it: README.md,
#   - two names without a space between them, {a,b}, or a path from outside the project
# A line without such a name passes when it is None, or names what the run passes over (see
# contract/issue-body.md): a folder, a pattern or another file, at its start, and text after
# it only behind punctuation or code marks; or one word, such as Makefile.
# An indented line without a bullet belongs to the line above it: it needs no path.
#
# Headings, fields and placeholders inside a code fence or an HTML comment do not count.
# Section and field names match in any case; CRLF line endings are fine.
set -uo pipefail
# shellcheck source=scripts/_extract-body-paths.sh
. "$(dirname "${BASH_SOURCE[0]}")/_extract-body-paths.sh"

usage() { echo "Usage: next-validate-issue-body.sh [--draft] [<file>|-]" >&2; exit 2; }

draft=0; src=""
while [ $# -gt 0 ]; do
  case "$1" in
    --draft) draft=1 ;;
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
case_id=""; field=""      # the case and the field the current line is in
fields=" "                # the fields of that case that hold text
in_comment=0; fence=""
section_problems=(); case_problems=(); placeholders=()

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
# A word that holds a file name with an extension the run knows; not Node.js, a flag, a URL.
NAME_RE="${FILE_EXT_RE%\$}(\\.?\$|[^[:alnum:]_./-]|\\.[^[:alnum:]])"
NO_NAME_RE='^\(?([A-Z][a-z]+\.js|--[[:alpha:]]|<?https?://)'
# What the run may read as a path and is none, unless the project has a file of that name.
MISREAD_RE="^([-/~]|\\.\\./)|[],:;|\"'<>{}=\\\\]"
# Bold text, an open bracket or a link; anything else with one of [ ] * ? is a pattern.
MARKUP_RE='^\(?(\*\*[^/]|\[[^]]*$)|\]\('
# A whole value in angle brackets that reads as words, not as a tag, a link or an image.
# Nor as an object that a program printed: <Response [200]>, <class 'int'>.
NOT="][<>=\"'\`"
PLACEHOLDER_RE="(^|:[*_]*|[-*+])[[:space:]]*<([[:alpha:]][^$NOT/]* [^$NOT]*[^$NOT/]|path|file|number|title|action|result)>\\.?[[:space:]]*\$|blocked by #<[[:alpha:]]+>"

# paths_in <text>: the paths the run reads from it as a line under Affected areas.
paths_in() {
  local path
  while IFS= read -r path; do
    if [ -n "$path" ] && { [[ ! "$path" =~ $MISREAD_RE ]] || grep -Fxq -- "$path" <<<"$BP_TREE_INDEX"; }; then
      printf '%s\n' "$path"
    fi
  done < <(bp_body_paths "## Affected areas"$'\n'"$1")
}

# passed_over <item>: it starts with a name that the run passes over.
passed_over() {
  local name note="" marked=0
  if [[ "$1" =~ ^\`([^\`]+)\`(.*)$ ]]; then
    marked=1; name="${BASH_REMATCH[1]}"; note="${BASH_REMATCH[2]}"
  else
    [[ "$1" =~ ^([^[:space:]]+)(.*)$ ]] || return 1
    name="${BASH_REMATCH[1]}"; note="${BASH_REMATCH[2]}"
    # Punctuation at the end of the name belongs to the note.
    [[ "$name" =~ ^(.*[^,.\;:])([,.\;:]+)$ ]] && { name="${BASH_REMATCH[1]}"; note="${BASH_REMATCH[2]}$note"; }
  fi
  note="${note#"${note%%[![:space:]]*}"}"
  [[ ! "$name" =~ [[:space:]:#\"\'\<\>\|{}=()] && ! "$name" =~ $MARKUP_RE ]] || return 1
  if [[ "$name" =~ [][/*?]|\.[[:alnum:]] ]]; then
    [ "$marked" = 1 ] || [[ ! "$note" =~ ^[[:alnum:]] ]]
  else
    [[ -z "$note" || "$note" == . ]] || { [ "$marked" = 1 ] && [[ ! "$note" =~ ^[[:alnum:]] ]]; }
  fi
}

# judge_affected <line> <the same as GitHub has it>: names what the run does not read from it.
affected_problems=()
cut=0                     # 1 below a line in a comment that ends the section for the run
judge_affected() {
  local problem
  shopt -u nocasematch
  bp_tree_index >/dev/null     # once, for every reading below
  problem="$(affected_problem "$@")"
  [ -z "$problem" ] || affected_problems+=("affected-path|$problem: $1")
  shopt -s nocasematch
}
affected_problem() {
  local item own=1 none=0 paths=0 word words bare
  [[ "$1" != '##'* ]] || { echo "the run takes a line that starts with ## for the section's end"; return; }
  [[ "$1" =~ ^[[:space:]]*$BULLET(.*)$ ]]; item="${BASH_REMATCH[3]}"
  [[ "$1" != [[:space:]]* || -n "${BASH_REMATCH[1]}" ]] || own=0
  [[ ! "$item" =~ ^[Nn](one|ONE)([^[:alnum:]]|$) ]] || none=1
  read -ra words <<<"${item//\`/}"
  for word in "${words[@]+"${words[@]}"}"; do
    [[ "$word" =~ $NAME_RE && ! "$word" =~ $NO_NAME_RE ]] || continue
    if [ -n "$(paths_in "$word")" ]; then paths=1; continue; fi
    bare="${word%%+([_,.;:)])}"
    if [[ "$word" != *[]*?[]* || ! "$bare" =~ $FILE_EXT_RE || "$bare" =~ $MARKUP_RE ]]; then
      echo "the run does not read '$word', give the bare path a line of its own"; return
    fi
  done
  if [ -z "$(bp_drop_negated_lines <<<"$2")" ]; then
    [ "$paths" = 0 ] && [ "$none$own" != 01 ] || echo "the run passes over a line that says not to change something"
  elif [ "$paths" = 1 ]; then
    [ "$cut" = 0 ] || echo "a line above that starts with ## ends the section for the run"
  elif [ "$own" = 1 ] && [ "$none" = 0 ] && [ -z "$(paths_in "$item")" ] && ! passed_over "$item"; then
    echo "no path is read"
  fi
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
      [ "$section" != affected-areas ] || ! has_text "$line" || judge_affected "$line" "$line"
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
  if [ "$section" = affected-areas ] && [[ "${lines[at]}" == '##'* && "$line" != '##'* ]]; then cut=1; fi
  if [ "$section" = affected-areas ] && has_text "$line"; then judge_affected "$line" "${lines[at]}"; fi
  if [ "$section" = acceptance ]; then
    if [[ "$line" =~ ^###[[:space:]] ]]; then
      close_case
      # The id and the mark are read by other scripts, so their case counts.
      shopt -u nocasematch
      if [[ "${line%"${line##*[![:space:]]}"}" =~ $CASE_RE ]]; then
        cases=$((cases + 1)); case_id="A${BASH_REMATCH[1]}"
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
  for name in "${case_problems[@]+"${case_problems[@]}"}" "${placeholders[@]+"${placeholders[@]}"}" \
    "${affected_problems[@]+"${affected_problems[@]}"}"; do
    problem "${name%%|*}" "${name#*|}"
  done
fi

if [ "${#problems[@]}" -gt 0 ]; then
  echo "BODY=invalid reason=${problems[0]}"
  exit 1
fi
echo "BODY=ok"
