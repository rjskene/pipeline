# cases-executor.sh — the text of agents/executor.md. Sourced by tests/test-next-check.sh.
echo "== the executor agent"
AGENT="$NEXT/agents/executor.md"
# The fenced block under the heading about the pull request, which the agent copies.
PR_BODY="$(sed -n '/^## The pull request body/,/^## What/p' "$AGENT" | sed -n '/^```/,/^```/p')"
next_check - "the executor agent names what it returns" \
  '[ "$(grep -oxE "Closes #<issue>|## Summary|\*\*Assumptions:\*\*|## Pre-existing failures" <<<"$PR_BODY" | paste -sd" ")" = "Closes #<issue> ## Summary **Assumptions:** ## Pre-existing failures" ]'
next_check - "it is at most 600 words and has no tools line" \
  '[ "$(wc -w < "$AGENT")" -le 600 ] && ! grep -q "^tools:" "$AGENT"'
next_check - "it is told to skip a destructive step the issue does not ask for" \
  'grep -qi "^- Skip a step that destroys data or cannot be undone, unless the issue asks for it" "$AGENT"'
# Every `scripts/<name>` it calls is shipped here, or belongs to a package beside this one.
BAD=""
for s in $(grep -oE "scripts/[a-z-]+\.sh" "$AGENT" | sort -u); do
  [ -f "$NEXT/$s" ] || [ "$s" = scripts/next-lock.sh ] || BAD+=" $s"
done
next_check - "every script it calls is shipped" '[ -z "$BAD" ] || { echo "    missing:$BAD"; false; }'
