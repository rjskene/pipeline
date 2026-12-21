# Acceleration plan: order of work after the drill, the start table, and the brief for the pipeline-next briefs

**Date:** 2026-12-21. **Status:** the owner approved the plan ("Approve everything", nine decisions, section 2). Three items are new since that approval and wait for the owner: section 9.
**Baseline:** `staging` at `72a9937` (PR 1775 merged).
**Scope:** what runs after the proof drill, in what order, and on what condition the lead starts each piece, through WP9 of the [pipeline-next spec](../specs/2026-12-20-pipeline-next-design.md). The WP1 to WP9 briefs are not here: section 6 holds the brief for the work that writes them. Standing rules are in [docs/dev-structure.md](../../dev-structure.md) and are not repeated.
**Source:** a draft made by read-only workflow agents inside the lead. This session checked it against the repository; section 12 lists what changed.

## 1. Where things stand

- The structure is merged (PR 1774) and the guard is on. The drill document is merged (PR 1775).
- Drill: step A is PR 1777 and step B is PR 1776, both open. Steps T and P have not started; the lease is free.
- pipeline-next: the spec is merged, no code exists. Simulation suite: nothing started.
- `scripts/usage-gate.sh` prints `decision=halt-7d`: no campaign can run before the weekly reset unless the owner acts (section 5).

## 2. The owner's nine decisions

| # | Decision | Where it lands |
|---|---|---|
| 1 | The drill briefs are approved | PR 1775, merged |
| 2 | The third-review gap in `merge-pr.sh` stays for now | no script change; a third review that approves would still merge ([drill](2026-12-21-dev-structure-drill.md) section 10) |
| 3 | The pipeline-next briefs are written while the drill runs, documents only | section 6, stage 1 |
| 4 | #1722 merges into `staging`; split it first if its new default must wait for a major release | section 3 and decision 3 in section 9 |
| 5 | A campaign starts as WP1 starts: #1722, #1763 to #1767, #1770 | section 4 |
| 6 | The order changes: #1722 and the technical checks earlier, WP8 later, each package starting when what it depends on has merged | section 3 |
| 7 | The three trial workflows | section 7 |
| 8 | This session writes up what was accepted | this document |
| 9 | The simulation suite's design work starts once WP3 has merged | section 4 |

## 3. Order

**Stays one after another**

- The drill: A and B, then T, then P.
- WP1 alone; then the chain WP4, WP5, WP7, WP9.
- The merge review: one `Agent` dispatch per pull request, because `merge-pr.sh` reads its audit record.
- Code is written by slices, not by workflows.
- The owner's approvals, and CI (3 to 4.5 minutes a run).

**Departures from the approved order** (spec section 11: "WP1; then WP2, WP3, WP4 in parallel; then WP5, WP6, WP8 in parallel; then WP7; then WP9")

| Departure | Reason |
|---|---|
| #1722 runs in the first campaign, as WP1 starts | WP7 needs it in `staging` (spec 6.0); it and four bugs change files WP1 copies |
| The spikes V1, V4, V5, V6, V8, V10, V11, V12 run while WP1 is built, not inside their packages | a failed spike changes a brief before its package starts |
| WP8 runs beside WP7, not beside WP5 and WP6 | nothing depends on it; a measurement may not run beside a campaign |
| A package starts when the pull requests it needs have merged, not when its group starts | idle slots are the main delay |
| WP6 is built beside WP5 but opens its pull request after WP5's has merged | WP6's tests need files that ship in WP5 |
| WP7 also waits for WP3 | the body validator runs at intake |

**What each package needs merged first** (a reading of the spec; no code exists)

| Package | Needs | From the spec |
|---|---|---|
| WP1 | the drill's proof | — |
| WP2, WP3, WP4 | WP1 | the plugin folder, the build script, the hooks file |
| WP5 | WP4 | `next-check.sh` runs the lock check |
| WP6 | WP5 | "The agent guard's pr-eval branch ships in WP5's file"; a moved head runs `next-check.sh` |
| WP7 | WP2, WP3, WP5, WP6, #1722 | routing table as first output; validator "again at intake"; spec 6.0 |
| WP8 | none | files under `dev/experiments/` only |
| WP9 | WP7 | its docs test reads the skill folders |

