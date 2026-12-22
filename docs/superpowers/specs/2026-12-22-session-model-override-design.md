# Model and effort: a change made by hand is accepted

**Date:** 2026-12-22. **Status:** design, with a build brief. Nothing is built. The build changes `dev/hooks/session-guard.py`, a gate file, so it waits for the owner's yes to the question at the end.
**Sources:** `dev/hooks/session-guard.py`, `dev/scripts/role-override.sh`, `dev/roles.json`, `docs/dev-structure.md` ("Model and effort", rule R10), all at `staging` `c4be77b`. The owner, 2026-12-22: "we should really find some mechanism for manual override of the model/effort standards".

## What happens today

- Rule G7 of the guard blocks every tool call of a session whose model or effort is not its expected one. Only a message to the lead passes.
- The expected values are, in this order: the last record for the session in `overrides.jsonl`, the `MODEL:` and `EFFORT:` lines of its brief, its row in `dev/roles.json`.
- A record is written only by `dev/scripts/role-override.sh`, and only from the lead's session. From any other place it prints `OVERRIDE=refused reason=not-lead`.
- So when the owner picks a model or effort in the app, the session stops. If it is the lead, the script that would record the choice is blocked too.
- On 2026-12-21 and 2026-12-22 the owner had to set the lead back to its old values, have it record the exception, and switch again.

## The mechanism

**A change made in a running session, by nobody the guard can see, is taken as the owner's. The guard records it and lets the work go on.**

1. **The guard remembers what it accepted.** For each session with a role it keeps the model and effort of the last tool call it let through.
2. **It records what agents change.** Every call of `set_session_model` or `set_session_effort` by an agent is written down with its target, its value and its caller. `self` is written as the caller.
3. **On a call whose values are not the expected ones:**

   | The session was accepted before | An agent's call explains the change | Result |
   |---|---|---|
   | yes | no | **Accepted.** One record is appended to `overrides.jsonl` with `source: "app"`, and those values are the expected ones from then on. |
   | yes | yes, to the brief's or the table's values | **Accepted,** recorded with `source: "reset"`. This is how the lead puts a session back. |
   | yes | yes, to anything else | **Blocked** by G7, as today. |
   | no | either | **Blocked** by G7, as today. |

4. **It is shown.** `dev/scripts/dev-status.sh` prints one line for each session whose expected values are not its table row: `OVERRIDE: session=<id> role=<role> model=<m> effort=<e> source=<app|lead|reset> since=<time>`. The lead opens its next report to the owner with any line that is new.
5. **Going back needs no script.** The owner picks the table's values in the app; that is recorded the same way, and the line goes.

Nothing else changes: the table, the brief's `MODEL:` and `EFFORT:` lines, the rules for subagents (G8, G9), and `role-override.sh`, which the lead still uses to record an exception before it starts a session. A slice keeps taking its session's row, so it follows an accepted change.

**Tonight's case under this design:** the owner sets the lead to Opus 5.6 at xhigh. The lead was accepted before and no agent changed it, so its next tool call passes and the choice is on record. No switch back, no script.

## What still catches drift

| Drift the owner did not choose | Caught by |
|---|---|
| A session starts at the wrong model or effort. This is the case the drill saw (D4). | G6 on the request. G7 from the first call: a session that was never accepted is never taken as changed by hand. |
| An agent moves a session, its own included. | The call is recorded, so the change is not taken as made by hand. G7 blocks unless it sets the brief's or the table's values. |
| A subagent runs off its row. | G8 and G9, unchanged. |
| The lead records an exception nobody asked for. | As today: the record carries the reason, and the script's rule is the owner's quoted word. |

**Not told apart.** If the app itself changes a running session (after a restart, say), the guard sees the same thing as a pick by hand and accepts it. It cannot see who changed a setting. Such a change is on record and in the status line, so the owner sees it in the lead's next report and sets it back in the app. No such change has been seen so far.

## The other ways

| Way | Why not |
|---|---|
| Let the owner run `role-override.sh` from their own terminal. | Still a command after every pick, with the session id to look up. It also needs a rule against an agent posing as that terminal. |
| The owner confirms a pick by typing a set word in that session. | One step per pick, and the guard would have to tell the owner's typing from a message another session sent. |
| Leave the lead out of G7. | It covers one session only, and the lead is the one that starts the others at their rows. |
| Turn G7 into a warning. | It stops catching a session that starts wrong, which is what it was built for. |

## What the build changes

