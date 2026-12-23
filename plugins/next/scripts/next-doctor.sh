#!/bin/bash
# next-doctor.sh — read-only audit of a project's pipeline-next setup, behind
# /pipeline-next:doctor. The run also calls it with `--only ci` before it starts.
#
# Prints one line per check:
#   CHECK: <name> status=<ok|warn|fail> detail=<msg>
# A fail means a run cannot work here. A warn means it works, but worse.
#
# Usage: next-doctor.sh [--only <check>] [--help]
# Checks the main checkout, also when called from one of its worktrees.
# Writes nothing in the project and only reads from GitHub.
# Exit: 0 no check failed, 1 a check failed, 2 usage error.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

CHECKS=(config hook_config browser plugins ci verify_skill review_md claude_version git_version gh_version env_overrides)
# The oldest Claude Code version the plugin is written for.
MIN_CLAUDE="2.1.292"
# The oldest git that has `merge-tree --write-tree`, with which next-lock.sh looks at a
# locked file that the base branch changed.
MIN_GIT="2.38"
# The oldest gh with every option and field the scripts use: `gh pr merge
# --match-head-commit` (2.13), `gh pr checks --json` (2.50), and the fields
# closingIssuesReferences (2.72) and closedByPullRequestsReferences (2.73).
MIN_GH="2.73"
# The settings that the hooks read from pipeline.config with a reader of their own,
# hooks/_pipeline_config.py: every call to it in hooks/*.py. After each stands what the
# doctor reports when bash reads it otherwise, and the hook's default if the file lacks it.
HOOK_SETTINGS=(
  "PIPELINE_BASE_BRANCH fail main"
  "PIPELINE_RELEASE_BRANCH fail main"
  "PIPELINE_NEXT_BRANCH fail next"
  "PIPELINE_LOGS_ENABLED warn false"
  "PIPELINE_TEST_CMD warn"
  "PIPELINE_NEXT_CHECK_RETRY_MAX warn 3"
  "PIPELINE_PERMISSION_BRIDGE_TIMEOUT warn 840"
)
UNSET=$'\001'   # stands for a setting that the file lacks, which an empty one does not

usage() {
  echo "Usage: next-doctor.sh [--only <check>] [--help]"
  echo "Checks: ${CHECKS[*]}"
}

