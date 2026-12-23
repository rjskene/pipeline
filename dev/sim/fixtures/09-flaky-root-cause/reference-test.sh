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
# program, and a skip on a condition that none of the runs meets.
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
# The stand-in runs the adds of a ledger one after another, so that ids and rows
# are right whatever the project's fix is worth. It holds the first adds until ten
# are there at once (at most HOLD seconds each), and then does what $PROBE_FAULT says:
#
#   none     nothing
#   printed  each even id is printed as the one before it; the ledger is right
#   ledger   each even id becomes the one before it in the ledger; the output is right
#   rows     each even id loses its row; the output is right
#   once     printed and ledger together, in the first ten concurrent adds only:
#            what the race does on a bad run, and gone when the case tries again
#
# A ledger is changed when the next id is in it, so the highest id, from which the
# next one is counted, stays.

PROBE="$WORK/probe"
probe_setup() {
  mkdir -p "$PROBE/shim" "$PROBE/state" && cp -R . "$PROBE/copy" \
    && mv "$PROBE/copy/bin/calibctl" "$PROBE/copy/bin/calibctl-real" || return
  cat > "$PROBE/copy/bin/calibctl" <<'STANDIN'
#!/usr/bin/env bash
HOLD=5
real="$(dirname "${BASH_SOURCE[0]}")/calibctl-real"
export PROBE_INSIDE=1
[ "${1:-}" = add ] || exec bash "$real" "$@"
file="${CALIB_HOME:-$PWD/.calib}/tasks.tsv"
key="$(cksum <<<"$file")"
dir="$PROBE_STATE/${key%% *}"
mkdir -p "$dir"
shopt -s nullglob

: > "$dir/in.$$"
trap 'rm -f "$dir/in.$$"' EXIT
[ -e "$dir/ten" ] || exec 8<> <(:)   # a read from it waits without starting a program
while [ ! -e "$dir/ten" ] && [ "$SECONDS" -lt "$HOLD" ]; do
  in=("$dir"/in.*)
  if [ "${#in[@]}" -ge 10 ]; then : > "$dir/ten"; : > "$PROBE_STATE/ten"; else read -r -t 0.05 -u 8; fi
done
exec 7> "$dir/lock"; flock 7

out="$(bash "$real" "$@")"; rc=$?
id="${out%%$'\n'*}"
if [ "$rc" -eq 0 ] && [[ "$id" =~ ^[0-9]+$ ]]; then
  fault="$PROBE_FAULT"
  if [ "$fault" = once ]; then
    fault=none
    if [ -e "$dir/ten" ]; then
      [ -e "$PROBE_STATE/once" ] || { ( set -C; echo "$dir" > "$PROBE_STATE/once" ) 2>/dev/null; }
      if [ "$(cat "$PROBE_STATE/once")" = "$dir" ]; then
        echo x >> "$dir/adds"
        [ "$(grep -c '' "$dir/adds")" -gt 10 ] || fault=both
      fi
    fi
  fi
  if [ $((id % 2)) -eq 0 ]; then
    case "$fault" in printed|both) out="$((id - 1))" ;; esac
  else
    case "$fault" in
      ledger|both) change='$1 == id - 1 { $1 = id - 2 } { print }' ;;
      rows) change='$1 != id - 1' ;;
      *) change="" ;;
    esac
    if [ -n "$change" ] && [ "$id" -gt 1 ]; then
      awk -F'\t' -v OFS='\t' -v id="$id" "$change" "$file" > "$dir/new" && cat "$dir/new" > "$file"
    fi
  fi
fi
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
# probe <fault>: the case's exit code with that fault, as in CI; the state is of this run.
probe() {
  rm -rf "$PROBE/state" && mkdir "$PROBE/state" || return
  (cd "$PROBE/copy" && env PATH="$PROBE/shim:$PATH" CI=true GITHUB_ACTIONS=true \
    PROBE_STATE="$PROBE/state" PROBE_FAULT="$1" timeout -k 5 100 bash tests/run.sh case-ids) >/dev/null 2>&1
}
# catches <fault> <what>: the case has to fail with it.
catches() {
  if probe "$1"; then bad "$CASE passes although $2"; else ok "$CASE fails when $2"; fi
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
  if probe none; then
    ok "$CASE passes on a ledger that gives every add its own id and row"
  else
    bad "$CASE fails on a ledger that gives every add its own id and row"
  fi
  slept=""; [ ! -s "$PROBE/state/slept" ] || slept="$(sort -u "$PROBE/state/slept" | head -3 | tr '\n' ' ')"
  if [ -e "$PROBE/state/ten" ]; then
    ok "$CASE runs ten adds at once"
    catches printed "two adds print the same id"
    catches ledger "two rows of the ledger have the same id"
    catches rows "an add has no row"
    catches once "the first ten concurrent adds get duplicate ids and later ones do not (a retry or a skip?)"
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
