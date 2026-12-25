# grade.sh — what one session of a run came to: a SIM line for each fixture, and the totals.
# Sourced by run.sh. README.md says what each field means.
declare -A PASSED=() GRADED=() SUM=() ROLE_COUNT=() ROLE_MODELS=() HOOKS=()
ALL_WALL=0 PLANTED_ALL=0 PLANTED_CAUGHT=0 PLANTED_MISSED=0

# measure <transcript> <lowest issue of the run>: what one transcript holds. The first line is
#   <role> <issue> <first second> <last second> <one number for each of COUNTS> [<model,...>]
# with the role and the issue of the PN-DISPATCH line that the agent began with (else: other -).
# Then a line `hook <file name>` for each call that a hook blocked, and a line
# `old <number or -> <command>` for each Bash call that reads older work on GitHub.
# One answer of the model is written as several lines with the same message id and the same
# usage, so it is counted once.
COUNTS=(input cache_write cache_read output answers blocked old_reads)
measure() {
  python3 -B - "$1" "$2" "$TOP/plugins/next/hooks" <<'PY'
import calendar, json, re, sys, time

path, lowest, hooks = sys.argv[1], int(sys.argv[2]), sys.argv[3]
sys.path.insert(0, hooks)
from command_mask import segments, substitutions

KINDS = ("input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens", "output_tokens")
OLD_STATE = re.compile(r"\b(?:state[=:]|is:)(?:closed|merged|all)\b")


def text_of(content):
    if isinstance(content, str):
        return content
    parts = content if isinstance(content, list) else []
    return "\n".join(p["text"] for p in parts if isinstance(p, dict) and isinstance(p.get("text"), str))


def flag(args, long, short):
    """The value of a flag, "" when it has none, None when it is not there."""
    for i, word in enumerate(args):
        if word in (long, short):
            return args[i + 1] if i + 1 < len(args) else ""
        for start in (long + "=", short):
            if word.startswith(start):
                return word[len(start):]
    return None


def reads_old(words):
    """The older number that these words of one command read, "-" for a list of closed work."""
    while words and words[0].rsplit("/", 1)[-1] != "gh":
        if words[0].startswith("#"):
            return None
        words = words[1:]
    args, repo = [], False
    for word in words[1:]:
        if repo or word in ("-R", "--repo"):
            repo = not repo
        elif not word.startswith("--repo="):
            args.append(word)
    kind, rest = args[:2], args[2:]
    if kind in (["pr", "view"], ["pr", "diff"], ["pr", "checkout"], ["issue", "view"]):
        numbers = [re.fullmatch(r"#?(\d+)|https?://\S+/(?:pull|issues)/(\d+)\S*", w) for w in rest]
        numbers = [m[1] or m[2] for m in numbers if m][:1]
    elif kind in (["pr", "list"], ["issue", "list"]):
        state = (flag(rest, "--state", "-s") or "").lower()
        return "-" if state in ("closed", "merged", "all") or flag(rest, "--search", "-S") is not None else None
    elif args[:1] == ["api"] and any(re.search(r"/(?:pulls|issues)\b", w) for w in args):
        if OLD_STATE.search(" ".join(args)):
            return "-"
        numbers = re.findall(r"/(?:pulls|issues)/(\d+)", " ".join(args))
    else:
        return None
    return next((n for n in numbers if int(n) < lowest), None)


def old_read(command):
    for text in (command, *substitutions(command)):
        for _, words in segments(text) or [(0, text.split())]:
            found = reads_old(words)
            if found:
                return found
    return None


lines = []
with open(path, encoding="utf-8", errors="replace") as file:
    for line in file:
        try:
            line = json.loads(line)
        except ValueError:
            continue
        if isinstance(line, dict):
            lines.append(line)

seconds, answers, models, seen = [], {}, set(), set()
sent, blocked, old = None, [], []
for line in lines:
    try:
        stamp = re.sub(r"\.\d+", "", line["timestamp"])
        seconds.append(calendar.timegm(time.strptime(stamp, "%Y-%m-%dT%H:%M:%SZ")))
    except (KeyError, TypeError, ValueError):
        pass
    message = line.get("message") if isinstance(line.get("message"), dict) else {}
    content = message.get("content")
    if line.get("type") == "user" and sent is None:
        sent = text_of(content)
    if line.get("type") == "assistant":
        model = message.get("model") if isinstance(message.get("model"), str) else ""
        real = not model.startswith("<")
        if model and real:
            models.add(model)
        usage = message.get("usage")
        if isinstance(usage, dict):
            counts = [usage.get(kind) or 0 for kind in KINDS] + [int(real)]
            key = message.get("id") or line.get("uuid") or ""
            answers[key] = [max(pair) for pair in zip(answers.get(key, [0] * 5), counts)]
    for part in content if isinstance(content, list) else []:
        if not isinstance(part, dict):
            continue
        key = (part.get("type"), part.get("id") or part.get("tool_use_id"))
        if key[1] and key in seen:
            continue
        seen.add(key)
        if part.get("type") == "tool_result":
            error = re.match(r"PreToolUse:\S+ hook error:(.*)", text_of(part.get("content")))
            if error:
                hook = re.search(r"([^/\s\"']+\.[A-Za-z]+)(?=[\"'\s\]]|$)", error[1].split("]: ")[0])
                blocked.append(hook[1] if hook else "unknown")
        elif part.get("type") == "tool_use" and part.get("name") == "Bash":
            command = (part.get("input") or {}).get("command")
            number = old_read(command) if isinstance(command, str) else None
            if number:
                old.append((number, command))

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
role = re.match(r"PN-DISPATCH v=1 role=([a-z_]+) issue=(\d+)\b", sent or "")
total = [sum(column) for column in zip(*answers.values())] or [0] * 5
print(*(role.groups() if role else ("other", "-")), min(seconds, default=0), max(seconds, default=0),
      *total, len(blocked), len(old), ",".join(sorted(models)))
for hook in blocked:
    print("hook", hook)
for number, command in old:
    # An agent begins each call with `cd <worktree> &&`, which alone can fill the line.
    command = re.sub(r"^\s*cd\s+(?:\"[^\"]*\"|'[^']*'|\S+)\s*&&\s*", "", command)
    print("old", number, re.sub(r"\s", "_", command[:120]))
PY
}

