#!/bin/bash
# _scrub-pipeline-env.sh — sourceable helper: `scrub_pipeline_env` unsets every
# EXPORTED PIPELINE_* var so tests spawned afterwards see the same env CI does
# (CI exports none). A host pipeline.config sourced under `set -a` (skill boot
# fence, _resolve-config.sh) otherwise leaks its values into every test.
#
# Kept: PIPELINE_TEST_* (the runner's own knobs — PARALLELISM, VERBOSE,
# LEAK_GUARD_REPO, ROOT_OVERRIDE, CMD), plus PIPELINE_PROJECT_ROOT and
# PIPELINE_USE_LOCAL_PLUGIN when PIPELINE_TEST_ROOT_OVERRIDE=1 (the runner's
# roots escape hatch). set -u-safe; silent; idempotent.

scrub_pipeline_env() {
  local _spe_v
  for _spe_v in $(compgen -e); do
    case "$_spe_v" in
      PIPELINE_TEST_*) continue ;;
      PIPELINE_PROJECT_ROOT|PIPELINE_USE_LOCAL_PLUGIN)
        [ "${PIPELINE_TEST_ROOT_OVERRIDE:-0}" = "1" ] && continue ;;
      PIPELINE_*) ;;
      *) continue ;;
    esac
    unset "$_spe_v"
  done
}
