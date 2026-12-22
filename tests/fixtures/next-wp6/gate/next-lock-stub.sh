#!/bin/bash
# Stands in for next-lock.sh. Logs its folder and arguments, then answers for issue N
# from $GATE_CASE/lock-<N>: the exit code on line 1, the output below it.
printf '%s|%s\n' "$PWD" "$*" >> "$GATE_CASE/lock.log"
echo "a reason on stderr" >&2
tail -n +2 "$GATE_CASE/lock-$2"
exit "$(head -n 1 "$GATE_CASE/lock-$2")"
