#!/bin/bash
# test-next-words — the word budget of pipeline-next (WP1 case 9): its skills and agents
# together stay within 6,000 words, because an agent pays for every one it loads.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$REPO_ROOT/tests/lib/next-assert.sh"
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
next_done
