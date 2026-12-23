# The rest of a `gh` stub that keeps state for a whole run. lib.sh writes the first lines,
# which set DIR. The branches are those of DIR/origin.git, so a merge is a real one, and a
# pull request's head, files and conflicts are what git says.
#   DIR/gh/issues/<N>.json  {assoc, state, title, body, labels: [name], comments: [...]}
#   DIR/gh/prs/<P>.json     {number, title, body, state, base, head, sha, comments: [...]}
#   DIR/gh/ci-<P>           the state of the pull request's one check: SUCCESS, FAILURE,
#                           PENDING, SKIPPED or NONE (no check). Without the file it is
#                           FAILURE while the branch holds a file named ci-red, else SUCCESS.
#                           RERUN is a FAILURE and after it a run of the same name that is
#                           pending, for as many reads as DIR/gh/reruns says, then green.
#   DIR/gh/walls            the merge loop's time limit, once for each call it makes
#   DIR/gh/no-ci            no commit of the project ever had a check
#   DIR/gh/fail             calls to fail: <bash pattern>|<message>, one per line; one whose
#                           message ends in ", once" fails once
#   DIR/gh/old-<P>          the head GitHub still shows for the next <first line> reads, <second line>
#   DIR/gh/fork-<P>       once it is Approved, the pull request is from a fork
#   DIR/gh/kill             each kind of call that changes something is done once, and then
#                           next-step.sh is killed, with all between it and this call
#   DIR/gh/log              every call, on one line
S="$DIR/gh"; O="$DIR/origin.git"
args="$*"; printf '%s\n' "${args//$'\n'/ }" >> "$S/log"
[ -z "${PIPELINE_MERGE_LOOP_WALL_SECS:-}" ] || echo "$PIPELINE_MERGE_LOOP_WALL_SECS" >> "$S/walls"
[ -z "${PIPELINE_MERGE_LOOP_WALL_SECS:-}" ] || echo "$PIPELINE_MERGE_LOOP_WALL_SECS/${PIPELINE_MERGE_LOOP_CI_WAIT_SECS:-}" >> "$S/waits"
while IFS='|' read -r pattern message; do
  # shellcheck disable=SC2053
  [ -z "$pattern" ] || [[ "$args" != $pattern ]] || {
    [[ "$message" != *", once" ]] || grep -vxF "$pattern|$message" "$S/fail" > "$S/fail.new"
    [ ! -f "$S/fail.new" ] || mv "$S/fail.new" "$S/fail"
    echo "$message" >&2; exit 1
  }
done < "$S/fail"

filter="." fields="" prev="" label="" head="" base="" title="" body="" state=open add=() remove=()
for a in "$@"; do
  case "$prev" in
    --jq|-q) filter="$a" ;; --json) fields="$a" ;; --label) label="$a" ;; --head) head="$a" ;; --base) base="$a" ;;
    --title) title="$a" ;; --body|--comment) body="$a" ;; --body-file) body="$(cat "$a")" ;; --state) state="$a" ;;
    --add-label) add+=("$a") ;; --remove-label) remove+=("$a") ;;
  esac
  prev="$a"
