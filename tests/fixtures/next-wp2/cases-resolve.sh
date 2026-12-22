# cases-resolve.sh — next-resolve-role.sh (WP2 cases 1 to 5). Sourced by
# tests/test-next-roles.sh, which provides T, P, NEXT, run and the helpers.
# In the stubbed gh, issue 7 matches the security keywords, 8 does not, 9 cannot be read.
RESOLVE="$NEXT/scripts/next-resolve-role.sh"
ALL_ROLES="AUTHOR REPRO ORCHESTRATOR ACCEPTANCE EXECUTOR EXECUTOR_RETRY PR_EVAL SEARCH"
FABLE_ROLES="AUTHOR ACCEPTANCE EXECUTOR_RETRY PR_EVAL"
R=PIPELINE_NEXT

res_gh() {
  next_gh_reset "$T"
  next_gh_rule "$T" 'issue view 7 --repo acme/app *' 0 '{"title":"Rotate the signing key","body":"Users must authenticate again.","labels":[{"name":"ready"}]}'
  next_gh_rule "$T" 'issue view 8 --repo acme/app *' 0 '{"title":"Fix the author list","body":"Sort by name.","labels":[{"name":"ready"}]}'
  next_gh_rule "$T" 'issue view 9 --repo acme/app *' 1 'HTTP 502: bad gateway'
}
# config <line>...: the project's pipeline.config.
config() { printf '%s\n' 'PIPELINE_REPO="acme/app"' "$@" > "$P/pipeline.config"; }
# role <ROLE> [<issue>] [VAR=value...]: one resolve.
role() {
  local args=("$1"); shift
  case "${1:-}" in [0-9]*) args+=("$1"); shift ;; esac
  run "$RESOLVE" "$@" -- "${args[@]}"
}
# is <fields>: the last run printed exactly one line that holds these fields, and exited 0.
is() { [ $RC -eq 0 ] && [ "$(wc -l <<<"$OUT")" -eq 1 ] && [[ " $OUT " == *" $* "* ]]; }
# refused <text>: the last run failed, resolved nothing and named <text> on stderr.
refused() { [ $RC -eq 1 ] && [ -z "$OUT" ] && [[ "$ERR" == *"$1"* ]]; }
# all_are <issue or -> <fields> <role>...: the same for several roles.
all_are() {
  local n="$1" want="$2" one; shift 2; [ "$n" != - ] || n=""
  for one in "$@"; do
    role "$one" $n "${ENVS[@]}"
    is "$want" || { echo "    $one: $OUT $ERR"; return 1; }
  done
}
ENVS=()

echo "== next-resolve-role.sh"
res_gh; config

# --- 1: no settings
WANT="AUTHOR fable high
REPRO opus high
ORCHESTRATOR opus medium
ACCEPTANCE fable high
EXECUTOR opus high
EXECUTOR_RETRY fable high
PR_EVAL fable high
SEARCH haiku low"
defaults_ok() {
  local r m e f
  while read -r r m e; do
    f=n/a; [ "$r" != PR_EVAL ] || f=ok
    role "$r" $1
    [ $RC -eq 0 ] && [ -z "$ERR" ] && [ "$OUT" = "ROLE=$r ISSUE=${1:--} MODEL=$m EFFORT=$e REASON=default SOURCE_MODEL=default SOURCE_EFFORT=default FLOOR=$f" ] \
      || { echo "    $r: $OUT $ERR"; return 1; }
  done <<<"$WANT"
}
next_check WP2-1a "with no settings every role has the model and effort of the spec's table, on the one line" 'defaults_ok ""'
next_check WP2-1b "the same for an issue that does not match" 'defaults_ok 8'
declared_ok() {
  local r m e
  while read -r r m e; do
    grep -qE "^# ${R}_${r}_MODEL=\"claude-$m-[0-9-]+\"$" "$NEXT/pipeline.config.example" \
      && grep -qx "# ${R}_${r}_EFFORT=\"$e\"" "$NEXT/pipeline.config.example" || { echo "    $r"; return 1; }
  done <<<"$WANT"
}
next_check - "these are the defaults that the config example shows" declared_ok
rm "$P/pipeline.config"; role EXECUTOR
next_check - "without a pipeline.config the defaults hold" 'is ROLE=EXECUTOR ISSUE=- MODEL=opus EFFORT=high'
config

