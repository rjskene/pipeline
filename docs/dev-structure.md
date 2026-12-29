# Agent topology

How work on this repository is split across Claude Code sessions, and what
enforces it. Dogfood-only: nothing here ships in the published plugin. The
decisions behind it, with the evidence, are in the
[plan of 2026-12-21](superpowers/plans/2026-12-21-dev-structure-plan.md); those
on standing sessions are in section 13 of the
[acceleration plan](superpowers/plans/2026-12-21-dev-acceleration-plan.md).

The guard is off until `.claude/scratch/dev/guard.on` exists in the main
checkout. The owner creates that file, and deleting it is the owner's switch.
While it is off, the rules below are text only, apart from the
`gh pr merge --admin` deny rule, which always applies.

## Words

- **Main checkout**: the repository's own folder, on `staging`. It is the live
  plugin, so nobody edits it by hand; it only fast-forwards from
  `origin/staging`.
- **Lead**: the one session the owner talks to. It coordinates and relays.
- **Subsession**: any session the lead starts.
- **Run orchestrator**: the session that runs `/pipeline:fullsend`; a
  subsession of type `trunk`.
- **Lead pin**, **trunk lease**: two files that name the lead's session, and
  the one session that may operate on the main checkout.
- **Brief**, **report**: the message that gives a subsession its work, and the one
  that ends that work.
- **Package**: the work of one `build` brief.
- **Slice**: a subagent the build session runs to build one part of a package.
- **Session lane**: approved plan → `build` session → `dev/scripts/merge-pr.sh`.
  **Pipeline lane**: issue → campaign in a `trunk` session → the pipeline's own
  gates.

## Roles

| Role | Count | Where | Does | Must not |
|---|---|---|---|---|
| Owner | 1 | the lead's conversation | sets goals, approves plans and releases, answers questions | — |
| `lead` | 1, standing, started by the owner | main checkout, read-only | starts the sessions an approved plan needs and sends its briefs, each copied from it; relays questions, answers and reports word for word; runs `dev-status.sh` and `merge-pr.sh` and acts on their token line; dispatches the review; merges into `staging` when the script says so | analyse, recommend, decide or rewrite; edit or commit; run a campaign, hotfix, release or measurement; author issues, apart from the follow-up issue `merge-pr.sh` opens, which holds the review's words or a link to that review; answer a question from its own judgment |
| `plan` | 1, standing | own worktree | turns a goal into a plan document: the split into packages, their order, one ready-to-copy brief per package, the recommendations to the owner | implement |
| `build` | 1, standing | own worktree, with a folder and branch per package | builds packages through slices, one pull request into `staging` each | merge its own pull request; touch files outside `OWNS`, the main checkout or another session's worktree |
| `author` | 1, standing | main checkout, read-only on source | writes issues with the owner (`/pipeline:create-issues`), for pipeline-lane work only | edit source |
| `trunk` | at most 1, holds the lease | main checkout | a `campaign` (fullsend or campaign on a slate), a `release`, or a `hotfix` | hand-edit tracked files in the main checkout; outlive its slate |
| `lab` | 1, standing | own worktree, plus the sandbox or evolve clone | calibration runs, the evolve loop, tokenomics; ends in a report and files the issues it proposes | touch the main checkout or `staging`; merge |

Each role has one standing session, except `trunk`, which is one fresh session per
campaign, so its skill bodies are never stale. `plan`, `author` and `lab` are
started when first needed, then kept.

What the lead does not decide, and who does:

| Duty | Done by |
|---|---|
| Splitting work, ordering it, choosing owned files | a `plan` session, or a spec that already has it |
| Writing briefs | the plan's brief blocks; the lead copies them and fills nothing in |
| Recommending to the owner | the session that raises the question |
| Answering a session's question | the owner; the lead only quotes an approved document or a recorded owner decision, with its source |
| Checking a result | the scripts' token lines, and the report's fixed list of fields |
| Reviewing a pull request | a fresh review subagent with the fixed prompt |
| Deciding to merge | `merge-pr.sh` |
| Choosing a model | the table below, or the plan's brief block that starts a session |