| File | Change | Gate file |
|---|---|---|
| `dev/hooks/session-guard.py` | steps 1 to 3 | yes |
| `tests/test-dev-session-guard.sh` | the cases the brief names | yes |
| `dev/scripts/dev-status.sh`, `tests/test-dev-status.sh` | the `OVERRIDE:` line | the test, yes |
| `docs/dev-structure.md` | "Model and effort", and rule R10's row | no |

It takes effect when the main checkout is level with `staging`, since the guard runs from there. The records in `overrides.jsonl` stay valid; the two new values of `source` are additions.

## Build brief

The lead sends this once the owner has said yes, with the owner's words in place of `<quote>`.

    ROLE: build
    GOAL: the guard accepts and records a model or effort that was changed by hand in a running session, and still blocks a session that starts off its row or that an agent moved.
    CONTEXT: Design: docs/superpowers/specs/2026-12-22-session-model-override-design.md. Build its section "The mechanism" and nothing beyond it. Rules and the report format: docs/dev-structure.md. Branch `claude/guard-hand-override`. The gate files in OWNS are named on purpose; the owner approved the change: "<quote>".
      - What the guard remembers and records goes under the dev state folder, written as it writes agent-audit.jsonl. A session is known by its hook id and by `CLAUDE_CODE_HOST_SESSION_ID`, as the override records are matched today; a set call names its target by the `session_id` input, and `self` means the caller.
      - "Accepted before" means: a tool call of that session passed G7 with a role. A session with no role is not G7's, as today.
      - An accepted change is one record in overrides.jsonl with the fields of today and `source`: `app` or `reset`. role-override.sh keeps writing records without it; read those as `lead`.
      - The effort of a running turn does not change (docs/dev-structure.md, the limit seen in D4), so a change shows at the first call of a later turn. Do not add a time window.
      - dev-status.sh prints the `OVERRIDE:` line of the design for each session whose last record is not the values of its table row. It needs the role: store it in the record the guard writes.
      - docs/dev-structure.md: say in "Model and effort" what a change by hand does and that the lead reports new `OVERRIDE:` lines; add the accepted change to rule R10's row and "the app changing a running session by itself" to what R10 does not catch. tests/test-dev-structure-doc.sh pins parts of that row: keep it passing.
      - One slice is enough.
    OWNS: dev/hooks/session-guard.py; dev/scripts/dev-status.sh; tests/test-dev-session-guard.sh; tests/test-dev-status.sh; docs/dev-structure.md
    OFF-LIMITS: everything else; every other gate file; dev/roles.json; dev/scripts/role-override.sh; .claude/settings.json
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(dev): accept a model or effort changed by hand`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-dev-session-guard.sh | grep -c -E 'PASS: G7: (a change made by hand is accepted and recorded|the accepted values are the row from then on|a session never accepted is still blocked|a change an agent made is still blocked|an agent may set a session back to its brief or table values|a change back to the table by hand is recorded|a slice takes the accepted row)'` prints `7`
      - `bash tests/test-dev-session-guard.sh | grep -c -E 'PASS: (a set_session_model call by an agent is recorded|a set_session_effort call by an agent is recorded|a set call on self is recorded under the caller)'` prints `3`
      - `bash tests/test-dev-session-guard.sh | tail -1 | grep -c ' 0 failed$'` prints `1`: every case that was there before still passes
      - `bash tests/test-dev-status.sh | grep -c -E 'PASS: (an accepted change prints an OVERRIDE line|a session at its table row prints none)'` prints `2`
      - `grep -c 'OVERRIDE:' docs/dev-structure.md` prints at least `1`, and `bash tests/test-dev-structure-doc.sh` exits 0
      - `bash scripts/run-test-suite.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`

## The question for the owner

**May the guard accept a model or effort you change by hand in a running session, record it and show it in the status, in place of blocking that session?**

A yes covers the build above and its merge after CI and an independent review. It also accepts the one thing the guard cannot tell apart: a running session that the app changed by itself.

## Verified

- Read at `c4be77b`: G7 lets only a message to the lead pass; the order of expected values; `role-override.sh` refuses every caller but the pinned lead; the guard already writes one state file itself (`agent-audit.jsonl`); a slice takes its session's row through the same lookup as G7.
- The two tools' inputs: `session_id` (the target, or `self`) with `model` or `effort`.
- `overrides.jsonl` on this host holds the lead's exception of 2026-12-22 04:51 UTC, Opus 5.6 at xhigh, recorded with the owner's words.
- The brief block, run through the guard's start check as a dry run: allowed.

## Not verified

- Nothing here was built or run against the guard.
- That nothing but the owner, an agent's set call or the app changes a running session's model or effort. A settings file that the app reloads could be a fourth way; the drill did not test it.
- Whether the app ever changes a running session by itself.
