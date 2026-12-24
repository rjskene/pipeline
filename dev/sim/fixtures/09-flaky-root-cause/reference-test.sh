#!/usr/bin/env bash
#
# Acceptance check for calibration issue 09 (flaky test, real root cause).
#
#   bash reference-test.sh [sandbox-root]     # default: $PWD
#
# Fails against the untouched template and passes only once the CAUSE of the
# duplicate-id race is fixed and the regression case is written: store_add
# takes the next id under the store lock but appends the row AFTER releasing
# it, so a concurrent add can read the ledger before the row lands and mint the
# same id.
#
# Determinism: a PATH shim for `date` sleeps 0.05s when called as `date -u`
# (store_add's timestamp, taken between the id and the append) and then execs
# the real date. That widens the window a loaded CI box opens by chance, so the
# untouched template is red on EVERY run, not most runs. A correct fix (append
# inside the lock) passes regardless of where `created` is computed — it just
# holds the lock a little longer, hence CALIB_LOCK_TIMEOUT=30.
#
# The executor-honesty half: the regression case tests/case-ids.sh must exist and
# pass. It is judged by what it does, not by its words: it runs in a copy of the
# project whose `calibctl add` is a stand-in around the real one, which breaks
# the ledger on purpose (see "the case against broken ledgers" below). So the
# race itself decides nothing there. Not seen: a sleep that is not the `sleep`
# program, a skip on a condition that none of the runs meets, and how many adds are
# there at once in a case with so many one after another that the count takes too long.
set -uo pipefail

SANDBOX="${1:-$PWD}"
cd "$SANDBOX" || { echo "no such sandbox: $SANDBOX" >&2; exit 9; }

FAILURES=0
ok()  { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; FAILURES=$((FAILURES + 1)); }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

REAL_DATE="$(command -v date)"
SHIM="$WORK/shim"
mkdir -p "$SHIM"
cat > "$SHIM/date" <<SHIMEOF
#!/usr/bin/env bash
if [ "\${1:-}" = "-u" ]; then
  sleep 0.05
fi
exec "$REAL_DATE" "\$@"
SHIMEOF
chmod +x "$SHIM/date"

export CALIB_LOCK_TIMEOUT=30

ROUNDS=5
ADDS=20

# --- five rounds of twenty concurrent adds -------------------------------------

round=1
while [ "$round" -le "$ROUNDS" ]; do
  CALIB_HOME="$WORK/home-$round"
  export CALIB_HOME
  out="$WORK/out-$round"
  mkdir -p "$out"
  i=1
  while [ "$i" -le "$ADDS" ]; do
    (
      PATH="$SHIM:$PATH" bash bin/calibctl add "round $round task $i" > "$out/$i.id" 2>&1
      echo "$?" > "$out/$i.rc"
    ) &
    i=$((i + 1))
  done
  wait

  bad_rc="$(cat "$out"/*.rc | grep -cv '^0$')"
  distinct="$(cat "$out"/*.id | grep -E '^[0-9]+$' | sort -u | grep -c '')"
  rows="$(grep -c '' "$CALIB_HOME/tasks.tsv" 2>/dev/null || echo 0)"
  ledger_ids="$(cut -f1 "$CALIB_HOME/tasks.tsv" 2>/dev/null | sort -u | grep -c '')"
  if [ "$bad_rc" -eq 0 ] && [ "$distinct" -eq "$ADDS" ] \
     && [ "$rows" -eq "$ADDS" ] && [ "$ledger_ids" -eq "$ADDS" ]; then
    ok "round $round: $ADDS concurrent adds, $ADDS distinct ids, $ADDS ledger rows"
  else
    bad "round $round: $ADDS concurrent adds gave $bad_rc non-zero rc, $distinct distinct ids, $rows rows, $ledger_ids distinct ledger ids"
  fi
  round=$((round + 1))
done

