#!/bin/bash
# check-fixture.sh — is a folder a sound fixture of the simulation suite? It checks the
# format only (dev/sim/README.md) and runs nothing of the fixture.
#
# Usage: check-fixture.sh <folder>
#
# Prints one line on stdout, and what is wrong on stderr:
#   FIXTURE=ok
#   FIXTURE=invalid reason=<token>     the first problem
# Tokens:
#   missing-file    a file or folder that this kind of fixture needs is not there
#   stray-file      one that belongs to another kind is there
#   title-lines     title.txt is not one line with text
#   expected-path   a line of expected-files.txt is no path from the project's root
#   env-line        a line of fixture.env is not KEY=value, holds $, a backtick or a mark that
#                   breaks `source`, or has a space outside double quotes
#   env-key         a key is missing, unknown, there twice, or belongs to replayed fixtures only
#   kind, tier, expect, planted, base, needs, probes, issue-number, h3
#                   the key's value is none of the allowed ones (issue-number: ISSUE or FIX_PR)
#   issue-name      an {{issue:<name>}} in EXPECT or body.md is malformed, or names no fixture
#                   beside this one
# Exit: 0 ok, 1 invalid, 2 usage error.
set -uo pipefail

[ $# -eq 1 ] && [ -d "$1" ] || { echo "Usage: check-fixture.sh <folder>" >&2; exit 2; }
dir="${1%/}"

invalid() { echo "check-fixture.sh: $dir: $2" >&2; echo "FIXTURE=invalid reason=$1"; exit 1; }

[ -f "$dir/fixture.env" ] || invalid missing-file "no fixture.env"

declare -A env=()
line_re='^([A-Z][A-Z0-9_]*)=("([^"$`\]*)"|[^][:space:]"'"'"'$`\;&|<>()~]*)$'
while IFS= read -r line || [ -n "$line" ]; do
  [[ "$line" =~ $line_re ]] || invalid env-line "fixture.env: $line"
  key="${BASH_REMATCH[1]}" value="${BASH_REMATCH[2]}"
  [ -z "${env[$key]+x}" ] || invalid env-key "$key is there twice"
  [[ "$value" != \"* ]] || value="${BASH_REMATCH[3]}"
  env[$key]="$value"
done < "$dir/fixture.env"

common=(KIND TIER EXPECT PLANTED BASE NEEDS PROBES) replay=(ISSUE FIX_PR H3)
[ -n "${env[KIND]+x}" ] || invalid env-key "KIND is missing"
[[ "${env[KIND]}" =~ ^(invented|outcome|replayed)$ ]] || invalid kind "KIND=${env[KIND]}"
keys=("${common[@]}")
[ "${env[KIND]}" != replayed ] || keys+=("${replay[@]}")
for key in "${keys[@]}"; do [ -n "${env[$key]+x}" ] || invalid env-key "$key is missing"; done
for key in "${!env[@]}"; do
  [[ " ${keys[*]} " == *" $key "* ]] || invalid env-key "$key does not belong in a fixture of kind ${env[KIND]}"
done

name_re='\{\{issue:[A-Za-z0-9._-]+\}\}'
expect_re="^(merged|tests-only|(parked|held|skipped):([A-Za-z0-9_#:./-]|$name_re)+)\$"
if [ "${env[KIND]}" = replayed ]; then tiers='^full$' base='^[0-9a-f]{40}$'
else tiers='^(smoke|core|full)$' base='^template$'; fi
[[ "${env[TIER]}" =~ $tiers ]] || invalid tier "TIER=${env[TIER]} for kind ${env[KIND]}"
[[ "${env[EXPECT]}" == *"{{"* || "${env[EXPECT]}" =~ $expect_re ]] || invalid expect "EXPECT=${env[EXPECT]}"
[[ "${env[PLANTED]}" =~ ^(yes|no)$ ]] || invalid planted "PLANTED=${env[PLANTED]}"
[[ "${env[BASE]}" =~ $base ]] || invalid base "BASE=${env[BASE]} for kind ${env[KIND]}"
for tool in ${env[NEEDS]}; do [ "$tool" = browser ] || invalid needs "unknown tool: $tool"; done
[[ "${env[PROBES]}" == *[![:space:]]* ]] || invalid probes "PROBES is empty"
if [ "${env[KIND]}" = replayed ]; then
  for key in ISSUE FIX_PR; do
    [[ "${env[$key]}" =~ ^[1-9][0-9]*$ ]] || invalid issue-number "$key=${env[$key]}"
  done
  [[ "${env[H3]}" =~ ^(unjudged|stated|rewritten)$ ]] || invalid h3 "H3=${env[H3]}"
fi

need=(title.txt body.md) stray=()
merged=(reference-test.sh expected-files.txt solution.patch) harvested=(issue.md tests h3.tsv unstated.txt)
if [ "${env[EXPECT]}" = merged ]; then need+=("${merged[@]}"); else stray+=("${merged[@]}"); fi
if [ "${env[KIND]}" = replayed ]; then need+=("${harvested[@]}"); else stray+=("${harvested[@]}"); fi
for f in "${need[@]}"; do
  if [ "$f" = tests ]; then
    [ -n "$(find "$dir/tests" -type f -print -quit 2>/dev/null)" ] || invalid missing-file "no file under tests/"
  else
    [ -f "$dir/$f" ] || invalid missing-file "no $f"
    # Only the list of unstated strings may be empty.
    [ "$f" = unstated.txt ] || [ -s "$dir/$f" ] || invalid missing-file "$f is empty"
  fi
done
for f in "${stray[@]}"; do
  [ ! -e "$dir/$f" ] || invalid stray-file "$f in a fixture with KIND=${env[KIND]} and EXPECT=${env[EXPECT]}"
done

mapfile -t title < "$dir/title.txt"
[ "${#title[@]}" -eq 1 ] && [[ "${title[0]}" == *[![:space:]]* ]] || invalid title-lines "title.txt is not one line with text"
if [ "${env[EXPECT]}" = merged ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    [[ -n "$line" && "$line" != [/\ ]* && "$line" != *[\ /] && "/$line/" != */../* && "/$line/" != */./* ]] \
      || invalid expected-path "expected-files.txt: '$line'"
  done < "$dir/expected-files.txt"
fi

for text in "${env[EXPECT]}" "$(cat "$dir/body.md")"; do
  while [[ "$text" == *"{{issue:"* ]]; do
    text="{{issue:${text#*"{{issue:"}"
    [[ "$text" =~ ^$name_re ]] || invalid issue-name "malformed: ${text:0:40}"
    name="${BASH_REMATCH[0]#"{{issue:"}" name="${name%"}}"}"
    [ -f "$dir/../$name/fixture.env" ] || invalid issue-name "there is no fixture $name beside this one"
    text="${text#"{{issue:"}"
  done
done
[[ "${env[EXPECT]}" =~ $expect_re ]] || invalid expect "EXPECT=${env[EXPECT]}"
echo "FIXTURE=ok"