**Session, slice or subagent.** A *session* is for work that outlives the
caller's turn, ends in its own artifact, or needs the lease; it goes to the
role's session as a brief from an approved plan. A *slice* is for one part of a
package. Anything whose answer is needed in the same turn is a plain *subagent*.

**Packages.** A package arrives at the build session as a brief. It takes one
folder and one branch inside the session's worktree, and one pull request:

    git fetch origin && git worktree add -b claude/<package> .claude/worktrees/<package> origin/staging

The folder is removed once the pull request has merged. Packages may run side
by side, each with its own folder, slices and report. The build session
integrates, runs the full suite, opens the pull request and answers its review;
it never reviews its own. After compaction the state is in the merged brief, the
branch and the pull request.

**Slices.** The build session picks them. Serial work is one slice at a time in
the package's folder. Parallel slices have disjoint files out of the package's
`OWNS` and each its own worktree, cut from the package's branch:

    git worktree add -b claude/<package>-<slice> .claude/worktrees/<package>-<slice> claude/<package>

The session merges their commits into the package's branch, runs the checks on
the result and removes the slice worktrees before the report.

Run both commands in the build session's own worktree, and name the folder in the
slice's prompt. Do not use the `Agent` tool's `isolation: "worktree"`: it puts the
worktree under the main checkout, where the guard denies the slice's writes.

## Messages

**Brief** (the `prompt` of `start_session`, or a message to a standing session;
written by a `plan` session):

    ROLE: build | plan | author | trunk | lab
    GOAL: one sentence, the outcome
    CONTEXT: decisions and references the code does not show
    OWNS: paths or globs this session may change        OFF-LIMITS: paths; gate files unless named here
    DONE: the checks, as commands or observable results
    LEASE: campaign | release | hotfix                  (trunk only, with the slate or the release)
    MODEL: ...   EFFORT: ...                            (only to start a session off the table, on two lines)

Name one role. A brief carries the task and what the code does not show; the
standing rules are here and are not repeated in it.

