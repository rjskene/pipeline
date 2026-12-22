#!/bin/bash
# test-next-run-step — the step part of test-next-run.sh, on its own for the suite's time limit
exec bash "$(dirname "$0")/test-next-run.sh" step
