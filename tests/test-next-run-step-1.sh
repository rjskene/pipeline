#!/bin/bash
# test-next-run-step-1 — a quarter of the step part of test-next-run.sh, for the time limit of the suite
STEP_SLICE=1/4 exec bash "$(dirname "$0")/test-next-run.sh" step