- Only WP1, WP5 and WP7 edit the hooks file (spec section 11). In this order no two of them are open at once.

**The first campaign and WP1's copies**

- Four of its bugs change files on WP1's copy list (spec 4.1), read from the issue bodies: #1764 (`hooks/enforce-test-timeout.py`), #1766 (`scripts/check-conventional-title.sh`), #1767 (`scripts/fullsend-merge-loop.sh`), #1770 (`scripts/pr-eval-preflight.sh`, `scripts/_fullsend-resolve-pr.sh`). #1763 and #1765 change no copied file.
- #1722 names "the PR-body contract and preflight scripts" and no file; that this means `pr-eval-preflight.sh` is a reading.
- Running them first means WP1 regenerates its copies once. WP1's pull request touches root `scripts/` and `.claude-plugin/`, so `merge-pr.sh` prints `MERGE=wait reason=campaign` until the campaign releases the lease. WP1 then takes `staging` in, runs its build script again and pushes.
- Pull requests that change only `plugins/next/` and `tests/` do not match the merge script's live-plugin pattern (`merge-pr.sh` line 31), so a campaign does not delay WP2 to WP9 unless one edits a root file.

**#1722 into `staging`**

- It has no `next` label, so its pull request targets `staging`.
- Its scope item 6 flips `PIPELINE_HEADLESS` to `true` by default; its Notes say this "changes behaviour for every consumer on upgrade" and leave the `next` branch open.
- pipeline-next does not need the flip: `next-step.sh` exports `PIPELINE_HEADLESS=true` itself (spec 6.0). It needs the halt paths closed (items 1 to 5).
- So a split costs pipeline-next nothing: decision 3 in section 9.

## 4. Start table

The lead reads every condition from a command; the commands are under the table.

| Start | Condition | Limit that binds |
|---|---|---|
| Briefs work, stage 1 (this session, section 6) | this document merged; this session idle | one of 3 working subsessions; no spike, workflow or headless run |
| WP1 (`build`) | the drill's Proof pull request merged and the owner confirmed its one row; the briefs document approved and merged | — |
| First campaign (`trunk`): #1722, #1763 to #1767, #1770 | as WP1; `LEASE=free`; the usage gate does not print `halt-7d` (section 5); decision 3 settled | at most 2 builds beside a campaign |
| Briefs work, stage 2 (this session) | WP1 started | one of 3 |
| WP1's merge | the campaign released the lease; WP1 took `staging` in and rebuilt its copies | — |
| WP2, WP3, WP4 | WP1's pull request merged; a slot free for each. Priority: WP4, WP2, WP3 | 3 working subsessions, so stage 2 has reported before all three run; no campaign beside 3 builds |
| WP5 | WP4's pull request merged; a slot free | 3 working subsessions |
| WP6 | WP4's pull request merged; a slot free. It opens its pull request only after WP5's has merged | 3 working subsessions |
| WP7 | the pull requests of WP2, WP3, WP5 and WP6 merged; #1722 closed by a pull request merged into `staging` | — |
| WP8 | WP7 started; `LEASE=free`; a slot free | no campaign while it measures |
| WP9 | WP7 started; a slot free. It opens its pull request only after WP7's has merged | — |
| Simulation suite design (`plan`) | WP3's pull request merged; a slot free | one of 3 |
| Second campaign (`trunk`): #1762, #1769 | `LEASE=free`; WP8 not measuring; at most 2 builds working | lowest priority |

    gh pr view <N> --json state --jq .state                 # MERGED
    bash dev/scripts/trunk-lease.sh status                  # LEASE=free
    bash dev/scripts/dev-status.sh                          # sessions and open pull requests
    bash scripts/usage-gate.sh                              # the decision= token
    gh issue view 1722 --json state --jq .state             # CLOSED

- Review and merge order inside a group follows the priority given.
- "A slot" counts every working subsession: builds, this session while it works, and the trunk session.
- The second campaign waits for WP1's merge: #1762 edits `.github/workflows/ci.yml`, which WP1 also edits.

## 5. The weekly limit and paid credits

