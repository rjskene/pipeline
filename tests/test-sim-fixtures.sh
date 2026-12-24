#!/bin/bash
# test-sim-fixtures.sh — the fixtures of the simulation suite (dev/sim/README.md) are sound,
# without a model: each reference test fails on the sandbox project and passes with the
# fixture's own solution.
#
# Case 10 checks the issue bodies against pipeline-next's contract. Off until they are
# written in its format:
SIM_BODY_CHECK="${SIM_BODY_CHECK:-1}"

set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SIM="$ROOT/dev/sim" CHECK="$ROOT/dev/sim/check-fixture.sh" OWN="$ROOT/tests/fixtures/sim-fixtures"
VALIDATE="$ROOT/plugins/next/scripts/next-validate-issue-body.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
shopt -s nullglob

pass=0 fail=0 skip=0
# verdict <case> <what> <0 when it holds> [<detail>]
verdict() {
  if [ "$3" -eq 0 ]; then echo "PASS: SP1-$1 $2"; pass=$((pass + 1))
  else echo "FAIL: SP1-$1 $2${4:+ ($4)}"; fail=$((fail + 1)); fi
}

# value <fixture> <key>, without a program from the PATH: case 9 takes that away.
value() {
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    [[ "$line" == "$2="* ]] || continue
    line="${line#*=}" line="${line#\"}"
    printf '%s' "${line%\"}"
    return
  done < "$1/fixture.env"
}
lacks() {
  local tool b
  for tool in $1; do
    [ "$tool" != browser ] || for b in google-chrome chromium chromium-browser; do
      if command -v "$b" >/dev/null; then continue 2; fi
    done
    printf '%s' "$tool"
    return
  done
}

# Each works on $W/copy and leaves what was printed in $W/out.
W="$TMP"
copy() { rm -rf "$W/copy"; cp -R "$SIM/template" "$W/copy"; }
reference() { bash "$1/reference-test.sh" "$W/copy" > "$W/out" 2>&1 < /dev/null; }
applies() { copy; (cd "$W/copy" && git apply --check "$1/solution.patch") 2> "$W/out"; }
fails_on_template() { copy; reference "$1"; rc=$?; [ "$rc" -eq 1 ]; }
passes_with_solution() {
  applies "$1" && (cd "$W/copy" && git apply "$1/solution.patch") 2>> "$W/out" || { rc="no patch"; return 1; }
  reference "$1"; rc=$?; [ "$rc" -eq 0 ]
}
# strays <fixture>: the files its solution changes and expected-files.txt lacks. Run from the
# checkout's top: below it, git leaves out every path outside the current folder.
strays() {
  comm -23 <(cd "$ROOT" && git apply --numstat "$1/solution.patch" | cut -f3 | sort -u) <(sort -u "$1/expected-files.txt")
}
why() { echo "rc $rc: $(grep '^FAIL' "$W/out" | head -n 3 | tr '\n' ' ')"; }

# cases 3 to 5 for one fixture
prove() {
  local f="$1" name="${1##*/}" tool k rc=0
  tool="$(lacks "$(value "$f" NEEDS)")"
  if [ -n "$tool" ]; then
    for k in 3 4 5; do echo "SKIP: SP1-$k $name needs $tool"; skip=$((skip + 1)); done
    return
  fi
  fails_on_template "$f"; verdict 3 "$name: the reference test exits 1 on the template" $? "$(why)"
  applies "$f"; verdict 4 "$name: the solution applies" $? "$(tail -n 1 "$W/out")"
  passes_with_solution "$f"; verdict 5 "$name: with the solution the reference test exits 0" $? "$(why)"
}

all=("$SIM"/fixtures/*/ "$SIM"/replay/*/) all=("${all[@]%/}") provable=()
bad=""
for f in "${all[@]}"; do
  out="$(bash "$CHECK" "$f" 2>/dev/null)"
  [ "$out" = "FIXTURE=ok" ] || bad+="${f##*/}: $out "
  [ "$(value "$f" KIND) $(value "$f" EXPECT)" != "invented merged" ] || provable+=("$f")
done
[ "${#provable[@]}" -ge 10 ] || bad+="only ${#provable[@]} invented fixtures"
[ -z "$bad" ]; verdict 1 "the checker accepts every fixture" $? "$bad"

