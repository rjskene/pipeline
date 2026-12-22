# Model and effort: a change made by hand is accepted

**Date:** 2026-12-22. **Status:** design, with a build brief; revised after two reviews and one check by a fresh subagent. The owner said yes on 2026-12-22; see "The owner's answer". Nothing is built. The build changes `dev/hooks/session-guard.py`, a gate file.
**Sources:** `dev/hooks/session-guard.py`, `dev/scripts/role-override.sh`, `dev/scripts/guard-selftest.sh`, `dev/scripts/trunk-lease.sh`, `dev/scripts/merge-pr.sh`, `dev/roles.json`, `tests/test-dev-session-guard.sh`, `docs/dev-structure.md` ("Model and effort", rule R10, the limit seen in D4), all at `staging` `c3cf7f5`; they are unchanged since `c4be77b`. The owner, 2026-12-22: "we should really find some mechanism for manual override of the model/effort standards".

## What happens today

- Rule G7 of the guard blocks every tool call of a session whose model or effort is not its expected one.
- Four kinds of call are not checked at all: a message, loading the message tool, a subagent's own call, and any call of a session with no role.
- The expected values are, in this order: the last record for the session in `overrides.jsonl`, the `MODEL:` and `EFFORT:` lines of its brief, its row in `dev/roles.json`. The last two are called its **base values** below.
- A record is written only by `dev/scripts/role-override.sh`, and only from the lead's session. From any other place it prints `OVERRIDE=refused reason=not-lead`.
- So when the owner picks a model or effort in the app, the session stops. If it is the lead, the script that would record the choice is blocked too.
- On 2026-12-21 and 2026-12-22 the owner had to set the lead back to its old values, have it record the exception, and switch again.

## The mechanism

**Once a session has run at its expected values, a later change of its own values is taken as the owner's: recorded, not blocked. An agent cannot make such a change, because its call is blocked. When the expected values move and the session's do not, it is blocked as today.**