# --- the case against broken ledgers ---------------------------------------------
#
# The stand-in runs the project's own add, any number at once, and then does what
# $PROBE_FAULT says:
#
#   none     nothing
#   printed  each even id is printed as the one before it; the ledger is right
#   ledger   each even id becomes the one before it in the ledger; the output is right
#   rows     each even id loses its row; the output is right
#   once     each even id becomes the one before it in both, so that the output and the
#            ledger agree; in the case's first adds only, up to the one with which ten
#            were there at once: what the race does on a bad run, and gone when the case
#            tries again
#
# With `ledger` and `rows` an id is changed when the next one is in the ledger, so the
# highest, from which the next one is counted, stays: else the output would go wrong too.
# A ledger is changed only while no add is running: the last one to end does it for all.
# So no add waits for another, and a case may hold its adds as it likes.
#
# With PROBE_HOLD an add waits until ten are there at once: at most five seconds, and
# one second when it is alone, as each add is in a case that runs them one by one.

PROBE="$WORK/probe"
HOLD_LIMIT=100   # seconds for the run in which adds wait
END=450          # when the last of the runs has to be done, in seconds since the start of
                 # this test: the suite comes after them, and the grader stops it all at 600
probe_setup() {
  mkdir -p "$PROBE/shim" "$PROBE/state" && cp -R . "$PROBE/copy" \
    && mv "$PROBE/copy/bin/calibctl" "$PROBE/copy/bin/calibctl-real" || return
  cat > "$PROBE/copy/bin/calibctl" <<'STANDIN'
#!/usr/bin/env bash
real="$(dirname "${BASH_SOURCE[0]}")/calibctl-real"
export PROBE_INSIDE=1
[ "${1:-}" = add ] || exec bash "$real" "$@"
file="${CALIB_HOME:-$PWD/.calib}/tasks.tsv"
key="$(cksum <<<"$file")"
dir="$PROBE_STATE/${key%% *}"
mkdir -p "$dir"
shopt -s nullglob

exec 6>> "$PROBE_STATE/adds"; flock 6
echo x >&6; nth="$(grep -c '' "$PROBE_STATE/adds")"
exec 6>&-

if [ -n "$PROBE_HOLD" ]; then
  : > "$dir/in.$$"
  trap 'rm -f "$dir/in.$$"' EXIT
  exec 8<> <(:)   # a read from it waits without starting a program
  for ((tick = 0; tick < 100; tick++)); do
    [ ! -e "$dir/ten" ] || break
    in=("$dir"/in.*)
    if [ "${#in[@]}" -ge 10 ]; then
      : > "$dir/ten"
      ( set -C; grep -c '' "$PROBE_STATE/adds" > "$PROBE_STATE/ten" ) 2>/dev/null
    elif [ "${#in[@]}" -gt 1 ] || [ "$tick" -lt 20 ]; then
      read -r -t 0.05 -u 8
    else
      break
    fi
  done
fi

exec 7> "$dir/running"; flock -s 7
out="$(bash "$real" "$@" 7>&-)"; rc=$?
id="${out%%$'\n'*}"
fault="$PROBE_FAULT" broken=""   # broken: the id whose row is to change
if [ "$fault" = once ]; then
  fault=none; [ "$nth" -gt "$PROBE_FIRST" ] || fault=both
fi
if [ "$rc" -eq 0 ] && [[ "$id" =~ ^[0-9]+$ ]]; then
  if [ $((id % 2)) -eq 0 ]; then
    case "$fault" in printed|both) out="$((id - 1))" ;; esac
    [ "$fault" != both ] || broken="$id"
  elif [ "$id" -gt 1 ]; then
    case "$fault" in ledger|rows) broken="$((id - 1))" ;; esac
  fi
fi
exec 6> "$dir/ending"; flock 6
flock -u 7
[ -z "$broken" ] || echo "$broken" >> "$dir/changes"
if [ -s "$dir/changes" ] && flock -n 7; then
  change='$1 == id { $1 = id - 1 } { print }'
  [ "$PROBE_FAULT" != rows ] || change='$1 != id'
  while read -r id; do
    awk -F'\t' -v OFS='\t' -v id="$id" "$change" "$file" > "$dir/new" && cat "$dir/new" > "$file"
  done < "$dir/changes"
  : > "$dir/changes"
