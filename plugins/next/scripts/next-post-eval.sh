#!/bin/bash
# next-post-eval.sh — turn pr-eval's report into the verdict comment that the merge gate
# reads. This script decides Approved or Flagged; the report only supplies the facts.
#
# Usage, from the project's main checkout or one of its worktrees:
#   next-post-eval.sh <issue> <report file>
#   next-post-eval.sh <issue> --supersede    withdraw the verdict, before an agent that
#                                            can commit is sent to the branch
#
# Prints one line:
#   EVAL=<approved|flagged|superseded|none|error> issue=#N pr=<#P|none>[ open=<n>] reason=<token|none>
#   none   --supersede found no evaluation, so there was nothing to withdraw
#   error  nothing was posted; stderr says why
# Exit: 0 for all but error; 1 error; 2 usage error (no line).
#
# The report is Markdown; pr-eval writes it to .claude/scratch/issue-<N>/pr-eval-report.md
# in its worktree. Nothing in it says for which dispatch it was written, so delete the old
# one before each dispatch. These parts are read, each at the start of a line and outside a
# code fence; anything else in it is prose for the reader:
#
#   VERIFY=PASS                 or FAIL, BLOCKED or SKIP, once. Text may follow all but
#                               PASS; after SKIP it is the reason, and required.
#   REMAINING=none              or what pr-eval could not fix within its allowance; a
#                               line for each thing
#   OPEN=none                   or a confirmed problem on the base that the change neither
#                               made nor was asked to repair; a line for each. It may be
#                               missing. The comment counts them, and so does open=<n>
#                               when there are any; they change no verdict.
#   | Case | Test or evidence | Verified |
#   |---|---|---|
#   | A1 | tests/test_cart.py::test_total_has_tax | yes |
#   | A2 | docs/setup.md, lines 12-20, names both flags | no: one is misspelled |
#                               one row for each case; Verified is yes, or no and why; a `|`
#                               in a cell is written `\|`; `-` for no test or evidence
#
# The cases are those of the issue body's Acceptance section and those of the lock's
# manifest together, never the report's own. The body holds what the owner asked for, so
# a case the acceptance agent left out cannot slip through; the manifest holds what was
# locked, so an edit of the body cannot take a case away.
#
# Flagged, with every reason on the comment and the first of them, in this order, on the
# output line:
#   eval-fix-locked, eval-fix-over   what next-eval-fix-check.sh says
#   lock-mismatch, lock-error        what next-lock.sh verify says
#   no-cases            neither the issue nor the manifest has a case
#   case-not-locked     a case of the issue is not in the manifest, or is a review case
#                       there but not in the issue
#   case-unmapped       a case has no row, or its row names no test
#   review-no-evidence  a review case's row gives no evidence
#   case-not-verified   a row says no
#   verify-fail, verify-blocked, skip-no-reason, eval-remaining
#
# Error, by who can repair it:
#   the acceptance agent  lock-recheck: the base changed a locked file. Flagged would send
#                         an executor, who may not touch it. After the lock is recorded
#                         again, run this again with the same report.
#   pr-eval, once more    report-unreadable; report-invalid (a part above is missing or
#                         malformed); report-superseded (it was posted for this dispatch
#                         and withdrawn since); worktree-dirty; not-pushed; check-red
#                         (its commits fail next-check.sh); fix-check-failed (often a
#                         rebase, see that script)
#   nobody, run it again  gh-error, git-error, check-error, post-failed
#   the owner             config-error, no-pr, pr-ambiguous (also when the newest pull request
#                         of that branch name comes from a fork: ours may be behind it)
#
# If HEAD moved since the dispatch, next-check.sh runs first and must be green, which can
# take PIPELINE_NEXT_CHECK_TIMEOUT_SECS. A reason from the first two lines above is
# posted without it: the check would be red for that same reason.
#
# The comment goes on the pull request, where the gate looks. The same report for the
# same commit with the same verdict is not posted twice.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# GitHub refuses a comment over 65536 characters. This many bytes leave room for the rest.
MAX_REPORT=50000

