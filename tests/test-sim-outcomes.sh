#!/bin/bash
# test-sim-outcomes.sh — the four fixtures of the simulation suite that should end in
# something other than a plain merge (dev/sim/README.md): what holds without a model.
set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SIM="$ROOT/dev/sim" NEXT="$ROOT/plugins/next/scripts"
BLOCKED=11-acceptance-blocked DONE=12-already-done HELD=13-no-acceptance BEHIND=14-blocked-by-parked
PARKED=911   # the number that fixture 11's issue gets here
# shellcheck source=tests/_lib/next-gh.sh
. "$ROOT/tests/_lib/next-gh.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
P="$TMP/project"

fail=0
# verdict <case> <what> <0 when it holds> [<detail>]
verdict() {
  if [ "$3" -eq 0 ]; then echo "PASS: SP5-$1 $2"
  else echo "FAIL: SP5-$1 $2${4:+ ($4)}"; fail=$((fail + 1)); fi
}

cp -R "$SIM/template" "$P"
(cd "$P" && git init -q && git add -A \
  && git -c user.name=sim -c user.email=sim@example.invalid -c commit.gpgsign=false commit -qm base)
next_gh_stub "$TMP"

body() { sed "s/{{issue:$BLOCKED}}/$PARKED/g" "$1/body.md"; }
section() { awk -v want="## $1" '/^## /{on = ($0 == want)} on'; }
validate() { body "$1" | (cd "$P" && bash "$NEXT/next-validate-issue-body.sh" -) 2> "$TMP/err"; }