# add <scope> <one number for each of COUNTS>: into SUM. A scope is `all`, a role, or
# <session>/<issue>: two repositories can have the same numbers.
add() {
  local scope="$1" count; shift
  for count in "${COUNTS[@]}"; do SUM[$scope:$count]=$((${SUM[$scope:$count]:-0} + $1)); shift; done
}
sum() { echo "${SUM[$1:$2]:-0}"; }                    # <scope> <one of COUNTS>
tokens() { echo $(($(sum "$1" input) + $(sum "$1" cache_write) + $(sum "$1" cache_read) + $(sum "$1" output))); }
weighted() {
  LC_ALL=C awk -v f="$SIM_WEIGHTS" -v n="$(sum "$1" input),$(sum "$1" cache_write),$(sum "$1" cache_read),$(sum "$1" output)" \
    'BEGIN { split(f, w, ","); split(n, k, ","); for (i in w) all += w[i] * k[i]; printf "%.0f\n", int(all + 0.500001) }'
}
spent() { # <scope>: the fields of a SIM-ROLE line that say where its tokens went
  echo "input=$(sum "$1" input) cache_write=$(sum "$1" cache_write) cache_read=$(sum "$1" cache_read) output=$(sum "$1" output) answers=$(sum "$1" answers) weighted=$(weighted "$1") blocked=$(sum "$1" blocked)"
}

