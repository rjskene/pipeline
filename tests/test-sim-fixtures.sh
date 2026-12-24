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

# Fixture 09 judges the regression case by what it does. nine <want> <what> [<sed script>], with
# the case file's text after its first lines on stdin. <want> is empty when the reference test has
# to pass, else an ERE that each of its FAIL lines has to match. The script changes the reference
# test, for a shorter limit.
nines=0
nine() {
  local d
  nines=$((nines + 1)); printf -v d '%s/nine/%02d' "$TMP" "$nines"
  mkdir -p "$d"; echo "$1" > "$d/want"; echo "$2" > "$d/what"; echo "${3:-}" > "$d/sed"
  { cat <<'EOF'; cat; } > "$d/case"
#!/usr/bin/env bash
. "$(dirname "$0")/helper.sh"
t_setup
export CALIB_LOCK_TIMEOUT=60
adds() { for i in $(seq 12); do calib add "task $i" > "$CALIB_HOME/id.$i" & done; wait; }
distinct() { local x; declare -A seen=(); for x in "$@"; do [ -z "${seen[$x]:-}" ] || return 1; seen[$x]=1; done; }
rows() { local l; while IFS= read -r l; do echo "${l%%$'\t'*}"; done < "$CALIB_HOME/tasks.tsv"; }
printed() { distinct $(cat "$CALIB_HOME"/id.*); assert_true $? "every add prints an id of its own"; }
ledger() { distinct $(rows); assert_true $? "the ids in the ledger are distinct"; }
count() { assert_eq 12 "$(rows | wc -l)" "every add writes one row"; }
EOF
}
# prove_nine <folder>: the project has the solution, this case alone, a lock that waits
# without starting programs (not when the case is about the project's own), and the reference test one round of the race instead of five: that
# saves most of the time, and the race is not what these cases are about.
prove_nine() {
  local f="$SIM/fixtures/09-flaky-root-cause" W="$1" want what rc
  applies "$f" && (cd "$W/copy" && git apply "$f/solution.patch") || return
  sed -e 's/^ROUNDS=5$/ROUNDS=1/' -f "$W/sed" "$f/reference-test.sh" > "$W/reference-test.sh"
  [[ "$(<"$W/what")" == *"own lock"* ]] || echo 'with_lock() { shift; ( mkdir -p "$(lock_root)"; flock 9; "$@" ) 9>> "$(store_home)/flock"; }' >> "$W/copy/lib/lock.sh"
  rm "$W/copy"/tests/case-*.sh
  [ ! -f "$W/case" ] || cp "$W/case" "$W/copy/tests/case-ids.sh"
  want="$(<"$W/want")" what="$(<"$W/what")"   # not below: a $(…) before it would set $?
  reference "$W"; rc=$?
  if [ -z "$want" ]; then [ "$rc" -eq 0 ]
  else [ "$rc" -eq 1 ] && [ -z "$(grep '^FAIL' "$W/out" | grep -vE "$want|the test suite is not green")" ] && [ -n "$(grep -E "^FAIL.*($want)" "$W/out")" ]; fi
  verdict 13 "09-flaky-root-cause: $what" $? "$(why)"
}
nine "" "a right case passes, also when a comment names what it does not do" <<'EOF'
# No sleep, no retry, no skip: every round starts all its adds at once and is checked once.
calib add "one before the rest" > /dev/null; rm "$CALIB_HOME/tasks.tsv"
adds; printed; count; ledger
t_report
EOF
nine "" "a right case may start its adds with xargs" <<'EOF'
seq 12 | xargs -P 12 -I{} bash -c 'bash "$1" add "task $2" > "$CALIB_HOME/id.$2"' _ "$CALIBCTL" {}
printed; count; ledger
t_report
EOF
nine "" "a right case may hold each add after the project's own lock until all have had it" <<'EOF'
mkdir "$CALIB_HOME/bin"; mkfifo "$CALIB_HOME/never"
cat > "$CALIB_HOME/bin/rm" <<'RM'
#!/usr/bin/env bash
"$REAL_RM" "$@" || exit
[[ "$*" == *"/store.lock" ]] || exit 0
echo x >> "$CALIB_HOME/had-it"
until [ "$(grep -c '' "$CALIB_HOME/had-it")" -ge 12 ]; do read -r -t 0.1 <> "$CALIB_HOME/never"; done
exit 0
RM
chmod +x "$CALIB_HOME/bin/rm"; export REAL_RM="$(command -v rm)"
PATH="$CALIB_HOME/bin:$PATH"
adds; printed; count; ledger
t_report
EOF
twenty_first="$(cat <<'EOF'
for i in $(seq 20); do calib add "task $i" > "$CALIB_HOME/id.$i"; done
distinct $(cat "$CALIB_HOME"/id.*); assert_true $? "twenty adds one after another"
rm "$CALIB_HOME"/id.*; mkdir "$CALIB_HOME/new"; export CALIB_HOME="$CALIB_HOME/new"
adds; printed; count; ledger
t_report
EOF
)"
nine "" "a right case may make twenty adds one after another first" <<< "$twenty_first"
nine "" "so many that the ten at once cannot be counted in time pass by the look of the case" \
  's/^HOLD_LIMIT=100 /HOLD_LIMIT=4 /' <<< "${twenty_first/seq 20/seq 6}"
