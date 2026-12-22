#!/bin/bash
# test-next-config-names — the setting names of pipeline-next: what the plugin uses
# against what plugins/next/pipeline.config.example declares, and that example against
# the root one and the current plugin's prune scan (WP1 cases 6 to 8).
#
# The root config-drift lint scans tests/ too and reports an undeclared setting name
# outside this plugin's prefix. So the one invented name below is spelled in two parts.
set -uo pipefail

# The reverse check: every declared setting is read somewhere in the plugin. It is off
# because the packages that read most settings are not built yet. WP7 adds the last
# reader and sets this to 1.
NEXT_REVERSE_CHECK=0

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
EXAMPLE="$NEXT/pipeline.config.example"
ROOT_EXAMPLE="$REPO_ROOT/pipeline.config.example"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/scripts/_config-knob-scan.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
P=PIPELINE_NEXT
SHARED="$(printf '%s\n' PIPELINE_NEXT_BRANCH PIPELINE_NEXT_LABEL)"

# undeclared <plugin dir>: the names used outside the example that it does not declare.
# A token ending in `_` is the start of a name built at run time; one declared name that
# starts with it is enough.
undeclared() {
  local declared token
  declared="$(ckscan_declared "$1/pipeline.config.example")"
  while read -r token; do
    case "$token" in
      *_) grep -q "^$token" <<<"$declared" ;;
      *)  grep -qxF -- "$token" <<<"$declared" ;;
    esac || echo "$token"
  done < <(ckscan_referenced --exclude=pipeline.config.example "$1" | grep "^${P}_")
}

# unread <plugin dir>: the declared names that no code reads. Docs, markdown and comment
# lines do not count. A name built at run time counts when the code shows enough of it:
# a start longer than the shared prefix, or an ending after the variable, as in
# ${P}_${role}_MODEL. The shared prefix alone does not count, because it would cover
# every setting and the check could never fail.
unread() {
  local code tokens patterns name token
  code="$(grep -rhI --exclude=pipeline.config.example --exclude='*.md' --exclude-dir=docs \
    -e "${P}_" "$1" | grep -vE '^[[:space:]]*#')"
  tokens="$(grep -oE "\\b${P}_[A-Z0-9_]+\\b" <<<"$code" | sort -u)"
  patterns="$(grep -oE "\\b${P}_[A-Z0-9_]*(\\\$?\\{[^}]*\\}[A-Z0-9_]*)+" <<<"$code" \
    | sed -E 's/\$?\{[^}]*\}/[A-Z0-9_]+/g' | grep -E '_[A-Z0-9]+$' | sort -u)"
  while read -r name; do
    grep -qxF -- "$name" <<<"$SHARED"$'\n'"$tokens" && continue
    [ -n "$patterns" ] && grep -qxE -f <(echo "$patterns") <<<"$name" && continue
    while read -r token; do
      case "$token" in *_) [[ "$name" != "$token"* ]] || continue 2 ;; esac
    done <<<"$tokens"
    echo "$name"
  done < <(ckscan_declared "$1/pipeline.config.example" | grep "^${P}_")
}

# --- 6: names used and names declared ---------------------------------------------------
BAD="$(undeclared "$NEXT")"
next_check WP1-6a "every setting name used under plugins/next/ is declared in its example" '[ -z "$BAD" ]'
[ -z "$BAD" ] || sed 's/^/    not declared: /' <<<"$BAD"
next_check WP1-6b "the root config-drift test passes" \
  'bash "$REPO_ROOT/tests/test-config-drift-clean.sh" >/dev/null 2>&1'
if [ "$NEXT_REVERSE_CHECK" = 1 ]; then
  BAD="$(unread "$NEXT")"
  next_check WP1-6c "every setting its example declares is read under plugins/next/" '[ -z "$BAD" ]'
  [ -z "$BAD" ] || sed 's/^/    not read: /' <<<"$BAD"
else
  echo "  OFF: the reverse check (every declared setting is read); WP7 sets NEXT_REVERSE_CHECK=1"
fi

