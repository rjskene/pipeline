# Model and effort: a change made by hand is accepted

**Date:** 2026-12-22. **Status:** design, with a build brief; revised after its first review. The owner said yes on 2026-12-22; see "The owner's answer". Nothing is built. The build changes `dev/hooks/session-guard.py`, a gate file.
**Sources:** `dev/hooks/session-guard.py`, `dev/scripts/role-override.sh`, `dev/scripts/guard-selftest.sh`, `dev/roles.json`, `tests/test-dev-session-guard.sh`, `docs/dev-structure.md` ("Model and effort", rule R10), all at `staging` `c4be77b`. The owner, 2026-12-22: "we should really find some mechanism for manual override of the model/effort standards".

## What happens today

- Rule G7 of the guard blocks every tool call of a session whose model or effort is not its expected one. Only a message, and loading the message tool, pass; they pass unchecked.
- The expected values are, in this order: the last record for the session in `overrides.jsonl`, the `MODEL:` and `EFFORT:` lines of its brief, its row in `dev/roles.json`. The last two are called its **base values** below.
- A record is written only by `dev/scripts/role-override.sh`, and only from the lead's session. From any other place it prints `OVERRIDE=refused reason=not-lead`.
- So when the owner picks a model or effort in the app, the session stops. If it is the lead, the script that would record the choice is blocked too.
- On 2026-12-21 and 2026-12-22 the owner had to set the lead back to its old values, have it record the exception, and switch again.

## The mechanism

**Once a session has run at its expected values, a later change is taken as the owner's: recorded, not blocked. An agent cannot make such a change, because its call is blocked.**

1. **Settled.** A session with a role is settled once the guard has checked its model and effort on a tool call and found them the expected ones. A message that passes unchecked does not settle it. The guard remembers this for each session, with the session's two ids, its role and its base values.
2. **A settled session is not blocked on its values.** When they are not the expected ones, the guard appends one record to `overrides.jsonl` with `source: "app"`, and they are the expected values from then on. A session that is not settled is blocked by G7, as today.
3. **An agent cannot move a session off its row.** A call of `set_session_model` or `set_session_effort` is blocked unless the value is the target's expected value or its base value. For a base value that is not the expected one, the guard records the pair that is expected after the call, with `source: "reset"`: this is how the lead puts a session back. The target `self` is the caller. A target the guard does not remember passes; such a session is not settled, so rule 2 still blocks it if the call moved it off its row. The guard writes the reset record before the call runs: if the app then refuses the call, the target's next tool call records its real values again under rule 2.
4. **The lead is a session like any other.** It is settled by its first checked call at its expected values. A lead the owner opens off its row is blocked until the owner sets the row, as today; see "Limits".
5. **It is shown.** `dev/scripts/dev-status.sh` prints one line for each session the guard remembers whose last record is not its base values: `OVERRIDE: session=<id> role=<role> model=<m> effort=<e> source=<app|lead|reset> since=<time>`. The role and the base values come from what the guard remembers, matched by either id, so records that `role-override.sh` wrote are listed too (`source=lead`), and a line goes once the table's values are recorded. The lead opens its next report to the owner with any line that is new.
6. **Going back needs no script.** The owner picks the base values in the app; that is recorded the same way, and the line goes.

| Session | Its values against the expected ones | Result |
|---|---|---|
| any | the same | passes; a session with a role is settled from now on |
| settled | not the same | **accepted**, recorded with `source: "app"` |
| not settled | not the same | **blocked** by G7, as today |

Nothing else changes: the table, the brief's `MODEL:` and `EFFORT:` lines, the rules for subagents (G8, G9), and `role-override.sh`, which the lead still uses to record an exception before it starts or raises a session. A slice keeps taking its session's row, so it follows an accepted change.

**Tonight's case under this design:** the lead is running at its row, so it is settled. The owner sets it to Opus 5.6 at xhigh. Its next tool call passes and the choice is on record. No switch back, no script.

## What still catches drift

| Drift the owner did not choose | Caught by |
|---|---|
| A child session starts at the wrong model or effort. The app lowers a start above the lead's own effort (`docs/dev-structure.md`, "Starting a session"); the drill saw it (D4). | G6 on the request. G7 from the first call: the session is not settled, and its message to the lead does not settle it. |
| A lead session starts off its row. | G7 from its first call after `claim-lead`, as today. |
| An agent moves a session, its own included. | Rule 3: the call is blocked. |
| A subagent runs off its row. | G8 and G9, unchanged. |
| The lead records an exception nobody asked for. | As today: the record carries the reason, and the script's rule is the owner's quoted word. |

**Limits**

- **The app changing a running session by itself** (after a restart, say) looks the same as a pick by hand. It is accepted, recorded and shown. No such change has been seen so far.
- **A session the owner wants off its row from its start** is still blocked at its start, because the guard cannot tell that from a wrong start.
  - A child: the lead records the exception first, as today. Once the child is settled, a pick by hand passes.
  - A new lead: the owner sets the lead's row, the lead makes one tool call, and the owner then picks what they want. A record does not carry from one lead session to the next, because it is keyed by the session.
  - Letting a new lead run at whatever it was opened with is more than the owner was asked. It is not in the build; see "The owner's answer".