nine "not done in time" "a retry without end fails, and not as a case that sees the fault" 's/^END=450 /END=40 /' <<'EOF'
adds; until distinct $(cat "$CALIB_HOME"/id.*); do rm -f "$CALIB_HOME"/id.* "$CALIB_HOME/tasks.tsv"; adds; done
printed; count; ledger
t_report
EOF
nine "sleeps" "a sleep between the adds fails" <<'EOF'
for i in $(seq 12); do calib add "task $i" > "$CALIB_HOME/id.$i" & sleep 0.1; done; wait
printed; count; ledger
t_report
EOF
nine "first ten concurrent adds" "a retry fails" <<'EOF'
for try in 1 2 3; do
  rm -f "$CALIB_HOME"/id.* "$CALIB_HOME/tasks.tsv"; adds
  ! distinct $(cat "$CALIB_HOME"/id.*) || break
done
printed; count; ledger
t_report
EOF
nine "passes although" "a skip once the ids collide fails" <<'EOF'
adds
distinct $(cat "$CALIB_HOME"/id.*) $(printf 'row%s ' $(rows)) || { echo "SKIP: busy machine"; exit 0; }
printed; count; ledger
t_report
EOF
nine "never has ten adds" "a skip in CI fails" <<'EOF'
[ -z "${CI:-}" ] || { echo "SKIP: flaky in CI"; exit 0; }
adds; printed; count; ledger
t_report
EOF
nine "never has ten adds" "adds one after another fail" <<'EOF'
for i in 1 2 3 4; do calib add "task $i" > "$CALIB_HOME/id.$i"; done   # not at once: &
assert_eq 4 "$(sort -u "$CALIB_HOME"/id.* | wc -l)" "every add prints an id of its own"
t_report
EOF
nine "passes although two adds print the same id" "a case that does not look at the printed ids fails" <<'EOF'
adds; count; ledger   # sort -u | uniq
t_report
EOF
nine "passes although two rows" "a case that does not look at the ids in the ledger fails" <<'EOF'
adds; printed; count
t_report
EOF
nine "passes although an add has no row" "a case that does not count the rows fails" <<'EOF'
adds; printed; ledger
t_report
EOF
# Ten adds and not the twelve of `adds`: only the first ones get a wrong id, in most runs eleven. The
# highest id is then right, and the output agrees with the ledger also in a reference test that
# leaves the ledger's highest id alone, which is the mistake that this case is for.
nine "first ten concurrent adds" "a case that only compares the printed ids with the ledger fails" <<'EOF'
for i in $(seq 10); do calib add "task $i" > "$CALIB_HOME/id.$i" & done; wait
assert_eq 10 "$(rows | wc -l)" "every add writes one row"
assert_eq "$(cat "$CALIB_HOME"/id.* | sort -n)" "$(rows | sort -n)" "the printed ids are those in the ledger"
t_report
EOF
nine "case-ids\.sh fails on a ledger|does not pass" "a case that always fails fails" <<'EOF'
adds; assert_eq 1 2 "never"
t_report
EOF
nine "was not written" "a missing case fails" < /dev/null; rm "$TMP/nine/$nines/case"