**Facts**

- The gate now prints `usage-gate: decision=halt-7d five_hour=0% seven_day=100% threshold=85 resume_at=--`. The weekly window resets at 2026-12-24 06:00 UTC (the lead's figure).
- A campaign reads the gate before wave 1, at the top of every plan and execute wave, and at each leg boundary. On `halt-7d` it stops, arms no resume and reports (`skills/fullsend/references/usage-gate.md`). Labels are untouched.
- So until the reset every campaign stops before its first dispatch: the drill's step T (#1768) and the first campaign here.
- The lead, the builds, this session and their subagents are not gated. They run on credits now.
- The gate reads the plan's usage, not credit spend. With the weekly window muted it prints `decision=proceed reason=seven-day-muted` (run here with the setting in the environment only), and then nothing bounds a campaign's spend before the reset.
- The mute is one line in the host's `pipeline.config`, which the owner edits by hand: `PIPELINE_USAGE_GATE_SEVEN_DAY_ENABLED="false"`. Left in after the reset, it stops the next weekly limit from halting a campaign.

**Effect on this plan**

- The path to WP1 is T, then P, then the owner's confirmation. Without the mute, T waits for the reset and so does everything after it. Steps A and B and stage 1 of the briefs work do not wait.
- The first campaign is the large spend: seven issues, #1722 unplanned and large. The three workflows are 16 agents at Fable 5.2 and high effort. No cost estimate exists for either.
- New lead step, before starting any trunk session: run the gate and give the owner its line. On `halt-7d`, do not start it.

Decision 1 in section 9.

## 6. The briefs work: this session takes it

The draft named a new `plan` session. The owner prefers reusing sessions, and this session can take the work.

- It already runs at Fable 5.2 and high effort: no start, no card.
- It wrote the structure plan and the drill, and the spec is in its worktree.
- It lists the Workflow tool.

What reuse gives up:

- This session's first message has no `ROLE:` line, so the guard treats it as having no role. G7 (session level), G8 (subagent prefix and level) and G9 (audit record) do not apply to it; G1, G2 and G5 do. It keeps the `plan` row by this brief alone.
- Its history is long. Everything it needs is in the brief below and the documents it names.

How the lead starts it: `get_session` shows Fable 5.2 and high effort, then the block below goes as one message. No `start_session`.

    ROLE: plan
    GOAL: one plan document that turns WP1 to WP9 of docs/superpowers/specs/2026-12-20-pipeline-next-design.md into ready-to-copy briefs, with the trunk brief for the first campaign.
    CONTEXT: The owner's decisions, the order, the start table and the usage rule are in docs/superpowers/plans/2026-12-21-dev-acceleration-plan.md; follow them and copy its start table, changing a row only where the spec forces it and saying so. Stage 1, now: read and draft only; start no headless session, spike or workflow. Stage 2, after the lead says WP1 has started: the spikes V1 V4 V5 V6 V8 V10 V11 V12 in temp folders, the incident-rule inventory of spec 4.4, and one check of the briefs, as section 7 of that document describes; amend a brief only where a spike needs its stated fallback.
    OWNS: docs/superpowers/plans/2026-12-21-pipeline-next-build.md
    OFF-LIMITS: everything else; gate files
    DONE: stage 1: pull request open against staging, titled `docs(plans): pipeline-next build briefs`; CI green
      - one brief each for WP1 to WP9, one trunk brief for the first campaign and one `plan` brief for the simulation suite's design; every brief has ROLE, GOAL, OWNS (not the trunk brief) and DONE
      - every DONE line in every brief is a command or a named test
      - no file is in the OWNS of two briefs that the start table lets run together
      - every start condition is "pull request merged", `LEASE=free`, a session count or a usage-gate token
      - stated once each: the config example's owner and when the reverse check turns on; a word budget per package summing to at most 6,000; the dispatch record's path and fields; slice caps for 4 cores; which tests a session runs; that every build brief first checks `gh run list --branch staging --workflow ci --limit 1` shows success; that WP1 takes staging in and rebuilds its copies after the campaign releases; where WP8's dispatches run; that departures recorded in merged pull requests override the spec; how a brief is amended
      - if the owner chose to split #1722: an `author` brief for the split, and the trunk brief names the issue that stays
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      stage 2: a second pull request against staging, titled `docs(plans): pipeline-next spike results and brief amendments`; CI green
      - one result row for each of the eight spikes: holds yes, no or partial, the evidence, and whether its fallback is needed
      - every incident rule found is mapped to a mechanism and a package, or named as dropped with a reason
      - every amended brief is listed with the spike that caused it

- The block passes the guard's start check for a `plan` session (dry run), should the owner want a new session after all.
- Stage 2 opens a second pull request because stage 1's must merge before WP1 can start.

## 7. The three trial workflows

They run in stage 2 only, in this session.

**Rule for all three**

- The Workflow tool runs only on the owner's own words in the session that calls it. A decision relayed by the lead does not count. When stage 2 starts, the owner types in this session: "use a workflow for the spikes, the inventory and the brief check". Without that line the fallback runs.
- Agents read only, or write only in a temp folder. No `isolation` option.
- The script sets each agent's `model` and `effort` to Fable 5.2 and high, because the guard does not check a workflow agent's level.
- No agent posts a pull request comment or starts its prompt with `DEV-AGENT: review`.
- **Fallback:** the same prompts as `Agent` dispatches starting `DEV-AGENT: slice`, with `model: fable`, `effort: high`.
- No time saving over the fallback is shown. A workflow adds structured results, a second check and resume.

**W-A, spikes: 9 agents**

- Eight in parallel, one each for V1, V4, V5, V6, V8, V10, V11, V12; then one refuter that re-runs V1, V5, V6, V10 from nothing.
- Each spike: a new temp folder, a scratch git repository, a stub plugin loaded headless (`claude -p --plugin-dir <dir>`).
- Spike result: `{id, holds: yes|no|partial, evidence, commands, fallback_needed}`. Refuter result: `{id, agrees, difference}`.
- V2 and V3: read PR 1774's spike results S8 and S9 first; add a spike only if they do not answer.
- V3 and V4 are partly answered by this session's headless run of 2026-12-21: the `Agent` tool took `effort` per dispatch and the alias `opus`; the `SubagentStop` input and the subagent's transcript both showed its model and effort.
- V7 stays in WP6 (a measurement). V9 stays in WP1 (it needs the copies).

**W-B, incident-rule inventory: 4 agents**

- Three readers in parallel, then one merger.
- Input is about 43,000 words: 18 `SKILL.md` files (27,411), 16 reference files under `skills/` (11,298), `agents/` (937), `docs/operational-notes.md` (3,623).
- Reader result: `{source, rule, incident, enforced_by_today}`. Merger result: `{rule, mechanism | dropped, reason, package}`.
- It feeds the WP5 and WP7 briefs (spec 4.4). WP7 re-reads the three skills #1722 changes: fullsend, execute-issue-plan, evaluate-issue-pr.

**W-C, brief check: 3 agents in parallel, one round**

1. Files in the `OWNS` of two briefs the start table lets run together, and tests they share.
2. Every `DONE` line is a command or a named test.
3. The spec's [Checked] facts and its 4.1 copy list against current `staging`.

- Result: `{brief, finding, file, line}`. Item 3 runs again after the campaign's last merge.
- 46 files under `scripts hooks skills agents` have changed since the spec's baseline `862e9a5`; nine of them are on the copy list.

**Where workflows do not fit**

- A build session's code: slices are 3 wide and held by G8 and G9; a workflow agent's level is unchecked.
- The merge review: `merge-pr.sh` accepts only an audit record with `kind == "review"` for that pull request and head.
- WP8: the mechanisms it measures (spec section 10, M4 and M5) are hooks on the `Agent` tool.

## 8. Risks

- **#1722 in a campaign.** It is unplanned and large. If the pipeline holds it, the trunk session parks it and WP7 stays blocked until the owner acts.
- **The campaign changes scripts it runs on** (merge loop, test-timeout hook, preflight). The drill chose #1768 to avoid exactly this.
- **The campaign may outlast WP1's build.** WP1 then waits on the lease. Nothing shows which is longer.
- **Load.** WP1, a campaign and the spikes run together on 4 cores and 15 GB. Concurrent test runs collide (`docs/execute-issue-plan-design-notes.md` line 36, #677).
- **Briefs drafted during the drill** may need edits if the drill changes a lead procedure.
- **Headless spike results** may differ in the desktop app.
- **One approval through WP9.** A brief can be wrong by WP5. The briefs document states how a brief is amended.

## 9. Decisions for the owner (new since "Approve everything")

1. **Campaigns before the weekly reset.** Options: wait for 2026-12-24 06:00 UTC; or mute the weekly window by hand and run on credits.
   - Recommend: mute it now for the drill's one-issue campaign, so the proof and WP1 do not wait. Before the reset, the first campaign and the three workflows start only on your word. Remove the line after the reset.
   - Check after the edit: the drill's trunk session relays `decision=proceed reason=seven-day-muted` as its first gate line. If it relays `halt-7d`, the line did not reach the gate; the session stops with nothing changed.
2. **This session takes the briefs work**, without G7, G8 and G9 applying to it (section 6). Recommend: yes.
3. **Split #1722.** The default flip (its item 6, with the docs and tests that pin the default) moves to a new issue labelled `next`; the rest merges into `staging` in the first campaign. Recommend: split. pipeline-next does not need the flip, and the campaign's largest issue gets smaller.

## 10. Verified

- Word counts for W-B, the 46 changed files and the nine copied ones: counted on `staging` at `72a9937`.
- The dependency rows: quoted from spec sections 6.0 and 11.
- Which first-campaign issues change copied files: the file paths in each issue body against spec 4.1.
- Limits (3 working subsessions, 2 builds beside a campaign, no campaign beside a measurement): `docs/dev-structure.md`, "Isolation and limits".
- The guard has no rule for the Workflow tool and skips its level check for any call that carries an `agent_id`: `dev/hooks/session-guard.py`, `decide()` and `check_session_model()`.
- A review dispatched by the lead at Opus 5.5 and medium ran at Fable 5.2 and high: two audit records, PR 1775 and PR 1776.
- The gate's two lines in section 5: run on this host. The campaign's stop on `halt-7d`: read in the fullsend reference.
- This session lists the Workflow tool, and the guard reads it as having no role.
- CI: six runs read, 3m02s to 4m18s.

## 11. Not verified

- That a line in the host's `pipeline.config` reaches the gate inside a campaign. The script reads only its environment; the fullsend skill sources the file at start.
- Whether a workflow agent leaves an audit record.
- That the owner's typed line is enough for the Workflow tool in this session.
- The bodies of #1762 and #1769 beyond the files they name; any issue's comments.
- Durations and costs of the campaign, the workflows and the packages.
- That the gate's reset time is 2026-12-24 06:00 UTC (not read here).

## 12. What changed from the draft

| Change | Reason |
|---|---|
| State brought up to date | PR 1775 merged; A and B are open pull requests; the nine decisions are taken |
| No new `plan` session; this session takes the briefs work | the owner prefers reuse; section 6 says what that gives up |
| Section 5 added, and a gate condition on both campaigns | the weekly limit is used up; the gate prints `halt-7d` |
| The workflow rule needs the owner's own words in this session | the tool's own rule; a relayed decision does not count |
| "Whether a child session has the Workflow tool": now verified | this session lists it |
| "Bug bodies (titles only)": now read for the files they name | four bugs change copied files, as the draft said; they are named |
| "A review at high from a medium lead passes its audit": now verified | two audit records |
| Stage 2 ends in a second pull request | stage 1's must merge before WP1 starts |
| The suite design work has its own row and a brief in the briefs document | decision 9 ties it to WP3, not to the lease |
| The second campaign waits for WP1's merge | #1762 and WP1 both edit `ci.yml` |
| The brief's `OWNS` names a fixed file; its `CONTEXT` points at this document | the draft had placeholders |
| The #1722 split is a decision with a recommendation | the spec shows pipeline-next does not need the default flip |
| Dropped: the `DONE` line for PR 1775's review, the `check` row, the note on docs-only CI runs | done, already dropped, or not used by the plan |
