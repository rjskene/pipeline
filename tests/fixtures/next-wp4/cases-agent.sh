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
next_check - "the acceptance agent's text is at most 590 words" '[ "$(wc -w < "$AGENT")" -le 590 ]'
# The sentences are there. That an acceptance agent follows them, no test here shows.
next_check EV1-1 "the acceptance agent's text says that a test tries the refusal and leaves the issue's choice open" \
  'grep -qF "When the case expects that something happens or is refused, the test makes it happen" "$AGENT" \
   && grep -qF "Words found in a file are no such test, and an instruction refuses nothing. If the case leaves a choice, leave it open" "$AGENT"'
TOOLS=" $(sed -n 's/^tools: //p' "$AGENT" | tr -d ,) "
next_check - "the acceptance agent's tools hold Bash, Read, Edit and Write, and not Skill" \
  '[[ "$TOOLS" == *" Bash "* && "$TOOLS" == *" Read "* && "$TOOLS" == *" Edit "* && "$TOOLS" == *" Write "* && "$TOOLS" != *Skill* ]]'
TABLE="$KEEP"