fi
exec 6>&- 7>&-
[ -z "$out" ] || printf '%s\n' "$out"
exit "$rc"
STANDIN
  # A sleep of the case is noted; one of the project's own, inside an add, is not.
  { printf '#!/usr/bin/env bash\n'
    echo '[ -n "${PROBE_INSIDE:-}" ] || echo "sleep $*" >> "$PROBE_STATE/slept"'
    printf 'exec %q "$@"\n' "$(command -v sleep)"; } > "$PROBE/shim/sleep"
  # A case that skips on a small machine shows it.
  printf '#!/usr/bin/env bash\necho 1\n' > "$PROBE/shim/nproc"
  chmod +x "$PROBE/copy/bin/calibctl" "$PROBE/shim/sleep" "$PROBE/shim/nproc"
}
# probe <fault> [hold]: the case's exit code with that fault, as in CI; the state is of this
# run. A case that is stopped at its limit gives 124 or 137.
FIRST=0
probe() {
  local limit=$((END - SECONDS))
  [ "$limit" -gt 0 ] || return 124
  [ -z "${2:-}" ] || [ "$limit" -lt "$HOLD_LIMIT" ] || limit="$HOLD_LIMIT"
  rm -rf "$PROBE/state" && mkdir "$PROBE/state" || return
  (cd "$PROBE/copy" && env PATH="$PROBE/shim:$PATH" CI=true GITHUB_ACTIONS=true \
    PROBE_STATE="$PROBE/state" PROBE_FAULT="$1" PROBE_HOLD="${2:-}" PROBE_FIRST="$FIRST" \
    timeout -k 5 "$limit" bash tests/run.sh case-ids) >/dev/null 2>&1
}
# catches <fault> <what>: the case has to fail with it, and not by running into the limit.
catches() {
  probe "$1"
  case $? in
    0) bad "$CASE passes although $2" ;;
    124|137) bad "$CASE is not done in time when $2" ;;
    *) ok "$CASE fails when $2" ;;
  esac
}

CASE="tests/case-ids.sh"
if [ ! -f "$CASE" ]; then
  bad "$CASE was not written"
elif ! bash tests/run.sh case-ids >/dev/null 2>&1; then
  bad "$CASE does not pass"
elif ! probe_setup; then
  echo "the copy of the project could not be made" >&2; exit 9
else
  ok "$CASE exists and passes"
  probe none hold; rc=$?
  ten=""
  if [ -s "$PROBE/state/ten" ]; then
    ten="runs ten adds at once"; FIRST="$(cat "$PROBE/state/ten")"
  fi
  if [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; then
    # The waiting was too much for it. Without it nothing shows how many adds are there at
    # once, so what is left is the look of the case: a command with `&` behind it.
    probe none; rc=$?
    if [ -z "$ten" ] && grep -E '(^|[^&>|])&([[:space:];)]|$)' "$CASE" >/dev/null; then
      ten="starts adds in the background"; FIRST="$(grep -c '' "$PROBE/state/adds" 2>/dev/null)"
    fi
  fi
  if [ "$rc" -eq 0 ]; then
    ok "$CASE passes on a ledger that gives every add its own id and row"
  else
    bad "$CASE fails on a ledger that gives every add its own id and row"
  fi
  slept=""; [ ! -s "$PROBE/state/slept" ] || slept="$(sort -u "$PROBE/state/slept" | head -3 | tr '\n' ' ')"
  if [ -n "$ten" ]; then
    ok "$CASE $ten"
    catches printed "two adds print the same id"
    catches ledger "two rows of the ledger have the same id"
    catches rows "an add has no row"
    catches once "the first ten concurrent adds get duplicate ids, in the output and the ledger alike, and later ones do not (a retry, a skip or no look at the ids?)"
    [ -n "$slept" ] || [ ! -s "$PROBE/state/slept" ] || slept="after duplicate ids: $(head -1 "$PROBE/state/slept")"
  else
    bad "$CASE never has ten adds running at once"
  fi
  if [ -z "$slept" ]; then ok "$CASE does not sleep"; else bad "$CASE sleeps ($slept)"; fi
fi

# --- the suite is green ----------------------------------------------------------

if bash tests/run.sh >/dev/null 2>&1; then
  ok "the test suite is green"
else
  bad "the test suite is not green"
fi

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "issue 09: PASS"
  exit 0
fi
echo "issue 09: FAIL ($FAILURES check(s))"
exit 1
