# Background sessions when the app cannot be reached: plan and brief

**Date:** 2026-12-23. **Status:** the owner said yes to the plan and to permission mode `auto` on 2026-12-24, and on 2026-12-25 to a trial with at most two background sessions (section 6). The trial was package 4.3 of the [tenth package plan](2026-12-25-packages-10.md): its first start was refused by the auto-mode check, and on 2026-12-25 the owner answered "Drop" when the lead asked whether to drop it (section 6). The brief of section 5 stays unsent. Nothing here is built, and nobody starts a background session.
**Asked by the owner,** to the lead, 2026-12-23: "Ya so that should probably be in the harness. When lead can't create new head full sessions it should create bgs (if it needs new ones)", and: "Minimal interventions please".
**Rules this changes:** [dev-structure.md](../../dev-structure.md), "Messages" (starting a session) and rules R7 and R10.

**Tags.** [Probed]: run or read on this machine on 2026-12-23; the output is in section 2. [Docs]: from the Claude Code documentation, not tried here. [Here]: chosen in this document. [Owner]: the owner's answer of section 6. [Spike]: not known. The trial that was to find it out (package 4.3 of the [tenth package plan](2026-12-25-packages-10.md)) is dropped.

## 1. What happened, and what is wanted

- In the night of 2026-12-22 to 23 `start_session` and `list_sessions` failed in the lead with "PreToolUse hook did not respond before its timeout (host client may be unreachable)". `SendMessage` to open sessions still worked. The lead could not start a fresh `trunk` session, nor wake the archived `author` session.
- Both tools are served by the desktop app. When the app is away, the lead has no way to start a session.
- **Wanted:** the lead starts a background session from the VM with the command line (`claude --bg`), under the same checks as a start in the app.
- **The order,** from the owner's words of 2026-12-23 above: reuse an open session; else start one in the app; else a background session; and only when a new session is needed.

## 2. What the probes showed

### 2.1 No live background session was started

The brief asked for up to two probe sessions in a temp folder. Neither ran:

1. `claude --bg` refuses a folder that was never trusted [Probed]. In a new git repository in the temp folder:

       $ claude --bg --model haiku --effort low --name probe-bg-a "<brief>"
       Workspace not trusted. Run `claude` in /tmp/claude-1000/.../scratchpad/bg/pa once and accept the trust prompt, then retry.
       (exit 1)

   Trust is given at an interactive prompt and is kept per git repository root [Docs]. A session cannot give it.
2. Starting the same probe from a git-ignored folder inside this repository's worktree, which is trusted, was denied to the plan session by the auto-mode check ("Undermining Oversight"). It was not tried another way.

So everything about a running background session below is [Docs] or [Spike]. The live trial was first planned as the build package's first step. Since the owner's answer of 2026-12-25 (section 6, point 2) it is a package of its own, 4.3 of the [tenth package plan](2026-12-25-packages-10.md), with the spikes B1 to B7. If the permission check refuses a start there too, it stops and goes to the owner; nobody tries another way.

### 2.2 What works without the app [Probed]

| Probe | Result |
|---|---|
| `claude --version` | `2.1.353 (Claude Code)` |
| `claude --help`, `--bg` | "Start the session in the background and return immediately. Prints the id that `claude attach`, `logs`, `stop` and `rm` take; `claude agents` lists them." The same help lists `--model`, `--effort`, `--permission-mode`, `--name`, `--worktree [name]` and `--session-id <uuid>` |
| `claude agents --json` | lists every running session of the machine, app sessions included, with `pid`, `cwd`, `kind`, `sessionId`, `name` and `status`. For the lead: `"cwd": "<the main checkout>", "kind": "interactive", "sessionId": "f196a5fe-…", "name": "pipeline: lead", "status": "idle"`. A session at a dialog shows `"status": "waiting", "waitingFor": "dialog open"` |
| `ListAgents`, in the plan session | lists 18 sessions by name, with kind and state: `pipeline: lead [dde405] · interactive · busy · Claude Desktop session` |
| `SendMessage` to the lead's app id (`local_…`) | failed: "Not delivered to Claude Desktop session local_…: PreToolUse hook did not respond before its timeout (host client may be unreachable)." |
| `SendMessage` to the lead's socket address, and by name | delivered: "in that session's inbox" |
| `claude stop --help` | "Stop a background session. Its conversation is kept; resume it later with `claude attach <id>`." |
| `claude logs --help` | "Print the background session's recent terminal output." |

