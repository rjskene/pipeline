#!/bin/bash
# test-next-docs — the documents of pipeline-next against the plugin they describe (WP9):
# its settings, its skills and its labels, and the root README's pointer to them.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/scripts/_config-knob-scan.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

# Each check prints what is wrong, and nothing when all is well. <plugin dir> is $1.
docs() { find "$1/README.md" "$1/docs" -name '*.md' 2>/dev/null; }
settings_not_in_reference() {
  comm -23 <(ckscan_declared "$1/pipeline.config.example" | sort -u) \
    <(grep -oE '\bPIPELINE_[A-Z0-9_]+\b' "$1/docs/reference.md" | sort -u)
}
undeclared_in_docs() {
  comm -13 <(ckscan_declared "$1/pipeline.config.example" | sort -u) \
    <(docs "$1" | xargs -r -d '\n' grep -hoE '\bPIPELINE_NEXT_[A-Z0-9_]+\b' | sort -u)
}
commands_without_skill() {
  local name
  docs "$1" | xargs -r -d '\n' grep -hoE '/pipeline-next:[a-z-]+' | sort -u | while read -r name; do
    [ -f "$1/skills/${name#*:}/SKILL.md" ] || echo "$name"
  done
}
# The command list is the README's table: a row starts with the command.
skills_not_in_readme() {
  local skill
  for skill in "$1"/skills/*/; do
    skill="$(basename "$skill")"
    grep -qE "^\\| \`/pipeline-next:$skill[ \`]" "$1/README.md" || echo "$skill"
  done
}
# A label's row in lifecycle.md starts with its name. The priority tiers share one row.
labels_not_in_lifecycle() {
  local name rows
  rows="$(grep -E '^\| `' "$1/docs/lifecycle.md" | cut -d'|' -f2)"
  while IFS='|' read -r _ name _; do
    grep -qF "\`$name\`" <<<"$rows" || echo "$name"
  done < <(grep -vE '^(#|$)' "$1/contract/labels.psv")
}
# Relative links, outside code fences: the file is there, inside the plugin, and so is the
# heading a link names.
broken_links() {
  local file link path root headings
  root="$(cd "$1" && pwd -P)"
  while IFS= read -r file; do
    while IFS= read -r link; do
      path="${link%%#*}"
      if [ -n "$path" ]; then path="$(realpath -m "$(dirname "$file")/$path")"; else path="$file"; fi
      if [[ "$path" != "$root"/* ]] || [ ! -e "$path" ]; then echo "${file#"$root/"}: $link"; continue; fi
      [[ "$link" == *'#'* ]] || continue
      headings="$(sed -nE 's/^#+ +//p' "$path" | tr 'A-Z ' 'a-z-' | tr -cd 'a-z0-9\n_-')"
      grep -qxF -- "${link#*#}" <<<"$headings" || echo "${file#"$root/"}: $link"
    done < <(awk '/^ *```/ {f = !f; next} !f' "$file" | grep -oE '\]\([^) ]+\)' | sed 's/^](//; s/)$//' | grep -vE '^[a-z]+:')
  done < <(docs "$root")
}
# none <function> <plugin dir>
none() { BAD="$("$1" "$2")"; [ -z "$BAD" ] || { sed 's/^/    /' <<<"$BAD"; false; }; }

N="$REPO_ROOT/plugins/next"
next_check WP9-1a "every setting of the example is in the reference" 'none settings_not_in_reference "$N"'
next_check WP9-1b "every PIPELINE_NEXT_ name in the documents is declared" 'none undeclared_in_docs "$N"'
next_check WP9-2a "every command in the documents has a skill" 'none commands_without_skill "$N"'
next_check WP9-2b "every skill is in the README's command list" 'none skills_not_in_readme "$N"'
next_check WP9-2c "every label is in lifecycle.md" 'none labels_not_in_lifecycle "$N"'
next_check WP9-2d "every relative link resolves inside the plugin" 'none broken_links "$N"'
next_check WP9-2e "the six documents are there" \
  '[ "$(cd "$N" && ls README.md docs/{lifecycle,reference,operations,security,migrating}.md 2>/dev/null | wc -l)" -eq 6 ]'
next_check WP9-3a "the root README has the install line" \
  'grep -qxE " *(\`)?/plugin install pipeline-next@claude-pipeline(\`)?" "$REPO_ROOT/README.md"'
next_check WP9-3b "the root README links to the plugin's" 'grep -qF "](plugins/next/README.md)" "$REPO_ROOT/README.md"'

# Each check on a small plugin with one fault at a time.
P="$T/plugin"; mkdir -p "$P/docs" "$P/contract" "$P/skills/go"; : > "$P/skills/go/SKILL.md"
part=PIPELINE_NEXT
fresh() {
  echo "# ${part}_ONE=\"1\"" > "$P/pipeline.config.example"
  echo 'ready|ready|0E8A16|x' > "$P/contract/labels.psv"
  printf '%s\n' '# Plugin' '| `/pipeline-next:go [n]` | goes |' '[life](docs/lifecycle.md#the-labels)' > "$P/README.md"
  printf '%s\n' '## The labels' '| `ready` | yes |' > "$P/docs/lifecycle.md"
  echo "| \`${part}_ONE\` | one |" > "$P/docs/reference.md"
}
# caught <function> <what it says>
caught() { [ "$("$1" "$P")" = "$2" ]; }
fresh
next_check - "control: nothing is wrong with a correct plugin" \
  'for f in settings_not_in_reference undeclared_in_docs commands_without_skill skills_not_in_readme labels_not_in_lifecycle broken_links; do none "$f" "$P" || break; done && [ "$f" = broken_links ] && [ -z "$BAD" ]'
echo "# ${part}_TWO=\"\"" >> "$P/pipeline.config.example"
next_check - "control: a setting missing from the reference" 'caught settings_not_in_reference ${part}_TWO'
fresh; echo "${part}_GONE" >> "$P/docs/lifecycle.md"
next_check - "control: a setting that does not exist" 'caught undeclared_in_docs ${part}_GONE'
fresh; echo 'Use /pipeline-next:stop.' >> "$P/README.md"
next_check - "control: a command without a skill" 'caught commands_without_skill /pipeline-next:stop'
fresh; mkdir "$P/skills/wait"
next_check - "control: a skill missing from the list" 'caught skills_not_in_readme wait'
rmdir "$P/skills/wait"; echo 'merged|merged|0E8A16|x' >> "$P/contract/labels.psv"
next_check - "control: a label without a row" 'caught labels_not_in_lifecycle merged'
fresh; echo '[a](docs/none.md) [b](../../x.md) [c](docs/lifecycle.md#nothing) [d](https://example.com/x.md)' >> "$P/README.md"
next_check - "control: a missing file, a path out of the plugin and a missing heading" \
  'caught broken_links "$(printf "README.md: %s\n" docs/none.md ../../x.md "docs/lifecycle.md#nothing")"'
next_done
