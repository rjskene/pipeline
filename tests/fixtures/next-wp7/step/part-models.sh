# --- Model and effort of a first try (#1810) ------------------------------------------------
# resolved <ROLE> [<issue>]: what next-resolve-role.sh prints for them, as "model= effort=".
resolved() {
  (cd "$P" && env -i PATH="$D/bin:$PATH" HOME="$T" bash "$REPO_ROOT/plugins/next/scripts/next-resolve-role.sh" "$@" 2>/dev/null </dev/null) \
    | sed -nE 's/.* MODEL=([a-z]+) EFFORT=([a-z]+) REASON=([a-z-]+) .*/model=\1 effort=\2 reason=\3/p'
}
# off_table: the first-try dispatches so far whose values are not the resolver's.
off_table() {
  local line role n search want
  search="$(resolved SEARCH | sed -E 's/ reason=.*//; s/(model|effort)=/search_&/g')"
  while IFS= read -r line; do
    role="$(field "$line" role)" n="$(field "$line" issue)"
    want="$(resolved "${role^^}" "$n")"
    [ -n "$want" ] && [ -n "$search" ] && [[ "$line " == *" $want $search "* ]] || echo "$role #$n: $want $search"
  done < <(grep '^DISPATCH .* attempt=1 ' <<<"$ALL")
}
on_table() { local off; off="$(off_table)"; [ -z "$off" ] || { sed 's/^/    /' <<<"$off"; false; }; }
RISKY="$GOOD"$'\n\nIt decides who passes the authentication.'
two() { fresh; issue 1; issue 2 ready "${RISKY//src\/export.py/src\/2.txt}"; }

two; drive
next_check - "every first try has the model and effort of the table, for an ordinary issue and one with a security keyword" \
  'on_table && merged 1 && merged 2 && [ "$(sent "attempt=1 ")" = 6 ]'
next_check - "... which are not the same: the keyword moves the acceptance agent off its default" \
  '[ "$(sent "role=acceptance issue=1 .* model=fable effort=high reason=default ")" = 1 ] && [ "$(sent "role=acceptance issue=2 .* model=opus effort=xhigh reason=keyword ")" = 1 ]'

two; config PIPELINE_NEXT_{ACCEPTANCE,EXECUTOR,SEARCH}_MODEL=sonnet PIPELINE_NEXT_{ACCEPTANCE,EXECUTOR,SEARCH}_EFFORT=medium
UNTIL='role=executor' drive
next_check - "a user's setting is on the line of both issues" \
  'on_table && [ "$(sent "attempt=1 .* model=sonnet effort=medium reason=user search_model=sonnet search_effort=medium")" = 4 ]'

# The same look at a copy whose script leaves a value out, or has a fixed one.
NEXT_IS="$NEXT" bad=""
for cut in 's/ model=\$MODEL / /' 's/ effort=\$EFFORT / /' 's/ model=\$MODEL / model=opus /' 's/search_model=\$MODEL //' 's/ search_effort=\$EFFORT//'; do
  rm -rf "$D/copy"; cp -a "$NEXT_IS" "$D/copy"; sed -i "/line=\"DISPATCH\|search=\"search_model/$cut" "$D/copy/scripts/next-step.sh"
  two; NEXT="$D/copy"; step; NEXT="$NEXT_IS"
  ! cmp -s "$D/copy/scripts/next-step.sh" "$NEXT/scripts/next-step.sh" && [ "$(sent "attempt=1 ")" = 2 ] && [ -n "$(off_table)" ] || bad+=" [$cut]"
done
next_check - "control: a script that leaves a value out, or always prints the same, is seen" '[ -z "$bad" ] || { echo "   $bad"; false; }'
