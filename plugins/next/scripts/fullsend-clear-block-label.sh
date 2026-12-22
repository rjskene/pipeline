#!/bin/bash
# fullsend-clear-block-label.sh — nothing to undo here. The copied merge loop calls this
# script before the gate, to take back a label that the current plugin's loop sets on a
# blocked pull request. This plugin's fullsend-block-merge.sh sets none.
#
# Usage: fullsend-clear-block-label.sh <N>...
#
# Prints one line per issue and reads nothing from GitHub:
#   CLEAR: issue=#<N> pr=#none label=absent reason=none
# Exit 0 always.
for issue in "$@"; do echo "CLEAR: issue=#$issue pr=#none label=absent reason=none"; done
exit 0