bad="" seen=""
for f in "$OWN"/bad-*/; do
  name="$(basename "$f")" token="${name#bad-}" token="${token%%.*}"
  out="$(bash "$CHECK" "$f" 2>/dev/null)"; rc=$?
  [ "$rc $out" = "1 FIXTURE=invalid reason=$token" ] || bad+="$name: rc $rc $out "
  seen+="$token"$'\n'
done
[ "$(sort -u <<<"${seen%$'\n'}")" = "$(grep -oE '\binvalid [a-z0-9-]+ "' "$CHECK" | cut -d' ' -f2 | sort -u)" ] \
  || bad+="not every token of the checker has a folder "
[ -z "$bad" ]; verdict 2 "the checker refuses each broken folder with its token, and every token has one" $? "$bad"
bad="" seen=""
for f in "$OWN"/ok-*/ "$OWN"/control-*/; do
  out="$(bash "$CHECK" "$f" 2>/dev/null)"; rc=$?
  [ "$rc $out" = "0 FIXTURE=ok" ] || bad+="$(basename "$f"): rc $rc $out "
  e="$(value "$f" EXPECT)"; seen+=" ${e%%:*}"
done
for e in merged tests-only parked held skipped; do [[ "$seen " == *" $e "* ]] || bad+="no sound folder for $e "; done
[ -z "$bad" ]; verdict 2 "the checker accepts a sound folder for each EXPECT" $? "$bad"
bash "$CHECK" > "$TMP/out" 2>&1; rc=$?
bash "$CHECK" "$TMP/none" >> "$TMP/out" 2>&1; rc+=" $?"
[ "$rc" = "2 2" ] && [[ "$(<"$TMP/out")" != *FIXTURE=* ]]; verdict 2 "a usage error exits 2" $? "rc $rc"

# Four at a time: the suite stops a test file after 300 s. The last line of each is its counts.
export -f prove verdict value lacks copy reference applies fails_on_template passes_with_solution why
export SIM TMP
printf '%s\0' "${provable[@]}" | xargs -0 -P4 -I{} bash -c '
  pass=0 fail=0 skip=0 W="$TMP/prove/${1##*/}"
  mkdir -p "$W" && prove "$1" > "$W/lines" && echo "$pass $fail $skip" > "$W/counts"' _ {}
for f in "${provable[@]}"; do
  W="$TMP/prove/${f##*/}"
  cat "$W/lines"
  if read -r p x s 2>/dev/null < "$W/counts"; then pass=$((pass + p)) fail=$((fail + x)) skip=$((skip + s))
  else verdict 3 "${f##*/}: the proof did not finish" 1; fi
done
W="$TMP"
for f in "${provable[@]}"; do
  stray="$(strays "$f")"
  [ -z "$stray" ]; verdict 6 "${f##*/}: the solution changes expected files only" $? "$stray"
done

smoke=""
for f in "${all[@]}"; do [ "$(value "$f" TIER)" != smoke ] || smoke+="${f##*/} "; done
[ "$smoke" = "01-doc-stale 03-feature 06-planted-defect " ]; verdict 7 "the three smoke fixtures" $? "$smoke"

! fails_on_template "$OWN/control-passes-on-template"
verdict 8 "control: a reference test that passes on the template is found out" $?
fails_on_template "$OWN/control-solution-does-not-help" && applies "$OWN/control-solution-does-not-help" \
  && ! passes_with_solution "$OWN/control-solution-does-not-help"
verdict 8 "control: a solution that does not help is found out" $?

[ "$(cd "$ROOT/tests" && strays "$OWN/control-solution-strays")" = docs/usage.md ]
verdict 8 "control: a solution that strays is found out, also from a subfolder" $?
mkdir "$TMP/cut"; printf 'KIND=invented\nEXPECT="merged"' > "$TMP/cut/fixture.env"
[ "$(value "$TMP/cut" EXPECT)" = merged ]
verdict 8 "control: a last line without a newline is read" $?

mkdir "$TMP/no-tools"
out="$(PATH="$TMP/no-tools" prove "$SIM/fixtures/10-web-filter" 2>&1)"
want="$(for k in 3 4 5; do echo "SKIP: SP1-$k 10-web-filter needs browser"; done)"
[ "$out" = "$want" ]; verdict 9 "a fixture whose tool is missing is skipped" $? "$out"

if [ "$SIM_BODY_CHECK" = 1 ]; then
  copy
  (cd "$TMP/copy" && git init -q && git add -A \
    && git -c user.name=sim -c user.email=sim@example.invalid -c commit.gpgsign=false commit -qm base)
  for f in "${all[@]}"; do
    want="BODY=ok" e="$(value "$f" EXPECT)"
    [[ "$e" != held:body-* ]] || want="BODY=invalid reason=${e#held:body-}"
    out="$(cd "$TMP/copy" && sed 's/{{issue:[^}]*}}/1/g' "$f/body.md" | bash "$VALIDATE" - 2>/dev/null)"
    [ "$out" = "$want" ]; verdict 10 "${f##*/}: the validator prints $want" $? "$out"
  done
else
  echo "OFF: SP1-10"
fi

# A security keyword moves an issue to a stronger model, so a word used in passing changes what
# the fixture measures. These two are about races.
matched="$(. "$ROOT/plugins/next/scripts/_high-uncertainty-match.sh"
  cd "$SIM/fixtures" && for f in */; do ! cat "$f"title.txt "$f"body.md | grep -iE "$HIGH_UNCERTAINTY_RE" >/dev/null || printf '%s ' "${f%/}"; done)"