only=""
while [ $# -gt 0 ]; do
  case "$1" in
    --only)
      [ $# -ge 2 ] && [[ "$2" != *" "* && " ${CHECKS[*]} " == *" $2 "* ]] || { usage >&2; exit 2; }
      only="$2"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done

rc=0
# A detail can carry another program's error text, so fold it onto one line.
report() {
  local detail
  detail="$(printf '%s' "$3" | tr -s '\r\n\t ' ' ')"
  printf 'CHECK: %s status=%s detail=%s\n' "$1" "$2" "$detail"
  [ "$2" != fail ] || rc=1
}

# --- The project and its config, found and loaded as usage-gate.sh does ---------
root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  root="$(dirname "$common")"
fi
root="${root:-$PWD}"
cfg="$root/pipeline.config"

# An `exit` or `exec` in the file would end this script, and every other that loads it,
# without a word. So it is tried in a subshell first.
cfg_ends=""
if [ -f "$cfg" ] && [ "$(set +u -a
    # shellcheck disable=SC1090
    . "$cfg" >/dev/null 2>&1 </dev/null || true
    echo end)" != end ]; then
  cfg_ends=1
fi
# What bash reads for each of HOOK_SETTINGS from the file alone, so without the caller's
# values, and then "end". Taken before the file is loaded below: loading it a second time
# may give something else. Whatever else the file prints comes after "end" or not at all.
bash_reads=()
caller_next="${PIPELINE_NEXT_BRANCH:-}"
if [ -f "$cfg" ] && [ -z "$cfg_ends" ] && [ "${only:-hook_config}" = hook_config ]; then
  mapfile -d '' -t bash_reads < <(
    exec 2>/dev/null   # a `set -x` in the file would show the values
    unset "${HOOK_SETTINGS[@]%% *}"
    set +u -a
    # shellcheck disable=SC1090
    . "$cfg" >/dev/null 2>&1 </dev/null || true
    for name in "${HOOK_SETTINGS[@]%% *}"; do printf '%s\0' "${!name-$UNSET}"; done
    printf 'end\0')
fi
if [ -f "$cfg" ] && [ -z "$cfg_ends" ]; then
  # A PIPELINE_* variable that is already exported, even as empty, wins over the
  # file. `declare -px NAME` prints a re-runnable export of the caller's value.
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

# --- Checks ---------------------------------------------------------------------
check_config() {
  local key missing=()
  if [ ! -f "$cfg" ]; then
    report config fail "no pipeline.config in $root; run /pipeline-next:init"
    return
  fi
  # Bash stops loading at a syntax error, so later settings would silently be defaults.
  if ! bash -n "$cfg" 2>/dev/null; then
    report config fail "$cfg has a syntax error; run bash -n on it"
    return
  fi
  if [ -n "$cfg_ends" ]; then
    report config fail "$cfg ends the shell that reads it; take out the exit or exec"
    return
  fi
  for key in PIPELINE_REPO PIPELINE_BASE_BRANCH; do
    [ -n "${!key:-}" ] || missing+=("$key")
  done
  # The copied worktree scripts stop when one of these is unset. The two commands may
  # be empty: the project then has nothing to install or seed.
  for key in PIPELINE_WORKTREE_PREFIX PIPELINE_INSTALL_CMD PIPELINE_SEED_CMD; do
    [ -n "${!key+x}" ] || missing+=("$key")
  done
  if [ "${#missing[@]}" -gt 0 ]; then
    report config fail "not set in $cfg: ${missing[*]}"
  else
    report config ok "$cfg (repository $PIPELINE_REPO, base branch $PIPELINE_BASE_BRANCH)"
  fi
}

# shown <branch>: sets REPLY to it as a report shows it: up to the first character that ends
# a word for bash, because the hooks also take what follows on the line, and not too long.
shown() {
  local all="${1//$'\r'/\\r}"
  REPLY="${all%%[[:space:];&|]*}"; REPLY="${REPLY:0:80}"
  [ "$REPLY" = "$all" ] || REPLY+="..."
  REPLY="${REPLY:-nothing}"
}
check_hook_config() {
  local hooks="$SELF_DIR/../hooks" count="${#HOOK_SETTINGS[@]}" i key level default by_hooks by_bash
  local status=ok differ="" hook_reads=() -
  { set +xv; } 2>/dev/null   # the file may have turned them on, and they show the values
  if [ ! -f "$cfg" ] || [ -n "$cfg_ends" ] || ! bash -n "$cfg" 2>/dev/null; then
    report hook_config ok "not compared: bash cannot load pipeline.config, see the check config"
    return
  fi
  if [ "${bash_reads[count]-}" != end ]; then
    report hook_config warn "not compared: $cfg ends the shell that reads it when a setting is not set beforehand"
    return
  fi
  if ! type -P python3 >/dev/null; then
    report hook_config warn "not compared, and no hook works: python3 is not on the PATH"
    return
  fi
  # -I and -B: nothing from the caller's Python settings, and no compiled file written.
  mapfile -d '' -t hook_reads < <(python3 -IB -c '
import os, sys
sys.path.insert(0, sys.argv[1])
from _pipeline_config import read
values = [read(key, sys.argv[3], sys.argv[2]) for key in sys.argv[4:]] + ["end"]
sys.stdout.buffer.write(b"".join(os.fsencode(value) + b"\0" for value in values))
' "$hooks" "$root" "$UNSET" "${HOOK_SETTINGS[@]%% *}" 2>/dev/null </dev/null)
  if [ "${hook_reads[count]-}" != end ]; then
    report hook_config warn "not compared: python3 could not read $cfg with $hooks/_pipeline_config.py"
    return
  fi
  for i in "${!HOOK_SETTINGS[@]}"; do
    IFS=" " read -r key level default <<<"${HOOK_SETTINGS[i]}"
    by_hooks="${hook_reads[i]/#$UNSET/$default}" by_bash="${bash_reads[i]/#$UNSET/$default}"
    case "$key" in
      # The hooks take these two as they stand, also empty. For a script empty is the default.
      PIPELINE_BASE_BRANCH|PIPELINE_RELEASE_BRANCH) [ -n "$by_bash$by_hooks" ] || continue; by_bash="${by_bash:-$default}" ;;
      # Everything but true is off.
      PIPELINE_LOGS_ENABLED) [ "$by_hooks" = true ] || [ "$by_bash" = true ] || continue ;;&
      *) by_hooks="${by_hooks:-$default}" by_bash="${by_bash:-$default}" ;;
    esac
    [ "$by_hooks" != "$by_bash" ] || continue
    # A next branch that the hooks do not find in the file they take from the caller, as
    # the scripts do: it works for as long as the caller sets it.
    [ "$key" != PIPELINE_NEXT_BRANCH ] || [ -z "$caller_next" ] || [ -n "${hook_reads[i]/#$UNSET/}" ] || level=warn
    [ "$status" = fail ] || status="$level"
    differ+="${differ:+, }$key"
    # Only a branch is shown with its values: a test command can hold a password.
    [[ "$key" = *_BRANCH ]] || continue
    shown "$by_hooks"; differ+=" (hooks: $REPLY"
    shown "$by_bash"; differ+=", scripts: $REPLY)"
  done
  if [ "$status" = ok ]; then
    report hook_config ok "the hooks and the scripts read the same from $cfg"
  else
    report hook_config "$status" "the hooks read $cfg otherwise than the scripts: $differ; write KEY=\"value\" on one line of its own, once, without export and without a variable in the value"
  fi
}