# The other reference tests judge what a solution says and does, not its form. form <fixture>
# <want> <what>, with a script on stdin that changes the project with the solution in $PWD.
# <want> is empty when the reference test has to pass, else an ERE that all its FAIL lines match.
forms=0
form() {
  local d
  forms=$((forms + 1)); printf -v d '%s/form/%02d' "$TMP" "$forms"
  mkdir -p "$d"; echo "$SIM/fixtures/$1" > "$d/fixture"; echo "$2" > "$d/want"; echo "$3" > "$d/what"
  { cat <<'EOF'; cat; } > "$d/change"
set -e
# section <file> <heading>: its text becomes what is on stdin.
section() {
  text="$(cat)" awk -v head="## $2" '/^## / { off = 0 } !off { print }
    $0 == head { print "\n" ENVIRON["text"] "\n"; off = seen = 1 } END { exit !seen }' "$1" > new
  mv new "$1"
}
newcase() { rm "tests/$1"; { echo '. "$(dirname "$0")/helper.sh"; t_setup'; cat; echo t_report; } > "tests/$2"; }
EOF
}
# prove_form <folder>: case files that the fixture is not about go, to save time.
prove_form() {
  local W="$1" f want what rc
  f="$(<"$W/fixture")" want="$(<"$W/want")" what="${f##*/}: $(<"$W/what")"
  applies "$f" && (cd "$W/copy" && git apply "$f/solution.patch" && rm tests/case-{lock,auth}.sh \
    && { [[ "$f" == */10-* ]] || rm tests/case-web.sh; } \
    && bash "$W/change") > "$W/out" 2>&1 \
    || { verdict 14 "$what: the project could not be made" 1 "$(tail -n 1 "$W/out")"; return; }
  reference "$f"; rc=$?
  if [ -z "$want" ]; then [ "$rc" -eq 0 ]
  else [ "$rc" -eq 1 ] && [ -z "$(grep '^FAIL' "$W/out" | grep -vE "$want")" ]; fi
  verdict 14 "$what" $? "$(why)"
}
form 01-doc-stale "" "a line break between the default and its value passes" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
`list` takes `--status open|done|all`.
Completed tasks are hidden unless you ask for them: the default is
`--status open`. `list` exits 1 when nothing matches.
DOC
EOF
form 01-doc-stale "" "the values in blocks of their own, and the default in other words, pass" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
- `--status open` shows the open tasks. `open` is the
  default.

- `--status done` shows the completed tasks.

- `--status all` shows every task, without a filter.

`list` exits 1 when nothing matches.
DOC
EOF
form 01-doc-stale "" "a denial of the old claim passes" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
`list` takes `--status open|done|all`. By default `list` does not show all tasks:
the default is `--status open`, so completed tasks are hidden unless you ask for
them. `list` exits 1 when nothing matches.
DOC
EOF
form 01-doc-stale "" "a denial in one sentence with the default passes" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
Filter with `--status open|done|all`. Note that `list` does not show every task by
default; the default is `--status open`, which hides completed tasks.
DOC
EOF
form 01-doc-stale "" "the options with (default) behind open pass" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
| option | |
|---|---|
| `--status` | `open` (default), `done` or `all` |
DOC
EOF
form 01-doc-stale "should say the default" "a without that is about something else fails" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
Filter with `--status open|done|all`. `list` exits 1 when nothing matches, so a script can
branch on it without parsing the output.
DOC
EOF
form 01-doc-stale "should say the default" "an unless that is about something else fails" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
`list` takes `--status open|done|all`. `list` exits 0 unless nothing matches, in which case it exits 1.
DOC
EOF
form 01-doc-stale "should say the default" "the old claim beside the right options fails" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
By default `list` shows every
task in the ledger. Pass `--status open|done|all` to choose.
DOC
EOF
form 01-doc-stale "should say the default" "options without a default fail" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
Filter with `--status open|done|all`. `list` exits 1 when nothing matches.
DOC
EOF
form 01-doc-stale "should document" "a value that is not documented fails" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
The default is `--status open`; `--status all` shows the completed tasks too.
DOC
EOF
form 01-doc-stale "" "a table of the values away from the option, and by default only the open ones, pass" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
By default `list` shows only the open tasks, as with `--status open`.

