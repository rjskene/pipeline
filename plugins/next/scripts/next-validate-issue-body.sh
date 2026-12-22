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
#   case-heading         a level-3 heading there is not `### A<n>: ...` or `### A<n> (review): ...`
#   case-number          the cases do not count A1, A2, A3 without a gap or a repeat
#   case-given, case-when, case-expected   a case lacks that field, or the field is empty
#   placeholder          a `<...>` of the template is not filled in
# Exit: 0 ok, 1 invalid, 2 usage error or unreadable input (no BODY= line).
#
# Headings, fields and placeholders inside a code fence or an HTML comment do not count.
# Section and field names match in any case; CRLF line endings are fine.
set -uo pipefail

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

# strip_comments: take the HTML comments out of $line. One that starts a line may run
# over several; one inside a line must end there. Neither starts in a code span.
strip_comments() {
  local rest="$line" out="" tick='`'
  if [ "$in_comment" = 1 ]; then
    [[ "$rest" == *'-->'* ]] || { line=""; return; }
    rest="${rest#*-->}"; in_comment=0
  fi
  while [[ "$rest" == *'<!--'* ]]; do
    local before="${rest%%<!--*}"
    local ticks="${before//[^$tick]/}"
    if [ $(( ${#ticks} % 2 )) = 1 ]; then
      out+="$before<!--"; rest="${rest#*<!--}"
    elif [[ "${rest#*<!--}" == *'-->'* ]]; then
      out+="$before"; rest="${rest#*<!--}"; rest="${rest#*-->}"
    elif ! has_text "$out$before"; then
      in_comment=1; rest=""
    else
      out+="$before<!--"; rest="${rest#*<!--}"
    fi
  done
  line="$out$rest"
}

FENCE_RE='^[[:space:]]*([-*+][[:space:]]+)?(```+|~~~+)(.*)$'
HEADING_RE='^(#{1,2})[[:space:]]+(.*)$'
CASE_RE='^###[[:space:]]+A([0-9]+)( \(review\))?(:.*)?$'
FIELD_RE='^[[:space:]]*([-*+][[:space:]]+)?\**(given|when|expected)\**:\**(.*)$'
# A whole value in angle brackets that reads as words, not as a tag, a link or an image.
PLACEHOLDER_RE='(^|:\**|[-*+])[[:space:]]*<[[:alpha:]][^<>="/`]* [^<>="`]*[^<>="/`]>[[:space:]]*$'

shopt -s nocasematch
while IFS= read -r line || [ -n "$line" ]; do
  line="${line%$'\r'}"
  if [ -n "$fence" ]; then
    trimmed="${line//[[:space:]]/}"
    if [[ "$trimmed" == "$fence"* ]] && [ -z "${trimmed//${fence:0:1}/}" ]; then
      fence=""
    else
      mark_text "$line"
    fi
    continue
  fi
  strip_comments
  if [[ "$line" =~ $FENCE_RE ]] && [[ "${BASH_REMATCH[2]}" == '~'* || "${BASH_REMATCH[3]}" != *'`'* ]]; then
    fence="${BASH_REMATCH[2]}"
    continue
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
  if [ "$section" = acceptance ]; then
    if [[ "$line" =~ ^###[[:space:]] ]]; then
      close_case
      # The id and the mark are read by other scripts, so their case counts.
      shopt -u nocasematch
      if [[ "${line%"${line##*[![:space:]]}"}" =~ $CASE_RE ]]; then
        cases=$((cases + 1)); case_id="A${BASH_REMATCH[1]}"
        [ "$case_id" = "A$cases" ] || case_problems+=("case-number|$case_id stands where A$cases belongs")
      else
        case_problems+=("case-heading|not a case heading: $line")
      fi
      shopt -s nocasematch
      filled+="acceptance "
      continue
    fi
    if [ -n "$case_id" ] && [[ "$line" =~ $FIELD_RE ]]; then
      line="${BASH_REMATCH[3]}"
      case "${BASH_REMATCH[2]}" in given) field=given ;; when) field=when ;; *) field=expected ;; esac
    fi
  fi
  mark_text "$line"
done <<<"$body"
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
  for name in "${case_problems[@]+"${case_problems[@]}"}" "${placeholders[@]+"${placeholders[@]}"}"; do
    problem "${name%%|*}" "${name#*|}"
  done
fi

if [ "${#problems[@]}" -gt 0 ]; then
  echo "BODY=invalid reason=${problems[0]}"
  exit 1
fi
echo "BODY=ok"