# --- 2: the keyword fallback
next_check WP2-2a "on a matching issue each role on Fable by default moves to opus at xhigh, REASON=keyword" \
  'all_are 7 "MODEL=opus EFFORT=xhigh REASON=keyword SOURCE_MODEL=default SOURCE_EFFORT=default" $FABLE_ROLES'
next_check WP2-2b "the other roles stay as they are on that issue" \
  'all_are 7 "REASON=default SOURCE_MODEL=default SOURCE_EFFORT=default FLOOR=n/a" REPRO ORCHESTRATOR EXECUTOR SEARCH && role SEARCH 7 && is MODEL=haiku EFFORT=low'
ENVS=(${R}_KEYWORD_FALLBACK=false)
next_check WP2-2c "with the fallback off they stay on Fable" 'all_are 7 "MODEL=fable EFFORT=high REASON=default" $FABLE_ROLES'
ENVS=(${R}_KEYWORD_FALLBACK_MODEL=sonnet ${R}_KEYWORD_FALLBACK_EFFORT=medium)
next_check - "the fallback's own model and effort settings are used" \
  'all_are 7 "MODEL=sonnet EFFORT=medium REASON=keyword SOURCE_MODEL=default SOURCE_EFFORT=default" ACCEPTANCE AUTHOR'
ENVS=()

# unread <warning text>: the last run went to the fallback and said why.
unread() { is MODEL=opus EFFORT=xhigh REASON=keyword-unread && [[ "$ERR" == *"warning: issue #9 "*"$1"* ]]; }
role ACCEPTANCE 9
next_check - "a gh failure is shown and goes to the fallback, not to Fable" 'unread "HTTP 502: bad gateway"'
next_gh_rule "$T" 'issue view 9 *' 0 ''; role ACCEPTANCE 9
next_check - "an empty answer from gh: the same" 'unread "gh returned no issue"'
role ACCEPTANCE 9 PIPELINE_REPO=
next_check - "no repository to ask: the same" 'unread "PIPELINE_REPO is not set"'
mkdir -p "$T/lame"; cp "$RESOLVE" "$NEXT/scripts/_effort.sh" "$T/lame/"
run "$T/lame/next-resolve-role.sh" -- ACCEPTANCE 9
next_check - "the matcher file is gone: the same" 'unread "matcher did not load"'
echo "HIGH_UNCERTAINTY_RE='('" > "$T/lame/_high-uncertainty-match.sh"; next_gh_rule "$T" 'issue view 9 *' 0 '{"title":"x","body":"","labels":[]}'
run "$T/lame/next-resolve-role.sh" -- ACCEPTANCE 9
next_check - "the matcher's pattern is broken: the same" 'unread "keyword match failed"'
res_gh; role EXECUTOR 9
next_check - "a role that the rule cannot change does not ask gh" 'is MODEL=opus && [ -z "$ERR" ] && [ ! -s "$T/gh.log" ]'

# --- 3: user settings
next_check WP2-3a "a model and effort the user set are returned unchanged, for every role" \
  '(for r in $ALL_ROLES; do ENVS=(${R}_${r}_MODEL=sonnet ${R}_${r}_EFFORT=medium ${R}_GATE_FLOOR=false)
     all_are - "MODEL=sonnet EFFORT=medium REASON=user SOURCE_MODEL=user SOURCE_EFFORT=user" $r || exit 1; done)'
next_check WP2-3b "also on a matching issue, and also when the user set Fable" \
  '(for r in $ALL_ROLES; do ENVS=(${R}_${r}_MODEL=fable ${R}_${r}_EFFORT=low)
     all_are 7 "MODEL=fable EFFORT=low REASON=user SOURCE_MODEL=user SOURCE_EFFORT=user" $r || exit 1; done)'
