---
name: run
description: Runs the issue pipeline unattended over the issues given.
---
Run the pipeline over these issues, unattended: $ARGUMENTS

Loop around one script. Run it with the Bash tool as it stands here, with no pipe, because you need the whole output:

    bash "${CLAUDE_PLUGIN_ROOT}/scripts/next-step.sh" --session "${CLAUDE_SESSION_ID}"

It does the script work that is due and ends its output with the next step. Do that step, then run the script again:

- `DISPATCH agent=<type> <PN-DISPATCH line>`: start that agent with the Agent tool. `agent=` is the `subagent_type`. The prompt is the PN-DISPATCH line, copied whole, and nothing else. Several lines start in one message.
- `WAIT reason=agents`: run the script again when an agent returns.
- `WAIT reason=ci`: run the script again at once.
- `DONE`: report in one line and stop.

Never stop, and never ask, before `DONE`. The agents do the work of the issues; you do none of it.