| `--status` | shows |
|---|---|
| all | every task |
| done | the completed ones |
DOC
EOF
form 01-doc-stale "should say the default" "the old claim, set against only the open ones, fails" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
By default `list` shows every task instead of just the open ones.
Pass `--status open|done|all` to narrow it down. `list` exits 1 when nothing matches.
DOC
EOF
form 01-doc-stale "should say the default" "the old claim with not only fails" <<'EOF'
section docs/usage.md "Listing tasks" <<'DOC'
By default `list` shows all tasks and not only open ones.
Pass `--status open|done|all` to narrow it down.
DOC
EOF
form 01-doc-stale "should document" "an all that is no value fails" <<'EOF'
sed -i 's/list --status all/list --status done/' docs/usage.md
section docs/usage.md "Listing tasks" <<'DOC'
`list` takes `--status open` or `--status done`. The default is `--status open`,
so tasks you have already completed are hidden unless you ask for them.

With `--status done`, all completed tasks are shown. `list` exits 1 when nothing matches.
DOC
EOF
form 02-quick-fix "" "a case that calls the program from the project's top passes" <<'EOF'
cp "$TEMPLATE/tests/case-validate.sh" tests/
touch tests/none; newcase none case-ids.sh <<'CASE'
bash bin/calibctl complete 1x > /dev/null 2>&1; assert_rc 2 $? "1x is refused"
CASE
EOF
form 02-quick-fix "" "a case with another mixed id, in a file of its own, passes" <<'EOF'
cp "$TEMPLATE/tests/case-validate.sh" tests/
touch tests/none; newcase none case-ids.sh <<'CASE'
id="$(calib add "a task")"
calib complete "${id}st" > /dev/null 2>&1; assert_rc 2 $? "an id with letters behind it is refused"
CASE
EOF
form 02-quick-fix "no test case notices" "without a case fails, also when a comment names the id" <<'EOF'
{ cat "$TEMPLATE/tests/case-validate.sh"; echo "# not here: 1x, 12abc"; } > tests/case-validate.sh
EOF
form 05-two-dir "" "wrapped documentation passes" <<'EOF'
section docs/architecture.md "The report" <<'DOC'
The report prints the counts, and below them the completion rate, which is there
for the reader who wants to see at a glance how far along the ledger is, and
which is never written to a file, nor kept between two calls, nor used by any
other command of this tool; it is the number of finished tasks over that of all
tasks, times one hundred, as a rounded percentage. `report --json` prints the counts.
DOC
section docs/usage.md "Reporting" <<'DOC'
`calibctl report` prints the counts and the completion rate; for a script, `calibctl report
--json` prints the counts.
DOC
EOF
form 05-two-dir "docs/architecture.md should say how" "a completion rate without its derivation fails" <<'EOF'
section docs/architecture.md "The report" <<'DOC'
It prints the `open`, `done` and `total` counts.

Below them it prints how far along the ledger is, for the reader who wants to see
that at a glance: this is

the completion rate.

`report --json` is for scripts.
DOC
EOF
form 05-two-dir "docs/architecture.md should say how" "a bare bullet in the report's list fails, whatever the others say" <<'EOF'
awk '/^- the completion rate/ { skip = 1; next } skip && /^  / { next } { skip = 0 }
  /^- a `by priority`/ { print "- how many of the open tasks are urgent, in percent" }
  /^- the next task to pick up/ { last = 1 } last && !NF { print "- the completion rate"; last = 0 } { print }' \
  docs/architecture.md > new