[ $# -eq 2 ] && [[ "$1" =~ ^[1-9][0-9]*$ ]] && [ -n "$2" ] \
  || { echo "Usage: next-post-eval.sh <issue> <report file> | <issue> --supersede" >&2; exit 2; }
issue="$1"; report="$2"; PR_NUM="" open=""
result() { # <verdict> <reason>
  local points=""; [ "${open:-0}" -eq 0 ] || points=" open=$open"
  echo "EVAL=$1 issue=#$issue pr=${PR_NUM:+#}${PR_NUM:-none}$points reason=$2"
  [ "$1" != error ] || exit 1
  exit 0
}
error() { # <token> <why>
  echo "next-post-eval.sh: nothing posted: $2" >&2
  result error "$1"
}
tmp="$(mktemp -d)" || error git-error "no temporary folder"
trap 'rm -rf "$tmp"' EXIT

# --- The main checkout and its config, loaded as usage-gate.sh does ----------------
root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  root="$(dirname "$common")"
fi
root="${root:-$PWD}"
cfg="$root/pipeline.config"
if [ -f "$cfg" ]; then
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
export PIPELINE_PROJECT_ROOT="$root"
repo="${PIPELINE_REPO:-}"
[ -n "$repo" ] || error config-error "PIPELINE_REPO is not set in $cfg"

# --- The pull request and the evaluations it has -------------------------------------
# shellcheck source=/dev/null
source "$SELF_DIR/_fullsend-resolve-pr.sh"
# The core defines _AMG_EVAL_JQ: which comment it reads the verdict from.
# shellcheck source=/dev/null
source "$SELF_DIR/_auto-merge-gate-core.sh"
fullsend_resolve_pr "$issue" >&2
[ -z "$PR_REFUSED" ] || error pr-ambiguous "issue #$issue has more than one open pull request, or they could not be read"
if ! [[ "$PR_NUM" =~ ^[0-9]+$ ]]; then
  PR_NUM=""
  # The resolver does not tell a failed read from an empty list.
  [ -z "$BR" ] || gh pr list --repo "$repo" --head "$BR" --json number >/dev/null 2>&1 \
    || error gh-error "the pull requests of $BR could not be read"
  error no-pr "issue #$issue has no worktree with an open pull request"
fi
pr_json="$(gh pr view "$PR_NUM" --repo "$repo" --json isCrossRepository,headRefOid,comments 2>"$tmp/err")" \
  && jq -e '(.comments | type) == "array"' <<<"$pr_json" >/dev/null 2>&1 \
  || error gh-error "pull request #$PR_NUM could not be read: $(tail -n 1 "$tmp/err")"
# The resolver goes by the branch's name, which a fork can use too.
[ "$(jq -r .isCrossRepository <<<"$pr_json")" = false ] || error pr-ambiguous "pull request #$PR_NUM is from a fork"
trusted='.authorAssociation | IN("OWNER", "MEMBER", "COLLABORATOR")'
# last_of <jq filter>: the last evaluation once the filter has gone over the comments.
last_of() { jq -r ".comments |= map($1) | $_AMG_EVAL_JQ // empty" <<<"$pr_json" | tr -d '\r'; }
# Without its markup a stranger's evaluation is still the last one, but never passes for ours.
last_eval="$(last_of "if $trusted then . else .body |= gsub(\"<!--|\\\\*\\\\*\"; \"\") end")" \
  || error gh-error "the comments of pull request #$PR_NUM could not be parsed"

post() { # <file>
  gh pr comment "$PR_NUM" --repo "$repo" --body-file "$1" >/dev/null 2>"$tmp/err" </dev/null \
    || error post-failed "gh pr comment failed: $(tail -n 1 "$tmp/err")"
}

if [ "$report" = --supersede ]; then
  [ -n "$last_eval" ] || { echo "next-post-eval.sh: pull request #$PR_NUM has no evaluation to supersede" >&2; result none none; }
  # Never quote a verdict here: the core takes the first one it knows, wherever it stands.
  cat > "$tmp/body" <<'TEXT'
## PR Evaluation

**Verdict:** Superseded

The evaluation above no longer holds: another agent is about to change this branch. A new one follows.
TEXT
  # The whole text, because a comment that only opens like it could carry a verdict further on.
  [ "$last_eval" = "$(cat "$tmp/body")" ] || post "$tmp/body"
  result superseded none
fi

# --- The report --------------------------------------------------------------------------
# outside_fences: standard input without its fenced code blocks.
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
# blank <text>: whether the text says nothing.
blank() {
  local t="${1//[[:space:][:punct:]]/}"
  t="${t//[–—]/}"
  case "${t,,}" in
    ''|no|none|nothing|na|tbd|todo|missing|notapplicable|nottested) return 0 ;;
  esac
  [[ "$1" =~ ^[[:space:]]*\<[^\>]*\>[[:space:]]*$ ]] # a placeholder nobody filled in
}
invalid() { error report-invalid "$report: $1"; }

