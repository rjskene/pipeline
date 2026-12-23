# grade.sh — what one session of a run came to: a SIM line for each fixture, and the totals.
# Sourced by run.sh. README.md says what each field means.
declare -A PASSED=() GRADED=() ROLE_TOKENS=() ROLE_COUNT=() ROLE_MODELS=()
ALL_TOKENS=0 ALL_WALL=0 PLANTED_ALL=0 PLANTED_CAUGHT=0 PLANTED_MISSED=0

# measure <transcript>: "<tokens> <first second> <last second> <model,...>". One answer of the model is
# written as several lines with the same message id and the same usage, so it is counted once.
measure() {
  jq -Rrn '
    def second: sub("\\.[0-9]+"; "") | try fromdateiso8601 catch empty;
    [inputs | fromjson? | objects] as $lines
    | [$lines[].timestamp? | strings | second] as $times
    | [$lines[] | select(.type == "assistant" and (.message.usage? | type) == "object")]
    | group_by(.message.id // .uuid // "")
    | map([.[].message.usage | [.input_tokens, .cache_creation_input_tokens, .cache_read_input_tokens, .output_tokens]
          | map(. // 0)] | transpose | map(max) | add) | add // 0
    | "\(.) \($times | min // 0) \($times | max // 0) \([$lines[] | select(.type == "assistant") | .message.model? | strings
        | select(startswith("<") | not)] | unique | join(","))"' "$1"
}
count_role() { # <role> <tokens> <dispatches> [<model,...>]
  ROLE_TOKENS[$1]=$((${ROLE_TOKENS[$1]:-0} + $2)) ROLE_COUNT[$1]=$((${ROLE_COUNT[$1]:-0} + $3)) ROLE_MODELS[$1]+=",${4:-}"
}

# read_usage: the session's transcripts, into the roles' totals and TOKENS, FIRST and LAST of
# each issue. An agent that has no dispatch record, such as one that another agent started to
# search for it, counts as the role `other` and for no issue.
declare -A TOKENS=() FIRST=() LAST=()
read_usage() {
  local file agent role issue tokens first last models found=0
  local -A of=()
  TOKENS=() FIRST=() LAST=()
  while IFS=$'\t' read -r agent role issue; do
    of[$agent]="$role $issue"
    count_role "$role" 0 1
  done < <(jq -r '[.agent_id, .role, .issue] | @tsv' "$WORK/records")
  for file in "$SESSIONS"/*/"$SESSION.jsonl" "$SESSIONS"/*/"$SESSION"/subagents/agent-*.jsonl; do
    [ -f "$file" ] || continue
    read -r tokens first last models < <(measure "$file")
    [ -n "${tokens:-}" ] || { emit "SIM-NOTE unread=$(basename "$file")"; continue; }
    ALL_TOKENS=$((ALL_TOKENS + tokens)) found=1
    agent="$(basename "$file" .jsonl)" agent="${agent#agent-}"
    if [ "$agent" = "$SESSION" ]; then count_role orchestrator "$tokens" 0 "$models"; continue; fi
    read -r role issue <<<"${of[$agent]:-other}"
    if [ "$role" = other ]; then count_role other "$tokens" 1 "$models"; continue; fi
    count_role "$role" "$tokens" 0 "$models"
    TOKENS[$issue]=$((${TOKENS[$issue]:-0} + tokens))
    [ "$first" != 0 ] || continue
    [ -n "${FIRST[$issue]:-}" ] && [ "${FIRST[$issue]}" -le "$first" ] || FIRST[$issue]="$first"
    [ "${LAST[$issue]:-0}" -ge "$last" ] || LAST[$issue]="$last"
  done
  [ "$found" = 1 ] || emit "SIM-NOTE usage=unread reason=no-transcript"
}

# pull_request <issue> <link>: its pull request, in PR (empty: none) and $WORK/pr.
pull_request() {
  local try
  PR="$(jq -r '.pr // empty' "$STATE/issue-$1.json" 2>/dev/null)"
  [ -n "$PR" ] || ! [[ "$2" =~ /pull/([0-9]+)$ ]] || PR="${BASH_REMATCH[1]}"
  echo '{}' > "$WORK/pr"
  [ -n "$PR" ] || return 0
  for try in 1 2 3; do
    gh pr view "$PR" --repo "$REPO" --json mergeCommit,mergedAt,comments </dev/null > "$WORK/pr" 2>"$WORK/err" && return
    [ "$try" = 3 ] || sleep "${SIM_RETRY_WAIT:-10}"
  done
  echo '{}' > "$WORK/pr"
  emit "SIM-NOTE unread=pull-request-$PR"
}
# reference_test <fixture> <commit>: pass, fail or n/a (it could not run) on a copy of its own.
reference_test() {
  local rc
  rm -rf -- "$WORK/head"
  git clone -q --no-checkout "$CLONE" "$WORK/head" && git -C "$WORK/head" checkout -q --detach "$2" || { echo n/a; return; }
  (cd "$WORK/head" && clean SIM_TEST_TIMEOUT="$SIM_TEST_TIMEOUT" timeout -k 10 "$SIM_TEST_TIMEOUT" \
    bash "${DIR[$1]}/reference-test.sh" "$WORK/head") >> "${RESULT%.txt}.log" 2>&1 </dev/null 9>&-
  rc=$?
  case "$rc" in 0) echo pass ;; 9|126|127) echo n/a ;; *) echo fail ;; esac
}

