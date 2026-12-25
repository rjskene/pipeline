# cases-executor.sh — the text of agents/executor.md. Sourced by tests/test-next-check.sh.
echo "== the executor agent"
AGENT="$NEXT/agents/executor.md"
# The fenced block under the heading about the pull request, which the agent copies.
PR_BODY="$(sed -n '/^## The pull request body/,/^## What/p' "$AGENT" | sed -n '/^```/,/^```/p')"
next_check - "the executor agent names what it returns" \
  '[ "$(grep -oxE "Closes #<issue>|## Summary|\*\*Assumptions:\*\*|## Pre-existing failures" <<<"$PR_BODY" | paste -sd" ")" = "Closes #<issue> ## Summary **Assumptions:** ## Pre-existing failures" ]'
TOOLS=" $(sed -n 's/^tools: //p' "$AGENT" | tr -d ,) "
next_check - "it is at most 660 words, and its tools hold Bash, Read, Edit, Write and Agent, and not Skill" \
  '[ "$(wc -w < "$AGENT")" -le 660 ] && [[ "$TOOLS" == *" Bash "* && "$TOOLS" == *" Read "* && "$TOOLS" == *" Edit "* && "$TOOLS" == *" Write "* && "$TOOLS" == *" Agent "* && "$TOOLS" != *Skill* ]]'
next_check - "it is told to skip a destructive step the issue does not ask for" \
  'grep -qi "^- Skip a step that destroys data or cannot be undone, unless the issue asks for it" "$AGENT"'
next_check - "it is told not to get a refused thing done another way" \
  'grep -q "^- \*\*When a hook refuses a call\*\*, do what its message says\. Never get the refused thing done another way" "$AGENT"'
BAD="" CALLED="$(grep -oE "scripts/[a-z-]+\.sh" "$AGENT" | sort -u)"
for s in $CALLED; do [ -f "$NEXT/$s" ] || BAD+=" $s"; done
next_check - "every script it calls is shipped" '[ -n "$CALLED" ] && [ -z "$BAD" ] || { echo "    missing:$BAD"; false; }'