[ -f "$report" ] && [ -s "$report" ] && tr -d '\r\000' < "$report" > "$tmp/report" 2>/dev/null \
  || error report-unreadable "no report at $report, or it is empty"

verify="" verify_text="" remaining="" has_remaining="" open="" in_table="" # open: a count, once there is a line
declare -A row_state=() row_why=() # by case id: ok, blank or no, the worst of its rows; why no
while IFS= read -r line; do
  trim "$line"; row="$REPLY"
  if [[ "$row" == \|* ]]; then
    key="${row//[[:space:]*]/}"
    if [ "${key,,}" = '|case|testorevidence|verified|' ]; then in_table=1; continue; fi
    [ -n "$in_table" ] || continue
    [[ ! "$key" =~ ^[-:|]+$ ]] || continue
    [[ "$row" == *\| ]] || invalid "a row of the case table does not end with a bar: $row"
    row="${row#|}"; row="${row%|}"
    IFS='|' read -r -a cells <<<"${row//\\|/$'\x01'}"
    [ "${#cells[@]}" -eq 3 ] || invalid "a row of the case table needs three cells: |$row|"
    id="${cells[0]//[[:space:]*\`]/}"; id="${id%(review)}"
    [[ "$id" =~ ^A[1-9][0-9]*$ ]] || invalid "a row of the case table needs one case number: |$row|"
    trim "${cells[2]//[*\`]/}"; verified="${REPLY//$'\x01'/|}"
    state=ok
    if blank "${cells[1]}"; then state=blank; fi
    case "${verified,,}" in
      yes) ;;
      no|no[^[:alnum:]]*)
        row_why[$id]="$verified"
        [ "$state" = blank ] || state=no ;;
      *) invalid "Verified is yes, or no and why: |$row|" ;;
    esac
    [ "$state" = ok ] && [ -n "${row_state[$id]:-}" ] || row_state[$id]="$state"
    continue
  fi
  in_table=""
  case "$line" in
    VERIFY=*)
      [ -z "$verify" ] || invalid "more than one VERIFY= line"
      [[ "$line" =~ ^VERIFY=(PASS|FAIL|BLOCKED|SKIP)([^[:alnum:]_|].*)?$ ]] || invalid "not a VERIFY= line: $line"
      verify="${BASH_REMATCH[1]}"
      trim "${BASH_REMATCH[2]:-}"; verify_text="$REPLY"
      [ "$verify" != PASS ] || [ -z "$verify_text" ] || invalid "text after VERIFY=PASS: $line" ;;
    REMAINING=*)
      has_remaining=1
      trim "${line#REMAINING=}"
      [ -n "$REPLY" ] || invalid "REMAINING= is empty; write none"
      text="${REPLY%.}"
      [ "${text,,}" = none ] || remaining+="${remaining:+; }$REPLY" ;;
    OPEN=*)
      trim "${line#OPEN=}"
      [ -n "$REPLY" ] || invalid "OPEN= is empty; write none"
      text="${REPLY%.}"; open="${open:-0}"
      [ "${text,,}" = none ] || open=$((open + 1)) ;;
  esac
done < <(outside_fences < "$tmp/report")
[ -n "$verify" ] || invalid "no VERIFY= line at the start of a line outside a code fence"
[ -n "$has_remaining" ] || invalid "no REMAINING= line at the start of a line outside a code fence"

# --- The worktree -----------------------------------------------------------------------
head="$(git -C "$WT" rev-parse --verify -q HEAD)" || error git-error "no commit in $WT"
dirty="$(bash "$SELF_DIR/next-check.sh" --uncommitted "$WT" 2>"$tmp/err")" \
  || error git-error "the state of $WT could not be read: $(tail -n 1 "$tmp/err")"
[ -z "$dirty" ] || error worktree-dirty "not committed in $WT: $(tr '\n' ' ' <<<"$dirty")"
pr_head="$(jq -r '.headRefOid // ""' <<<"$pr_json")"
[ "$pr_head" = "$head" ] || error not-pushed "the worktree is at $head and pull request #$PR_NUM at ${pr_head:-no commit}"

reasons=(); details=""
flag() { # <token> <what is wrong>
  reasons+=("$1"); details+="- \`$1\`: $2"$'\n'
}

