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
# Affected areas: a file name is a word with an extension that _extract-body-paths.sh knows.
# The run reads the names with that script's bp_body_paths, and this script asks it too:
#   - Each line: the run must read every file name on it, just as it is written or completed
#     from the project's files. So a name is refused with a line number, in quotes, bold or
#     a link, joined to another name, outside the project, below a folder that it leaves
#     out, without a slash and with punctuation behind it (README.md,), or starting with _
#     (./_config.yml is read). So is every name on a line that the run drops: one with do,
#     does, must, should or will and not, or never, and then touch, change, edit, modify,
#     alter or rewrite.
#   - A line without a file name is refused unless it is None, a single word, or starts with
#     what the run passes over (see contract/issue-body.md): a folder, a pattern, or another
#     file, whose name needs a slash or code marks if text follows. An indented line without
#     a bullet, below an item, needs no name.
#   - The whole body: the run must read no more and no less than from those lines. It reads
#     more or less with a file name in a comment there, a second "Affected areas" or a
#     "Files to change" anywhere, a level-1 heading in the section, or text beside its
#     heading or in the next one that says not to change something.
# Not taken for a file name: a URL, a --flag=value, Node.js and the like, a pattern, a bare
# extension. Not seen: that a name holds a space.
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
# A whole value in angle brackets that reads as words, not as a tag, a link or an image.
# Nor as an object that a program printed: <Response [200]>, <class 'int'>.
NOT="][<>=\"'\`"
PLACEHOLDER_RE="(^|:[*_]*|[-*+])[[:space:]]*<([[:alpha:]][^$NOT/]* [^$NOT]*[^$NOT/]|path|file|number|title|action|result)>\\.?[[:space:]]*\$|blocked by #<[[:alpha:]]+>"

# --- Affected areas ---
EXT="${FILE_EXT_RE%\$}"
NONE_RE='^[Nn](one|ONE)([^[:alnum:]]|$)'
LONE_FILE_RE='^(Makefile|Dockerfile|Jenkinsfile|Gemfile|Procfile|Rakefile|Justfile|LICENSE|CODEOWNERS)$'
affected_problems=()
affected_paths=""         # what the run reads from the section's lines, one by one
folder=""; items=0        # the folder of the item above, and how many items there were

in_tree() { grep -Fxq -- "$1" <<<"$BP_TREE_INDEX"; }

