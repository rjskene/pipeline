#!/bin/bash
# A `gh` that knows the head of a pull request, for project.sh, which says what head-N
# holds. It lies at <dir>/bin/gh. Anything else goes to the rules of next-gh.sh.
D="$(cd "$(dirname "$0")/.." && pwd)"
case "$*" in
  "pr view "*" --json isCrossRepository,headRefOid "*)
    printf '%s\n' "$*" >> "$D/gh.log"
    n="${3%0}" fork=false rc=0 say=""
    if [ -s "$D/head-$n" ]; then say="$(head -n 1 "$D/head-$n")"; sed -i 1d "$D/head-$n"; fi
    oid="$(git -C "$D/origin.git" rev-parse "refs/heads/feature/issue-$n" 2>/dev/null)"
    case "$say" in "") ;; fork) fork=true ;; unsaid) fork=null ;; fail) rc=1 ;; *) oid="$say" ;; esac
    jq -rn --arg oid "$oid" --argjson fork "$fork" "{headRefOid: \$oid, isCrossRepository: \$fork} | ${*: -1}"
    exit $rc ;;
  "pr view "*" --json headRefOid "*)   # the merge script's own read: what the branch holds, at once
    printf '%s\n' "$*" >> "$D/gh.log"
    git -C "$D/origin.git" rev-parse "refs/heads/feature/issue-${3%0}" 2>/dev/null ;;
  *) exec bash "$D/bin/gh-rules" "$@" ;;
esac