1. **Settled.** A session with a role is settled once one of its checked calls has passed with both its model and its effort read.
   - The guard remembers each session with a role from its first tool call: its two ids, its role, its base values, and its **last passed values**, the model and the effort of its last checked call that passed. A call passes by matching the expected values or by rule 2.
   - These do not settle a session: a call that is not checked (a message, loading the message tool, a subagent's call); a call where the model or the effort could not be read.
   - A session whose hook has no `CLAUDE_CODE_HOST_SESSION_ID` is never settled. A set call names its target by that id, so rule 3 could not protect such a session.
   - A change of role, to or from none, clears the last passed values. The session is settled again by its next checked call that matches.
2. **A change of a settled session's own values is accepted.** When a settled session's values are not the expected ones, the guard asks, for the model and for the effort apart, which side moved.
   - Every field that is not its expected value is also not its last passed value: the session changed. The guard appends one record to `overrides.jsonl` with `source: "app"`, and the session's values are the expected ones from then on.
   - When the new values are the session's base values, the record has `source: "reset"` and names no model and no effort. It ends the exception: the expected values are the base values again, whatever the brief or the table say later.
   - A field that is not its expected value is still its last passed value: the expected value moved under the session, or a set call has landed for one field only. Blocked by G7, as today.
   - A session that is not settled is blocked by G7, as today.
   - Models are compared and recorded the way G7 compares them today: a context-window suffix and a date suffix are the same model.
3. **An agent cannot move a session.** A call of `mcp__ccd_session_mgmt__set_session_model` or `mcp__ccd_session_mgmt__set_session_effort` is blocked unless its value is the target's expected value for that field.
   - Nothing is recorded at the call.
   - The target `self` is the caller. A target is matched by either of its ids.
   - A target that has no role now, or that the guard has never seen, passes. Such a session is not settled, so it is blocked if the call moved it off its row.
   - The lead puts a session back as today: it records the base values with `role-override.sh`, on the owner's word, then sets them.
4. **The lead is a session like any other.** It is settled by its first checked call that matches its expected values. A lead the owner opens off its row is blocked until the owner sets the row, as today; see "Limits".
5. **It is shown.** `dev/scripts/dev-status.sh` prints one line for each session the guard remembers whose last record names values that are not its base values: `OVERRIDE: session=<id> role=<role> model=<m> effort=<e> source=<app|lead> since=<time>`. The role and the base values come from what the guard remembers, matched by either id, so records that `role-override.sh` wrote are listed too (`source=lead`). A line goes once a `reset` record, or a record of the base values, is the last one. The lead opens its next report to the owner with any line that is new.
6. **Going back needs no script.** The owner picks the base values in the app. Rule 2 writes the `reset` record, and the line goes.

| Session | Its values | Result |
|---|---|---|
| any | the expected ones | passes; with both values read, a session with a role is settled and these are its last passed values |
| settled | every field that is off its expected value is also off its last passed value | **accepted** and recorded; these are its last passed values |
| settled | a field that is off its expected value is still its last passed value | **blocked** by G7, as today |
| not settled | not the expected ones | **blocked** by G7, as today |

Nothing else changes: the table, the brief's `MODEL:` and `EFFORT:` lines, the rules for subagents (G8, G9), and `role-override.sh`.

**The lead's exception for a running session works as today.** `role-override.sh` records it. The session is blocked at its old values until the lead's set calls have landed for every field the exception changes; those calls are allowed, because each sets an expected value. The record stands, and the status shows it with `source=lead`.

**A slice** keeps taking its session's row, so a slice started after an accepted change runs at the new values. A slice that was started before the change and stops after it is audited by G9 against the new row and gets an audit record with `ok: false`. That record blocks nothing: `merge-pr.sh` reads review records only.

**Tonight's case under this design:** the lead is running at its expected values, so it is settled. The owner sets it to another model and effort. Its next tool call passes and the choice is on record. No switch back, no script.

## What still catches drift

| Drift the owner did not choose | Caught by |
|---|---|
| A child session starts at the wrong model or effort. The app lowers a start above the lead's own effort (`docs/dev-structure.md`, "Starting a session"); the drill saw it (D4). | G6 on the request. G7 from the first call: the session is not settled. Its message to the lead does not settle it, and neither does a call whose values could not be read. |
| A lead session starts off its row. | G7 from its first call after `claim-lead`, as today. |
| A session that was settled under another role takes the lead's pin, or a session's role lapses and returns. `claim-lead` takes a session without a worktree once the pin is free or forced free. | Rule 1: the change of role clears its last passed values, so it is not settled and is blocked on its new row. As today, a record that exists for the session still comes before the row. |
| A row of `dev/roles.json` changes under a running session. | Rule 2: its values are its last passed values, so it is blocked, as today. As today, a record that names values for the session still comes before the row; a `reset` record does not. |
| An exception the lead records for a running session has landed for one field only. | Rule 2: the other field is still its last passed value, so the session stays blocked and the record stands. |
| An agent moves a session, its own included. | Rule 3: the call is blocked. |
| A subagent runs off its row. | G8 and G9, unchanged. |
| The lead records an exception nobody asked for. | As today: the record carries the reason, and the script's rule is the owner's quoted word. |

**Limits**

- **The guard sees values, not who changed them.** Rule 3 covers the two tools an agent has for a session's model and effort. Anything else that changes a settled session's own values is taken as a pick by hand: accepted, recorded and shown.
  - **The app, by itself:** after a restart, say. No such change has been seen so far. The same holds when the app applies an allowed set call at a lower level than the one named; the tool's own text says it may.
  - **A settings file:** if the app loads a model or an effort from a settings file into a running session, an agent that writes that file changes its own values, and rule 2 accepts what today's guard blocks. Whether the app does so is not tested (`docs/dev-structure.md`, spike S3: live in a headless session, unchecked in the desktop app). See "The owner's answer".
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
| Let an agent's set call put a session back to its base values. | The second draft. Any agent could then take a session off an exception the owner chose, one field at a time. |
| Turn G7 into a warning. | It stops catching a child that starts wrong, which is what it was built for. |

## What the build changes

| File | Change | Gate file |
|---|---|---|
| `dev/hooks/session-guard.py` | rules 1 to 3; the lookup of the expected values ends an exception at a `reset` record; with `--dry-run` it remembers and records nothing, and takes `--settled no`, `yes` or `same` in place of what it remembers | yes |
| `dev/scripts/guard-selftest.sh` | its G7 probe for a tool call (line 90, "a tool call at the wrong effort", expected to be denied in every session with a role) becomes four: not settled, settled with changed values, settled with the same values, and a set call on `self`. Its probe for a message (line 91) stays | no |
| `tests/test-dev-session-guard.sh` | 23 new cases; 8 existing ones are rewritten, as below | yes |
| `dev/scripts/dev-status.sh`, `tests/test-dev-status.sh` | the `OVERRIDE:` line | the test, yes |
| `docs/dev-structure.md` | "Model and effort", and rule R10's row | no |

**The existing test cases the build rewrites.** The test has 171 cases today. Eight G7 cases expect a denial on a session that the same fixture has already let through a checked call, and each fires at values other than that session's last passed ones. Under rule 2 each would be accepted. Each keeps its name and what it proves, and moves to a session of its own that has not passed a checked call.

| Line | Case | Session | Let through before the case at |
|---|---|---|---|
| 205 | "G7: the wrong effort" | `build` | line 204, "a session at its row" |
| 206 | "G7: the wrong model" | `build` | line 204 |
| 207 | "G7: an older version of the row's model" | `build` | line 204 |
| 211 | "G7: loading another tool" | `build` | lines 204 and 208 |
| 213 | "G7: the lead against its own row" | `lead` | line 103, "G1: an ignored file", among others |
| 220 | "G7: the level a later brief names" | `later` | line 219, "a later brief's MODEL and EFFORT lines do not move the row" |
| 222 | "G7: the transcript's model when the event has none" | `plan` | line 215, "a plan session at its row" |
| 225 | "G7: the table's row once an exception replaced it" | `build` | line 224, at the recorded exception (`low`); the case fires at `high` |

The five self-test cases (lines 284 to 291) are not rewritten. Two of them fail until `guard-selftest.sh` has its new probes: "selftest passes as lead" and "selftest passes as a build child". The probe of line 90 expects a denial on the session that runs it, which is settled, at an effort that is not its last passed one. The other three do not depend on that probe.

It takes effect when the main checkout is level with `staging`: `guard-selftest.sh` names the main checkout's copy as the one every session's hooks load. The records in `overrides.jsonl` stay valid; `source` is an addition. A session that is running at the merge is settled at its next checked call at its expected values.

## Build brief

The owner has said yes; the lead sends this as it is.

    ROLE: build
    GOAL: the guard accepts and records a model or effort that was changed by hand in a settled session, blocks an agent's set call that would move a session, and still blocks a session that starts off its row, the lead included, and a session whose expected values moved under it.
    CONTEXT: Design: docs/superpowers/specs/2026-12-22-session-model-override-design.md. Build its section "The mechanism" and nothing beyond it; "What the build changes" lists the files and the existing test cases that change. Rules and the report format: docs/dev-structure.md. Branch `claude/guard-hand-override`. The gate files in OWNS are named on purpose. The owner was asked "May the guard accept a model or effort you change by hand in a running session, record it and show it in the status?" and answered "Yes, build it".
      - What the guard remembers goes under the dev state folder: per session its hook id, `CLAUDE_CODE_HOST_SESSION_ID`, its role, its base values, and the model and effort of its last checked call that passed (none: not settled). Remember a session with a role from its first tool call. Write it only when it changes, under the lock the guard uses for agent-audit.jsonl.
      - Settled: a checked call passed, by a match or by an accepted change, with both model and effort read; that call's values are the last passed values. These settle nothing and change nothing remembered: the two calls G7 lets through unchecked (a message, loading the message tool), a subagent's call, a call where the model or the effort could not be read (no mismatch, as today), and any call of a session whose hook has no `CLAUDE_CODE_HOST_SESSION_ID`. A change of role, to or from none, clears the last passed values. The lead is settled the same way as any session; give it no rule of its own.
      - A mismatch of a settled session is judged per field. Accept only when every field that is off its expected value is also off its last passed value. When a field that is off its expected value is still its last passed value, deny with G7 as today.
      - Models: use the guard's own `norm` wherever a model is compared or written: against the expected value, against the last passed value, against the base value, in a set call, and in dev-status.sh. Take the model as G7 takes it (the transcript's when the event has none).
      - A record the guard appends has the fields of today and `source`. `app`: the accepted model and effort. `reset`, when the accepted values are the session's base values: no model and no effort. The lookup of the expected values starts again from the brief and the table at a `reset` record; today's loop would keep an earlier record's values. role-override.sh keeps writing records without `source`; read those as `lead`.
      - Order: append the record, then update what is remembered; read what is remembered, then the records. Do not append a record equal to the session's last one. Two calls of one session can run at once.
      - A set call is `mcp__ccd_session_mgmt__set_session_model` or `mcp__ccd_session_mgmt__set_session_effort`. It names its target by the `session_id` input; `self` is the caller; match a target by either id. Allowed: the target's expected value for that field, and nothing else. A target that has no role now, or that the guard does not remember, passes. Record nothing at the call. The rule holds for a subagent's call too.
      - `--dry-run` remembers nothing and records nothing. With it, `--settled` replaces what the guard remembers about the session: `no` (not settled), `yes` (its last passed values are its expected ones) or `same` (they are this event's own values). Without `--dry-run`, `--settled` prints a usage line to stderr and exits 2.
      - guard-selftest.sh: replace the probe "a tool call at the wrong effort" by four. `--settled no`: deny with any role, allow with none. `--settled yes`: allow. `--settled same`: deny with any role, allow with none. A `set_session_effort` on `self` with a value that is not its expected one: deny with any role, allow with none.
      - tests/test-dev-session-guard.sh: move the eight denial cases the design names to sessions of their own that have not passed a checked call, under their names; add the cases of DONE. List in the pull request every other existing case you had to change, with the reason.
      - The guard reads the effort setting, and a change shows at the session's next tool call; a model set by a set call shows from the target's next turn (docs/dev-structure.md, the limit seen in D4; the tool's own text). Add no time window.
      - dev-status.sh prints the `OVERRIDE:` line of the design: for each session the guard remembers whose last record names values that are not its base values. A `reset` record prints none. A record whose session the guard does not remember is not listed.
      - docs/dev-structure.md: say in "Model and effort" what a change by hand does, that an agent's set call may set only the expected value, and that the lead reports new `OVERRIDE:` lines. In rule R10's row add the accepted change and, under what it does not catch, a running session's values changed by the app itself or through a settings file. Say that a lead opened off its row is still blocked. tests/test-dev-structure-doc.sh pins parts of that row: keep it passing.
      - One slice is enough.
    OWNS: dev/hooks/session-guard.py; dev/scripts/guard-selftest.sh; dev/scripts/dev-status.sh; tests/test-dev-session-guard.sh; tests/test-dev-status.sh; docs/dev-structure.md
    OFF-LIMITS: everything else; every other gate file; dev/roles.json; dev/scripts/role-override.sh; dev/scripts/trunk-lease.sh; .claude/settings.json
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(dev): accept a model or effort changed by hand`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-dev-session-guard.sh | grep -c -E 'PASS: G7: (a change in a settled session is accepted and recorded|the accepted values are the row from then on|a message let through does not settle a session|a call whose values could not be read does not settle a session|a change back to the base values is recorded as a reset|after a reset a changed table row blocks the session|a change back right after an accepted change is accepted|a context-window suffix is no change)'` prints `8`
      - `bash tests/test-dev-session-guard.sh | grep -c -E 'PASS: G7: (a settled session that becomes the lead is blocked at its old values|a role that lapses and returns does not keep a session settled|a recorded exception blocks a settled session at its old values|an exception for model and effort blocks until both have landed|a changed table row blocks a settled session at its old values|a dry run remembers and records nothing|the settled flag without a dry run is refused)'` prints `7`
      - `bash tests/test-dev-session-guard.sh | grep -c -E 'PASS: G7: (a set call to a recorded exception passes|a set call off the row is blocked|a set call to a base value that is not the expected one is blocked|a set call on self off the row is blocked|a set call by a subagent off the row is blocked|a set call finds its target by either id|a set call for a session the guard does not remember passes)'` prints `7`
      - `bash tests/test-dev-session-guard.sh | grep -c 'PASS: G8: a slice takes an accepted row'` prints `1`
      - `bash tests/test-dev-session-guard.sh | grep -c -E 'PASS: G7: (the wrong effort|the wrong model|an older version of the row.s model|loading another tool|the lead against its own row|the level a later brief names|the transcript.s model when the event has none|the table.s row once an exception replaced it)'` prints `8`: each fires on a session that is not settled
      - `bash tests/test-dev-session-guard.sh | grep -c -E 'PASS: selftest (passes as lead|passes as none|passes as a build child|logs and audits nothing|says so when the guard is off)'` prints `5`
      - `bash tests/test-dev-session-guard.sh | grep -c 'PASS: '` prints at least `194`, and `bash tests/test-dev-session-guard.sh | tail -1 | grep -c ' 0 failed$'` prints `1`
      - `bash tests/test-dev-status.sh | grep -c -E 'PASS: (an accepted change prints an OVERRIDE line|a record written by role-override.sh prints one with source=lead|a session back at its base values prints none)'` prints `3`
      - `grep -c 'OVERRIDE:' docs/dev-structure.md` prints at least `1`, and `bash tests/test-dev-structure-doc.sh` exits 0
      - `bash scripts/run-test-suite.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`

## The owner's answer

- **Asked:** "May the guard accept a model or effort you change by hand in a running session, record it and show it in the status?"
- **Answered, 2026-12-22:** "Yes, build it".
- **What the lead had told them by then:** the review found that a wrong start could slip through, that a new lead session opened off its row stays blocked, and that the build would break the guard's self-test and eight existing test cases.
- **So the build stays inside that:** a session that starts on the wrong model or effort stays blocked, the lead included, and a change an agent makes with the two set tools stays blocked.
- **One thing the build cannot close:** the guard cannot tell a pick by hand from a change the app makes by itself or loads from a settings file. If the app loads a settings file into a running session, an agent can change its own values that way and be accepted. That is not tested; it is the first item under "Not verified".
- **Left out, one more question if the owner wants it:** "May a lead session you open off its row run at the values it was opened with, recorded and shown, in place of being blocked until you set its row?"

## Verified

- Read at `c3cf7f5`:
  - G7 returns before it reads any value for a subagent's call, a message, the loading of the message tool, and a session with no row.
  - G7 counts a model or an effort it could not read as no mismatch.
  - The order of the expected values. A record's model or effort replaces the brief's and the table's; the loop has no way to end an exception today.
  - `norm` drops a context-window suffix and a date suffix.
  - `role-override.sh` refuses every caller but the pinned lead. Its header says that an exception ends by recording the table's own values.
  - The guard appends to `agent-audit.jsonl` under a lock, and reads `CLAUDE_CODE_HOST_SESSION_ID` to match override records.
  - A slice takes its session's row through the same lookup as G7. G9 audits a subagent against the row at its stop. `merge-pr.sh` selects audit records of kind `review` only.
  - A pinned session has the role `lead` whatever its brief says. `claim-lead` refuses a worktree session, the lease holder, and a pin another session holds.
  - `guard-selftest.sh` has two G7 probes, for a tool call (line 90) and for a message (line 91), at the session's own id. Its comment names the main checkout's guard as the copy every session's hooks load.
  - `scripts/check-cross-cutting-guards.sh` prints its `ok` line to stderr.
- `bash tests/test-dev-session-guard.sh`: `RESULT: 171 passed, 0 failed`. Its eight G7 denial cases and five self-test cases, by name and line; for each of the eight, an earlier allowed case of the same session, and the values the case fires at.
- The two set tools' inputs: `session_id` (the target, or `self`) with `model` or `effort`. Their text: a model applies from the target's next turn; an effort may be refused or lowered.
- `overrides.jsonl` on this host: the lead's exception of 2026-12-22 04:51 UTC under its `local_` id, while `lead.json` holds its other id; and a record of 2026-12-21 for another session, with the reason "builder now opus 5.6 high".
- This session's own shell has `CLAUDE_CODE_HOST_SESSION_ID` set to its `local_` id.
- The brief block, run through the guard's start check as a dry run: allowed; refused without `OWNS:`.
- A fresh subagent read this design against the code before the push of 2026-12-22. Its eleven points are worked in: the per-field rule, the set call limited to the expected value, the `reset` record, the role change, the unread value, the order of writes, `norm`, the settings file, the slice's audit record, the corrected line numbers, and the added `DONE` cases.

## Not verified

- **Whether the app loads a model or an effort from a settings file into a running session.** If it does, an agent can change its own values by writing that file, and rule 2 accepts it. A test before the build merges would settle it: in a running desktop session, change the model in the project's settings file by hand and read the model of the next hook event.
- Nothing here was built or run against the guard.
- That no existing test case beyond the eight has to change. The brief has the build list any other.
- Whether the app ever changes a running session by itself, and whether fast mode changes the model the hook reports. An agent can turn fast mode on with `set_session_fast_mode`; the guard has no rule for that tool.
- When a set call lands in the target's hook events. The drill saw an effort setting show at the next tool call; the tool's text gives a model from the next turn.
- Whether every hook event of an app session carries a model and an effort, and whether every app session's hook has `CLAUDE_CODE_HOST_SESSION_ID`. Where one is missing, rule 1 keeps the session unsettled, so nothing is accepted that today's guard blocks.
- Whether a session's hook id changes when it is resumed or restarted. If it does, the session is new to the guard and not settled.
- That the two `local_` ids in `overrides.jsonl` are the lead's and a build session's: the files are consistent with it.