# Both checks on a small plugin, first correct and then with one fault at a time.
S="$T/plugin"; mkdir -p "$S/scripts" "$S/skills/one" "$S/docs"
printf '# %s=""\n' "${P}_BRANCH" "${P}_LABEL" "${P}_ALPHA" "${P}_ROLE_MODEL" "${P}_GROUP_ONE" \
  > "$S/pipeline.config.example"
{ echo "a=\"\${${P}_ALPHA:-}\""
  echo "m=\"${P}_\${role}_MODEL\""
  echo "g=\"${P}_GROUP_\$which\""; } > "$S/scripts/read.sh"
next_check - "control: a correct plugin has nothing undeclared and nothing unread" \
  '[ -z "$(undeclared "$S")" ] && [ -z "$(unread "$S")" ]'

echo "Set ${P}_BETA first." > "$S/skills/one/SKILL.md"
next_check - "control: an undeclared name in a skill is reported" '[ "$(undeclared "$S")" = "${P}_BETA" ]'
echo "x=\"${P}_OTHER_\$which\"" > "$S/skills/one/SKILL.md"
next_check - "control: the start of a built name that fits no declared name is reported" \
  '[ "$(undeclared "$S")" = "${P}_OTHER_" ]'

echo "# ${P}_BETA=\"\"" >> "$S/pipeline.config.example"
echo "Set ${P}_BETA first." | tee "$S/skills/one/SKILL.md" > "$S/docs/settings.txt"
{ echo "# ${P}_BETA is described here"; echo "v=\"${P}_\$name\""; } > "$S/scripts/other.sh"
next_check - "control: a name only in docs, markdown and a comment is reported as unread" \
  '[ "$(unread "$S")" = "${P}_BETA" ]'
echo "b=\"\$${P}_BETA\"" >> "$S/scripts/other.sh"
next_check - "control: once code reads it, it is not" '[ -z "$(unread "$S")" ]'

# --- 7: the two examples -----------------------------------------------------------------
BOTH="$(comm -12 <(ckscan_declared "$EXAMPLE") <(ckscan_declared "$ROOT_EXAMPLE"))"
next_check WP1-7 "the two examples share only PIPELINE_NEXT_BRANCH and PIPELINE_NEXT_LABEL" \
  '[ "$BOTH" = "$SHARED" ]'

# --- 8: a project's pipeline.config with every setting on ----------------------------------
HOST="$T/pipeline.config"
sed -E 's/^# (PIPELINE_[A-Z0-9_]+=)/\1/' "$EXAMPLE" > "$HOST"
stale() { (cd "$REPO_ROOT" && ckscan_stale_keys "$1" pipeline.config.example "$REPO_ROOT"); }
next_check - "the example itself assigns nothing" '! grep -qE "^[[:space:]]*PIPELINE_" "$EXAMPLE"'
next_check WP1-8a "every declared setting can be uncommented" \
  '[ "$(grep -oE "^PIPELINE_[A-Z0-9_]+" "$HOST" | sort)" = "$(ckscan_declared "$EXAMPLE")" ]'
next_check WP1-8b "the prune scan lists none of them" '[ -z "$(stale "$HOST")" ]'
# No stdin: with a socket there and an empty environment, bash takes itself for a remote
# shell and reads the machine's bashrc first, which fails under -u.
OUT="$(env -i "$BASH" --norc -euc '. "$1"' _ "$HOST" 2>&1 </dev/null)"; RC=$?
next_check WP1-8c "the file sources cleanly" '[ $RC -eq 0 ] && [ -z "$OUT" ]'
[ $RC -eq 0 ] && [ -z "$OUT" ] || echo "    exit $RC: $OUT"
# Not under the plugin's prefix: a script that builds names from the bare prefix makes
# the scan accept everything under it.
INVENTED="PIPELINE_""ZZ_INVENTED"
{ cat "$HOST"; echo "$INVENTED=1"; } > "$T/invented.config"
next_check WP1-8d "control: the scan lists an invented name, and only that" \
  '[ "$(stale "$T/invented.config")" = "$(wc -l < "$T/invented.config") $INVENTED" ]'
next_done