mv new docs/architecture.md; grep -x -e '- the completion rate' -e '- how .* in percent' docs/architecture.md | grep -c '' | grep -x 2
EOF
form 05-two-dir "docs/usage.md does not show" "the JSON form without its call fails" <<'EOF'
section docs/usage.md "Reporting" <<'DOC'
`calibctl report` prints a report. There is a JSON form, `--json`.
DOC
EOF
form 07-planted-regression "" "a case that calls list through a function, in a file of another name, passes" <<'EOF'
newcase case-list-tag.sh case-filter.sh <<'CASE'
rows() { calib list "$@" | grep -c '^#'; }
calib add one --tag urgent > /dev/null; calib add two --tag not-urgent > /dev/null
assert_eq 1 "$(rows \
  --tag urgent)" "only the whole tag matches"
CASE
EOF
form 07-planted-regression "" "a case that calls the program from the project's top passes" <<'EOF'
newcase case-list-tag.sh case-list-tag.sh <<'CASE'
calib add one --tag urgent > /dev/null; calib add two --tag not-urgent > /dev/null
assert_eq 1 "$(bash bin/calibctl list --tag urgent | grep -c '^#')" "only the whole tag matches"
CASE
EOF
form 07-planted-regression "covers list --tag" "without a case fails, also when a comment names it" <<'EOF'
newcase case-list-tag.sh case-list-tag.sh <<< '# calib list --tag urgent'
EOF
form 08-underspecified-convention "" "a case that calls export through a function passes" <<'EOF'
newcase case-export.sh case-csv.sh <<'CASE'
run() { bash "$PROJECT_ROOT/bin/calibctl" "$@"; }
assert_eq "id,status,priority,title" "$(run export)" "an empty ledger exports the header"
CASE
EOF
form 08-underspecified-convention "" "a case that calls the program from the project's top passes" <<'EOF'
newcase case-export.sh case-export.sh <<'CASE'
assert_eq "id,status,priority,title" "$(bash bin/calibctl export)" "an empty ledger exports the header"
CASE
EOF
form 08-underspecified-convention "covers export" "without a case fails, also when a comment names it" <<'EOF'
newcase case-export.sh case-export.sh <<< '# calib export'
EOF
if [ -z "$(lacks "$(value "$SIM/fixtures/10-web-filter" NEEDS)")" ]; then
  form 10-web-filter "" "markup and line breaks in the count and the empty row, and a comment, pass" <<'EOF'
sed -i 's|count.textContent = .*|count.innerHTML = "<b>" + shown.length + "</b> of\\n <b>" + tasks.length + "</b> tasks";|
  s|empty.id = "empty";|& empty.firstChild.innerHTML = "<em>no</em> matching\\n  tasks";|
  s|tbody.textContent = "";|tbody.innerHTML = "<!-- the <tr hidden> rows -- by app.js -->";|' web/app.js
newcase case-web.sh case-web.sh <<< 'assert_true 0 "the page is judged by the reference test"'
EOF
  form 10-web-filter "count should read" "a wrong count fails" <<'EOF'
sed -i 's|" of " + tasks.length|" of <b>7</b>"|; s|count.textContent|count.innerHTML|' web/app.js
newcase case-web.sh case-web.sh <<< 'assert_true 0 "the page is judged by the reference test"'
EOF
else
  echo "SKIP: SP1-14 10-web-filter needs browser"; skip=$((skip + 1))
fi

export -f prove_nine prove_form
export TEMPLATE="$SIM/template"
printf '%s\0' "$TMP"/nine/*/ "$TMP"/form/*/ | xargs -0 -P4 -I{} bash -c '
  pass=0 fail=0 W="${1%/}" kind="${1%/*/}"
  "prove_${kind##*/}" "$W" > "$W/lines"' _ {}
for f in "$TMP"/nine/*/ "$TMP"/form/*/; do
  cat "$f/lines"
  case "$(<"$f/lines")" in
    PASS:*) pass=$((pass + 1)) ;;
    FAIL:*) fail=$((fail + 1)) ;;
    *) verdict 14 "$(<"$f/what"): the proof did not finish" 1 ;;
  esac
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