evalfix="$(cd "$WT" && bash "$SELF_DIR/next-eval-fix-check.sh" "$issue" 2>"$tmp/fix" </dev/null)"
case "$evalfix" in
  EVALFIX=none|EVALFIX=ok) ;;
  EVALFIX=locked|EVALFIX=over) flag "eval-fix-${evalfix#*=}" "$(tr -s '\n ' ' ' < "$tmp/fix")" ;;
  *) error fix-check-failed "$(tail -n 1 "$tmp/fix")" ;;
esac
dispatched="$(jq -r .eval_dispatch_head "$root/.claude/scratch/pipeline-next/issue-$issue.json")"

lock_line="$(cd "$WT" && bash "$SELF_DIR/next-lock.sh" verify "$issue" 2>"$tmp/err" </dev/null)"
lock=error
[[ ! "$lock_line" =~ ^LOCK=(ok|mismatch|recheck)\ issue=#$issue\  ]] || lock="${BASH_REMATCH[1]}"
case "$lock" in
  ok) ;;
  mismatch) flag lock-mismatch "changed since they were locked: ${lock_line##* files=}" ;;
  recheck) [ "${#reasons[@]}" -gt 0 ] || error lock-recheck "the base branch changed a locked file: ${lock_line##* files=}" ;;
  *) flag lock-error "the lock could not be verified: $(tail -n 1 "$tmp/err")" ;;
esac

if [ "${#reasons[@]}" -eq 0 ] && [ "$head" != "$dispatched" ]; then
  check="$(bash "$SELF_DIR/next-check.sh" "$issue" "$WT" 2>"$tmp/err" </dev/null)"
  case "$check" in
    "CHECK=green issue=#$issue head=$head "*) ;;
    "CHECK=red issue=#$issue "*) error check-red "pr-eval's commits fail the check: $check" ;;
    *) error check-error "next-check.sh gave no answer for $head: $check $(tail -n 1 "$tmp/err")" ;;
  esac
fi

# --- The cases ----------------------------------------------------------------------------
declare -A in_issue=() in_lock=() # by case id: review, or test in the issue, or the lock's mode
issue_body="$(gh issue view "$issue" --repo "$repo" --json body --jq '.body // ""' 2>"$tmp/err" </dev/null)" \
  || error gh-error "issue #$issue could not be read: $(tail -n 1 "$tmp/err")"