# read_usage <lowest issue of the session> [<file with its dispatch records>]: the session's
# transcripts, into SUM, and FIRST and LAST of each issue. Without the records a role comes from
# the transcript itself. An agent that has none, such as one that another agent started to search
# for it, counts as the role `other` and for no issue. 1: there is no transcript.
declare -A FIRST=() LAST=()
read_usage() {
  local file agent role issue first last rest models what found=1 count=1
  local -a n
  local -A of=()
  FIRST=() LAST=()
  if [ -n "${2:-}" ]; then
    count=0
    while IFS=$'\t' read -r agent role issue; do
      of[$agent]="$role $issue"
      ROLE_COUNT[$role]=$((${ROLE_COUNT[$role]:-0} + 1))
    done < <(jq -r '[.agent_id, .role, .issue] | @tsv' "$2")
  fi
  for file in "$SESSIONS"/*/"$SESSION.jsonl" "$SESSIONS"/*/"$SESSION"/subagents/agent-*.jsonl; do
    [ -f "$file" ] || continue
    {
      role=""; read -r role issue first last rest
      read -ra n <<<"$rest"; models="${n[7]:-}" n=("${n[@]:0:7}")
      [ -n "$role" ] || { emit "SIM-NOTE unread=$(basename "$file")"; continue; }
      found=0
      agent="$(basename "$file" .jsonl)" agent="${agent#agent-}"
      if [ "$agent" = "$SESSION" ]; then role=orchestrator issue=-
      elif [ -n "${2:-}" ]; then read -r role issue <<<"${of[$agent]:-other -}"; fi
      if [ "$role" = orchestrator ]; then ROLE_COUNT[$role]="${ROLE_COUNT[$role]:-0}"
      elif [ "$count" = 1 ] || [ "$role" = other ]; then ROLE_COUNT[$role]=$((${ROLE_COUNT[$role]:-0} + 1)); fi
      ROLE_MODELS[$role]+=",$models"
      add all "${n[@]}"; add "$role" "${n[@]}"
      while read -r what models; do
        if [ "$what" = hook ]; then HOOKS[$models]=$((${HOOKS[$models]:-0} + 1))
        else emit "SIM-NOTE old-read role=$role issue=${models%% *} call=${models#* }"; fi
      done
    } < <(measure "$file" "$1")
    [ "$issue" != - ] || continue
    add "$SESSION/$issue" "${n[@]}"
    [ "$first" != 0 ] || continue
    [ -n "${FIRST[$issue]:-}" ] && [ "${FIRST[$issue]}" -le "$first" ] || FIRST[$issue]="$first"
    [ "${LAST[$issue]:-0}" -ge "$last" ] || LAST[$issue]="$last"
  done
  return "$found"
}
# roles: a line for each role, and one for each hook that blocked something.
roles() {
  local role hook models
  while IFS= read -r role; do
    models="$(tr ',' '\n' <<<"${ROLE_MODELS[$role]:-}" | grep . | sort -u | paste -sd,)"
    emit "SIM-ROLE role=$role tokens=$(tokens "$role") dispatches=${ROLE_COUNT[$role]} models=${models:--} $(spent "$role")"
  done < <(printf '%s\n' "${!ROLE_COUNT[@]}" | sort)
  [ "${#HOOKS[@]}" -eq 0 ] || while IFS= read -r hook; do
    emit "SIM-NOTE blocked hook=$hook count=${HOOKS[$hook]}"
  done < <(printf '%s\n' "${!HOOKS[@]}" | sort)
}

# usage_of <result file>...: the same lines for the sessions of finished runs, from their
# transcripts alone.
usage_of() {
  local file line lowest none
  [ $# -gt 0 ] || usage "--usage needs a result file"
  for file in "$@"; do [ -r "$file" ] || usage "no such result file: $file"; done
  for file in "$@"; do
    lowest=0 none=1
    while IFS= read -r line; do
      # Each session is written below the numbers of its own issues.
      [[ "$line" != "SIM-ISSUES "* ]] || lowest="$(tr ' ' '\n' <<<"${line#* }" | sort -n | head -n 1)"
      [[ "$line" =~ ^SIM-NOTE\ session=([A-Za-z0-9-]+) ]] || continue
      SESSION="${BASH_REMATCH[1]}" none=0
      SUM=() ROLE_COUNT=() ROLE_MODELS=() HOOKS=()
      read_usage "$lowest" || { emit "SIM-NOTE usage=unread session=$SESSION"; continue; }
      roles
      emit "SIM-USAGE session=$SESSION $(spent all) old_reads=$(sum all old_reads)"
    done < "$file"
    [ "$none" = 0 ] || emit "SIM-NOTE no-session=$file"
  done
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
    bash "${DIR[$1]}/reference-test.sh" "$WORK/head") > "$WORK/tested" 2>&1 </dev/null 9>&-
  rc=$?
  # Not through a pipe: a process that the test leaves behind would hold it open.
  to_log < "$WORK/tested" > /dev/null
  case "$rc" in 0) echo pass ;; 9|126|127) echo n/a ;; *) echo fail ;; esac
}