ENVS=()
role ACCEPTANCE 7 ${R}_ACCEPTANCE_MODEL=sonnet
next_check WP2-3c "only the model set, on a matching issue: the role's default effort, not the fallback's" \
  'is MODEL=sonnet EFFORT=high REASON=user SOURCE_MODEL=user SOURCE_EFFORT=default'
role ACCEPTANCE 7 ${R}_ACCEPTANCE_EFFORT=low
next_check WP2-3d "only the effort set, on a matching issue: the model leaves Fable, the effort stays" \
  'is MODEL=opus EFFORT=low REASON=keyword SOURCE_MODEL=default SOURCE_EFFORT=user'
role ACCEPTANCE ${R}_ACCEPTANCE_EFFORT=low
next_check - "only the effort set, no issue: the default model" \
  'is MODEL=fable EFFORT=low REASON=default SOURCE_MODEL=default SOURCE_EFFORT=user'

config "${R}_EXECUTOR_MODEL=sonnet" "${R}_EXECUTOR_EFFORT=low"
role EXECUTOR
next_check - "settings are read from the project's pipeline.config" 'is MODEL=sonnet EFFORT=low REASON=user'
git -C "$P" worktree add -q "$T/wt" 2>/dev/null; echo "${R}_EXECUTOR_MODEL=haiku" > "$T/wt/pipeline.config"
RUN_CWD="$T/wt" role EXECUTOR
next_check - "from a worktree, the main checkout's config is read, not the worktree's" 'is MODEL=sonnet EFFORT=low'
role EXECUTOR ${R}_EXECUTOR_MODEL=haiku ${R}_EXECUTOR_EFFORT=
next_check - "a value in the environment wins, and an empty one means the default" \
  'is MODEL=haiku EFFORT=high REASON=user SOURCE_MODEL=user SOURCE_EFFORT=default'
config

# full_ids_ok: <id>=<alias>; the id is mapped, with one line on stderr.
full_ids_ok() {
  local pair
  for pair in claude-opus-5-6=opus claude-fable-5-2=fable claude-haiku-5-5=haiku claude-3-5-sonnet-20241022=sonnet \
      us.anthropic.claude-opus-5-5-v1:0=opus 'claude-sonnet-5-5[1m]=sonnet'; do
    role REPRO "${R}_REPRO_MODEL=${pair%=*}"
    is "MODEL=${pair##*=} EFFORT=high REASON=user SOURCE_MODEL=user" && [ "$(wc -l <<<"$ERR")" -eq 1 ] \
      && [[ "$ERR" == *"${R}_REPRO_MODEL=${pair%=*}: a dispatch takes only the alias"* ]] || { echo "    $pair: $OUT $ERR"; return 1; }
  done
  role ACCEPTANCE 7 ${R}_KEYWORD_FALLBACK_MODEL=claude-sonnet-5-5
  is MODEL=sonnet EFFORT=xhigh REASON=keyword && [[ "$ERR" == *"KEYWORD_FALLBACK_MODEL=claude-sonnet-5-5: "* ]]
}
next_check - "a full model id in a role setting never reaches MODEL=" full_ids_ok
bad_models() {
  local value
  for value in gpt-5 claude-instant-1 claude-opus-sonnet-5 opusplan inherit Opus 'opus[1m]' my-opus-5 'claude-opus 5' ' ' '*'; do
    role REPRO "${R}_REPRO_MODEL=$value"
    refused "error: ${R}_REPRO_MODEL=" || { echo "    $value: $OUT $ERR"; return 1; }
  done
}
next_check - "any other model is an error that names the setting, and nothing is resolved" bad_models
next_check - "so is an effort that is not low, medium, high or xhigh" \
  '(for v in max High 3 " "; do role REPRO "${R}_REPRO_EFFORT=$v"; refused "error: ${R}_REPRO_EFFORT=" || exit 1; done)'
