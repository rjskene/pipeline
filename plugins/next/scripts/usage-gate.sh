#!/bin/bash
# usage-gate.sh — pipeline-next's usage gate: load the project's pipeline.config,
# then run the copied gate (_usage-gate-core.sh) with the same arguments.
#
# The core reads its switches and threshold from the environment only, and its
# callers (next-step.sh and the resume cron's prompt) run it with no config
# loaded, so a muted window would still halt the run. This wrapper is the one
# place that loads the config. A variable already set in the environment, even to
# the empty string, wins over the file.
#
# Prints the core's one line and exits as the core does (always 0). With no
# config found the core runs on its defaults.
set -uo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# The main checkout, also when called from one of its worktrees.
root="${PIPELINE_PROJECT_ROOT:-}"
if [ -z "$root" ] && common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
  root="$(dirname "$common")"
fi
cfg="${root:-$PWD}/pipeline.config"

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

exec bash "$SELF_DIR/_usage-gate-core.sh" "$@"