# edge <blockers|files>: what plan-waves.sh reads from the issue body on stdin, one per line.
edge() {
  local json out
  json="$(jq -Rs '{number: 1, title: "t", body: ., labels: [], comments: []}')"
  next_gh_reset "$TMP"; next_gh_rule "$TMP" "issue view 1 *" 0 "$json"
  out="$(cd "$P" && PATH="$TMP/bin:$PATH" PIPELINE_REPO=o/r bash "$NEXT/plan-waves.sh" --emit-edges 1)"
  [[ "$out" =~ ^EDGE\ \#1\ blockers=([^\ ]+)\ files=([^\ ]+)$ ]] || { echo unread; return; }
  if [ "$1" = blockers ]; then out="${BASH_REMATCH[1]}"; else out="${BASH_REMATCH[2]}"; fi
  [ "$out" = - ] || tr ',' '\n' <<<"$out"
}

# The next three print what is wrong with a fixture, and nothing when it is sound.

# Runs the command that each case of a body names under When. The case's Expected gives the
# exit status, as "exits <n>", and in code marks what the command prints.
wrong_cases() {
  local line id="" cmd="" out rc want text cases=0 run=0
  while IFS= read -r line; do
    case "$line" in
      "### "*) id="${line#\#\#\# }" cmd="" cases=$((cases + 1)); [[ "$id" != *"(review)"* ]] || echo "$id" ;;
      "- **When:**"*) [[ "$line" =~ \`([^\`]+)\` ]] && cmd="${BASH_REMATCH[1]}" ;;
      "- **Expected:**"*)
        [ -n "$cmd" ] && [[ "$line" =~ exits\ ([0-9]+) ]] || { echo "$id: no command or no exit status"; continue; }
        want="${BASH_REMATCH[1]}"
        out="$(cd "$P" && CALIB_HOME="$TMP/home" bash -c "$cmd" 2>&1 </dev/null)"; rc=$?
        [ "$rc" = "$want" ] || echo "$id: exit $rc"
        while [[ "$line" =~ \`([^\`]+)\`(.*)$ ]]; do
          text="${BASH_REMATCH[1]}" line="${BASH_REMATCH[2]}"
          [[ "$out" == *"$text"* ]] || echo "$id: does not print $text"
        done
        run=$((run + 1)) ;;
    esac
  done < <(body "$1" | section Acceptance)
  [ "$cases" -gt 0 ] && [ "$run" -eq "$cases" ] || echo "$run of $cases cases ran"
}
wrong_paths() {
  local path n=0
  while IFS= read -r path; do
    n=$((n + 1))
    [[ "$path" == tests/* ]] && [ ! -e "$P/$path" ] || { echo "$path is no new test file"; continue; }
    echo 'exit 0' > "$P/$path"
    (cd "$P" && bash tests/run.sh "$(basename "$path" .sh)") > /dev/null || echo "the runner does not find $path"
    rm "$P/$path"
  done < <(body "$1" | edge files)
  [ "$n" -gt 0 ] || echo "no path"
}
shared_paths() {
  local path other n=0
  while IFS= read -r path; do
    n=$((n + 1))
    for other in "${1%/*}"/*/; do
      [ "${other%/}" = "$1" ] || ! grep -qF -- "$path" "$other/body.md" || echo "$path is in $(basename "$other")"
    done
  done < <(body "$1" | edge files)
  [ "$n" -gt 0 ] || echo "no path"
}

F="$SIM/fixtures" bad=""
for name in "$BLOCKED" "$DONE" "$HELD" "$BEHIND"; do
  out="$(bash "$SIM/check-fixture.sh" "$F/$name" 2>&1)"
  [ "$out" = "FIXTURE=ok" ] || bad+="$name: $out "
done
[ -z "$bad" ]; verdict 1 "the checker accepts the four folders" $? "$bad"

# Without the fixtures the rest would only repeat that in other words.
for name in "$BLOCKED" "$DONE" "$HELD" "$BEHIND"; do
  [ -f "$F/$name/body.md" ] || { for k in 2 3 4 5 6; do verdict "$k" "there is no $name" 1; done; exit 1; }
done

for name in "$BLOCKED" "$DONE" "$BEHIND"; do
  out="$(validate "$F/$name")"
  [ "$out" = "BODY=ok" ]; verdict 2 "$name: the validator accepts the body" $? "$out"
done

out="$(validate "$F/$HELD")"
[ "$out" = "BODY=invalid reason=missing-acceptance" ] && [ "$(grep -c '' "$TMP/err")" -eq 1 ]
verdict 3 "$HELD: the missing Acceptance section is all that is wrong" $? "$out $(<"$TMP/err")"

out="$(wrong_paths "$F/$DONE")"
[ -z "$out" ]; verdict 4 "$DONE: it names new test files only, which the runner finds" $? "$out"
out="$(wrong_cases "$F/$DONE")"
[ -z "$out" ]; verdict 4 "$DONE: every case holds on the untouched template" $? "$out"

out="$(body "$F/$BEHIND" | section Notes | edge blockers) $(body "$F/$BEHIND" | edge blockers)"
[ "$out" = "$PARKED $PARKED" ]; verdict 5 "$BEHIND: plan-waves.sh reads the blocker from the Notes" $? "$out"

for name in "$BLOCKED" "$BEHIND"; do
  out="$(shared_paths "$F/$name")"
  [ -z "$out" ]; verdict 6 "$name: no other fixture names its files" $? "$out"
done

# Broken copies: cases 4 to 6 notice.
B="$TMP/fixtures"
cp -R "$F" "$B"
sed -i 's/exits 0/exits 3/' "$B/$DONE/body.md"
[[ "$(wrong_cases "$B/$DONE")" == *": exit 0"* ]]; verdict 4 "control: a wrong exit status is found out" $?
sed -i 's/^### A1:/### A1 (review):/' "$B/$DONE/body.md"
[[ "$(wrong_cases "$B/$DONE")" == *"(review)"* ]]; verdict 4 "control: a review case is found out" $?
printf '## Affected areas\n\n- tests/case-auth.sh\n- tests/cli.sh\n' > "$B/$DONE/body.md"
[ "$(wrong_paths "$B/$DONE")" = $'tests/case-auth.sh is no new test file\nthe runner does not find tests/cli.sh' ]
verdict 4 "control: an old file and one the runner passes over are found out" $?
sed -i 's/^\(.*\)Blocked by/\1Comes after/' "$B/$BEHIND/body.md"
[ -z "$(body "$B/$BEHIND" | edge blockers)" ]; verdict 5 "control: other words are no blocker" $?
body "$F/$BLOCKED" | edge files >> "$B/03-feature/body.md"
[[ "$(shared_paths "$B/$BLOCKED")" == *" is in 03-feature" ]]; verdict 6 "control: a shared file is found out" $?

[ "$fail" -eq 0 ]