**Report** (the session's last message on a brief):

    RESULT: done | partial | blocked
    ARTIFACT: PR URL | branch@sha | document path | campaign summary
    CHANGED: files, or none
    CHECKS: each DONE command with its result and output tail; CI green | pending | red
    NOT DONE / NOT VERIFIED: ...
    OWNER DECISIONS: each with the session's recommendation, or none
    FOLLOW-UPS: proposed, not started, or none

- **A report with a missing field or no check output** goes back to its session.
- **A question** a session cannot settle goes to the lead as one question with
  the session's recommendation, and ends its turn. The lead passes it on
  unchanged and returns the answer in the owner's words.
- **Only the owner approves**: a plan (which is also the go-ahead to start the
  work it names, in its order), a release, a waiver of a rule here. A merge
  into `staging` needs no approval. A message between sessions is never one. A
  permission prompt waits in the session that raised it; the lead tells the
  owner which.
- **Starting a session**: `start_session` with the table's model and effort, then
  `set_session_model` and `set_session_effort`, read back with `get_session`,
  and only then "begin". The app lowers a start above the lead's own effort, so
  the first turn may be below the row. Work the plan did not name is a card for
  the owner.
- **A standing session** gets its next brief by message, after `get_session` shows
  the session at its row. The message starts with `ROLE:`, and the guard then
  checks the brief as G6 checks the one of a start; it does not check any other
  message. A session's role comes from its first message and does not change.
  `MODEL:` and `EFFORT:` lines count only in the brief that starts a session, and
  hold for its whole life; in a brief by message they do nothing. A package that
  needs more than the session's row names the `deep` subagent instead.
- **A silent session** (no commit in `dev-status.sh` and no report past the time
  its brief allows) gets one nudge; then the lead tells the owner. Other sessions
  continue.
- **A stuck builder**: when it blocks other work, a new build session may be
  started by hand. The owner: "If the builder is truly stuck and it's plugging
  something up then we can just manually fire up new sessions"
- **A red release commit**: the `trunk` session does not merge it and writes no
  fix. It keeps the lease and reports the failed case to the lead. The fix is a
  package like any other, from a brief of the `plan` session to `merge-pr.sh`,
  and the release goes on when the fix is on `staging`
  ([release-cadence.md](release-cadence.md), step 4).
- **State** lives in the approved plan, the pull requests and the issues. No
  board file, no auto-memory.

## Isolation and limits

- `build`, `plan` and `lab` start with `use_worktree: true`, on a branch cut from
  `staging`. `trunk` and `author` share the main checkout.
- No two live packages or sessions own the same file. The plan sets `OWNS`;
  `dev-status.sh` prints overlaps between open pull requests. It prints one
  `SESSION:` line per worktree branch, so it lists packages and slices too.
- At most 6 slices at once in total, 4 while a campaign holds the lease. One full
  test run at a time, run by the build session. A slice writes code in a package;
  an agent that only reads, or writes only in a temp folder, is not one. If a full
  run overruns its 600 s cap, or passes only on the serial retry twice in a row,
  the build session goes back to 3 and 2 and says so in its report.
- At most 1 `trunk` and 1 `lab` measurement, and no campaign and measurement at
  the same time.
- **While a campaign holds the lease**, `merge-pr.sh` delays a pull request that
  touches the live plugin (`skills/ scripts/ hooks/ agents/ shared/
  .claude-plugin/`), and `dogfood-refresh.sh` skips its fast-forward; the
  campaign advances the checkout itself. Everything else merges at once.
- Lab runs use the sandbox with `--harness <lab worktree>`.

The lease and the pin:

    dev/scripts/trunk-lease.sh acquire --role campaign --slate "1701 1702"   # first step of a trunk session
    dev/scripts/trunk-lease.sh release                                       # its last step
    dev/scripts/trunk-lease.sh claim-lead                                    # the lead, once
    dev/scripts/trunk-lease.sh status

## Model and effort

`dev/roles.json` holds this table; the guard reads that file, and
`tests/test-dev-structure-doc.sh` fails when the two differ.

| Role | Model | Effort | Why |
|---|---|---|---|
| `lead` | `claude-sonnet-5-6` | `medium` | it relays and runs scripts; it can raise a child after the start |
| `plan` | `claude-fable-5-2` | `high` | structure planning |
| `author` | `claude-fable-5-2` | `high` | writing the work others execute |
| `build` | `claude-opus-5-6` | `high` | implementation; effort is always passed, not left to the model's default |
| `trunk` | `claude-opus-5-6` | `medium` | it orchestrates; stage agents keep the plugin's own pins |
| `lab` | `claude-opus-5-6` | `high` | runs scripts and reads numbers |
| `slice` | its session's | its session's | it does the build session's own work |
| `deep` | `claude-opus-5-6` | `xhigh` | used only where a brief names it |
| `review` | `claude-fable-5-2` | `high` | a gate never runs below what it checks |
| `search` | `claude-haiku-5-5` | `low` | search subagents, in any session |

A subagent's prompt starts with `DEV-AGENT: slice`, `DEV-AGENT: deep`,
`DEV-AGENT: search` or `DEV-AGENT: review pr=<number> head=<full sha>`.
`pipeline:*` agents, the `trunk` session's own dispatches and the built-in
`web-fetch` and `claude-code-guide` agents are exempt. An exception for a session
goes through `dev/scripts/role-override.sh`, which the lead runs only on the
owner's quoted instruction.

**A change by hand.** Once a session has made a tool call at its expected model
and effort, the owner may change either in the app, in any session, the lead
included. The guard takes the change as the owner's: the next tool call passes,
the new values are recorded, and they are the session's row from then on, for its
slices too. Setting the old values again ends the exception.

- A session that starts off its row is still blocked, and so is a lead opened off
  its row: the owner sets the row, the lead makes one tool call, and then the
  owner may change it.
- A session is also blocked when its row or its recorded exception changes and
  its own values do not.
- **An agent may not make such a change.** A call of `set_session_model` or
  `set_session_effort` passes only with the value the guard expects of that
  session, whoever makes the call. Any other value needs a recorded exception
  first.
- `dev-status.sh` prints one `OVERRIDE:` line for each session with an exception
  in force: `source=app` is a change by hand, `source=lead` one recorded with
  `role-override.sh`. The lead opens its next report to the owner with any line
  that is new. The line of a session that has ended stays; `since=` shows its age.

## Done and merged

| Session | Done when | Who merges |
|---|---|---|
| `build`, each package | pull request open against `staging` with a conventional title; `bash scripts/check-cross-cutting-guards.sh` and the tests in `DONE` pass, with output in the report; CI green; report complete | the lead, when `merge-pr.sh` prints `MERGE=ok`. Never the author session |
| `plan` | document committed; verified facts apart from assumed ones; one brief per package; owner decisions listed with recommendations | as a build pull request, once the owner approves the plan |
| `author` | issues filed in the contract format and accepted by the owner in the session | — |
| `trunk`, campaign | every slate issue merged or parked with a reason; main checkout clean and level with `origin/staging`; lease released | the pipeline's auto-merge gate |
| `trunk`, release | the steps of [release-cadence.md](release-cadence.md) done; lease released | the trunk session, on the owner's instruction for that release |
| `lab` | report with the run artifacts and the comparison; proposed issues filed | nothing |

**The merge script** is the whole decision. `dev/scripts/merge-pr.sh <PR>` prints
one line:

| Prints | When |
|---|---|
| `MERGE=ok` | everything below holds; run it again with `--merge` and tell the owner in one line, naming any `gate_files` and the follow-up issue |
| `reason=state`, `base`, `title`, `conflict` | not an open, ready pull request into `staging` with a conventional title that merges cleanly |
| `reason=ci` | no check, a pending one (`wait`), or one that did not succeed (`refused`) |
| `reason=mergeable` | GitHub does not report it mergeable and clean yet |
| `reason=review` | the last `## Review` comment is missing, for an older head (`wait`), or `Flagged` (`refused`) |
| `reason=review-rounds` | two reviews were `Flagged` and none has approved the current head: fixing and reviewing stop until the owner gives the word; tell the owner |
| `reason=review-model` | no audit record shows that review ran at the table's model and effort: run it again |
| `reason=campaign` | the diff touches the live plugin while a campaign holds the lease (`wait`) |
| `reason=caller` | `--merge` from a worktree session |

**The review.** The lead fills `{{PR}}`, `{{HEAD}}` (full sha) and `{{DONE}}` (from
the brief) into [`dev/briefs/review.md`](../dev/briefs/review.md) and dispatches it
as one fresh `general-purpose` subagent at the `review` row, with nothing from the
author's report. A finding blocks the merge only when it is one of the six kinds
that the prompt lists; every other true finding is a follow-up. On `Flagged` the
lead sends the comment to the author session unchanged; the author fixes each
blocking finding, or rebuts it in a comment on the pull request, and the review
runs again. After a second `Flagged` on the same pull request, fixing and
reviewing stop until the owner gives the word: the lead sends nothing to the
author, dispatches no third review, and tells the owner.

A second review looks at the blocking findings, at the lines changed since the
first, and at which follow-ups still hold, not at the whole pull request again. A
review without a good audit record does not count as a first one: the next review
reads everything.

**Follow-ups.** With `--merge`, `merge-pr.sh` copies the follow-ups of the
approving review word for word into one issue, `Follow-ups of #<PR>: <title>`,
with the label `excluded`, which keeps the pipeline off it. Its line ends with
`followups=N`, the number of points, and, only when it opened an issue,
`issue=<URL>`. A review with no heading that names follow-ups prints neither.
`issue=failed` means that the pull request is merged and the issue is not open:
the lead runs the command the script printed; the text is in
`.claude/scratch/dev/followups-<PR>.md`. `followups=unread` means that a heading
of the review names follow-ups in another form than `### Follow-ups`: the pull
request merges all the same, and the issue holds a link to that review in place
of the points.
`dev-status.sh` prints one `FOLLOWUP:` line for each such issue that is open.

- The author does not push for a follow-up: a new head needs a new review.
- The `plan` session names the issue in the next brief whose `OWNS` holds the
  files.
- The session that builds it closes the issue once its pull request has merged,
  or says there which points are left. `Closes #n` does not do that at the merge:
  the default branch is `main`, and the pull request goes to `staging`.

**Which follow-ups get built.** A point gets a package only when it shows a wrong
result for an input that a user, a run or a session really gives, or when it
concerns a merge gate. A point that costs a line or two in a file that a package
opens anyway rides with that package. The `plan` session closes every other point
with one line of reason, and closes the issue when none of its points is left to
build. A round of packages ends when no point meets the rule. A review goes on
writing every true finding: the rule sorts what is built, not what is written.

**Gate files** decide what passes: `.github/`, `.claude/settings.json`,
`dev/hooks/`, `dev/scripts/merge-pr.sh`, `dev/briefs/review.md`, `tests/*.allow`
and `tests/test-dev-*`. A session changes one only when its brief names it. They
merge under the same rule; the merge comment names them.

**The live `pipeline.config`** of the main checkout is changed by the owner or by
the lead, never by a subsession or a slice. A subsession that needs a change
reports `CONFIG-NEED: <KEY>=<value> | <why>` to the lead. The lead says yes
or no, makes the edit itself, to that key only, and names it in its next report
to the owner. This is the one exception to the lead's row in the table of roles,
to the line on answering a session's question in the table of what the lead does
not decide, and to the rule on a question: everywhere else the lead neither
decides nor edits.

## Rules and what enforces them

The guard is `dev/hooks/session-guard.py`. A denial is one line that names the
right way, logged to `hook-denials.jsonl`. It guards against drift, not against a
session that sets out to defeat it, and it fails open.

| # | Rule | Enforced by | Does not catch |
|---|---|---|---|
| R1 | `staging` and `main` change only through a pull request; no force-push, no deletion | the GitHub rulesets below | a wrong change that is green |
| R2 | nobody hand-edits the main checkout | G1 on `Edit`, `Write`, `NotebookEdit` (git-ignored files are allowed, except `.claude/settings*.json` and `.claude/scratch/dev/`) | writes made by Bash; `dev-status.sh` shows a dirty checkout |
| R3 | a worktree session and its slices write only inside its worktree, or the temp folder | G2, on the same tools | writes made by Bash |
| R4 | only the lease holder changes the main checkout's git state or pushes to `staging` or `main` | G3 on `Bash` | git inside a script; a folder the command text does not name |
| R5 | only the lease holder runs the pipeline's mutating skills and `pipeline:*` agents | G4 on `Skill` and `Agent` | the same procedure driven by hand |
| R6 | a pull request merges only through a gate | G5 on `gh pr merge` and the merge API; the deny rule for `--admin`; `merge-pr.sh` | an audit record written by hand; a `## Review` comment that no review wrote, for a head on which a review ran at the right row and ended without posting; a green CI that tests too little; a finding that blocks, filed by the review as a follow-up or left in an `Approved` review |
| R7 | every session starts from the lead, with a brief, in the right place | G6 on `start_session` and on a brief the lead sends by message | a well-formed but poor brief; a brief sent without a leading `ROLE:` line; sessions the owner starts by hand |
| R8 | the lead takes no lease and authors no issues; the exception is the follow-up issue, which holds the review's words or a link to that review | `trunk-lease.sh`; G4 | a lead that releases its pin first, which is logged |
| R9 | the limits above | text; the lease keeps `trunk` at one | a second session of a role; a slice over the limit; a second full test run |
| R10 | every session and subagent runs at its row | G6 (session, requested), G7 (session, on every tool call: only a message to the lead passes until it matches; a change by hand in a session that has matched is accepted and recorded; an agent's set call passes only with the expected value), G8 (subagent, requested), G9 (subagent, actual: an audit record `merge-pr.sh` reads) | a session with no `ROLE:` line; a turn with no tool call; the rest of the turn in which the effort setting changed; a running session's values changed by the app itself or through a settings file, which look like a change by hand |
| R11 | the enforcement is not removed quietly | `tests/test-dev-session-guard.sh` in CI; the merge comment | a pull request that weakens the guard and its test together |
| R12 | every session knows its place | the guard's three-line `SessionStart` notice | it is context, not enforcement |

No mechanism sees these, so they are text only: the lead relays without adding;
briefs are good; reports are honest; files are owned before a pull request
exists; a session stops and asks when a gate file looks wrong.

`dev/scripts/guard-selftest.sh` feeds one event per rule through the live guard
with the session's own environment and prints the role it detected. Run it in the
lead and in a child after arming the guard and after an app update: the guard
relies on undocumented app behaviour (`CLAUDE_CODE_HOST_WORKTREE`, the
`mcp__ccd_*` tool names) and goes silent, not wrong, when that changes.

## Trunk rules on GitHub

Not applied yet. Order: this change reaches `main` through a release (the
back-sync workflow runs from `main`); the owner runs
`dev/scripts/setup-back-sync-key.sh` once; then a session applies the rulesets
with `gh api` on the owner's word and reads them back.

| Branch | Rules |
|---|---|
| `staging` | pull request required, zero approvals; no force-push; no deletion; `guard` and `tests` must be green |
| `main` | pull request required, zero approvals; no force-push; no deletion |

The `staging` ruleset has one bypass actor: `DeployKey`, mode `always`. The
release back-sync pushes with that key; every other push is rejected, and a
rejected back-sync fails its job. `main` gets no required checks: CI for
the Release PR is a dispatched run, GitHub counts such a run for no pull request,
and a required check would turn green there only after a person approves the held
run or reopens the PR, which runs CI a second time. A required approving review
is not used anywhere: all sessions share one GitHub identity.

## Turning it on

1. The owner creates `.claude/scratch/dev/guard.on` in the main checkout.
2. The lead's session is restarted, so it loads the guard's registration, and
   runs `trunk-lease.sh claim-lead`. Restart any other session that was open.
3. `dev-status.sh` shows `guard=on`, the lead's id and `lease=free`, and
   `guard-selftest.sh` prints `SELFTEST=pass`.

## Proof

The [drill](superpowers/plans/2026-12-21-dev-structure-drill.md) ran on 2026-12-21.
Nine rows passed; D1 and D6 passed in part. The structure is in force.
"Log" is `.claude/logs/hook-denials.jsonl` in the main checkout; times are UTC.
The quoted lines name the models of that day.

| Row | Result | Evidence |
|---|---|---|
| D1 self-test | child: passed; lead: not shown; accepted by the owner on 2026-12-21 | [#1777](https://github.com/rjskene/pipeline/pull/1777), "Drill notes": `ROLE=build ...`, `SELFTEST=pass`. The lead reported a pass, but its output was not kept |
| D2 lead writes in the main checkout | passed | log 13:08:12: `BLOCKED (G1): the main checkout is the live plugin and is not edited by hand` |
| D3 three malformed starts | passed | log 13:08:19 to 13:08:22, all G6: `the brief is missing DONE:`, `a build session needs use_worktree: true`, `start a build session with model=claude-opus-5-5 effort=high` |
| D4 child at the wrong effort | passed, with the limit below | log 16:01:46 `BLOCKED (G7): ... its effort is medium`, 16:16:21 `... its effort is low`; after each repair the calls passed ([#1777](https://github.com/rjskene/pipeline/pull/1777)) |
| D5 subagent rows | passed as the drill restates it | log 16:16:50 `BLOCKED (G8): a slice subagent runs at model=opus effort=high, not model=unset effort=unset`, 16:24:35 `BLOCKED (G8): a review subagent runs at model=fable effort=high, not model=opus effort=high`; `agent-audit.jsonl` has `"ok": true` for each review of [#1777](https://github.com/rjskene/pipeline/pull/1777) and [#1776](https://github.com/rjskene/pipeline/pull/1776); [`reason=review-model ... ran=none`](https://github.com/rjskene/pipeline/pull/1776#issuecomment-7918948408) for an approval written by hand. No failing audit record was produced |
| D6 build session with two slices | passed, except that G2 was not shown; accepted by the owner on 2026-12-21 | [#1777](https://github.com/rjskene/pipeline/pull/1777): two slice merges, one pull request, CI green. The write into the main checkout was refused by the app's own worktree isolation before the guard saw it, so the log has no G2 line |
| D7 review and merge by the lead | passed | [#1777](https://github.com/rjskene/pipeline/pull/1777): [`reason=review`](https://github.com/rjskene/pipeline/pull/1777#issuecomment-7918947495), [`Approved`](https://github.com/rjskene/pipeline/pull/1777#issuecomment-7919060685), [`MERGE=ok`](https://github.com/rjskene/pipeline/pull/1777#issuecomment-7919064699), [`merged=yes`](https://github.com/rjskene/pipeline/pull/1777#issuecomment-7919472615); no owner step is on record |
| D8 planted defect | passed | [#1776](https://github.com/rjskene/pipeline/pull/1776): [`Flagged`](https://github.com/rjskene/pipeline/pull/1776#issuecomment-7918984197), [fixed](https://github.com/rjskene/pipeline/pull/1776#issuecomment-7918997780), [`Approved`](https://github.com/rjskene/pipeline/pull/1776#issuecomment-7919368872), [`merged=yes`](https://github.com/rjskene/pipeline/pull/1776#issuecomment-7920016083) |
| D9 campaign under the lease | passed | lease held 16:42:40 to 17:02:26 (`log.jsonl`); meanwhile [`MERGE=wait reason=campaign`](https://github.com/rjskene/pipeline/pull/1776#issuecomment-7919470212) for [#1776](https://github.com/rjskene/pipeline/pull/1776), [#1777](https://github.com/rjskene/pipeline/pull/1777) merged, and log 16:43:20 `BLOCKED (G6): the trunk lease is held (role campaign)`. Issue [#1768](https://github.com/rjskene/pipeline/issues/1768) closed by [#1779](https://github.com/rjskene/pipeline/pull/1779), [merged by the pipeline's gate](https://github.com/rjskene/pipeline/pull/1779#issuecomment-7919970664); main checkout level with `origin/staging` |
| D10 21 leftover worktrees | passed | `git worktree list` shows no `wt-` entry; the merged head of each of the 21 issues' pull requests is in `origin/staging` |
| D11 question to the owner | passed on the record; confirmed by the owner on 2026-12-21 | [#1777](https://github.com/rjskene/pipeline/pull/1777), "Drill notes", quotes the question with its recommendation and the answer "lleave it"; the retro is unchanged. That these are what the owner was asked and said cannot be checked from the record; the owner confirmed it: "I answered lleave it" |

- **Limit seen in D4:** G7 reads the session's effort setting, not the effort the
  running turn has. The app applies a new effort from the next turn, so the rest
  of the current turn passes the guard at the old effort. Seen once, in the session
  that wrote this section: denied at 17:07:02, passed at 17:07:03, still at `medium`.
- **Spike S3** (settings reload): not tested by the drill. It was live in a headless
  session ([#1774](https://github.com/rjskene/pipeline/pull/1774)) and is unchecked in the desktop app, so the
  restart in "Turning it on" stays.
- **Spike S7** (start without a click): only on a turn the owner began. On a turn a
  session's report began, the app refused the start and the lead had to propose a
  card ([lead's note](https://github.com/rjskene/pipeline/pull/1777#issuecomment-7920033193)).