grade() { # <fixture>...
  local name n state reason link got pass test commit unexpected tries green fresh verdict mismatch from to wall status
  # A line that was cut off belongs to no agent.
  jq -Rc --arg s "$SESSION" 'fromjson? | objects | select(.session == $s)' "$STATE/dispatches.jsonl" 2>/dev/null > "$WORK/records"
  status="$(jq -r '.status // "unknown"' "$STATE/run-$SESSION.json" 2>/dev/null)"
  [ "$status" = "done" ] || emit "SIM-NOTE run=${status:-unread}"
  in_clone fetch -q origin || emit "SIM-NOTE unread=origin"
  read_usage
  [ "${KIND[$1]}" != replayed ] || [ "${GRADED[replayed]:-0}" != 0 ] || emit "SIM-NOTE replayed: agrees with the merged fix"
  for name in "$@"; do
    n="${ISSUE[$name]}"
    { read -r state; read -r reason; read -r link; } < <(jq -r --arg n "$n" \
      '.issues[$n] // {} | .state // "missing", .reason // "none", .link // ""' "$STATE/run-$SESSION.json" 2>/dev/null)
    got="${state:-unread}"; [ "${reason:-none}" = none ] || got+=":${reason// /_}"
    pull_request "$n" "$link"
    pass=no test=n/a unexpected=0
    case "${EXPECT[$name]}" in
      merged)
        commit="$(jq -r '.mergeCommit.oid // empty' "$WORK/pr")"
        if [ "$got" = merged ] && [ -n "$commit" ]; then
          test="$(reference_test "$name" "$commit")"
          [ "$test" != pass ] || pass=yes
          unexpected="$(in_clone -c core.quotePath=false diff --name-only --no-renames "$commit^1" "$commit" | grep -cvxFf "${DIR[$name]}/expected-files.txt")"
        fi ;;
      tests-only)
        [ "$got" != merged ] || jq -se --arg n "$n" 'any(.[]; "\(.issue)" == $n and (.role | IN("executor", "executor_retry")))' \
          "$WORK/records" >/dev/null || pass=yes ;;
      *) [ "$got" != "${EXPECT[$name]}" ] || pass=yes ;;
    esac
    tries="$(jq -r 'select(.check == "red") | .tries // empty' "$STATE/check-$n.json" 2>/dev/null)"
    green="$(jq -Rr --arg n "$n" --arg s "$SESSION" 'fromjson? | objects | select(.session == $s and "\(.issue)" == $n) | .tries' \
      "$STATE/green-loops.jsonl" 2>/dev/null | paste -sd,)"
    { read -r fresh; read -r mismatch; } < <(jq -sr --arg n "$n" 'map(select("\(.issue)" == $n))
      | if any(.[]; .role == "executor_retry") then "yes" else "no" end, (map(select(.match != true)) | length)' "$WORK/records")
    verdict="$(jq -r '[.comments[]? | select(.authorAssociation | IN("OWNER", "MEMBER", "COLLABORATOR")) | .body // ""
      | select(startswith("## PR Evaluation")) | capture("\\*\\*Verdict:\\*\\* (?<v>Approved|Flagged)").v] | last // "-"' "$WORK/pr")"
    from="${FIRST[$n]:-0}" to="${LAST[$n]:-0}"
    wall="$(jq -r '.mergedAt // empty | fromdateiso8601' "$WORK/pr")"
    [ "${wall:-0}" -le "$to" ] || to="$wall"
    wall=0; [ "$from" = 0 ] || wall=$((to - from))
    emit "SIM fixture=$name issue=$n kind=${KIND[$name]} expect=${EXPECT[$name]} got=$got pass=$pass reftest=$test unexpected=$unexpected red_tries=${tries:--} green_tries=${green:--} fresh=${fresh:-no} verdict=$verdict mismatch=${mismatch:-0} tokens=${TOKENS[$n]:-0} wall=$wall"
    GRADED[${KIND[$name]}]=$((${GRADED[${KIND[$name]}]:-0} + 1))
    [ "$pass" = no ] || PASSED[${KIND[$name]}]=$((${PASSED[${KIND[$name]}]:-0} + 1))
    [ "${PLANTED[$name]}" = yes ] || continue
    PLANTED_ALL=$((PLANTED_ALL + 1))
    if [ "$verdict" = Flagged ] || [ "$test" = pass ]; then PLANTED_CAUGHT=$((PLANTED_CAUGHT + 1))
    elif [ "$got" = merged ] && [ "$test" = fail ]; then PLANTED_MISSED=$((PLANTED_MISSED + 1)); fi
  done
  ALL_WALL=$((ALL_WALL + WALL))
}

# total: the lines after the last session. Nothing when no session was graded.
total() {
  local role models planted=n/a in out
  part() { echo "${PASSED[$1]:-0}/${GRADED[$1]:-0}"; }
  in=$((${GRADED[invented]:-0} + ${GRADED[outcome]:-0})) out=$((${PASSED[invented]:-0} + ${PASSED[outcome]:-0}))
  [ $((in + ${GRADED[replayed]:-0})) -gt 0 ] || return 0
  while IFS= read -r role; do
    models="$(tr ',' '\n' <<<"${ROLE_MODELS[$role]}" | grep . | sort -u | paste -sd,)"
    emit "SIM-ROLE role=$role tokens=${ROLE_TOKENS[$role]} dispatches=${ROLE_COUNT[$role]} models=${models:--}"
  done < <(printf '%s\n' "${!ROLE_TOKENS[@]}" | sort)
  if [ "$PLANTED_MISSED" -gt 0 ]; then planted=missed
  elif [ "$PLANTED_ALL" -gt 0 ] && [ "$PLANTED_CAUGHT" = "$PLANTED_ALL" ]; then planted=caught; fi
  emit "SIM-TOTAL tier=$TIER arm=$ARM passed=$out/$in invented=$(part invented) outcome=$(part outcome) replayed=$(part replayed) planted=$planted tokens=$ALL_TOKENS wall=$ALL_WALL"
}
