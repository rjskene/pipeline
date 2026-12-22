#!/bin/bash
# check-cross-cutting-guards.sh — replaces the root script of the same name, which
# runs this repository's own lint and tests. The copied pr-eval-preflight.sh calls
# it by name; a project has no such guards, and preflight runs
# check-branch-cruft.sh separately. Project-wide guards belong in the project's CI.
echo "check-cross-cutting-guards: ok (none in pipeline-next)"
exit 0