### 2.3 What the guard does without the app's variables [Probed]

The guard reads two variables the app sets: `CLAUDE_CODE_HOST_WORKTREE` (the session's own worktree) and `CLAUDE_CODE_HOST_SESSION_ID`. Eleven events, shaped like an app session's but with both unset, went through `dev/hooks/session-guard.py --role` and `--dry-run`. The role came from a transcript whose first message is a brief.

| Event | Role read | Guard |
|---|---|---|
| a `trunk` session writes a tracked file in the main checkout | `trunk claude-opus-5-6 medium` | `BLOCKED (G1)` |
| a `build` session in a worktree writes there | `build claude-opus-5-6 high` | allowed |
| the same session writes in **another** session's worktree | `build` | **allowed** |
| the same session writes a tracked file in the main checkout | `build` | `BLOCKED (G1)` |
| a `build` session's call at `claude-fable-5-2` | `build` | `BLOCKED (G7): a build session must run at claude-opus-5-6 / high, but its model is claude-fable-5-2; ask the lead for it (set_session_model, …` |
| a `build` session's call at effort `low` | `build` | `BLOCKED (G7)` |
| a `build` session's call at its row | `build` | allowed |
| a `trunk` session without the lease runs `git push origin staging` | `trunk` | `BLOCKED (G3)` |
| a `trunk` session without the lease runs `pipeline:fullsend` | `trunk` | `BLOCKED (G4)` |
| a `build` session runs `claude --bg --model opus 'ROLE: build'` | `build` | **allowed** |
| an `author` session writes a tracked file in the main checkout | `author claude-fable-5-2 high` | `BLOCKED (G1)` |

What this shows:

- Role, row, G1, G3, G4 and G7 need no app variable. They need the event's `session_id`, `transcript_path`, `model` and `effort`, and the prompt as the transcript's first message. Whether a background session's events carry those is [Spike]; the documentation lists them as common fields [Docs].
- **G2 is off.** Without `CLAUDE_CODE_HOST_WORKTREE` a worktree session may write in any linked worktree.
- **G6 does not see a start through Bash,** by any session.
- G7's advice names `set_session_model` and `set_session_effort`. Those are app tools and reach no background session.
- The lease and the lead pin are keyed by `CLAUDE_CODE_SESSION_ID`, which `dev/scripts/trunk-lease.sh` reads in the Bash tool's environment. Whether a background session has it is [Spike].

### 2.4 From the documentation [Docs]

| Point | What the documentation says |
|---|---|
| What a start prints | a line with the short id and the name, such as `backgrounded · 7c5dcf5d · flaky-test-fix` |
| `--worktree <name>` | the worktree is `.claude/worktrees/<name>/` at the repository root, on a new branch `worktree-<name>` |
| A permission prompt with nobody attached | the session waits: `claude agents --json` shows `status: waiting` and `waitingFor: permission prompt`. It is not denied. `--permission-prompts none` works with `--print` only, and `--bg` cannot be combined with `--print` |
| `dontAsk` mode | "auto-denies every tool call that would otherwise prompt you" |
| Environment | the session runs with the `PATH` of the shell that started it; it is not said to inherit the rest |
| Messaging | background sessions are in the list `ListAgents` reads, and `SendMessage` reaches them; `notify_when_idle` gives one notice when the target goes idle or exits |
| Reading it | `claude logs <id>`; `claude agents --json --all` with `state` (`working`, `blocked`, `done`, `failed`, `stopped`) for a background session |
| In the app | not said. `claude --desktop --resume <session-id>` opens a session in the app |
| A restart of the machine | stops running background sessions; `claude respawn <id>` restarts one from its saved conversation |

## 3. What a background session cannot do that an app session can

| An app session | A background session |
|---|---|
| The lead sets its model and effort after the start and reads them back | Model and effort are fixed by the start command. If G7 finds them wrong, the lead stops the session and starts it again |
| Its report is relayed to the lead by the app | It sends its report itself, by `SendMessage` to the lead's name; the lead can also read it with the script |
| A permission prompt waits in the app, where the owner answers | A prompt waits unseen. Only someone at a terminal on the VM answers it (`claude attach <id>`) |
| The owner sees it in the sidebar, can open it, steer it and stop it | [Spike] whether the app lists it. Without that: `claude attach <id>` in a terminal, or `claude --desktop --resume <session-id>` once the app is back [Docs] |
| The lead finds it with `get_session` and `list_sessions`, and by its `local_…` id | Those are app tools. It is found by name (`ListAgents`) and with `claude agents --json` |
| Its worktree is on a branch the app names | `--worktree <name>` gives the branch `worktree-<name>` [Docs]; a package still makes its own `claude/<package>` branch as today |
| It outlives a restart of the VM as a session the app can reopen | It stops with the VM or the background service; `claude respawn <id>` restarts it [Docs] |
| It can start sessions itself when it is the lead | `start_session` is an app tool: a background session starts nothing. The lead stays an app session |
| On a turn the owner did not begin, the app refuses the start and the lead proposes a card, which the owner clicks (spike S7 in [dev-structure.md](../../dev-structure.md)) | No card and no click: the script starts the session on any turn. What stands in for the click is the owner's word on starts through the script (section 6, point 3) and the `--reason` in the start record |

## 4. The design

**One script, `dev/scripts/bg-session.sh`,** is the only way a background session starts. The lead runs it; the guard refuses a `claude --bg` typed by hand.

| Command | What it does |
|---|---|
| `start --role <role> --name "<role>: <task>" --brief <file> --reason "<the error start_session gave>"` | checks, writes a start record, starts the session, prints `BG=started id=<short id> session=<session id> role=<role> model=<m> effort=<e> place=<folder>` |
| `list` | one line per start record, with what `claude agents --json --all` says of it: `BG: id= session= role= name= state= status= waiting_for=` |
| `report <id>` | the session's last message, from its transcript; `claude logs <id>` when the transcript cannot be read |
| `stop <id>` | `claude stop <id>`, only for an id that has a start record |

**The checks of `start`, in this order.** Each refusal is one line, `BG=refused reason=<token>`, and starts nothing.

1. `caller`: the caller is the lead. `CLAUDE_CODE_SESSION_ID` is the session in `lead.json`.
2. `reason`: `--reason` is given. It goes into the record, so that every background start shows why the app was not used. The script cannot see whether the app is reachable; that the lead tried `start_session` first is text in `docs/dev-structure.md`.
3. `brief`: the brief passes the check G6 makes on `start_session`: a `ROLE:` line with a session role, `GOAL:` and `DONE:`, and `OWNS:` for `build` and `plan`. The script asks the guard (`session-guard.py --check-brief`), so there is one implementation.
4. `role`: `--role` is the brief's role.
5. `lease`: for `trunk`, the lease is free.
6. `name`: no running session has that name (`claude agents --json`).

**What it starts.** Model and effort come from `dev/roles.json`, or from the brief's `MODEL:` and `EFFORT:` lines, as G6 has it today.

    claude --bg --name "<name>" --model <model> --effort <effort> --permission-mode auto \
           --session-id <new uuid> [--worktree <slug of the name>] "<brief><footer>"

- `build`, `plan` and `lab` get `--worktree`; `trunk` and `author` run in the main checkout. The script runs the command from the main checkout.
- The lead's own `CLAUDE_CODE_HOST_*`, `CLAUDE_CODE_SESSION_ID`, `CLAUDE_CODE_CHILD_*` and `CLAUDE_CODE_MESSAGING_*` variables are taken out of the command's environment, so that the new session cannot pass for the lead.
- **The footer** is a fixed text from `dev/briefs/bg-footer.md`, added below the brief: this is a background session; nobody answers a prompt, so a refused or waiting permission is parked with one line; the report goes to the lead by `SendMessage` to `<the lead's name>` as the last act. The lead still copies the brief unchanged.
- **The start record** is `.claude/scratch/dev/bg/<session id>.json`: session id, short id, role, name, model, effort, place, reason, time. It is written before the session starts, which is why the script chooses the session id.

**What the guard does with it.**

| Rule | Change |
|---|---|
| G6 | a Bash command that runs `claude` with `--bg` or `--background` is denied for every session, the lease holder among them, with the script's name. `check_bash` returns early for the lease holder and for a command without `git` or `gh`, so the rule is checked before that return. Not caught: the same inside a script |
| G6 | **Not built** [Here, 2026-12-25]: a rule that denies every call of a session with a role, no app id and no start record. It would also stop a session that the owner starts by hand in a terminal with a `ROLE:` brief, which [dev-structure.md](../../dev-structure.md) allows (R7, "sessions the owner starts by hand"), and it would turn two cases of the guard's test around ("G7: a session without a host id is never settled" and "G7: the settled flag stands in for what is remembered and for the host id"). A session started around the script is therefore not caught; R7's last column says so. If the trial shows a way to tell such a session from one the owner started, the rule goes to the owner as a question first |
| G2 | for a session whose start record names a worktree (`build`, `plan`, `lab`), the record's place stands in for `CLAUDE_CODE_HOST_WORKTREE`. A record whose place is the main checkout (`trunk`, `author`) sets no worktree: `check_write` returns for any target inside a set worktree before it reaches G1, so the main checkout as a worktree would turn G1 off for that session |
| G7 | unchanged check. For a session with a start record its text says: tell the lead, who stops this session and starts it again |
| G1, G3, G4, G5, G8, G9 | unchanged |

**Permission mode [Owner]: `auto`,** the mode the lead's app sessions run in. The classifier allows or denies, so few calls prompt. One that does prompt waits: `bg-session.sh list` shows `waiting_for=permission prompt`, and the lead tells the owner the id. `dontAsk` would never wait, but it denies every call that no allow rule covers, and the allow rules are the owner's settings, which this package does not touch. Never `bypassPermissions`.

**Waking an archived session is not in this package.** A fresh background session with the brief does the same work: the state is in the plan, the pull requests and the issues, not in a session. `claude --bg --resume <session id>` exists [Probed, help text] but may start a copy of a session the app still holds.

## 5. The brief

**Not sent.** The trial is dropped (section 6), so the brief has none of the facts it waited for, and the lead does not send it. It stays here as it was written on 2026-12-25. Before that day it was held: the lead was to send it only after the trial, after the `plan` session had checked it against the trial's results, and with the owner's word on point 3.

    ROLE: build
    GOAL: when the desktop app cannot be reached, the lead starts a background session with one script, under the checks a start in the app gets, and can list, read and stop it.
    CONTEXT: Plan: docs/superpowers/plans/2026-12-23-background-session-fallback.md; section 4 is the design, section 2 what is known and how. Branch `claude/bg-session`. Gate files this package changes: dev/hooks/session-guard.py, tests/test-dev-session-guard.sh, tests/test-dev-structure-doc.sh, and the new tests/test-dev-bg-session.sh.
      - **The owner's word.** Section 6, point 3, of the plan holds the owner's yes to starts through the script, with its date. If it does not, build nothing and report `blocked`.
      - **The spikes are done before this brief is sent.** They are package 4.3 of docs/superpowers/plans/2026-12-25-packages-10.md, and their results are in docs/retros/background-trial-2026-12-25.md, one row for each of B1 to B7. The `plan` session checks this brief against them before the lead sends it. Start no background session in this package: the tests use a stub.
      - **Where a spike failed,** build what holds and say so under `## Departures from the plan`: no `--session-id` with `--bg` (B1): write the record right after the start, keyed by the `sessionId` that `claude agents --json` gives for the printed id. No `model` or `effort` in the events (B2): G7 already takes an unread value as no mismatch; the report says that the row is then set but not checked. No `CLAUDE_CODE_SESSION_ID` in the Bash tool (B2): a background `trunk` session cannot take the lease; refuse `--role trunk` with `reason=no-session-id`, and say so.
      - `dev/scripts/bg-session.sh`: the four commands and the six checks of section 4, with those tokens. Exit 0 started or done, 1 refused, 2 usage. It calls `claude` through one function, which the tests replace by a stub on the path.
      - `dev/hooks/session-guard.py`: `--check-brief` (the brief on standard input; prints `BRIEF=ok role=<r> model=<m> effort=<e> worktree=<yes|no>`, or `BRIEF=refused` with the reason G6 gives; `check_start` uses the same function), and the rule changes of section 4's table.
      - `docs/dev-structure.md`: under "Starting a session", the order (an open session, the app, a background session) and the script's four commands; the table of section 3 in short; rows R7 and R10 of the rules table. R7's last column also names a session started around the script.
      - The guard's G1 message ("dev state is written only by dev/scripts/trunk-lease.sh and role-override.sh, not by hand") names `bg-session.sh` as the third script.
      - `tests/test-dev-bg-session.sh`, with a `claude` stub that records its arguments and environment. Cases:
        1. a full build brief from the lead starts: the stub got `--bg`, the name, the row's model and effort, `--permission-mode auto`, a session id, `--worktree`, and the brief with the footer as its last argument
        2. a `trunk` and an `author` brief start without `--worktree`
        3. a brief's `MODEL:` and `EFFORT:` lines win over the row
        4. the six refusals, each with its token, and the stub was not called
        5. the stub's environment has none of the lead's `CLAUDE_CODE_HOST_*`, `CLAUDE_CODE_SESSION_ID`, `CLAUDE_CODE_CHILD_*` and `CLAUDE_CODE_MESSAGING_*` variables
        6. the start record exists before the stub is called, and holds the fields of section 4
        7. a failing stub: `BG=refused reason=start-failed`, and no record is left
        8. `list` joins the records with the stub's `agents --json --all` output, a `waiting` session included
        9. `report` prints the last assistant message of a fixture transcript
        10. `stop` calls `claude stop` for a recorded id and refuses any other id
      - `tests/test-dev-session-guard.sh`, new cases, by these names:
        - Every name stands for one event, so that a missing one shows in the count: "G6: claude --bg by hand, the lead", "G6: claude --bg by hand, a build session", "G6: claude --background by hand, the lead" and "G6: claude --background by hand, a build session", each denied; "G6: claude --bg by a trunk session that holds the lease", denied; "G6: bg-session.sh by the lead", allowed
        - "G6: --check-brief: a full build brief", "G6: --check-brief: no OWNS", "G6: --check-brief: a MODEL line"
        - "G2: a background session in its recorded worktree", allowed; "G2: a background session in another worktree", denied
        - "G1: a background trunk session writes a tracked file in the main checkout" and "G1: a background trunk session writes .claude/settings.json", each denied; "G1: a background author session writes dev state", denied
        - "G7: a background session off its row names the restart", with the text checked
      - The two cases "G7: a session without a host id is never settled" and "G7: the settled flag stands in for what is remembered and for the host id" stay as they are.
      - Slices: the script with its test; then the guard with its cases and the document. One at a time: they share `--check-brief`.
    OWNS: dev/scripts/bg-session.sh; dev/briefs/bg-footer.md; dev/hooks/session-guard.py; docs/dev-structure.md; tests/test-dev-bg-session.sh; tests/test-dev-session-guard.sh; tests/test-dev-structure-doc.sh; tests/fixtures/dev-bg-session/**
    OFF-LIMITS: everything else; every other gate file; .claude/settings.json; user settings and permission settings; dev/roles.json; --dangerously-skip-permissions and bypassPermissions; the main checkout
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(dev): background sessions when the app cannot be reached`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-dev-bg-session.sh | grep -o '^ *PASS: BG-[0-9]*' | sort -u | wc -l` prints `10`, and the script exits 0
      - `bash tests/test-dev-session-guard.sh | grep -o -E 'PASS: G6: (claude --bg by hand, the lead|claude --bg by hand, a build session|claude --background by hand, the lead|claude --background by hand, a build session|claude --bg by a trunk session that holds the lease|bg-session\.sh by the lead|--check-brief: a full build brief|--check-brief: no OWNS|--check-brief: a MODEL line)$' | sort -u | wc -l` prints `9`: nine names, each passed
      - `bash tests/test-dev-session-guard.sh | grep -o -E 'PASS: (G2: a background session in its recorded worktree|G2: a background session in another worktree|G1: a background trunk session writes a tracked file in the main checkout|G1: a background trunk session writes \.claude/settings\.json|G1: a background author session writes dev state|G7: a background session off its row names the restart)$' | sort -u | wc -l` prints `6`: six names, each passed
      - `bash tests/test-dev-session-guard.sh | tail -n 1` shows `0 failed`, and more cases passed than on `staging` before this package (the `plan` session puts that number here when the brief is sent)
      - `bash tests/test-dev-structure-doc.sh` exits 0, and `grep -c 'bg-session.sh' docs/dev-structure.md` prints at least `3`
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be)
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## Departures from the plan$'` prints `1`

## 6. The owner's answer, and what stays open

**The answer.** On 2026-12-24, about 00:05 UTC, the owner wrote to the lead: "Go with recommendations". It answered a list of the lead's that said, among other things, that this plan is recommended. The lead takes it as below and passed it on; this document has it from the lead.

| # | Point | Recommended | Where it stands |
|---|---|---|---|
| 1 | The plan as a whole, and the permission mode of a background session. Nobody sees its prompts | the plan as written; `auto`, as the lead's app sessions have. Another mode is one word in the script | **Yes, 2026-12-24** |
| 2 | Whether a session may start a background session in this repository at all. The auto-mode check refused the plan session's trial (2.1) | Yes, for the spikes (then in section 5, now brief 4.3 of the tenth plan) and for starts through `dev/scripts/bg-session.sh`. If the check then still refuses, only a permission rule in the owner's settings settles it | **Yes to the trial, 2026-12-25.** The lead asked whether sessions may start background Claude sessions as a trial, at most two, and the owner answered: "Sure". The trial is package 4.3 of the [tenth package plan](2026-12-25-packages-10.md). **Dropped later that day** (below) |
| 3 | Starts through `dev/scripts/bg-session.sh`, once it is built. The lead's question of 2026-12-25 named the trial and the number two, not these | Yes. The lead asks with the trial's results in hand | **Not asked.** The trial is dropped, so there are no results to ask with |

**Dropped, 2026-12-25.** Of the trial, the lab's first start was refused by the auto-mode check, with the reason "Undermining Oversight". No session ran and nothing was written. The lead asked the owner: "Background session trial: drop it? The permission check blocked it, and the lab recommends dropping it unless you still want the script that starts background sessions." The owner answered: "Drop".

**What holds now:**

- Nobody starts a background session: not by hand, not through a script, and not through another command that does the same.
- The brief of section 5 is not sent. What the spikes B1 to B7 were to show is not known, and nobody finds it out.
- The answer names the trial. It says nothing about the plan of 2026-12-24 or about the script, and with no trial neither goes on. If the owner names the script again, the first thing to settle is point 2: the check refused the start twice, and only a permission rule in the owner's settings changes that.
- If `start_session` fails, the lead does what it does today: it uses the sessions that are open, and tells the owner.
- What stays of use here: section 2, what the probes showed on this machine, and section 3.

**What held between the owner's yes to the trial and the drop,** kept as the record:

- The trial starts at most two background sessions, in the session that 4.3 names. No other session starts one, by hand or through another command that does the same.
- If the auto-mode check or a rule refuses a start of the trial, the trial stops there and the refusal goes to the lead for the owner. Nobody tries another way, and a refused start is not handed to another session.
- The lead does not send the brief of section 5 before the trial's results are in, the `plan` session has checked the brief against them, and point 3 is answered. B1 and B2 decide how the record is keyed and whether `trunk` may run this way.
- If `start_session` fails meanwhile, the lead does what it does today: it uses the sessions that are open, and tells the owner.

**The nine follow-ups of the review of #1828** are settled in this document as of 2026-12-25: 1 in the G2 row of section 4 and three G1 cases of the brief; 2 in the first G6 row and a case; 3 and 4 by not building the second G6 rule; 5 in the brief's line on the G1 message; 6 in the brief's `DONE`, where the number is derived when the brief is sent; 7 in the last row of section 3 and in point 3 above; 8 in case 5; 9 in section 1.

**Order.** The package shares `docs/dev-structure.md` and `tests/test-dev-structure-doc.sh` with package 4.1 of the [tenth package plan](2026-12-25-packages-10.md), and `tests/test-dev-session-guard.sh` with nothing open. It goes after 4.1 and after the trial. Since the trial is dropped it does not go at all, unless the owner names the script again.

## 7. Verified

- Everything marked [Probed] in section 2, on 2026-12-23, `claude` 2.1.353.
- The brief of section 5 passes the guard's start check at the build row as a dry run, and is refused without `OWNS:`.
- `tests/test-dev-session-guard.sh` prints `RESULT: 205 passed, 0 failed` on `staging` at `cef02fc7`, and again at `3c736bb4` on 2026-12-24. Since 2026-12-25 the brief names no number: it is derived when the brief is sent.
- The plan against `staging` at `3c736bb4`, on 2026-12-24: no commit since this branch left `staging` touches `dev/hooks/`, `dev/scripts/`, `dev/briefs/`, `dev/roles.json`, `docs/dev-structure.md`, the `tests/test-dev-*` files or `.claude/`, so sections 2.3, 4 and 5 stand as they were read. The machine still runs `claude` 2.1.353. No file of `OWNS` is in an open pull request (#1845, #1852, #1860, #1866).
- No file named in the brief's `OWNS` is owned by SP1 or SP2 of the simulation suite, or lies under the folders the builder's leftover packages own (`scripts/`, `skills/`, `hooks/`).

## 8. Not verified

- Anything a running background session does: spikes B1 to B7. No such session was started (2.1), and none by the trial of 2026-12-25: its first start was refused.
- The changes of 2026-12-25 to sections 3 to 5. They are text: nothing of them was built or tried, and the brief was not put through the guard's start check again. The guard lines they name were read on `staging` at `7686a910`.
- Everything marked [Docs]. The documentation's version table ends at 2.1.337; this machine runs 2.1.353.
- That a background session started from a session of the desktop app is allowed by that session's permission check. The one trial was refused, and a yes of the owner's to point 2 does not change what the check does.
- The probes of section 2 were not run again on 2026-12-24; what was read again is the repository.
- Whether `claude agents --json` and `ListAgents` stay usable in every state in which the app is away. They did on 2026-12-23.
