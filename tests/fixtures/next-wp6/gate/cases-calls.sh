# cases-calls.sh — how the gate function behaves in the shell that sources it.
# Sourced by tests/test-next-gate.sh.

gate_project calls
# Without $( ): a core sourced into this shell would answer the second call by itself.
shell 'set -uo pipefail; source "$S/auto-merge-gate.sh"
  auto_merge_should_fire 7 70
  printf "%s\n" 1 "LOCK=mismatch issue=#7 files=a" > "$GATE_CASE/lock-7"
  auto_merge_should_fire 7 70'
next_check - "the gate function called twice checks twice" \
  '[ "$(xargs <<<"$OUT")" = "green block-lock-mismatch" ] && [ "$(wc -l < "$D/lock.log")" -eq 2 ] && [ "$(wc -l < "$D/core.log")" -eq 1 ]'
lock 7 0 "LOCK=ok issue=#7 files=none"

# BASH_*, FUNCNAME, _ and the like change by themselves.
config 'PIPELINE_NEXT_LOCK_PATHS="x"' 'LEAKED=1'
shell 'set -uo pipefail
  state() { compgen -v | grep -vE "^(BASH_.*|FUNCNAME|PIPESTATUS|_|before|after)$"; compgen -A function; set +o; shopt; trap -p; pwd; }
  before="$(state)"; source "$S/auto-merge-gate.sh"; auto_merge_should_fire 7 70 >/dev/null; after="$(state)"
  diff <(echo "$before") <(echo "$after")'
next_check - "the caller gets one new function, and no variable, option, trap or folder" \
  '[ "$(grep "^[<>]" <<<"$OUT")" = "> auto_merge_should_fire" ] || { echo "    $OUT"; false; }'
config

shell 'set -euo pipefail; shopt -s inherit_errexit; source "$S/auto-merge-gate.sh"; X=$(auto_merge_should_fire 7 70); echo "$X"'
next_check - "green for a caller with set -e" 'core green 0'
lock 7 1 "LOCK=mismatch issue=#7 files=a"
shell 'set -euo pipefail; shopt -s inherit_errexit; source "$S/auto-merge-gate.sh"; rc=0; X=$(auto_merge_should_fire 7 70) || rc=$?; echo "$X"; exit $rc'
next_check - "a block for a caller with set -e" 'blocked block-lock-mismatch'
shell 'bash "$S/auto-merge-gate.sh" 7 70'
next_check - "run as a script, a block is its exit status" 'blocked block-lock-mismatch'
lock 7 0 "LOCK=ok issue=#7 files=none"
shell 'bash "$S/auto-merge-gate.sh" 7 70'
next_check - "run as a script" 'core green 0'

shell PIPELINE_PROJECT_ROOT="$P" 'cd "$S" && source ./auto-merge-gate.sh && auto_merge_should_fire 7 70'
next_check - "sourced by a relative path, outside the project" 'core green 0'
CWD="$W" gate; next_check - "called from the issue's worktree" 'core green 0'
CWD="$T" gate; next_check - "outside any project: block-lock-error" 'blocked block-lock-error'

sed -i /BASE_BRANCH/d "$P/pipeline.config"
gate; next_check - "the core's own error is passed on: status 2 and no token" 'core "" 2'
config
mv "$S/_auto-merge-gate-core.sh" "$T/core"
gate; next_check - "the core is missing: block-lock-error" 'blocked block-lock-error'
mv "$T/core" "$S/_auto-merge-gate-core.sh"
