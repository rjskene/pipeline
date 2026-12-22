#!/bin/bash
# test-next-words — the skill and agent text of pipeline-next. The word budget (WP1 case
# 9): together at most 6,000 words, because an agent pays for every one it loads. And two
# rules for every file: a name and a description, and no positional reference in a fence.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
CAP=6000

# words <plugin dir>: the words in every *.md under skills/ and agents/. A folder that
# does not exist counts 0. Each file is counted alone, so that a file without a final
# newline does not join its last word to the next file's first.
words() {
  local dir
  for dir in "$1/skills" "$1/agents"; do
    [ ! -d "$dir" ] || find "$dir" -type f -name '*.md' -exec sh -c 'for f; do wc -w < "$f"; done' _ {} +
  done | awk '{ n += $1 } END { print n + 0 }'
}
within_cap() { [ "$(words "$1")" -le "$CAP" ]; }

echo "  plugins/next skills and agents: $(words "$REPO_ROOT/plugins/next") of $CAP words"
next_check WP1-9 "the skills and agents total at most $CAP words" 'within_cap "$REPO_ROOT/plugins/next"'

# The same check on a scratch plugin, at the cap and one word over it.
filler() { yes word | head -n "$1"; }
next_check - "control: a plugin without either folder counts 0" '[ "$(words "$T")" -eq 0 ]'
mkdir -p "$T/skills/one/references"
filler 3000 > "$T/skills/one/SKILL.md"; filler 1000 > "$T/skills/one/references/more.md"
next_check - "control: a missing agents folder counts 0" '[ "$(words "$T")" -eq 4000 ]'
mkdir "$T/agents"; filler 2000 > "$T/agents/two.md"
next_check - "control: exactly $CAP words pass" '[ "$(words "$T")" -eq "$CAP" ] && within_cap "$T"'
printf ' word' >> "$T/agents/two.md"
next_check - "control: one more word fails" '! within_cap "$T"'

# no_frontmatter <plugin dir>: the skills and agents that do not open with frontmatter
# holding a non-empty name and description.
no_frontmatter() {
  local f
  for f in "$1"/skills/*/SKILL.md "$1"/agents/*.md; do
    [ ! -f "$f" ] || awk '
      NR == 1 { if ($0 != "---") exit; next }
      $0 == "---" { closed = 1; exit }
      /^name:[ \t]*[^ \t]/ { name = 1 }
      /^description:[ \t]*[^ \t]/ { description = 1 }
      END { exit !(closed && name && description) }' "$f" || echo "${f#"$1"/}"
  done
}
# The root test's own scan of a bash fence for $0, $1 and so on, which the harness
# replaces with the skill's arguments. That test reads only the root skills.
eval "$(sed -n '/^scan() {/,/^}/p' "$REPO_ROOT/tests/test-skill-fence-positional-args.sh")"
positional() {
  local f
  [ ! -d "$1/skills" ] || find "$1/skills" -type f -name '*.md' | sort | while IFS= read -r f; do
    scan "$f" | sed "s#^#${f#"$1"/}:#"
  done
}
OUT="$(no_frontmatter "$REPO_ROOT/plugins/next")"; [ -z "$OUT" ] || printf '    %s\n' "$OUT"
next_check - "every skill and agent has a name and a description" '[ -z "$OUT" ]'
OUT="$(positional "$REPO_ROOT/plugins/next")"; [ -z "$OUT" ] || printf '    %s\n' "$OUT"
next_check - "no positional reference in a skill" '[ -z "$OUT" ]'

C="$T/control"; mkdir -p "$C/skills/"{good,late,empty}"/references" "$C/agents"
printf '%s\n' --- 'name: a' 'description: "b"' --- 'Prose may say $1.' '```bash' 'echo "$HOME"' '```' > "$C/skills/good/SKILL.md"
printf '%s\n' 'name: a' --- 'description: b' --- > "$C/skills/late/SKILL.md"
printf '%s\n' --- 'name: a' 'description:' --- 'description: b' > "$C/skills/empty/SKILL.md"
printf '%s\n' --- 'name: a' 'description: b' > "$C/agents/open.md"
next_check - "control: frontmatter that is late, half empty or never closed is seen" \
  '[ "$(no_frontmatter "$C" | sort | xargs)" = "agents/open.md skills/empty/SKILL.md skills/late/SKILL.md" ]'
printf '%s\n' '```bash' "awk '{print \$2}'" '```' > "$C/skills/good/references/more.md"
next_check - "control: a reference in a fence is seen, one in prose is not" \
  '[ "$(positional "$C" | cut -d: -f1)" = "skills/good/references/more.md" ]'
next_done
