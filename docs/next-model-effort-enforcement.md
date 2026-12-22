# pipeline-next: which mechanism makes a dispatch run at the table's model and effort

Report of the one-off experiment in section 10 of the
[pipeline-next design](superpowers/specs/2026-12-20-pipeline-next-design.md). Run on
2026-12-22 with headless Claude Code 2.1.353. Nothing here ships.

Chosen mechanism: M2

Effort observed: yes

Cells not reached: none

M2 is the dispatch line: `next-step.sh` prints `model=` and `effort=` from the resolver, and
the run skill tells the session to pass both in the Agent call. It ran 108 of 108 dispatches
as the table says. **It did not win on that score:** M1, M4 and M5 also had 108 of 108, and
the spec's rule, "the lightest mechanism with full compliance", read literally names M1.
Why it is M2 all the same is under [The choice](#the-choice).

## Results

Dispatches that ran at the table's model and effort, of 36 in each cell:

| Mechanism | fresh | long | compacted |
|---|---|---|---|
| M1 skill text only | 36 | 36 | 36 |
| M2 the values on the dispatch line | 36 | 36 | 36 |
| M3 pins in the agent files | 14 | 14 | 14 |
| M4 a hook that refuses a mismatch | 36 | 36 | 36 |
| M5 a hook that rewrites the call | 36 | 36 | 36 |

- **M3 fails by design, not by chance.** A pin is one fixed pair per agent file. It misses the
  security-keyword fallback, the fresh executor (the same file as the first one, on another
  model) and every user setting: 36 of 54 right with the default table, 6 of 54 with user
  settings. The share depends on the slate, so read it as "cannot follow the table".
- **M4 refused 106 of its 108 dispatches once** before they ran right, because its skill text
  said nothing about models. Every refused call came back right at the second try. That is one
  extra Agent call per dispatch, and a fresh session took 50 s on average against M2's 32 s.
- **M5** needed no second try.

The counts per cell are in [results.tsv](../dev/experiments/model-effort-enforcement/results.tsv),
every dispatch in [dispatches.tsv](../dev/experiments/model-effort-enforcement/dispatches.tsv).

## The choice

M2 over M1, for reasons that do not come from the scores:

- **M1 breaks the dispatch record.** `next-on-agent-stop.py` compares what an agent ran at with
  the `model=` and `effort=` of its dispatch line. Fed a line without them, it writes
  `match: false` for a dispatch that ran right.
- **M1 cannot follow a change in mid-run.** In WP7
  ([#1807](https://github.com/rjskene/pipeline/pull/1807), open at the time of writing) a
  second try can go to the fallback model (`reason=fallback`). Only `next-step.sh` knows that.
- **M1 is a second resolver, in prose.** The spec's 6.9 wants one resolver for dispatch, table
  and checks. M1's text repeats its defaults and rules in 110 words; M2's is 16.
- **M1 had help here.** The stub's line told it `keyword=yes`. Text alone cannot know that.

M2 over M4 and M5: they add a hook and gained nothing measurable.

**When to go further.** `next-run-summary.sh` lists every dispatch that did not run as its line
says. If it ever shows one, add the M4 check to `next-run-guard.py`, which WP7 already registers
on the Agent tool. That check must compare the call with the line, not resolve the role again,
or it would refuse the mid-run fallback.

The follow-up issue is [#1810](https://github.com/rjskene/pipeline/issues/1810): tests that keep
M2 in place.

## Can the effort be observed? (spike V3)

Yes. A stand-in for the API on localhost received the real requests of a headless session, with
a made-up key and nothing forwarded. In 12 of 12 cases the `model` and `output_config.effort` in
the request equalled what the subagent's transcript and the SubagentStop hook reported: all five
efforts on Opus; Fable, Haiku and Sonnet at one or two each; and three calls that left out the
effort, or both. Those three ran at `medium`, the parent's effort in this run. The 12 rows are in
[wire.tsv](../dev/experiments/model-effort-enforcement/wire.tsv).

## How it was measured

- **A session** is `claude -p "/pipeline-next:run 101 102 103"` on Opus at medium, the table's
  `ORCHESTRATOR` row, with a stub plugin in a scratch repository. A stub `next-step.sh` prints
  three rounds of three dispatches. The stub agents answer `ok`.
- **The slate** has one issue that matches the security keywords, a fresh executor and a CI fix.
  Each cell is four sessions of nine dispatches, two of them with user settings.
- **The table** is what the plugin's own `next-resolve-role.sh` prints for the role and issue.
- **M3, M4 and M5 got no text about models,** so what is measured is the mechanism.
- **fresh:** the dispatches come first, at 21,000 to 34,000 tokens of context.
- **long:** seven steps of CI log come first; dispatched at 109,000 to 136,000 tokens.
- **compacted:** the same with a 100,000-token auto-compact window; every dispatch came after
  one or two automatic compactions.
- **An agent counts as right** when every assistant line of its transcript has the table's model
  family and effort. The hook agreed with the transcript for all 540.
- **The line arrived whole.** For all 540, the agent's type and its entire prompt equal a line
  that `next-step.sh` printed in that session. None of the nine lines of a session was left out
  or sent twice.
- All 60 sessions exited with 0. Time and cost of each are in
  [sessions.tsv](../dev/experiments/model-effort-enforcement/sessions.tsv).
- **No M1 session ran the resolver,** which the stub plugin also held: each read
  `pipeline.config` and worked the values out from the text.

**`SEARCH`** is dispatched by a stage agent, so it was checked apart, six dispatches each way,
in a fresh session. Copying `search_model` and `search_effort` from the line was right 6 of 6.
Both hooks also reach a stage agent's call: 6 of 6 each
([nested.tsv](../dev/experiments/model-effort-enforcement/nested.tsv)).

## Limits

- **36 of 36 is not proof.** If dispatches were independent, 108 without a miss would put the
  true miss rate under 3% with 95% confidence, and one cell alone under 8%. They are not
  independent: M2's 108 come from 12 sessions.
- One orchestrator setting (Opus at medium), the version of that day, and headless only. A user
  who sets a lighter orchestrator is not covered, nor is the desktop app.
- The compacted sessions had a short skill, and Claude Code gives an invoked skill back after a
  compaction. A real run is longer and its agents return more than `ok`.
- `next-on-agent-stop.py` fires for `pipeline-next:` agents only. A `SEARCH` dispatch to a
  built-in agent is not in the record, so a miss there would not be seen.

## Running it again

From `dev/experiments/model-effort-enforcement/`, with folders outside any repository:

    ./wire-check.py <empty folder>                                  # the V3 table, no API use
    ./run-all.sh <folder>                                           # 60 sessions, 4 at a time
    ./analyze.py <folder> dispatches.tsv results.tsv sessions.tsv   # exit 1 on any irregularity
    ./nested-check.sh <copy|deny|rewrite> <folder>                  # SEARCH

`run-all.sh` used 69 USD at list price.