next_check - "so is a bad fallback model, fallback effort or switch" \
  '(for n in KEYWORD_FALLBACK_MODEL KEYWORD_FALLBACK_EFFORT KEYWORD_FALLBACK GATE_FLOOR; do
     role ACCEPTANCE 7 ${R}_$n=nope; refused "error: ${R}_$n=nope" || exit 1; done)'

# --- 4: the gate floor
role PR_EVAL ${R}_PR_EVAL_MODEL=sonnet
next_check WP2-4a "a PR_EVAL model the user set below the executor's is unchanged, FLOOR=violated" \
  'is MODEL=sonnet EFFORT=high REASON=user SOURCE_MODEL=user SOURCE_EFFORT=default FLOOR=violated'
# As shipped, a default PR_EVAL is on Fable, the highest tier, or set by the fallback. So
# the raise is tested on a copy with a lower default.
mkdir -p "$T/low"; cp "$NEXT"/scripts/_*.sh "$T/low/"
sed 's/\[PR_EVAL\]=fable/[PR_EVAL]=sonnet/' "$RESOLVE" > "$T/low/next-resolve-role.sh"
low() { run "$T/low/next-resolve-role.sh" "$@" -- PR_EVAL 8; }
low ${R}_EXECUTOR_RETRY_MODEL=haiku
next_check WP2-4b "a default PR_EVAL model below the executor's is raised to it, REASON=floor" \
  'is MODEL=opus EFFORT=high REASON=floor SOURCE_MODEL=default SOURCE_EFFORT=default FLOOR=ok'
low
next_check - "PR_EVAL is compared with the higher of EXECUTOR and EXECUTOR_RETRY" 'is MODEL=fable EFFORT=high REASON=floor'
low ${R}_GATE_FLOOR=false
next_check - "with the floor off nothing is raised" 'is MODEL=sonnet EFFORT=high REASON=default SOURCE_MODEL=default SOURCE_EFFORT=default FLOOR=n/a'
role PR_EVAL ${R}_PR_EVAL_MODEL=opus ${R}_EXECUTOR_RETRY_MODEL=opus
next_check - "PR_EVAL level with both executors is ok" 'is MODEL=opus EFFORT=high REASON=user SOURCE_MODEL=user SOURCE_EFFORT=default FLOOR=ok'
role PR_EVAL ${R}_PR_EVAL_MODEL=opus
next_check - "PR_EVAL below EXECUTOR_RETRY alone is violated" 'is MODEL=opus && is FLOOR=violated'
role PR_EVAL ${R}_PR_EVAL_MODEL=haiku ${R}_GATE_FLOOR=false
next_check - "with the floor off nothing is flagged" 'is MODEL=haiku && is FLOOR=n/a'
role PR_EVAL 7
next_check - "on a matching issue PR_EVAL and both executors are level" 'is MODEL=opus EFFORT=xhigh REASON=keyword && is FLOOR=ok'
role PR_EVAL 7 ${R}_EXECUTOR_MODEL=fable
next_check WP2-4c "a PR_EVAL model that the fallback lowered below the executor's is neither raised again nor a violation" 'is MODEL=opus EFFORT=xhigh REASON=keyword && is FLOOR=n/a'
role PR_EVAL 7 ${R}_KEYWORD_FALLBACK_MODEL=sonnet
next_check - "a fallback model the user set below the executor's is unchanged and flagged" 'is MODEL=sonnet EFFORT=xhigh REASON=keyword && is FLOOR=violated'
role PR_EVAL ${R}_EXECUTOR_MODEL=nope
next_check - "a bad executor model stops PR_EVAL too: the floor cannot be checked" 'refused "error: ${R}_EXECUTOR_MODEL=nope"'