section=""
while IFS= read -r line; do
  if [[ "$line" =~ ^##?[[:space:]]+(.*)$ ]]; then
    trim "${BASH_REMATCH[1]%%#*}"; section="${REPLY,,}"
  elif [ "$section" = acceptance ] && [[ "$line" =~ ^\#{3,6}[[:space:]]+(A[1-9][0-9]*)([^0-9A-Za-z].*)?$ ]]; then
    id="${BASH_REMATCH[1]}"; mark="test"
    [[ "${BASH_REMATCH[2]:-}" != " (review)"* ]] || mark=review
    [ "${in_issue[$id]:-}" = test ] || in_issue[$id]="$mark"
  fi
done < <(tr -d '\r' <<<"$issue_body" | outside_fences)

if [ "$lock" != error ]; then
  # next-lock.sh has just accepted the last manifest; this picks the same one.
  comments="$(bash "$SELF_DIR/filter-trusted-comments.sh" --json "$issue" 2>"$tmp/err" </dev/null)" \
    || error gh-error "the comments of issue #$issue could not be read: $(tail -n 1 "$tmp/err")"
  lock_cases="$(jq -r --argjson n "$issue" '
    [.comments | sort_by(.createdAt // "")[] | .body // "" | gsub("\r"; "")
      | select(test("^\\s*## Acceptance tests[ \\t]*(\\n|\\z)"))
      | (split("\n```json\n")[1] // "") | split("\n```")[0] // "" | try fromjson catch null
      | select(type == "object" and .issue == $n)]
    | last | .cases[] | "\(.id) \(.mode)"' <<<"$comments" 2>"$tmp/err")" \
    || error gh-error "the manifest's cases could not be read: $(tail -n 1 "$tmp/err")"
  while read -r id mode; do
    [ -z "$id" ] || in_lock[$id]="$mode"
  done <<<"$lock_cases"
fi

not_locked="" unmapped="" no_evidence="" not_verified="" why="" mapped=0
while IFS= read -r id; do
  [ -n "$id" ] || continue
  if [ "$lock" != error ] && [ -n "${in_issue[$id]:-}" ]; then
    case "${in_lock[$id]:-none} ${in_issue[$id]}" in
      none\ *|review\ test) not_locked+=" $id" ;;
    esac
  fi
  mark="${in_issue[$id]:-${in_lock[$id]:-}}"
  case "${row_state[$id]:-missing} $mark" in
    ok\ *) mapped=$((mapped + 1)) ;;
    blank\ review) no_evidence+=" $id" ;;
    no\ *) not_verified+=" $id"; why+="; $id ${row_why[$id]}" ;;
    *) unmapped+=" $id" ;;
  esac
done < <(printf '%s\n' "${!in_issue[@]}" "${!in_lock[@]}" | sort -u -V)
[ $(( ${#in_issue[@]} + ${#in_lock[@]} )) -gt 0 ] || flag no-cases "issue #$issue has no acceptance case"
[ -z "$not_locked" ] || flag case-not-locked "no locked test:$not_locked"
[ -z "$unmapped" ] || flag case-unmapped "no test named in the report:$unmapped"
[ -z "$no_evidence" ] || flag review-no-evidence "no evidence in the report:$no_evidence"
[ -z "$not_verified" ] || flag case-not-verified "not verified: ${why#; }"

# --- The verdict ----------------------------------------------------------------------------
case "$verify" in
  FAIL) flag verify-fail "${verify_text:-see the report}" ;;
  BLOCKED) flag verify-blocked "${verify_text:-see the report}" ;;
  SKIP)
    ! blank "$verify_text" || flag skip-no-reason "verify was skipped and the report does not say why" ;;
esac
[ -z "$remaining" ] || flag eval-remaining "$remaining"
verdict=Approved; token=none
if [ "${#reasons[@]}" -gt 0 ]; then verdict=Flagged; token="${reasons[0]}"; fi

# --- The comment ------------------------------------------------------------------------------
# harmless: standard input, cleaned of what would act in a comment. A zero-width space
# keeps a name from being mentioned, a quoted verdict cannot be taken for this one, and
# nothing hides in an HTML comment.
harmless() {
  sed -e $'s/@/@\xe2\x80\x8b/g' -e 's/<!--/\&lt;!--/g' -e 's/\*\*Verdict/**quoted Verdict/g'
}
# start_of <file> <bytes>: valid UTF-8 also where the cut splits a character.
start_of() { head -c "$2" "$1" | jq -Rrs .; }

report_id="$(git hash-object --no-filters -- "$report")" || error git-error "the report could not be hashed"
key="<!-- pipeline-next: dispatch=$dispatched report=$report_id"
all_reasons="$(IFS=,; echo "${reasons[*]:-none}")"
marker="$key head=$head verdict=$verdict reasons=$all_reasons -->"
[[ "$last_eval" != *"$marker"* ]] || result "${verdict,,}" "$token"
# It was posted for this dispatch, and one of ours has replaced it since.
if [[ "$(last_of "select($trusted)")" != *"$key "* ]] && jq -e --arg key "$key " \
    "any(.comments[]; ($trusted) and (.body // \"\" | contains(\$key)))" <<<"$pr_json" >/dev/null; then
  error report-superseded "this report was posted before and does not hold any more"
fi

harmless < "$tmp/report" > "$tmp/clean"
printf '%s' "$details" | harmless > "$tmp/details"
size="$(wc -c < "$tmp/clean")"
{
  printf '%s\n\n%s\n\n' "## PR Evaluation" "**Verdict:** $verdict"
  [ "$token" = none ] || printf '**Reason:** %s\n\n' "${all_reasons//,/, }"
  [ -z "$open" ] || printf '**Open points:** %s\n\n' "$open"
  printf '%s\n\n' "$marker"
  if [ -n "$details" ]; then
    start_of "$tmp/details" 6000
  fi
  echo "Commit $head; $mapped of $(( mapped + $(wc -w <<<"$not_verified$unmapped$no_evidence") )) cases verified; verify: $verify."
  [ "$size" -le "$MAX_REPORT" ] || printf '\n%s\n' "The report is cut: it has $size bytes, and the first $MAX_REPORT are below."
  printf '\n%s\n\n' "### Report"
  start_of "$tmp/clean" "$MAX_REPORT"
} > "$tmp/body"
post "$tmp/body"
result "${verdict,,}" "$token"
