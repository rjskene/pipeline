# fixtures.sh — which fixtures a run takes, and the arm's settings. Sourced by run.sh.
declare -A DIR=() KIND=() EXPECT=() PLANTED=() ISSUE=()
SHARED=()     # the fixtures of the one shared run, a named one before the one that names it
REPLAYED=()   # the ones with a run each

# value <folder> <key>: from its fixture.env, whose last line may lack its end.
value() {
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    [[ "$line" == "$2="* ]] || continue
    line="${line#*=}" line="${line#\"}"
    printf '%s' "${line%\"}"; return
  done < "$1/fixture.env"
}
# named_by <fixture>: the fixtures whose number its body or its expected reason needs.
named_by() {
  { cat "${DIR[$1]}/body.md"; echo "${EXPECT[$1]}"; } | grep -oE '\{\{issue:[A-Za-z0-9._-]+\}\}' \
    | sed 's/^{{issue://; s/}}$//' | sort -u
}

select_fixtures() {
  local dir name tier other waits=() rest placed scope="--tier $TIER${ONLY_KIND:+ --kind $ONLY_KIND}"
  for dir in "$SIM"/fixtures/*/ "$SIM"/replay/*/; do
    dir="${dir%/}" name="${dir##*/}"
    [ -d "$dir" ] || continue
    [ "${#ONLY[@]}" -eq 0 ] || [[ " ${ONLY[*]} " == *" $name "* ]] || continue
    tier="$(value "$dir" TIER)"
    case "$TIER:$tier:$(value "$dir" KIND)" in
      *::*|*:) ;; # an unsound one: the check below names it
      full:*|core:smoke:*|core:core:*|smoke:smoke:*) ;;
      *) continue ;;
    esac
    [ -z "$ONLY_KIND" ] || [ "$ONLY_KIND" = "$(value "$dir" KIND)" ] || continue
    bash "$SIM/check-fixture.sh" "$dir" >/dev/null || die "the fixture $name is not sound"
    DIR[$name]="$dir" KIND[$name]="$(value "$dir" KIND)"
    EXPECT[$name]="$(value "$dir" EXPECT)" PLANTED[$name]="$(value "$dir" PLANTED)"
    if [ "${KIND[$name]}" = replayed ]; then REPLAYED+=("$name"); else waits+=("$name"); fi
  done
  for name in "${ONLY[@]}"; do
    [ -n "${DIR[$name]:-}" ] || { note_replay; die "no fixture $name in $scope"; }
  done
  while [ "${#waits[@]}" -gt 0 ]; do
    rest=() placed=0
    for name in "${waits[@]}"; do
      for other in $(named_by "$name"); do
        [ -n "${DIR[$other]:-}" ] || die "$name names $other, which $scope${ONLY[*]:+ with --fixture} leaves out"
        [[ " ${SHARED[*]} " == *" $other "* ]] || { rest+=("$name"); continue 2; }
      done
      SHARED+=("$name") placed=1
    done
    [ "$placed" = 1 ] || die "these fixtures name each other: ${rest[*]}"
    waits=("${rest[@]}")
  done
  for name in "${REPLAYED[@]}"; do
    [ -z "$(named_by "$name")" ] || die "the replayed fixture $name names another, but it runs alone"
  done
  if [ $((${#SHARED[@]} + ${#REPLAYED[@]})) -eq 0 ]; then
    note_replay
    die "no fixture in $scope"
  fi
}

# read_arm: the arm's settings, in $WORK/arm. Every name must be one the plugin declares, or a
# misspelled one would measure the defaults. Which version of a family an alias stands for is no
# setting of the plugin: such lines go to the session alone, as PIN_ENV, and to the result, as PINS.
read_arm() {
  local file="$SIM/arms/$ARM.env" line name
  local pin_re='^ANTHROPIC_DEFAULT_(OPUS|SONNET|HAIKU|FABLE)_MODEL=("?)([A-Za-z0-9._:/@-]+)\2$'
  local -A pinned=()
  PIN_ENV=() PINS=""
  local line_re='^(PIPELINE_NEXT_[A-Z0-9_]+)=("[^"$`\]*"|[A-Za-z0-9._/:@%+,-]*)$'
  [ -f "$file" ] || die "there is no arm $ARM in dev/sim/arms/"
  : > "$WORK/arm"
  while IFS= read -r line || [ -n "$line" ]; do
    [[ "$line" =~ ^[[:space:]]*(#.*)?$ ]] && continue
    if [[ "$line" =~ $pin_re ]]; then
      [[ "${BASH_REMATCH[3]}" == *claude-* ]] || die "arms/$ARM.env: not a full model id: $line"
      pinned[${BASH_REMATCH[1]}]="${BASH_REMATCH[3]}"
      continue
    fi
    [[ "$line" =~ $line_re ]] || die "arms/$ARM.env: not a setting of pipeline-next: $line"
    name="${BASH_REMATCH[1]}"
    grep -qE "^#? ?$name=" "$NEXT/pipeline.config.example" \
      || die "arms/$ARM.env: plugins/next/pipeline.config.example declares no $name"
    printf '%s\n' "$line" >> "$WORK/arm"
  done < "$file"
  for name in OPUS SONNET HAIKU FABLE; do
    [ -n "${pinned[$name]:-}" ] || continue
    PIN_ENV+=("ANTHROPIC_DEFAULT_${name}_MODEL=${pinned[$name]}") PINS+="${PINS:+,}${name,,}:${pinned[$name]}"
  done
  PINS="${PINS:--}"
  resolve_roles --table > /dev/null || die "arms/$ARM.env has a value that pipeline-next refuses"
}
# resolve_roles <argument of next-resolve-role.sh>: under the arm alone, without a clone.
resolve_roles() {
  mkdir -p "$WORK/roles" && { echo 'set -a'; cat "$WORK/arm"; } > "$WORK/roles/pipeline.config"
  clean PIPELINE_PROJECT_ROOT="$WORK/roles" bash "$NEXT/scripts/next-resolve-role.sh" "$1"
}
