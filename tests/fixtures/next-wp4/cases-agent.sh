# cases-agent.sh — the acceptance agent's text: what it returns is what `record` reads.
AGENT="$NEXT/agents/acceptance.md"
RETURN="$(sed -n '/^## Return the case table/,/^## Check again/p' "$AGENT")"
lock_project agent
mkdir -p "$W/tests"; git -C "$W" mv tests/test_old.py tests/other.py; branch_commit
TABLE="$(grep -v blocked <<<"$RETURN")"; record; M="$(json "$OUT")"
TABLE="$RETURN"; record
next_check - "the acceptance agent names what it returns" \
  '[[ "$RETURN" == *"end your reply with the same table"* && "$RETURN" == *cases.md* ]] \
   && [ "$(jq -r ".cases[].mode" <<<"$M" | xargs)" = "fail-first regression review" ] \
   && [ "$RC" -eq 3 ] && [[ "$ERR" == *"A4: the reason"* ]]'
next_check - "the acceptance agent's text is at most 530 words" '[ "$(wc -w < "$AGENT")" -le 530 ]'
TOOLS=" $(sed -n 's/^tools: //p' "$AGENT" | tr -d ,) "
next_check - "the acceptance agent's tools hold Bash, Read, Edit and Write, and not Skill" \
  '[[ "$TOOLS" == *" Bash "* && "$TOOLS" == *" Read "* && "$TOOLS" == *" Edit "* && "$TOOLS" == *" Write "* && "$TOOLS" != *Skill* ]]'
TABLE="$KEEP"