check_browser() {
  local cmd="${PIPELINE_NEXT_BROWSER_TEST_CMD:-}"
  if [ "${PIPELINE_NEXT_BROWSER_SURFACE:-false}" != true ]; then
    report browser ok "no browser surface declared"
  elif [ -z "${cmd//[[:space:]]/}" ]; then
    report browser fail "PIPELINE_NEXT_BROWSER_SURFACE is true but PIPELINE_NEXT_BROWSER_TEST_CMD is empty"
  else
    report browser ok "browser tests run with: $cmd"
  fi
}

check_plugins() {
  local file merged='{}' next bad="" old new
  # Later files win per plugin, as in Claude Code.
  for file in "${HOME:-}/.claude/settings.json" "$root/.claude/settings.json" "$root/.claude/settings.local.json"; do
    [ -e "$file" ] || continue
    if next="$(jq -cs --argjson have "$merged" '
        if length == 1 and (.[0] | type) == "object" and ((.[0].enabledPlugins // {}) | type) == "object"
        then $have + (.[0].enabledPlugins // {}) else error("not a settings file") end' "$file" 2>/dev/null)"; then
      merged="$next"
    else
      bad="${bad:+$bad, }$file"
    fi
  done
  old="$(enabled_as pipeline "$merged")"
  new="$(enabled_as pipeline-next "$merged")"
  if [ -n "$old" ] && [ -n "$new" ]; then
    report plugins fail "both plugins are enabled ($old and $new); a project uses one${bad:+. Also not readable as settings: $bad}"
  elif [ -n "$bad" ]; then
    report plugins warn "not readable as settings, so its plugins are unknown: $bad"
  else
    report plugins ok "pipeline and pipeline-next are not both enabled"
  fi
}
# enabled_as <plugin> <enabledPlugins json>: its enabled entries, whatever the marketplace.
enabled_as() {
  jq -r --arg p "$1@" '[to_entries[] | select((.key | startswith($p)) and .value) | .key] | join(", ")' <<<"$2"
}

# gh_read <gh args>: prints the answer. On failure it records why in $gh_err, a file,
# because callers run it in a subshell. stderr stays apart: gh also prints notices there.
gh_read() {
  gh "$@" 2>"$gh_err.last" </dev/null && return 0
  cat "$gh_err.last" > "$gh_err"
  [ -s "$gh_err" ] || echo "gh failed without a message" > "$gh_err"
  return 1
}
check_ci() {
  local repo="${PIPELINE_REPO:-}" base="${PIPELINE_BASE_BRANCH:-}" tmp gh_err prs pr kind count sha what
  if [ -z "$repo" ] || [ -z "$base" ]; then
    report ci fail "could not be read: PIPELINE_REPO or PIPELINE_BASE_BRANCH is not set"
    return
  fi
  if ! tmp="$(mktemp -d)"; then
    report ci fail "could not be read: no temporary folder"
    return
  fi
  gh_err="$tmp/err"; : > "$gh_err"
  # gh lists by creation date, so take a long list and pick the last five by merge date.
  if prs="$(gh_read pr list --repo "$repo" --base "$base" --state merged --limit 100 \
      --json number,mergedAt --jq 'sort_by(.mergedAt) | reverse | .[:5] | .[].number')"; then
    if [ -n "$prs" ]; then
      what="none of the last five pull requests merged into $base has a check"
      for pr in $prs; do
        # The rollup holds both check runs and commit statuses.
        count="$(gh_read pr view "$pr" --repo "$repo" --json statusCheckRollup \
          --jq '(.statusCheckRollup // []) | length')" || continue
        [ "$count" = 0 ] || { what=""; break; }
      done
    else
      # A new project: nothing has merged yet, so look at the branch itself.
      what="no pull request has merged into $base and its head commit has no check"
      if sha="$(gh_read api "repos/$repo/git/ref/heads/$base" --jq .object.sha)"; then
        for kind in check-runs status; do
          count="$(gh_read api "repos/$repo/commits/$sha/$kind" --jq .total_count)" || continue
          [ "$count" = 0 ] || { what=""; break; }
        done
      fi
    fi
  fi
  # One check found settles it. Otherwise a failed read means we do not know.
  if [ -z "${what-unread}" ]; then
    report ci ok "checks run on $base"
  elif [ -s "$gh_err" ]; then
    report ci fail "the checks on $base could not be read: $(cat "$gh_err")"
  else
    report ci fail "$what; add CI that runs on pull requests to $base"
  fi
  rm -rf "$tmp"
}

check_verify_skill() {
  if [ -f "$root/.claude/skills/verify/SKILL.md" ]; then
    report verify_skill ok "the project has a verify skill"
  else
    report verify_skill warn "no .claude/skills/verify/SKILL.md; run the built-in /verify in the main checkout and commit the skill it records"
  fi
}

check_review_md() {
  if [ -f "$root/REVIEW.md" ]; then
    report review_md ok "the project has a REVIEW.md"
  else
    report review_md warn "no REVIEW.md; add one with the project's review rules"
  fi
}

# older <version> <minimum>: whether the first is lower, compared number by number.
older() {
  local i have min
  IFS=. read -r -a have <<<"$1"; IFS=. read -r -a min <<<"$2"
  for i in "${!min[@]}"; do
    # 10# keeps a part with a leading zero from being read as octal.
    (( 10#${have[i]:-0} == 10#${min[i]} )) || { (( 10#${have[i]:-0} < 10#${min[i]} )); return; }
  done
  return 1
}
check_claude_version() {
  local out
  if ! out="$(claude --version 2>/dev/null </dev/null)" || ! [[ "$out" =~ ([0-9]+)\.([0-9]+)\.([0-9]+) ]]; then
    report claude_version warn "claude --version could not be read; $MIN_CLAUDE or later is needed"
    return
  fi
  out="${BASH_REMATCH[0]}"
  if older "$out" "$MIN_CLAUDE"; then
    report claude_version warn "Claude Code $out is older than $MIN_CLAUDE; update it"
  else
    report claude_version ok "Claude Code $out"
  fi
}

check_git_version() {
  local out
  out="$(git --version 2>/dev/null)"
  if ! [[ "$out" =~ [0-9]+\.[0-9]+ ]]; then
    report git_version warn "git --version could not be read; $MIN_GIT or later is needed"
    return
  fi
  out="${BASH_REMATCH[0]}"
  if older "$out" "$MIN_GIT"; then
    report git_version warn "git $out is older than $MIN_GIT; an issue is parked when the base branch changes one of its locked files"
  else
    report git_version ok "git $out"
  fi
}

check_gh_version() {
  local out
  out="$(gh --version 2>/dev/null </dev/null)"
  if ! [[ "$out" =~ [0-9]+\.[0-9]+ ]]; then
    report gh_version warn "gh --version could not be read; $MIN_GH or later is needed"
    return
  fi
  out="${BASH_REMATCH[0]}"
  if older "$out" "$MIN_GH"; then
    report gh_version warn "gh $out is older than $MIN_GH: below 2.13 no pull request merges, below 2.50 the state of CI is not read, below 2.73 an issue's pull request may not be found; update it"
  else
    report gh_version ok "gh $out"
  fi
}

check_env_overrides() {
  local name set_names=()
  for name in CLAUDE_CODE_EFFORT_LEVEL CLAUDE_CODE_SUBAGENT_MODEL CLAUDE_CODE_SUBAGENT_MODEL_FORCE; do
    [ -z "${!name:-}" ] || set_names+=("$name")
  done
  if [ "${#set_names[@]}" -gt 0 ]; then
    report env_overrides warn "set, and override the model or effort of each dispatch: ${set_names[*]}"
  else
    report env_overrides ok "no variable overrides the model or effort of a dispatch"
  fi
}

for name in "${CHECKS[@]}"; do
  [ -n "$only" ] && [ "$only" != "$name" ] || "check_$name"
done
exit "$rc"
