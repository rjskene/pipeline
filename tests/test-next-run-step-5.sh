#!/bin/bash
# test-next-run-step-5 — a fifth of the step part of test-next-run.sh, for the time limit of the suite
STEP_SLICE=5/5 exec bash "$(dirname "$0")/test-next-run.sh" step