## The other ways

| Way | Why not |
|---|---|
| Let the owner run `role-override.sh` from their own terminal. | Still a command after every pick, with the session id to look up. It also needs a rule against an agent posing as that terminal. |
| The owner confirms a pick by typing a set word in that session. | One step per pick, and the guard would have to tell the owner's typing from a message another session sent. |
| Record every agent's set call and accept a change only when none explains it. | The first draft. It needs the order of two events in two sessions; blocking the call (rule 3) needs none. |
| Turn G7 into a warning. | It stops catching a child that starts wrong, which is what it was built for. |

## What the build changes

| File | Change | Gate file |
|---|---|---|
| `dev/hooks/session-guard.py` | rules 1 to 3; with `--dry-run` it remembers and records nothing, and takes `--settled yes` or `--settled no` in place of what it remembers | yes |
| `dev/scripts/guard-selftest.sh` | its one G7 probe ("a tool call at the wrong effort", expected to be denied in every session with a role) becomes three: not settled, settled, and a set call on `self` | no |
| `tests/test-dev-session-guard.sh` | 11 new cases; 8 existing ones are rewritten, as below | yes |
| `dev/scripts/dev-status.sh`, `tests/test-dev-status.sh` | the `OVERRIDE:` line | the test, yes |
| `docs/dev-structure.md` | "Model and effort", and rule R10's row | no |

**The existing test cases the build rewrites.** The test has 171 cases today. Eight G7 cases expect a denial on a session that the same fixture already let through a checked call at its expected values. Under rule 2 that session is settled, and the case would be accepted. Each keeps its name and what it proves, and moves to a session that is not settled.

| Line | Case | Session | What settled it before the case |
|---|---|---|---|
| 205 | "G7: the wrong effort" | `build` | line 204, "a session at its row" |
| 206 | "G7: the wrong model" | `build` | line 204 |
| 207 | "G7: an older version of the row's model" | `build` | line 204 |
| 211 | "G7: loading another tool" | `build` | line 204 |
| 213 | "G7: the lead against its own row" | `lead` | earlier cases, such as "G4: a read-only skill" |
| 220 | "G7: the level a later brief names" | `later` | line 219, "a later brief's MODEL and EFFORT lines do not move the row" |
| 222 | "G7: the transcript's model when the event has none" | `plan` | line 215, "a plan session at its row" |
| 225 | "G7: the table's row once an exception replaced it" | `build` | line 204, and line 224 at the recorded exception |

The five self-test cases (lines 284 to 291) are not rewritten. They fail until `guard-selftest.sh` has its three probes, because its one probe today expects a denial on the session that runs it, which is settled.

It takes effect when the main checkout is level with `staging`, since the guard runs from there. The records in `overrides.jsonl` stay valid; `source` is an addition. A session that is running at the merge is settled at its next call at its expected values.

## Build brief

