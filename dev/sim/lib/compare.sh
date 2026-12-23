# compare.sh — two arms side by side, from their result files. Sourced by run.sh.

# field <line> <key>
field() { local rest=" $1 "; [[ "$rest" == *" $2="* ]] || return 0; rest="${rest#* "$2"=}"; printf '%s' "${rest%% *}"; }
# middle <number>...: the middle value; of an even count, the mean of the middle two.
middle() {
  local -a v
  mapfile -t v < <(printf '%s\n' "$@" | sort -n)
  echo $(((v[($# - 1) / 2] + v[$# / 2]) / 2))
}

# compare <file>... -- <file>...
compare() {
  local -a setup_fields=(user_md mcp pins driver cli)
  local side=a file line name kind what label graded lines=0 na=0 nb=0 heading=0 diff tries setup ungraded="" sessions=()
  local -A files=([a]=0 [b]=0) runs=([a]=0 [b]=0) passed=() count=() kinds=() values=() arms=() seen=()
  for file in "$@"; do
    if [ "$file" = -- ]; then [ "$side" = a ] || usage "one -- between the two arms"; side=b; continue; fi
    [ -r "$file" ] || usage "no such result file: $file"
    files[$side]=$((files[$side] + 1)) graded=0 tries=0 sessions=()
    while IFS= read -r line; do
      case "$line" in
        "SIM-NOTE session="*) sessions+=("$line") ;;
        "SIM "*)
          name="$(field "$line" fixture)"
          kinds[$name]="$(field "$line" kind)"
          count[$side:$name]=$((${count[$side:$name]:-0} + 1))
          [ "$(field "$line" pass)" != yes ] || passed[$side:$name]=$((${passed[$side:$name]:-0} + 1))
          # The first loop that ended green is the executor's; what follows it are repairs.
          what="$(field "$line" green_tries)"
          case "$what" in
            "") tries="" ;;
            [0-9]*) [ -z "$tries" ] || tries=$((tries + ${what%%,*})) ;;
          esac ;;
        "SIM-TOTAL "*)
          graded=1 runs[$side]=$((runs[$side] + 1))
          arms[$side]+="$(field "$line" tier)/$(field "$line" arm)"$'\n'
          values[$side:tokens]+=" $(field "$line" tokens)" values[$side:wall]+=" $(field "$line" wall)"
          values[$side:weighted]+=" $(field "$line" weighted)" ;;
      esac
    done < "$file"
    if [ "$graded" = 0 ]; then ungraded+="SIM-NOTE no-grade=$file"$'\n'; continue; fi
    values[$side:green_tries]+=" $tries"
    [ "${#sessions[@]}" -gt 0 ] || sessions=("")
    for line in "${sessions[@]}"; do for what in "${setup_fields[@]}"; do
      name="$(field "$line" "$what")"
      # An older result does not say it, so it may be anything.
      if [ -z "$name" ]; then seen[$what]=differs; continue; fi
      [ "${seen[$what]:-$name}" = "$name" ] || name=differs
      seen[$what]="$name"
    done; done
  done
  [ "${files[a]}" -gt 0 ] && [ "${files[b]}" -gt 0 ] || usage "--compare needs files on both sides of --"
  [ "${runs[a]}" -gt 0 ] && [ "${runs[b]}" -gt 0 ] || die "one side has no graded run"
  setup=""
  for what in "${setup_fields[@]}"; do [ "${seen[$what]}" != differs ] || setup+=" $what"; done
  [ -z "$setup" ] || echo "SIM-COMPARE differs: setup$setup"
  printf '%s' "$ungraded"
  for side in a b; do
    what="$(printf '%s' "${arms[$side]}" | sort -u | paste -sd,)"
    echo "SIM-COMPARE side=$side tier/arm=$what runs=${runs[$side]}$([ "${runs[$side]}" -ge 3 ] || echo ' single run')"
    [[ "$what" != *,* ]] || say "side $side mixes tiers or arms: $what"
  done
  # Fewer than three runs say little, whatever they show.
  label=""; [ "${runs[a]}" -ge 3 ] && [ "${runs[b]}" -ge 3 ] || label=" single run"
  while read -r kind name; do
    if [ "$kind" = replayed ] && [ "$heading" = 0 ]; then echo "SIM-NOTE replayed: agrees with the merged fix"; heading=1; fi
    na="${count[a:$name]:-0}" nb="${count[b:$name]:-0}"
    local pa="${passed[a:$name]:-0}" pb="${passed[b:$name]:-0}"
    # Two or more of three: at least two runs apart, and two thirds of the runs.
    diff=$((pa * nb - pb * na)) what="no difference seen"
    if [ "$na" -gt 0 ] && [ "$nb" -gt 0 ] && [ $((3 * ${diff#-})) -ge $((2 * na * nb)) ] \
      && { [ $((pa - pb)) -ge 2 ] || [ $((pb - pa)) -ge 2 ]; }; then what=differs; fi
    lines="$label"; [ "$na" -ge 3 ] && [ "$nb" -ge 3 ] || lines=" single run"
    echo "SIM-COMPARE fixture=$name a=$pa/$na b=$pb/$nb $what$lines"
  done < <(for name in "${!kinds[@]}"; do echo "${kinds[$name]} $name"; done | sort -k1,1 -k2,2)
  # An older result can lack a field; then its side has no middle value.
  side_middle() { # <side> <field>
    local -a v; read -ra v <<<"${values[$1:$2]}"
    if [ "${#v[@]}" -lt "${runs[$1]}" ]; then echo n/a; else middle "${v[@]}"; fi
  }
  for what in tokens weighted wall green_tries; do
    echo "SIM-COMPARE middle=$what a=$(side_middle a "$what") b=$(side_middle b "$what")$label"
  done
}
