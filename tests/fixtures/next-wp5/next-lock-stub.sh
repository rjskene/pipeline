#!/bin/bash
# next-lock-stub.sh — stands in for next-lock.sh (WP4) in a temp copy of the plugin.
# Answers from files under $STUB_LOCK: `verify` holds the LOCK= token (default ok) and
# `files` the locked acceptance files. Every call is logged with its folder, and each
# mode fails when the call is not the one the build plan fixes in 2.13.
echo "$PWD|$*" >> "$STUB_LOCK/calls"
token="$(cat "$STUB_LOCK/verify" 2>/dev/null || echo ok)"
case "$*" in
  "verify "[0-9]*)
    [ ! -f "$STUB_LOCK/hang" ] || sleep 60
    csv="$(sed 's/%/%25/g; s/ /%20/g; s/,/%2C/g' "$STUB_LOCK/files" | paste -sd, -)"
    # Exit 0 for every token: callers must read the line.
    [ "$token" = silent ] || echo "LOCK=$token issue=#$2 files=${csv:-none}" ;;
  "files "[0-9]*" --kind acceptance")
    [ ! -f "$STUB_LOCK/files-fail" ] || { echo "next-lock.sh: no manifest" >&2; exit 1; }
    cat "$STUB_LOCK/files" ;;
  *) echo "next-lock stub: unexpected call: $*" >&2; exit 2 ;;
esac