The owner has said yes; the lead sends this as it is.

    ROLE: build
    GOAL: the guard accepts and records a model or effort that was changed by hand in a settled session, blocks an agent's set call that would move a session off its row, and still blocks a session that starts off its row, the lead included.
    CONTEXT: Design: docs/superpowers/specs/2026-12-22-session-model-override-design.md. Build its section "The mechanism" and nothing beyond it; "What the build changes" lists the files and the existing test cases that change. Rules and the report format: docs/dev-structure.md. Branch `claude/guard-hand-override`. The gate files in OWNS are named on purpose. The owner was asked "May the guard accept a model or effort you change by hand in a running session, record it and show it in the status?" and answered "Yes, build it".
      - What the guard remembers goes under the dev state folder, written as it writes agent-audit.jsonl: per session its hook id, `CLAUDE_CODE_HOST_SESSION_ID`, its role, its base values and whether it is settled. Write it only when it changes.
      - Settled: G7 checked the session's values on a call and they were the expected ones. The two calls G7 lets through unchecked (a message, loading the message tool) and a subagent's call settle nothing. The lead is settled the same way as any session; give it no rule of its own.
      - A record the guard appends has the fields of today and `source`: `app` or `reset`. role-override.sh keeps writing records without it; read those as `lead`.
      - A set call names its target by the `session_id` input; `self` is the caller; match a target by either id. Allowed: the target's expected value, or its base value. A target the guard does not remember passes. For a base value that is not the expected one, append the pair expected after the call, with `source: reset`. The rule holds for a subagent's call too.
      - `--dry-run` remembers nothing and records nothing. With it, `--settled yes` or `--settled no` replaces what the guard remembers about the session; without it, refuse the flag.
      - guard-selftest.sh: replace the probe "a tool call at the wrong effort" by three. Not settled: deny with any role, allow with none. Settled: allow. A `set_session_effort` on `self` with a value that is not its row: deny with any role, allow with none.
      - tests/test-dev-session-guard.sh: move the eight denial cases the design names to sessions that are not settled, under their names; add the cases of DONE. List in the pull request every other existing case you had to change, with the reason.
      - The guard reads the effort setting, and a change shows at the session's next tool call (docs/dev-structure.md, the limit seen in D4). Add no time window.
      - dev-status.sh prints the `OVERRIDE:` line of the design: for each session the guard remembers whose last record is not its base values. A record whose session the guard does not remember is not listed.
      - docs/dev-structure.md: say in "Model and effort" what a change by hand does, what an agent's set call may set, and that the lead reports new `OVERRIDE:` lines. In rule R10's row add the accepted change and, under what it does not catch, the app changing a running session by itself. Say that a lead opened off its row is still blocked. tests/test-dev-structure-doc.sh pins parts of that row: keep it passing.
      - One slice is enough.
    OWNS: dev/hooks/session-guard.py; dev/scripts/guard-selftest.sh; dev/scripts/dev-status.sh; tests/test-dev-session-guard.sh; tests/test-dev-status.sh; docs/dev-structure.md
    OFF-LIMITS: everything else; every other gate file; dev/roles.json; dev/scripts/role-override.sh; dev/scripts/trunk-lease.sh; .claude/settings.json
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(dev): accept a model or effort changed by hand`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-dev-session-guard.sh | grep -c -E 'PASS: G7: (a change in a settled session is accepted and recorded|the accepted values are the row from then on|a message let through does not settle a session|a change back to the table by hand is recorded|a dry run remembers and records nothing)'` prints `5`
      - `bash tests/test-dev-session-guard.sh | grep -c -E 'PASS: G7: (a set call to the expected value passes|a set call off the row is blocked|a set call back to a base value passes and is recorded|a set call on self off the row is blocked|a set call for a session the guard does not remember passes)'` prints `5`
      - `bash tests/test-dev-session-guard.sh | grep -c 'PASS: G8: a slice takes an accepted row'` prints `1`
      - `bash tests/test-dev-session-guard.sh | grep -c -E 'PASS: G7: (the wrong effort|the wrong model|an older version of the row.s model|loading another tool|the lead against its own row|the level a later brief names|the transcript.s model when the event has none|the table.s row once an exception replaced it)'` prints `8`: each fires on a session that is not settled
      - `bash tests/test-dev-session-guard.sh | grep -c -E 'PASS: selftest (passes as lead|passes as none|passes as a build child|logs and audits nothing|says so when the guard is off)'` prints `5`
      - `bash tests/test-dev-session-guard.sh | grep -c 'PASS: '` prints at least `182`, and `bash tests/test-dev-session-guard.sh | tail -1 | grep -c ' 0 failed$'` prints `1`
      - `bash tests/test-dev-status.sh | grep -c -E 'PASS: (an accepted change prints an OVERRIDE line|a record written by role-override.sh prints one with source=lead|a session back at its base values prints none)'` prints `3`
      - `grep -c 'OVERRIDE:' docs/dev-structure.md` prints at least `1`, and `bash tests/test-dev-structure-doc.sh` exits 0
      - `bash scripts/run-test-suite.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`

## The owner's answer

- **Asked:** "May the guard accept a model or effort you change by hand in a running session, record it and show it in the status?"
- **Answered, 2026-12-22:** "Yes, build it".
- **What the lead had told them by then:** the review found that a wrong start could slip through, that a new lead session opened off its row stays blocked, and that the build would break the guard's self-test and eight existing test cases.
- **So the build stays inside that:** a session that starts on the wrong model or effort stays blocked, the lead included, and a change an agent makes stays blocked.
- **Left out, one more question if the owner wants it:** "May a lead session you open off its row run at the values it was opened with, recorded and shown, in place of being blocked until you set its row?"

## Verified

- Read at `c4be77b`:
  - G7 lets a message and the loading of the message tool pass before it reads any value.
  - The order of the expected values.
  - `role-override.sh` refuses every caller but the pinned lead.
  - The guard already writes one state file itself (`agent-audit.jsonl`), and reads `CLAUDE_CODE_HOST_SESSION_ID` to match override records.
  - A slice takes its session's row through the same lookup as G7.
  - `guard-selftest.sh` has one G7 probe for a tool call, at the session's own id, expecting a denial with any role.
- `bash tests/test-dev-session-guard.sh`: `RESULT: 171 passed, 0 failed`. Its eight G7 denial cases and five self-test cases, by name and line; for each of the eight, the earlier case that lets its session through at its expected values.
- The two tools' inputs: `session_id` (the target, or `self`) with `model` or `effort`.
- `overrides.jsonl` on this host holds the lead's exception of 2026-12-22 04:51 UTC, Opus 5.6 at xhigh, recorded with the owner's words under the lead's host session id; `lead.json` holds its other id.
- The brief block, run through the guard's start check as a dry run: allowed; refused without `OWNS:`.

## Not verified

- Nothing here was built or run against the guard.
- That no existing test case beyond the eight has to change. The brief has the build list any other.
- That nothing but the owner, an agent's set call or the app changes a running session's model or effort. A settings file that the app reloads could be a fourth way; the drill did not test it.
- Whether the app ever changes a running session by itself.
- That a pick in the app reaches the hook's input at the session's next tool call in every case. The drill saw it for effort.