done
CUT='def cut: if type == "array" then map(cut) elif type == "object" and $fields != "" then with_entries(select(.key | IN($fields | split(",")[]))) else . end;'
answer() { # <jq program> [jq args]: what gh prints for it: the fields of --json, with this --jq; null as nothing
  local program="$1"; shift
  jq --arg fields "$fields" -r "$CUT ($program) | cut | ($filter) | if . == null then \"\" else . end" "$@"
}
change() { # <file> <jq args>
  local file="$1"; shift
  jq "$@" "$file" > "$file.new" && mv "$file.new" "$file"
}
comment() { # <file>: each comment a second after the one before
  local n; n="$(( $(cat "$S/seq" 2>/dev/null || echo 0) + 1 ))"; echo "$n" > "$S/seq"
  change "$1" --arg b "$body" --arg t "$(date -u -d "2026-01-01 + $n seconds" +%Y-%m-%dT%H:%M:%SZ)" \
    '.comments += [{author: {login: "runner"}, authorAssociation: "OWNER", createdAt: $t, body: $b}]'
}
ref() { git -C "$O" rev-parse -q --verify "refs/heads/$1"; }
ci_of() { # <P> <head sha>
  if [ -f "$S/ci-$1" ]; then cat "$S/ci-$1"
  elif git -C "$O" cat-file -e "$2:ci-red" 2>/dev/null; then echo FAILURE
  else echo SUCCESS; fi
}
pr_view() { # <P>
  local file="$S/prs/$1.json" h b sha ci n merge="MERGEABLE CLEAN"
  [ -f "$file" ] || { echo "no pull request $1" >&2; exit 1; }
  { read -r h; read -r b; read -r sha; } < <(jq -r '.head, .base, .sha // ""' "$file")
  sha="$(ref "$h" || echo "$sha")"
  if [ -s "$S/old-$1" ] && n="$(head -n 1 "$S/old-$1")" && [ "$n" -gt 0 ]; then sha="$(sed -n 2p "$S/old-$1")"; sed -i "1s/.*/$((n - 1))/" "$S/old-$1"; fi
  ci="$(ci_of "$1" "$sha")"
  if [ "$ci" = RERUN ] && [[ "$args" == *statusCheckRollup* ]]; then
    n="$(cat "$S/reruns")"
    if [ "$n" -gt 0 ]; then echo $((n - 1)) > "$S/reruns"; else ci=RERAN; fi
  fi
  [[ "$args" != *mergeable* ]] || git -C "$O" merge-tree --write-tree "refs/heads/$b" "$sha" >/dev/null 2>&1 || merge="CONFLICTING DIRTY"
  jq --arg sha "$sha" --arg ci "$ci" --arg m "${merge% *}" --arg s "${merge#* }" --arg p "$1" \
    --argjson fork "$([ -e "$S/fork-$1" ] && grep -qF "** Approved" "$file" && echo true || echo false)" --arg files "$([[ "$args" != *files* ]] || git -C "$O" diff --name-only "$b...$sha" 2>/dev/null)" '. + {headRefOid: $sha, headRefName: .head, baseRefName: .base,
      isCrossRepository: $fork, mergeable: $m, mergeStateStatus: $s, mergeCommit: {oid: .merge},
      closingIssuesReferences: [.body | scan("Closes #([0-9]+)")[0] | {number: tonumber}],
      files: [$files | split("\n")[] | select(. != "") | {path: .}],
      statusCheckRollup: ({NONE: [], RERUN: ["FAILURE", "PENDING"], RERAN: ["FAILURE", "SUCCESS"]}[$ci] // [$ci]
        | map({__typename: "CheckRun", name: "test", detailsUrl: "https://example.invalid/actions/runs/9\($p)/job/1",
          status: (if . == "PENDING" then "IN_PROGRESS" else "COMPLETED" end), conclusion: (if . == "PENDING" then "" else . end)}))}' "$file"
}