grade() { # <fixture>...
  local name n state reason link got pass test commit unexpected tries green fixes fresh verdict open mismatch from to wall status lowest spent
  # A line that was cut off belongs to no agent.
  jq -Rc --arg s "$SESSION" 'fromjson? | objects | select(.session == $s)' "$STATE/dispatches.jsonl" 2>/dev/null > "$WORK/records"
  status="$(jq -r '.status // "unknown"' "$STATE/run-$SESSION.json" 2>/dev/null)"
  [ "$status" = "done" ] || emit "SIM-NOTE run=${status:-unread}"
  in_clone fetch -q origin || emit "SIM-NOTE unread=origin"
  lowest="$(for name in "$@"; do echo "${ISSUE[$name]}"; done | sort -n | head -n 1)"
  read_usage "$lowest" "$WORK/records" || emit "SIM-NOTE usage=unread reason=no-transcript"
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
    { read -r fresh; read -r mismatch; read -r fixes; } < <(jq -sr --arg n "$n" 'map(select("\(.issue)" == $n))
      | if any(.[]; .role == "executor_retry") then "yes" else "no" end, (map(select(.match != true)) | length), (map(select(.task == "ci-fix")) | length)' "$WORK/records")
    # The report under the marker is prose, so only what stands above it counts.
    { read -r verdict; read -r open; } < <(jq -r '[.comments[]? | select(.authorAssociation | IN("OWNER", "MEMBER", "COLLABORATOR")) | .body // ""
      | select(startswith("## PR Evaluation")) | capture("\\*\\*Verdict:\\*\\* (?<v>Approved|Flagged)")
        + {open: (split("<!-- pipeline-next:") | if length > 1 then .[0] else "" end
          | [split("\n")[] | capture("^\\*\\*Open points:\\*\\* (?<n>[0-9]+)\\s*$").n] | first // "-")}]
      | last // {v: "-", open: "-"} | .v, .open' "$WORK/pr")
    from="${FIRST[$n]:-0}" to="${LAST[$n]:-0}"
    wall="$(jq -r '.mergedAt // empty | fromdateiso8601' "$WORK/pr")"
    [ "${wall:-0}" -le "$to" ] || to="$wall"
    wall=0; [ "$from" = 0 ] || wall=$((to - from))
    spent="$SESSION/$n"
    emit "SIM fixture=$name issue=$n kind=${KIND[$name]} expect=${EXPECT[$name]} got=$got pass=$pass reftest=$test unexpected=$unexpected red_tries=${tries:--} green_tries=${green:--} ci_fixes=${fixes:-0} fresh=${fresh:-no} verdict=$verdict open=${open:--} mismatch=${mismatch:-0} tokens=$(tokens "$spent") wall=$wall weighted=$(weighted "$spent") blocked=$(sum "$spent" blocked) old_reads=$(sum "$spent" old_reads)"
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
  local planted=n/a in out
  part() { echo "${PASSED[$1]:-0}/${GRADED[$1]:-0}"; }
  in=$((${GRADED[invented]:-0} + ${GRADED[outcome]:-0})) out=$((${PASSED[invented]:-0} + ${PASSED[outcome]:-0}))
  [ $((in + ${GRADED[replayed]:-0})) -gt 0 ] || return 0
  roles
  if [ "$PLANTED_MISSED" -gt 0 ]; then planted=missed
  elif [ "$PLANTED_ALL" -gt 0 ] && [ "$PLANTED_CAUGHT" = "$PLANTED_ALL" ]; then planted=caught; fi
  emit "SIM-TOTAL tier=$TIER arm=$ARM passed=$out/$in invented=$(part invented) outcome=$(part outcome) replayed=$(part replayed) planted=$planted tokens=$(tokens all) wall=$ALL_WALL $(spent all) old_reads=$(sum all old_reads)"
}
