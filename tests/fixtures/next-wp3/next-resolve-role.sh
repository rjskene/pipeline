#!/bin/bash
# Stands in for the plugin's next-resolve-role.sh (WP2): the line of the spec's 6.9.
[ "$*" = REPRO ] || { echo "stub resolver: unexpected arguments: $*" >&2; exit 2; }
echo "ROLE=REPRO ISSUE= MODEL=sonnet EFFORT=xhigh REASON=user SOURCE_MODEL=user SOURCE_EFFORT=user FLOOR=n/a"