kill_step() {
  local kind="$1 $2" pid=$PPID line=() up top=0
  [ "$kind" != "pr merge" ] || kind+=" $3"
  [ "$kind" != "issue comment" ] || kind+=" $3 $(head -n 1 <<<"$body")"
  [ "$kind" != "issue edit" ] || kind+=" $3 ${add[*]} ${remove[*]}"
  if [ ! -f "$S/kill" ] || grep -qxF "$kind" "$S/kill"; then return; fi
  # A subshell of next-step.sh has the same command line: the last of them in a row is the script.
  while [ "$pid" -gt 1 ]; do
    mapfile -d '' -t up < "/proc/$pid/cmdline"
    if [[ "${up[1]:-}" == */next-step.sh && "${up[2]:-}" == --session ]]; then top=$((${#line[@]} + 1))
    elif [ "$top" -gt 0 ]; then break; fi
    line+=("$pid")
    pid="$(sed 's/.*) //' "/proc/$pid/stat" | cut -d' ' -f2)"
  done
  [ "$top" -eq 0 ] || { echo "$kind" >> "$S/kill"; kill -9 "${line[@]:0:top}"; }
}
case "$1 $2" in "issue edit"|"issue comment"|"pr create"|"pr comment"|"pr merge") trap 'kill_step "$@"' EXIT ;; esac

issue="$S/issues/${3:-}.json"
case "$1 $2" in "issue list") ;; "issue "*) [ -f "$issue" ] || { echo "gh: Not Found (HTTP 404)" >&2; exit 1; } ;; esac
case "$1 $2" in
  "api repos/o/r/issues/"*)
    issue="$S/issues/${2##*/}.json"; [ -f "$issue" ] || { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
    answer '{author_association: .assoc, user: {login: "opener"}}' "$issue" ;;
  "api repos/o/r/pulls/"*)
    p="${2%/files}"; pr_view "${p##*/}" | answer '[.files[] | {filename: .path, status: "modified"}]' ;;
  "api repos/o/r/git/ref/heads/"*) answer '{object: {sha: $s}}' -n --arg s "$(ref "${2##*/}")" ;;
  "api repos/o/r/commits/"*) if [ -f "$S/no-ci" ]; then answer '{total_count: 0}' -n; else answer '{total_count: 1}' -n; fi ;;
  "issue view") answer '{number: $n, state, title, body, labels: [.labels[] | {name: .}], comments, closedByPullRequestsReferences: []}' --argjson n "$3" "$issue" ;;
  "issue list")
    for f in "$S"/issues/*.json; do
      jq --arg l "$label" --arg n "$(basename "$f" .json)" \
        'select(.state == "OPEN" and any(.labels[]; . == $l)) | {number: ($n | tonumber)}' "$f"
    done | answer . -s ;;
  "issue edit")
    change "$issue" --argjson add "$(jq -cn '$ARGS.positional' --args "${add[@]}")" --argjson rm "$(jq -cn '$ARGS.positional' --args "${remove[@]}")" \
      '.labels = (.labels + $add - $rm | unique)' ;;
  "issue comment") comment "$issue" ;;
  "issue close") change "$issue" '.state="CLOSED"'; [ -z "$body" ] || comment "$issue" ;;
  "pr list")
    for f in "$S"/prs/*.json; do [ ! -f "$f" ] || cat "$f"; done \
      | answer '[.[] | select(($s == "ALL" or .state == $s) and ($h == "" or .head == $h) and ($b == "" or .base == $b))]' \
        -s --arg s "${state^^}" --arg h "$head" --arg b "$base" ;;
  "pr create")
    p=$(( 100 + $(find "$S/prs" -name '*.json' | wc -l) ))
    ref "$head" >/dev/null || { echo "no commits between $base and $head" >&2; exit 1; }
    jq -n --argjson n "$p" --arg t "$title" --arg b "$body" --arg base "$base" --arg h "$head" \
      '{number: $n, title: $t, body: $b, state: "OPEN", base: $base, head: $h, comments: []}' > "$S/prs/$p.json"
    echo "https://example.invalid/pull/$p" ;;
  "pr view") pr_view "$3" | answer . ;;
  "pr comment") comment "$S/prs/$3.json" ;;
  "pr edit") change "$S/prs/$3.json" --arg b "$body" '.body=$b' ;;
  "pr close") change "$S/prs/$3.json" '.state="CLOSED"' ;;
  "pr checks")
    view="$(pr_view "$3")"
    [ "$(jq '.statusCheckRollup | length' <<<"$view")" -gt 0 ] || { echo "no checks reported on the branch" >&2; exit 1; }
    answer '[.statusCheckRollup | last | {name, link: .detailsUrl, state: (if .status == "IN_PROGRESS" then "PENDING" else .conclusion end)}]' <<<"$view" ;;
  "pr merge")
    view="$(pr_view "$3")"; b="$(jq -r .base <<<"$view")"; h="$(jq -r .head <<<"$view")"; sha="$(jq -r .headRefOid <<<"$view")"
    tree="$(git -C "$O" merge-tree --write-tree "$b" "$sha")" || { echo "Pull request is not mergeable" >&2; exit 1; }
    new="$(git -C "$O" -c user.name=gh -c user.email=gh@example.invalid commit-tree "$tree" -p "$b" -p "$sha" -m "Merge #$3")" || exit 1
    git -C "$O" update-ref "refs/heads/$b" "$new"; git -C "$O" update-ref -d "refs/heads/$h"
    change "$S/prs/$3.json" --arg m "$new" --arg s "$sha" '.state="MERGED" | .merge=$m | .sha=$s' ;;
  "run view") echo "test  step  the log of run $3"; echo "test  step  AssertionError: CI-LOG-END" ;;
  "run rerun") ;;
  *) echo "gh stub: no answer for: $args" >&2; exit 1 ;;
esac