# names_in <text>: the file names that a reader sees in it, one per line.
names_in() {
  local name
  # First out goes what is no file name, then the marks of emphasis around one; then the
  # text is cut behind every extension and at every character that no file name has.
  sed -E "s#https?://[^[:space:])>]*# #g; s/(^|[[:space:](])--[[:alnum:]-]+=[^[:space:]]*/\1 /g
    s/(^|[^[:alnum:]_.@/-])(node|next|nuxt|vue|react|d3|three|express|chart|alpine|p5)\.js(\$|[^[:alnum:]/])/\1 \3/Ig
    s/(^|[^[:alnum:]_.@/-])(r|res|resp|response|req|request)\.json\(/\1 (/Ig
    s/\*\*([^*/])/ \1/g; s/(^|[[:space:](])[*_]+([^[:space:]*]*$EXT)[*_]/\1\2 /g
    s/($EXT)(\$|\.\$|[^[:alnum:].]|\.[^[:alpha:]])/\1\n\3/g" <<<"$1" |
    sed -E "s/.*[^][[:alnum:]_.+@()*?/-]//" | grep -E "$FILE_EXT_RE" |
    while IFS= read -r name; do
      name="${name#./}"
      [[ "$name" =~ ^\[[xX]?\](.*)$ ]] && name="${BASH_REMATCH[1]}"
      # Brackets belong to the name in pairs only.
      while [[ "$name" =~ ^[^\(]*\)(.*)$ || "$name" =~ ^[^\[]*\](.*)$ || "$name" =~ ^[\(]([^\)]*)$ || "$name" =~ ^\[([^]]*)$ ]]; do
        name="${BASH_REMATCH[1]}"
      done
      # What stands before a name; a folder may be called @types.
      [[ "$name" == @[[:alnum:]]*/* && $'\n'"$BP_TREE_INDEX" == *$'\n'"${name%%/*}/"* ]] || name="${name##*([-+@\/])}"
      [[ "$name" == *[][*?]* || "$name" =~ ^$EXT$ || -z "$name" ]] || printf '%s\n' "$name"
    done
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
  [[ ! "$name" =~ [[:space:]:#\"\'\<\>\|{}=()] && ! "$name" =~ ^\*\*[^/]|\]\( ]] || return 1
  [[ ! "$name" =~ $EXT$ || "$name" == *[][*?]* ]] || return 1
  if [[ "$name" =~ $LONE_FILE_RE || "$name" =~ /$|[][*?]|/.*\.[[:alnum:]]+$ ]] || in_tree "$name"; then return 0; fi
  if [[ "$name" =~ /|\.[[:alnum:]] ]]; then
    [ "$marked" = 1 ] || [[ ! "$note" =~ ^[[:alnum:]] ]]
  else
    [[ -z "$note" || "$note" == . ]] || { [ "$marked" = 1 ] && [[ ! "$note" =~ ^[[:alnum:]] ]]; }
  fi
}

# judge_affected <line>: names what the run does not read from it.
judge_affected() {
  local problem=""
  shopt -u nocasematch
  bp_tree_index >/dev/null     # once, for every reading below
  affected_problem "$1"
  [ -z "$problem" ] || affected_problems+=("affected-path|$problem: $1")
  shopt -s nocasematch
}
# affected_problem <line>: sets $problem.
affected_problem() {
  local item text paths path name names own=1 negated=""
  if [[ "$1" == '##'* ]]; then problem="the run takes a line that starts with ## for the section's end"; return; fi
  [[ "$1" =~ ^[[:space:]]*$BULLET(\[[ xX]\][[:space:]]+)?(.*)$ ]] || { problem="a character that cannot be read"; return; }
  item="${BASH_REMATCH[4]}"
  [[ "$1" != [[:space:]]* || -n "${BASH_REMATCH[1]}" || "$items" = 0 ]] || own=0
  items=$((items + own))
  paths="$(bp_body_paths "## Affected areas"$'\n'"$1")"
  [ -z "$paths" ] || affected_paths+="$paths"$'\n'
  text="${1//\`/}"
  if [[ "$text" =~ [}\>][^[:space:]]*${EXT}([^[:alnum:]]|$) ]]; then problem="write out each file name"; return; fi
  # A file of the project may have a name that would look like two.
  while IFS= read -r path; do
    [[ ! "$path" =~ ${EXT}[^[:alnum:].]|[^][:alnum:]_.+@()/-] ]] || ! in_tree "$path" || text="${text//"$path"/}"
  done <<<"$paths"
  names="$(names_in "$text")"
  [ -n "$(bp_drop_negated_lines <<<"$1")" ] || negated="the run passes over a line that says not to change something"
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    if [[ "$name" =~ //|(^|/)\.\.\.?/ ]]; then problem="'$name' is no path from the project's root"; return; fi
    if [[ -n "$folder" && "$1" == [[:space:]]* && "$name" != "$folder"* ]]; then
      problem="write '$name' with its path from the project's root"; return
    fi
    grep -Fxq -- "$name" <<<"$paths" && continue
    # The run completes a part of a path that only one of the project's files ends with.
    path="$(awk -v s="/$name" 'length($0) > length(s) && substr($0, length($0) - length(s) + 1) == s' <<<"$paths")"
    [ -n "$path" ] && in_tree "$path" && continue
    if [ -n "$negated" ]; then
      problem="$negated"
    elif [[ "$name" == _* ]]; then
      problem="the run does not read '$name', write ./$name"
    else
      problem="the run does not read '$name', write the bare path on a line of its own"
    fi
    return
  done <<<"$names"
  [[ "$1" == [[:space:]]* ]] || { folder=""; [[ ! "$item" =~ ^\`?([^[:space:]\`]+/)\`?([^[:alnum:]]|$) ]] || folder="${BASH_REMATCH[1]#./}"; }
  [ -z "$names" ] && [ "$own" = 1 ] && [[ ! "$item" =~ $NONE_RE ]] || return 0
  while IFS= read -r path; do [ -z "$path" ] || ! in_tree "$path" || return 0; done <<<"$paths"
  problem="$negated"
  [ -n "$problem" ] || passed_over "$item" || problem="no path is read"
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
      [ "$section" != affected-areas ] || ! has_text "$line" || judge_affected "$line"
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
  if [ "$section" = affected-areas ] && has_text "$line"; then judge_affected "$line"; fi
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
if [[ "$seen" == *" affected-areas "* ]]; then
  whole="$(bp_body_paths "$body" | sort -u)"; affected_paths="$(sort -u <<<"${affected_paths%$'\n'}")"
  while IFS= read -r name; do
    [ -z "$name" ] || affected_problems+=("affected-path|the run does not read $name: the section's heading, a comment or a line that starts with ## is in the way")
  done < <(comm -13 <(printf '%s\n' "$whole") <(printf '%s\n' "$affected_paths"))
  while IFS= read -r name; do
    [ -z "$name" ] || affected_problems+=("affected-path|the run also reads $name, from a comment, another Affected areas or Files to change, or below a heading that says not to change something")
  done < <(comm -23 <(printf '%s\n' "$whole") <(printf '%s\n' "$affected_paths"))
fi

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