# --- 5: the table
# table_ok <issue or ""> [VAR=value...]: each row equals the role's own line, and a cell has
# a `*` exactly when its source is the user.
table_ok() {
  local n="$1" table r m e why f want; shift
  run "$RESOLVE" "$@" -- --table $n; table="$OUT"
  [ $RC -eq 0 ] || return 1
  for r in $ALL_ROLES; do
    role "$r" $n "$@"
    want="$(sed -E 's/.* MODEL=([^ ]+) EFFORT=([^ ]+) REASON=([^ ]+) SOURCE_MODEL=([^ ]+) SOURCE_EFFORT=([^ ]+) FLOOR=(.*)/\1:\4 \2:\5 \3 \6/; s/:default//g; s/:user/*/g' <<<"$OUT")"
    read -r _ m e why f <<<"$(grep "^$r " <<<"$table")"
    [ "$m $e $why $f" = "$want" ] || { echo "    $r: table '$m $e $why $f', role '$want'"; return 1; }
  done
  OUT="$table"
}
MIXED=(${R}_EXECUTOR_MODEL=sonnet ${R}_PR_EVAL_MODEL=claude-haiku-5-5 ${R}_PR_EVAL_EFFORT=xhigh ${R}_ACCEPTANCE_EFFORT=low)
next_check WP2-5a "every cell of --table equals the single-role output, with no settings and with some" \
  'table_ok "" && ! grep -q "[a-z]\\*" <<<"$OUT" && table_ok "" "${MIXED[@]}"'
next_check WP2-5b "the same for a matching issue, one that does not match and one that cannot be read" \
  'table_ok 7 "${MIXED[@]}" && table_ok 8 "${MIXED[@]}" && table_ok 9'
run "$RESOLVE" "${MIXED[@]}" -- --table
next_check WP2-5c "cells the user set are marked, and only those" \
  '[ "$(grep -oE "^[A-Z_]+ |[a-z]+\\*" <<<"$OUT" | tr -d "\n")" = "ROLE AUTHOR REPRO ORCHESTRATOR ACCEPTANCE low*EXECUTOR sonnet*EXECUTOR_RETRY PR_EVAL haiku*xhigh*SEARCH " ]'
next_check - "a broken floor is spelled out under the table" \
  'grep -q "^Gate floor violated: PR_EVAL on haiku is below EXECUTOR_RETRY on fable" <<<"$OUT"'
# crooked: the rows in which a cell does not begin where its heading does.
crooked() {
  grep -E "^(ROLE|$(tr " " "|" <<<"$ALL_ROLES")) " <<<"$OUT" | awk '
    NR == 1 { for (i = 2; i <= NF; i++) at[i] = index($0, " " $i) + 1; n = NF }
    { for (i = 2; i <= n; i++) if (substr($0, at[i] - 1, 1) != " " || substr($0, at[i], 1) == " ") { print; next } }
    END { if (NR != 9) print NR " rows" }'
}
next_check - "no line is wider than a terminal, and the columns line up" '[ "$(wc -L <<<"$OUT")" -le 100 ] && [ -z "$(crooked)" ]'
res_gh; run "$RESOLVE" -- --table 7
next_check - "the table reads the issue once" '[ "$(wc -l < "$T/gh.log")" -eq 1 ]'
run "$RESOLVE" ${R}_AUTHOR_MODEL=nope ${R}_SEARCH_EFFORT=max ${R}_KEYWORD_FALLBACK_EFFORT=max -- --table
next_check - "bad settings: no table, and every one of them is named" \
  'refused "${R}_AUTHOR_MODEL=nope" && refused "${R}_SEARCH_EFFORT=max" && refused "${R}_KEYWORD_FALLBACK_EFFORT=max"'

usage_ok() {
  local args
  for args in "" "NOPE" "executor" "EXECUTOR x" "EXECUTOR 0" "EXECUTOR 7 8" "--table x"; do
    run "$RESOLVE" -- $args
    [ $RC -eq 2 ] && [ -z "$OUT" ] && [[ "$ERR" == Usage:* ]] || { echo "    '$args': $RC $OUT"; return 1; }
  done
}
next_check - "an unknown role, a bad issue number or no argument is a usage error" usage_ok
