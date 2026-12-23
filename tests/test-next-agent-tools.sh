#!/bin/bash
# test-next-agent-tools — which agents of pipeline-next carry a list of tools, and that a list
# holds what the agent's text needs: an agent cannot use, nor ask for, a tool it leaves out.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
AGENTS="$REPO_ROOT/plugins/next/agents"

# head_of <agent>: its frontmatter. listed <agent>: its tools, one per line.
head_of() { awk 'NR == 1 { next } $0 == "---" { exit } { print }' "$1"; }
listed() { head_of "$1" | sed -n 's/^tools: *//p' | tr ',' '\n' | sed 's/^ *//; s/ *$//'; }
holds() { [ "$(listed "$1" | grep -cx -- "$2")" = 1 ]; }
# lean <agent>: it has one list, with the four that every stage needs, and neither the Skill
# tool, whose listing is most of what a list saves, nor a pattern for every tool.
lean() {
  local tool
  [ "$(head_of "$1" | grep -c '^tools:')" = 1 ] || return 1
  for tool in Bash Read Edit Write; do holds "$1" "$tool" || return 1; done
  ! holds "$1" Skill && ! holds "$1" '\*'
}
dispatches() { grep -qi 'dispatch an agent' "$1"; }
calls_skill() { grep -q 'Skill tool' "$1"; }

for name in acceptance executor; do
  next_check ON2-1 "$name has a list with Bash, Read, Edit and Write, and neither Skill nor a bare *" 'lean "$AGENTS/$name.md"'
done
next_check ON2-2 "the executor's text dispatches an agent, and its list holds Agent" \
  'dispatches "$AGENTS/executor.md" && holds "$AGENTS/executor.md" Agent'
next_check ON2-3 "the acceptance agent's text dispatches none, and neither text calls a skill" \
  '! dispatches "$AGENTS/acceptance.md" && ! calls_skill "$AGENTS/acceptance.md" && ! calls_skill "$AGENTS/executor.md"'
for name in pr-eval repro; do
  next_check ON2-4 "$name has no list, so it keeps the project's own MCP tools" '! head_of "$AGENTS/$name.md" | grep "^tools:" > /dev/null'
done
next_check ON2-5 "every agent still has a name and a description" \
  '[ "$(for f in "$AGENTS"/*.md; do head_of "$f" | grep -E "^(name|description): *[^ ]" | cut -d: -f1; done | sort | uniq -c | xargs)" = "4 description 4 name" ]'
for name in acceptance executor pr-eval; do
  next_check ON2-6 "$name is told the timeout of a Bash call that runs tests" 'grep "timeout" "$AGENTS/$name.md" | grep 600000 > /dev/null'
done

# The checks above can fail.
agent() { printf '%s\n' --- 'name: x' "$1" --- 'tools: Bash, Read, Edit, Write' > "$T/x.md"; }
BAD=""
for line in 'description: none' 'tools: Bash, Read, Edit' 'tools: Bash, Read, Edit, Write, Skill' 'tools: Bash, Read, Edit, Write, *'; do
  agent "$line"; ! lean "$T/x.md" || BAD+=" [$line]"
done
agent 'tools: Bash, Read, Edit, Write'
next_check - "control: no list, a missing tool, Skill and a bare * are each seen" '[ -z "$BAD" ] && lean "$T/x.md"'
next_done