[ "$matched" = "04-race-auth 09-flaky-root-cause " ]
verdict 11 "only the issues about a race have a security keyword" $? "$matched"

# case_files <fixture> <moved|gone>: the project with the solution, whose case files are under
# other names or are the template's again.
case_files() {
  local path n=0
  applies "$1" && (cd "$W/copy" && git apply "$1/solution.patch") || return
  while IFS= read -r path; do
    [[ "$path" == tests/case-*.sh ]] || continue
    n=$((n + 1))
    if [ "$2" = moved ]; then mv "$W/copy/$path" "$W/copy/tests/case-moved-$n.sh"; else rm "$W/copy/$path"; fi
    [ ! -f "$SIM/template/$path" ] || cp "$SIM/template/$path" "$W/copy/$path"
  done < "$1/expected-files.txt"
  [ "$n" -gt 0 ]
}
for name in 04-race-auth 05-two-dir; do
  f="$SIM/fixtures/$name"
  case_files "$f" moved && { reference "$f"; rc=$?; [ "$rc" -eq 0 ]; }
  verdict 12 "$name: passes with its regression cases in files of other names" $? "$(why)"
  case_files "$f" gone && { reference "$f"; rc=$?; [ "$rc" -eq 1 ]; } \
    && [ -z "$(grep '^FAIL' "$W/out" | grep -v '^FAIL - no tests/case-\*\.sh file ')" ]
  verdict 12 "$name: without a regression case fails, and for that alone" $? "$(why)"
done

# An output larger than a pipe holds, with the match in its first line: a `grep -q` in the
# project's assertions or in validate_tags leaves printf with a broken pipe each time.
# large_output <project>: the assertions that hold, the ones that fail, validate_tags' exit code.
large_output() {
  bash -c '. "$1/tests/helper.sh"; . "$1/lib/validate.sh"
    big="a first line"$'"'\\n'"'"$(seq 40000)"
    { assert_contains "$big" first ""; assert_match "$big" "^a first" ""
      assert_contains "$big" absent ""; assert_match "$big" "^absent" ""; } > /dev/null
    validate_tags "$big" 2> /dev/null; echo "$T_PASS $T_FAIL $?"' _ "$1"
}
W="$TMP"
out="$(large_output "$SIM/template")"
[ "$out" = "2 2 2" ]; verdict 15 "the project's assertions read a large output to its end" $? "$out"
copy; sed -i '/| grep .*>\/dev\/null; then$/{s/| grep /&-q /;s/ >\/dev\/null//}' "$W/copy/tests/helper.sh" "$W/copy/lib/validate.sh"
out="$(large_output "$W/copy")"
[ "$out" = "0 4 0" ]; verdict 15 "control: with grep -q they fail on it" $? "$out"

echo "SIM-FIXTURES pass=$pass fail=$fail skip=$skip"
[ "$fail" -eq 0 ]
