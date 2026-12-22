#!/bin/bash
# test-next-check — next-check.sh, next-verify-executor.sh, the executor agent and the
# next-on-agent-stop.py hook, in a scratch project with a stubbed `gh` (WP5 cases 1 to 7).
# The cases are in tests/fixtures/next-wp5/cases-{check,verify,executor,stop}.sh.
#
# They run a temp copy of the plugin, because next-lock.sh is a stub there. One case runs
# the shipped next-lock.sh.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
FIX="$REPO_ROOT/tests/fixtures/next-wp5"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
source "$REPO_ROOT/tests/_lib/next-gh.sh"
T="$(mktemp -d)"; T="$(cd "$T" && pwd -P)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home"; mkdir -p "$HOME"
PLUG="$T/plugin copy"; cp -a "$NEXT" "$PLUG"
cp "$FIX/next-lock-stub.sh" "$PLUG/scripts/next-lock.sh"

# ck_project <name>: sets D (case folder), P (project), W (issue 7's worktree) and STATE.
# The worktree has two locked tests that pass, committed and pushed; the config runs a
# locked file with $D/run.sh.
ck_project() {
  D="$T/$1"; P="$D/project"; W="$P/.claude/worktrees/wt-7-x"; STATE="$P/.claude/scratch/pipeline-next"
  next_repo "$D"; next_gh_stub "$D"
  printf '%s\n' /pipeline.config .claude/worktrees/ .claude/scratch/ > "$P/.gitignore"
  git -C "$P" add .gitignore && git -C "$P" commit -qm "chore: ignore" && git -C "$P" push -q origin staging
  git -C "$P" worktree add -q "$W" -b feature/x
  mkdir -p "$W/tests"
  echo 'exit 0' > "$W/tests/a one.sh"; echo 'exit 0' > "$W/tests/b.sh"
  ck_commit "test: acceptance"; git -C "$W" push -q -u origin feature/x 2>/dev/null
  mkdir -p "$D/lock"; printf '%s\n' 'tests/a one.sh' tests/b.sh > "$D/lock/files"
  # The runner logs `<folder>|<argument count>|<arguments>` and runs its first argument.
  printf '#!/bin/bash\nprintf "%%s|%%s|%%s\\n" "$PWD" "$#" "$*" >> %q\n[ $# -eq 0 ] || bash "$1"\n' "$D/ran" > "$D/run.sh"
  : > "$D/ran"
  ck_config "PIPELINE_TEST_CMD='bash \"$D/run.sh\"'"
}
ck_commit() { git -C "$W" add -A && git -C "$W" commit -qm "$1"; }
ck_head() { git -C "$W" rev-parse HEAD; }
# ck_config <line>...: the main checkout's config.
ck_config() {
  printf '%s\n' 'PIPELINE_REPO="acme/app"' 'PIPELINE_BASE_BRANCH="staging"' \
    'PIPELINE_WORKTREE_PREFIX="wt"' "$@" > "$P/pipeline.config"
}
# ck_env <command...>: run it from the case folder with a clean environment.
ck_env() {
  (cd "${CK_CWD:-$D}" && env -i PATH="$D/bin:$PATH" HOME="$HOME" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null \
    STUB_LOCK="$D/lock" "$@")
}
# ck_run [VAR=value...]: next-check.sh on issue 7; sets OUT, RC, LOG and TOOK (seconds).
ck_run() {
  local from=$SECONDS
  : > "$D/ran"
  OUT="$(ck_env "$@" bash "$PLUG/scripts/next-check.sh" 7 "$W" 2>"$D/err")"; RC=$?
  LOG="${OUT##* log=}"; TOOK=$((SECONDS - from))
}
ck_receipt() { jq -r "$1" "$STATE/check-7.json" 2>/dev/null; }
ck_ran() { wc -l < "$D/ran"; }

for part in check verify executor stop; do
  next_has "$FIX/cases-$part.sh" && source "$FIX/cases-$part.sh"
done
next_done
