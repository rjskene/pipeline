# Acceleration plan: order of work after the drill, the start table, and the brief for the pipeline-next briefs

**Date:** 2026-12-21. **Status:** the owner approved the plan ("Approve everything", nine decisions, section 2) and then answered the three later decisions (section 9). Amended on 2026-12-21 for the owner's next direction, one standing build session (sections 13 to 15). Amended on 2026-12-22 for more work at once (section 16); its four decisions are the owner's, and its pull request merges only after they are answered. Two spends before the weekly reset still need the owner's word, and the first campaign also needs the usage-gate mute put back (section 5); one small decision is new (section 13).
**Baseline:** `staging` at `72a9937` (PR 1775 merged) for the counts; the state in sections 1 and 3 was read at `8639d16` (PR 1780 merged), and the usage gate's on the host at about 18:50 UTC on 2026-12-21.
**Scope:** what runs after the proof drill, in what order, and on what condition the lead starts each piece, through WP9 of the [pipeline-next spec](../specs/2026-12-20-pipeline-next-design.md). The WP1 to WP9 briefs are not here: section 6 holds the brief for the work that writes them. Standing rules are in [docs/dev-structure.md](../../dev-structure.md) and are not repeated.
**Source:** a draft made by read-only workflow agents inside the lead. This session checked it against the repository; section 12 lists what changed.

## 1. Where things stand

- The structure is merged (PR 1774) and the guard is on. The drill document is merged (PR 1775).
- The drill is done: PRs 1777, 1776 and 1780 are merged, and the campaign closed #1768 through PR 1779. The owner accepted its two partial rows and confirmed the last one, so the structure is in force (section 13).
- pipeline-next: the spec is merged, no code exists. Simulation suite: nothing started.
- The weekly limit is used up. The gate's weekly window was muted for the drill's campaign only; the mute is out again and the gate prints `halt-7d` (section 5).

## 2. The owner's nine decisions

| # | Decision | Where it lands |
|---|---|---|
| 1 | The drill briefs are approved | PR 1775, merged |
| 2 | The third-review gap in `merge-pr.sh` stays for now | no script change; a third review that approves would still merge ([drill](2026-12-21-dev-structure-drill.md) section 10) |
| 3 | The pipeline-next briefs are written while the drill runs, documents only | section 6, stage 1 |
| 4 | #1722 merges into `staging`; split it first if its new default must wait for a major release | section 3; the owner chose the split (section 9) |
| 5 | A campaign starts as WP1 starts: #1722, #1763 to #1767, #1770 | section 4 |
| 6 | The order changes: #1722 and the technical checks earlier, WP8 later, each package starting when what it depends on has merged | section 3 |
| 7 | The three trial workflows | section 7 |
| 8 | This session writes up what was accepted | this document |
| 9 | The simulation suite's design work starts once WP3 has merged | section 4 |

## 3. Order

**Stays one after another**

- The structure-change package (section 14), before any work package.
- WP1 alone. Then the pull requests of the chain WP4, WP5, WP6, WP7, WP9 open one after another; the packages before WP7 are built side by side (section 16).
- The merge review: one `Agent` dispatch per pull request, because `merge-pr.sh` reads its audit record.
- Code is written by slices, not by workflows.
- The owner's approvals, and CI (3 to 4.5 minutes a run).

**Departures from the approved order** (spec section 11: "WP1; then WP2, WP3, WP4 in parallel; then WP5, WP6, WP8 in parallel; then WP7; then WP9")

| Departure | Reason |
|---|---|
| #1722 runs in the first campaign, as WP1 starts | WP7 needs it in `staging` (spec 6.0); it and four bugs change files WP1 copies |
| The spikes V1, V4, V5, V6, V8, V10, V11, V12 run while WP1 is built, not inside their packages | a failed spike changes a brief before its package starts |
| WP8 starts once the first campaign has reported (section 16) | nothing depends on it; a measurement may not run beside a campaign |
| A package opens its pull request when the pull requests it needs have merged, not when its group does; WP5 and WP6 are sent before that (section 16) | idle slots are the main delay |
| WP5 is built beside WP4, and WP6 beside WP5; each opens its pull request after the one before has merged | their tests need files the earlier package ships |
| WP7 also waits for WP3 | the body validator runs at intake |

**What each package needs merged before its pull request opens** (a reading of the spec; no code exists; when each is sent is in section 4)

| Package | Needs | From the spec |
|---|---|---|
| WP1 | the structure-change package | section 14 |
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

**#1722: split, then into `staging`** (owner: "agree with split 1722 as well")

- #1722 keeps its items 1 to 5, and the parts of items 7 and 8 that do not pin the default. It has no `next` label, so its pull request targets `staging`, in the first campaign.
- A new issue takes item 6, the flip of `PIPELINE_HEADLESS` to `true` by default, with the docs and tests that pin the default. It carries the `next` label and depends on #1722.
- pipeline-next does not need the flip: `next-step.sh` exports `PIPELINE_HEADLESS=true` itself (spec 6.0). WP7 waits for #1722 only.
- Who splits: one `author` session, before the first campaign starts. It edits #1722's body and creates the new issue. Its brief is in the briefs document (section 6).

**The `next` branch** (owner: "is "next" going to be a branch now?")

- It is one already: `origin/next` exists. Nobody has to create it.
- It is stale. Its head is `f151a11` of 2026-10-31, 308 commits behind `staging` at `8ed9df1` and none ahead; it is an ancestor of `staging`. The last pull request into it merged on 2026-06-10.
- The `next` label exists; no open issue carries it. The host's `pipeline.config` leaves both `next` settings at their defaults.
- How the pipeline uses it: for an issue with the label, fullsend cuts the worktree from the tip of `origin/next` and opens the pull request against `next`; the preflight and the merge gate accept that base only for a labelled issue. CI runs on any pull request, whatever its base.

What has to be in place before the new issue can use it:

| Needed | State | Who, when |
|---|---|---|
| The `next` label on the new issue | label exists | the `author` session, at the split |
| #1722's own pull request merged into `staging` | open | the first campaign; the flip builds on the halt paths it closes |
| `next` brought up to `staging` | 308 behind; a fast-forward, no force | the `trunk` session of the campaign that carries the new issue, as its first step after taking the lease; if `next` is no longer an ancestor of `staging`, it stops and reports |

- The new issue runs in the second campaign, never the first: a worktree cut from today's `next` would lack everything merged since 2026-10-31.
- Not written anywhere in the repository: how `next` is kept current after its first merge (it is then ahead of `staging`), and how it is promoted to `main`. Until the owner settles that, the flip sits on `next` and reaches no consumer. Nothing in this plan waits for it.
- The guard treats only `staging` and `main` as trunks. From the main checkout it denies every `git push` by a session without the lease (G3), `next` included; from a worktree a push to `next` passes. The trunk brief is what puts that push in the trunk session.

## 4. Start table

Amended for the standing sessions (section 13).

- **Sends:** the lead sends the brief to the standing session of that role as one message, after `get_session` shows the session at its row.
- **Starts:** a new session. On a turn that a report began, the app turns this into a card for the owner.
- **The lead counts no slots.** The build session queues the packages it is sent and keeps the limits itself: 6 slices at once in total, 4 while a campaign holds the lease, one full test run at a time (section 16).

Every condition is one of six kinds. The lead reads the first four from a command under the table.

1. A pull request or an issue, read with `gh`: its state, its body or its checks.
2. `LEASE=free`.
3. The usage-gate token, read with the config sourced (section 5).
4. A git check: an ancestry check, or the main checkout level with `staging`.
5. A brief the lead sent itself, or a report it received: "WP1 sent", "this session idle", "WP8 not measuring".
6. **Owner's word**, marked so in the table: the owner's own words in the lead's conversation.

| Work | Session | Condition | Notes |
|---|---|---|---|
| Structure change (section 14) | `build`, sends | this amendment's pull request merged | its first package, alone |
| Briefs work, stage 1 (section 6) | this session, sends | this amendment's pull request merged; this session idle | no spike, workflow or headless run |
| #1722 split, the two pipeline issues and the note on #1763 of section 13 | `author`, starts once, then standing | the briefs document's pull request merged | done before the first campaign starts |
| Structure change, after-merge check (section 14) | `build`, sends | the structure-change pull request merged; the main checkout level with `staging` | one `deep` dispatch and the self-test, on the live guard; the lead runs the self-test too (section 13) |
| WP1 | `build`, sends | the after-merge check has reported; the briefs document's pull request merged | — |
| First campaign: #1722, #1763 to #1767, #1770 | `trunk`, starts fresh | WP1 sent; `LEASE=free`; the split done; the usage gate, read with the config sourced, does not print `halt-7d` (before the weekly reset that needs the mute back); **owner's word** if before the weekly reset (section 5) | the build session runs at most 4 slices meanwhile |
| Briefs work, stage 2 | this session, sends | WP1 sent; **owner's word** if before the weekly reset (section 5) | — |
| WP1's merge | — | the first campaign has reported and `LEASE=free`; `staging` is an ancestor of WP1's branch; WP1's `guard` check is green on that head (it runs the build script's `--check`) | — |
| WP2, WP3, WP4 | `build`, sends, in the order WP4, WP2, WP3 | WP1's pull request merged | side by side, within the slice limit |
| WP5 | `build`, sends | WP1's pull request merged | it opens its pull request only after WP4's has merged |
| WP6 | `build`, sends | WP1's pull request merged | it opens its pull request only after WP5's has merged |
| WP7 | `build`, sends | the pull requests of WP2, WP3, WP5 and WP6 merged; #1722 closed, and its pull request (named in the first campaign's report) merged with base `staging` | — |
| WP8 | `lab` or the build session: the briefs document says which | the first campaign has reported; `LEASE=free` | no campaign while it measures; at most 4 headless sessions at a time |
| WP9 | `build`, sends | WP7 sent | it opens its pull request only after WP7's has merged |
| Simulation suite design | this session, sends | WP3's pull request merged; this session idle | — |
| Second campaign: #1762, #1769, the new `next` issue, the two pipeline issues | `trunk`, starts fresh | WP1's and #1722's pull requests merged; `LEASE=free`; WP8 not measuring | lowest priority; its first step brings `next` up to `staging` (section 3) |

    gh pr view <N> --json state,baseRefName                 # MERGED, and the base
    bash dev/scripts/trunk-lease.sh status                  # LEASE=free
    ( source ./pipeline.config && bash scripts/usage-gate.sh )   # the decision= token, read as a campaign reads it
    gh issue view 1722 --json state --jq .state             # CLOSED
    gh issue view 1722 --json body --jq .body               # the split: no default flip left in it
    gh issue list --label next --state open                 # the split: lists the new issue
    git fetch origin && git merge-base --is-ancestor origin/staging origin/<WP1 branch> && echo current
    gh pr checks <WP1 PR>                                    # guard pass
    bash dev/scripts/dev-status.sh                          # level=yes: the main checkout is level with staging

- Review and merge order inside a group follows the order the briefs were sent in.
- The second campaign waits for WP1's merge: #1762 edits `.github/workflows/ci.yml`, which WP1 also edits.
- "It opens its pull request only after ..." (WP5, WP6, WP9) is a rule in that package's brief, not a condition.
- Send order at WP1's merge: WP4, WP2, WP3, WP5, WP6 (section 16).
- The drill's proof is no longer a condition: it is merged and accepted.

## 5. The weekly limit and paid credits

**Facts**

- Unmuted, the gate prints `usage-gate: decision=halt-7d five_hour=0% seven_day=100% threshold=85 resume_at=--`. The weekly window resets at 2026-12-24 06:00 UTC (the lead's figure).
- A campaign reads the gate before wave 1, at the top of every plan and execute wave, and at each leg boundary. On `halt-7d` it stops, arms no resume and reports (`skills/fullsend/references/usage-gate.md`). Labels are untouched.
- So until the reset an unmuted gate stops every campaign before its first dispatch: the drill's step T (#1768) and the first campaign here.
- The lead, the build session, this session and their subagents are not gated. They run on credits now.
- The gate reads the plan's usage, not credit spend. With the weekly window muted nothing bounds a campaign's spend before the reset.
- The mute is one line in the host's `pipeline.config`, a hand edit on the host: `PIPELINE_USAGE_GATE_SEVEN_DAY_ENABLED="false"`. It goes above the file's closing `set +a`: a line after it is set but not exported, and the gate, a child process, does not see it. Left in after the reset, it stops the next weekly limit from halting a campaign.
- **Which reading counts.** The script reads only its environment, never `pipeline.config`. A campaign sources the file first (`skills/fullsend/SKILL.md`, "Boot"). So the reading that counts, here and in the start table, is the one with the file sourced: `( source ./pipeline.config && bash scripts/usage-gate.sh )`, run in the main checkout. Both run on this host with the mute in: the plain call prints `decision=halt-7d`; the sourced call prints `decision=proceed reason=seven-day-muted`.

**Decided** (owner: "Yes, mute it"), **and where it stands now**

- The mute was in for the drill's campaign, which took the lease at 16:42:40Z and closed #1768.
- The lead took the line out at 17:02:52Z, after that campaign. Today the host's `pipeline.config` has no mute line, and the gate, read with the file sourced, prints `decision=halt-7d`.
- So before 2026-12-24 06:00 UTC the first campaign needs two things from the owner: the word, and the mute put back. Stage 2's agents are not gated and need the word only. After the reset both start on the start table alone. Recommendations: section 9.
- If the mute goes back in, it comes out again after the reset. The lead says so at the first trunk start after the reset.

**Effect on this plan**

- WP1's brief can be sent before the reset, but WP1's merge waits for the first campaign (section 4). Without the mute back, that campaign waits for the reset, and so do WP1's merge and every package after it.
- The first campaign is the large spend: seven issues, #1722 unplanned and large. The three workflows are 16 agents at Fable 5.2 and high effort. No cost estimate exists for either.
- New lead step, before starting any trunk session: read the gate with the file sourced, as above, and give the owner its line. On `halt-7d` in that reading, do not start it.

## 6. The briefs work: this session takes it

The draft named a new `plan` session. The owner prefers reusing sessions and decided this session writes the briefs: "planner should plan including writing briefs if so needed."

- It already runs at Fable 5.2 and high effort: no start, no card.
- It wrote the structure plan and the drill, and the spec is in its worktree.
- It lists the Workflow tool.

What reuse gives up:

- This session's first message has no `ROLE:` line, so the guard treats it as having no role. G7 (session level) and G8 (subagent prefix and level) do not apply to it, and G9 writes no audit record for its `slice` dispatches (it still records a `review` or `search`); G1, G2 and G5 do apply. It keeps the `plan` row by this brief alone.
- Its history is long. Everything it needs is in the brief below and the documents it names.

How the lead starts it: `get_session` shows Fable 5.2 and high effort, then the block below goes as one message. No `start_session`.

    ROLE: plan
    GOAL: one plan document that turns WP1 to WP9 of docs/superpowers/specs/2026-12-20-pipeline-next-design.md into ready-to-copy briefs, with the trunk briefs for the two campaigns.
    CONTEXT: The owner's decisions, the order, the start table and the usage rule are in docs/superpowers/plans/2026-12-21-dev-acceleration-plan.md; follow them and copy its start table, changing a row only where the spec forces it and saying so. Stage 1, now: read and draft only; start no headless session, spike or workflow. Stage 2, after the lead says WP1's brief has been sent: the spikes V1 V4 V5 V6 V8 V10 V11 V12 in temp folders, the incident-rule inventory of spec 4.4, and one check of the briefs, as section 7 of that document describes; amend a brief only where a spike needs its stated fallback.
    OWNS: docs/superpowers/plans/2026-12-21-pipeline-next-build.md
    OFF-LIMITS: everything else; gate files
    DONE: stage 1: pull request open against staging, titled `docs(plans): pipeline-next build briefs`; CI green
      - one brief each for WP1 to WP9, one trunk brief each for the first and the second campaign, and one `plan` brief for the simulation suite's design; every brief has ROLE, GOAL, OWNS (not the trunk brief) and DONE
      - every build brief is written to be sent by message to the standing build session: it names its branch `claude/<package>` and says which of its slices may run at the same time
      - every DONE line in every brief is a command or a named test
      - no file is in the OWNS of two briefs that the start table lets run together
      - every condition is one of the six kinds listed in section 4 of that document, and each of the first four kinds has its command under the table
      - stated once each: the config example's owner and when the reverse check turns on; a word budget per package summing to at most 6,000; the dispatch record's path and fields; the slice limits of section 4; which tests a slice runs and that only the build session runs the full suite; how the plugin's settings reach the copied `usage-gate.sh`, which reads only its environment; that every build brief first checks `gh run list --branch staging --workflow ci --limit 1` shows success; that WP1 takes staging in and rebuilds its copies after the campaign releases; where WP8's dispatches run; that departures recorded in merged pull requests override the spec; how a brief is amended
      - one `author` brief for the split of #1722 (section 3 of that document), for the two pipeline issues of its section 13 and for the note it adds to #1763; the trunk brief for the second campaign has the fast-forward of `next` to staging as its first step and stops if `next` is not an ancestor of staging
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      stage 2: a second pull request against staging, titled `docs(plans): pipeline-next spike results and brief amendments`; CI green
      - one result row for each of the eight spikes: holds yes, no or partial, the evidence, and whether its fallback is needed
      - every incident rule found is mapped to a mechanism and a package, or named as dropped with a reason
      - every amended brief is listed with the spike that caused it

- The lead sends it only after this document has merged.
- The block passes the guard's start check for a `plan` session (dry run), should a new session ever be needed.
- Stage 2 opens a second pull request because stage 1's must merge before WP1 can be sent.

## 7. The three trial workflows

They run in stage 2 only, in this session. Before the weekly reset they also need the owner's word (section 5).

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
- **One build session is one queue.** A review fix on one package waits while the session is mid-turn on another, and a stuck session stalls every package. The branches and pull requests hold the state, and the owner's rule in section 13 covers the stuck case.

## 9. The three later decisions

Put to the owner by the lead, from this pull request's description. The owner answered in the lead's session on 2026-12-21 (16:42 UTC), not on the pull request; the lead relayed the words below. This table and the author's comment on PR 1778 are the record.

| # | Decision | Owner, verbatim | Where it lands |
|---|---|---|---|
| 1 | Mute the weekly window for the drill's campaign; the first campaign and the workflows wait for the owner's word until the reset | "Yes, mute it" | section 5 |
| 2 | This session takes the briefs work, with G7 and G8 not applying to it and no audit record for its slices | "planner should plan including writing briefs if so needed." | section 6 |
| 3 | Split #1722: the default flip to a new `next` issue, the rest into `staging` | "agree with split 1722 as well ... is "next" going to be a branch now?" | section 3, with the answer on the branch |

Still open, and blocking nothing here:

- The two spends, if either would start before 2026-12-24 06:00 UTC. No cost estimate exists for either.
  - First campaign: it needs the owner's word and the mute put back; the mute is out since 17:02:52Z. Recommend: yes to both, at the time WP1's brief is sent. WP1's merge and WP7 both wait on this campaign, and run after WP1's merge it would make WP1's copies stale once per pull request.
  - Stage 2's agents (the three workflows or their fallback; the spend is the same): they need the word only. Recommend: no, hold them for the reset. Nothing needs their results until WP1 has merged.
- How `next` is kept current and promoted to `main` (section 3). Recommend: settle it when the flip is ready to ship, not now.

## 10. Verified

- Word counts for W-B, the 46 changed files and the nine copied ones: counted on `staging` at `72a9937`.
- The dependency rows: quoted from spec sections 6.0 and 11.
- Which first-campaign issues change copied files: the file paths in each issue body against spec 4.1.
- Limits as they stood before section 13 (3 working subsessions, 2 builds beside a campaign, no campaign beside a measurement): `docs/dev-structure.md`, "Isolation and limits".
- For section 13: the guard reads a session's role from its first message only, allows any write inside the session's own worktree, and takes any subagent row of `dev/roles.json` after `DEV-AGENT:` (`dev/hooks/session-guard.py`: `Session.role`, `check_write`, `AGENT_RE` with `agent_row`). The guard's `--role` on each of the four build sessions' transcripts prints `build claude-opus-5-5 high`. Every assistant entry of this session's transcript carries an `effort` field.
- One session taking successive tasks by message, with a branch and a pull request each: this session, for PRs 1773, 1775 and 1778.
- The section 14 brief passes the guard's start check for a `build` session (dry run); without `OWNS:` it is denied.
- The guard has no rule for the Workflow tool and skips its level check for any call that carries an `agent_id`: `dev/hooks/session-guard.py`, `decide()` and `check_session_model()`.
- A review dispatched by the lead at Opus 5.5 and medium ran at Fable 5.2 and high: two audit records, PR 1775 and PR 1776.
- The gate's lines in section 5: run on this host with the mute in (plain `halt-7d`, sourced `proceed reason=seven-day-muted`) and, at about 18:50 UTC with the mute out, sourced `halt-7d`; `grep -c USAGE_GATE pipeline.config` in the main checkout prints 0. The campaign's stop on `halt-7d`: read in the fullsend reference.
- The mute reached the drill's campaign: it ran under the lease and closed #1768. Its gate line itself was not read here.
- This session lists the Workflow tool, and the guard reads it as having no role.
- CI: six runs read, 3m02s to 4m18s.
- The `next` branch, its label and how the pipeline routes onto it: `git ls-remote`, `gh label list`, `skills/fullsend/SKILL.md` line 182, `scripts/pr-eval-preflight.sh` and `scripts/auto-merge-gate.sh`, `docs/release-cadence.md` "Next-branch base routing".

## 11. Not verified

- A campaign with issues on two bases (`staging` and `next`) in one slate.
- Whether a workflow agent leaves an audit record.
- A package folder with its own pull request inside a build session's worktree. The mechanism is shown for slices only (drill row D6).
- Slices in the background while the build session answers the lead.
- A subagent at `xhigh`. Section 14 tests it after its pull request has merged.
- Whether the guard can see the running turn's effort at hook time. Not pursued: G7 is left alone (section 13).
- That the lead's `bash dev/hooks/dogfood-refresh.sh` passes the guard was a dry run; the script was not run.
- The live-guard facts of section 13 were read, not run: the hook command in `.claude/settings.json`, the guard's own path to `dev/roles.json`, and `guard-selftest.sh` line 16.
- The value of `CLAUDE_PROJECT_DIR` in the standing build session's own hooks. It rests on spike S2, read in another worktree session of the same app.
- That the owner's typed line is enough for the Workflow tool in this session.
- The bodies of #1762 and #1769 beyond the files they name; any issue's comments.
- Durations and costs of the campaign, the workflows and the packages.
- That the gate's reset time is 2026-12-24 06:00 UTC (not read here).

## 12. What changed from the draft

| Change | Reason |
|---|---|
| State brought up to date | PRs 1775 and 1777 merged; PR 1776 open; step T running; the nine decisions are taken |
| No new `plan` session; this session takes the briefs work | the owner prefers reuse; section 6 says what that gives up |
| Section 5 added, with a gate condition on the first campaign and the reading that counts | the weekly limit is used up; the plain gate call prints `halt-7d` even with the mute in |
| The workflow rule needs the owner's own words in this session | the tool's own rule; a relayed decision does not count |
| "Whether a child session has the Workflow tool": now verified | this session lists it |
| "Bug bodies (titles only)": now read for the files they name | four bugs change copied files, as the draft said; they are named |
| "A review at high from a medium lead passes its audit": now verified | two audit records |
| Stage 2 ends in a second pull request | stage 1's must merge before WP1 starts |
| The suite design work has its own row and a brief in the briefs document | decision 9 ties it to WP3, not to the lease |
| The second campaign waits for WP1's merge | #1762 and WP1 both edit `ci.yml` |
| The brief's `OWNS` names a fixed file; its `CONTEXT` points at this document | the draft had placeholders |
| #1722 is split, and the `next` branch's state and needs are stated | the owner's decision and question; the spec shows pipeline-next does not need the default flip |
| The second campaign carries the new `next` issue and first brings `next` up to `staging` | `next` is 308 commits behind |
| Dropped: the `DONE` line for PR 1775's review, the `check` row, the note on docs-only CI runs | done, already dropped, or not used by the plan |

## 13. Amendment: one standing session per role

**Owner, verbatim, in the lead's session and relayed by the lead:** "ya so tell planner that we are already experiencing some "build" drift b/c we've got 3 separate builder sessions going. the lead should really be reusing the same build session and that build session should be creating subagents for serial and/or parallel work"

**Decided.** The lead put three points to the owner in its own session; the owner answered there "1. Yes 2. Yes 3. I answered lleave it. If the builder is truly stuck and it's plugging something up then we can just manually fire up new sessions".

| # | Decision | Where it lands |
|---|---|---|
| 1a | The drill-proof session (worktree `vibrant-colden-476610`, PR 1780), now titled `build: pipeline`, is the standing build session; the other three build sessions are archived | done; lead steps below |
| 1b | Packages may run side by side inside it: 3 slices at once in total, 2 while a campaign holds the lease, one full test run at a time | section 4; section 14 puts it in the doc; section 16 raises the numbers |
| 1c | One standing session per role, except `trunk`: one fresh session per campaign | this section; section 14 |
| 1d | A brief the lead sends by message is checked as G6 checks a start | section 14 |
| 1e | A worker row at `xhigh`, kept only if one test dispatch runs at `xhigh` | section 14: the row goes in with the pull request; the dispatch is run after the merge, when the live guard has the row |
| 2 | The drill's two partial rows, D1 and D6, are accepted; the structure is in force | section 14 updates the proof section |
| 3 | Drill row D11: the owner confirms the question and the answer "lleave it" | section 14 updates the proof section |
| — | **Stuck builder:** if the standing build session is truly stuck and blocks other work, a new build session may be started by hand | section 14 puts it in the doc |

- With 1a accepted, the two app tests for raising a session without a card (an owner's standing instruction; an auto-mode rule) are dropped. A standing session is raised once.

**How the build session works**

- **A package arrives as a brief by message.** The session's role comes from its first message and does not change, so G7, G8 and G9 hold for its whole life.
- **One folder and one branch per package,** inside the session's own worktree, and one pull request from it:

      git fetch origin && git worktree add -b claude/<package> .claude/worktrees/<package> origin/staging

  The folder is removed once the pull request has merged.
- **Serial work:** one `slice` at a time in the package's folder. The prompt names the folder, the files and the test files to run; the session checks the commit and dispatches the next.
- **Parallel work in one package:** slices on disjoint files, each in its own slice worktree; the session merges their commits and runs the checks once. This is today's rule.
- **Packages side by side:** each in its own folder, with its own slices and its own report, within the slice limits (section 16). Slices run in the background so the session can still answer the lead.
- **The session itself** integrates, runs the full suite, opens the pull request and answers its review. It never reviews its own pull request.
- **After compaction** the state is in the merged brief, the branch and the pull request. On each new package the session reads its brief from the document.

**The live guard and the main checkout**

- Every session's hooks run the guard in the main checkout, with the model table beside it, not the copy in a worktree (`.claude/settings.json`; PR 1774, spike S2). A change to the guard or the table takes effect only when the main checkout has moved to it.
- The main checkout moves by `dev/hooks/dogfood-refresh.sh`: at a session start, and by its manual form `bash dev/hooks/dogfood-refresh.sh`. It skips while a campaign holds the lease.
- Standing sessions start rarely, so the main checkout lags: at about 18:50 UTC `dev-status.sh` printed `level=behind:6`.
- `docs/dev-structure.md` does not say who runs the manual form: the new decision below.

**The roles**

| Role | Session |
|---|---|
| `lead` | standing, as now |
| `plan` | this session (section 6) |
| `build` | the drill-proof session |
| `trunk` | one fresh session per campaign: a session keeps the skill text it started with. Its row is the lead's own level, so it needs no raise |
| `author` | started when first needed (the #1722 split), then kept |
| `lab` | started when first needed, then kept |

**New decision for the owner**

- **Who brings the main checkout level after a merge.** Recommend: the lead runs `bash dev/hooks/dogfood-refresh.sh` after each merge it makes, when the lease is free.
  - It is a fast-forward only and the repository's own manual command, and the lead already runs `dev-status.sh`, which shows the lag.
  - Rule R4 keeps the main checkout's git state to the lease holder. This script is the one exception the structure already has: it runs at every session start, with no lease. The guard allows the lead's call (dry run).
  - If the owner agrees, the line that says so in `docs/dev-structure.md` is a later package for the build session; it is not in the section 14 brief.
  - Until this is decided, the after-merge check of section 14 waits for the next session start.

**Lead steps**

Done on 2026-12-21, as the lead reports: the drill-proof session is titled `build: pipeline` and runs at Opus 5.5 and high; the three other build sessions are archived.

Still to do, once this amendment has merged:

1. `get_session` on the standing build session shows Opus 5.5 and high; then send the section 14 brief as one message.
2. When its pull request has merged and `dev-status.sh` prints `level=yes`:
   - run `bash dev/scripts/guard-selftest.sh` in the lead: it prints `SELFTEST=pass`, and its two lines for the message rule read `ok`, one `expected=deny got=deny` and one `expected=allow got=allow`. Only the lead's run shows the rule, because the rule checks the lead's messages;
   - send the build session one line: "the main checkout is level; run the after-merge check of your brief".
3. Leave the app's "auto-archive after PR merge" off: turned on, it would archive the standing session when its pull request merges (the setting's own description; not tried).

**Follow-ups other sessions proposed, and where they belong**

| Proposed by | Follow-up | Belongs in |
|---|---|---|
| drill-proof session | G7 reads the session's effort setting, not the effort of the running turn | not taken now: section 14 records the limit in rule R10 and leaves G7 alone. Reason below |
| drill-proof session | add that limit to rule R10's "Does not catch" cell | section 14 |
| drill's trunk session | `skills/fullsend/references/usage-gate.md` shows the gate call without loading `pipeline.config` | a pipeline issue, written by the `author` session with the #1722 split; second campaign |
| drill's trunk session | `evaluate-issue-pr-fetch-plan.sh` prints an Approve that quotes the Revise line as `PLAN-AMENDMENTS` | the same: a pipeline issue, second campaign |
| drill's trunk session | the skill says to run the suite in the foreground with a 600s timeout, but the harness moved the executor's run to the background at 180s | no new issue: evidence for #1763, which is in the first campaign. The `author` session adds it to #1763's body at the #1722 split, before that campaign starts |

- **Why G7 is left alone.** The guard would have to read the running turn's effort from the transcript. PR 1774's spike S8 found that the transcript does not yet show the current turn at a turn's first `PreToolUse`, so a guard that reads the latest entry would deny the first call after a repair, at the right effort. The gap itself is the rest of one turn, right after a level change, and a standing session's level changes once. Closing it needs a check of the transcript at hook time first; that is a package of its own if the owner wants it.
- The trunk session proposed three follow-ups; the table has all three. The lead's message to this session named two, and the review of this pull request found the third in the trunk session's report.
- #1763 bounds local suite runs "under the 600s Bash cap" and already records the harness backgrounding a run. A move to the background at 180s changes the bound it has to meet, so it goes into that issue before the campaign plans it. That it fits #1763 is this session's reading of the issue body.
- pipeline-next copies `usage-gate.sh` (spec 4.1), so the usage-gate follow-up also reaches the briefs: section 6 asks them to say how the plugin's settings reach that script.
- pipeline-next does not port plan evaluation (spec 4.3), so the `PLAN-AMENDMENTS` follow-up touches the current plugin only.

## 14. The brief for the structure-change package

The lead sends this block to the standing build session as one message. It is that session's first package.

    ROLE: build
    GOAL: the development structure runs on one standing session per role: the doc, the model table, the guard and their tests say so, and the proof section records the owner's last answers.
    CONTEXT: The owner's decisions and the working method are in docs/superpowers/plans/2026-12-21-dev-acceleration-plan.md, section 13; you are the standing build session it names. Work as that section describes: a package folder on the branch claude/standing-sessions, built through slices. The gate files in OWNS are named here on purpose. Owner, verbatim, for the doc: "If the builder is truly stuck and it's plugging something up then we can just manually fire up new sessions"; and on drill row D11: "I answered lleave it".
    OWNS: docs/dev-structure.md; dev/roles.json; dev/hooks/session-guard.py; dev/scripts/guard-selftest.sh; tests/test-dev-session-guard.sh; tests/test-dev-structure-doc.sh
    OFF-LIMITS: everything else; every other gate file
    DONE: first report, with the pull request open against staging, titled `chore(dev): one standing session per role`; CI green
      - `bash tests/test-dev-structure-doc.sh` passes and has a case for each of these in docs/dev-structure.md: the `build` row's count is "1, standing"; a package takes one folder and one branch inside the session's worktree, with the `git worktree add` line of section 13; a brief may arrive by message, after `get_session` shows the row; one standing session per role except `trunk`; the limits are 3 slices at once in total, 2 while a campaign holds the lease, and one full test run at a time, run by the build session; the owner's stuck-builder sentence, quoted; the `deep` row's "Why" cell reads "used only where a brief names it"; rule R7's "Does not catch" cell contains "a brief sent without a leading `ROLE:` line"; rule R10's "Does not catch" cell contains "the rest of the turn in which the effort setting changed"; the proof section's D1 and D6 rows each contain "accepted by the owner on 2026-12-21", its D11 row contains "confirmed by the owner on 2026-12-21", and it contains the sentence "The structure is in force."
      - `bash tests/test-dev-session-guard.sh` passes with three new cases: a message from the lead whose text starts with `ROLE:` and lacks GOAL, DONE, or OWNS for a build or plan role prints `BLOCKED (G6)`; the same message complete passes; a message that does not start with `ROLE:` passes
      - `jq -r '.roles.deep | "\(.kind) \(.model) \(.effort)"' dev/roles.json` prints `subagent claude-opus-5-5 xhigh`, and the doc's table has the same row (`bash tests/test-dev-structure-doc.sh` fails when the two differ); `bash tests/test-dev-session-guard.sh` has a case where `DEV-AGENT: deep` at that level passes and one where it is denied at another level
      - `git diff origin/staging -- dev/hooks/session-guard.py` shows no changed line inside `check_session_model`: G7 is left alone
      - `grep -n "ROLE:" dev/scripts/guard-selftest.sh` shows two probes for the message rule: for the lead, an incomplete brief message expects deny and a complete one expects allow; for any other role both expect allow
      - `grep -n "for the owner to confirm" docs/dev-structure.md` prints nothing
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      second report, after the merge, when the lead says the main checkout is level with staging (until then the live guard has neither the `deep` row nor the message rule, so run neither check before):
      - one `deep` dispatch from this session: the report quotes its record from the main checkout's `.claude/scratch/dev/agent-audit.jsonl` with `"kind": "deep"`, `"effort": "xhigh"`, `"ok": true`
      - `bash dev/scripts/guard-selftest.sh`, run from the package folder, prints `SELFTEST=pass`; its output is quoted in the report (the script there is the merged one, and it drives the main checkout's guard)
      - if the dispatch is denied, or its record shows another effort: a second pull request against staging, titled `chore(dev): remove the deep row`, takes the row and the cases that name it out again; CI green; the report says so

- The block passes the guard's start check for a `build` session (dry run).
- The tests in the first report run the guard copy in the package folder, so they hold with the pull request open. The dispatch and the self-test run the live guard, so they come after the merge.
- `dev-status.sh` is not in `OWNS`. Its `SESSION:` lines are one per worktree branch, so they will list packages and slices; the doc says so.

## 15. What the amendment changed in this document

| Section | Change |
|---|---|
| Header, 1 | state at `8639d16`: the drill is done and accepted |
| 3 | the structure-change package comes before WP1 |
| 4 | rewritten: "sends" and "starts"; six kinds of condition, the session count gone; the limits are the build session's to keep; the two pipeline issues join the `author` work and the second campaign |
| 5 | the drill's campaign ran with the mute in; after the second review: the mute is out since 17:02:52Z, and what the first campaign needs before the reset |
| 6 | the brief: build briefs are written for the standing session; six kinds; the slice limits; the `author` brief covers the two pipeline issues; how settings reach the copied gate script |
| 8, 10, 11 | one risk, four verified facts and four unverified ones added |
| 13, after the first review | the trunk session's third follow-up placed; the lead's steps recorded as done |
| 14, after the first review | every `DONE` line is a command, a named test or a quoted record |
| 4, 13, 14, after the second review | the `deep` dispatch and the self-test move to a second report after the merge, because the live guard is the main checkout's; G7 is left alone; a decision on who brings the main checkout level |
| 13, 14 | new |

## 16. Amendment: more work at once

**Owner, verbatim, in the lead's session and relayed by the lead:** "and increase parallelism as well", after "Go on all three" for the `author` session, the first campaign and stage 2. On usage: "weekly 2x usage that resets on Thursday".

**Status:** the numbers and the order below are this session's proposal, and the four decisions at the end are the owner's.

- **In force from this pull request's merge,** and not before: the standing rules, the start tables and the briefs change with it.
- **It merges only after the owner has answered.** Until then the pull request is a draft, and `merge-pr.sh` refuses a draft (`state=DRAFT`, line 63).
- **Four times yes:** the lead marks it ready and merges it as it is. **Any no:** it comes back to this session, which takes that part out before the merge. So `staging` never holds a value the owner has not approved.

**What bounds work on this host** (read on 2026-12-22 at about 00:35 UTC)

- 4 cores and 15 GB, shared with other projects' sessions. 9.4 GB was available with the lead, the build session, this session's stage 2 agents and those sessions running.
- A full suite run takes every core: `scripts/run-test-suite.sh` fans out with `xargs -P` at the core count. With WP1's full run and six stage 2 agents going, the 1-minute load was 6.5.
- Under a load of about 24, a quarter of the suite overran the 600 s cap (`docs/execute-issue-plan-design-notes.md`, #1708, the campaign of 2026-12-20).
- A slice is a subagent inside the build session's own process. What it adds on the host is the few test files it runs. A headless child of a stage 2 spike took about 170 MB and 5% of one core.
- Usage: the lead read the gate at `proceed` with the weekly window at 1%. Sessions and slices are not gated (section 5).
- So the cores bound full test runs, and file ownership bounds slices. Usage bounds neither this week.

**Limits**

| Limit | Was | Proposed | Why |
|---|---|---|---|
| Slices at once, in total | 3 | 6 | five packages side by side (below); a slice costs little of a core |
| Slices while a campaign holds the lease | 2 | 4 | a campaign's executors run test chunks on the same cores |
| Full test runs | one at a time, by the build session | unchanged | one run takes every core |
| Packages side by side in the build session | "two" in section 13, three in the start table | as many as the start table sends | the slice limit is the bound |
| Agents that only read, or write only in a temp folder (a review, a search, a `plan` session's readers and spikes) | not stated | not slices, not counted | they run no tests in the repository |
| WP8's headless sessions at a time | not stated | 4 | the cost measured above |
| `trunk` sessions; `lab` measurements; a campaign beside a measurement | 1; 1; never | unchanged | the lease; usage is shared |

- **Step back.** If a full suite run overruns the 600 s cap, or a test fails in the parallel pass and passes on the serial retry in two full runs in a row, the build session goes back to 3 and 2 and says so in its report. The rule is part of the limits bullet of `docs/dev-structure.md` and of rule 2.2 of the briefs document.
- Nothing here is measured at 6 slices. The packages after WP1 are the measurement.

**Order**

| Change | Was | Proposed | What it removes | Risk |
|---|---|---|---|---|
| WP5 and WP6 are sent with WP4 | after WP4's pull request merged | when WP1's pull request has merged | the wait for WP4's build, full run, CI and review | WP5 is built against an interface, not merged code: the output line of `next-lock.sh verify`. The spec gives it in 6.5 under [Proposed], so WP4's brief now tells WP4 to keep it and pins it with a named case; WP5 tests against a stub until WP4 merges, then reads WP4's departures and has one case that runs the merged script |
| WP8 starts earlier | WP7 sent | the first campaign has reported | a wait for packages it does not use | it delays the second campaign, which may not run beside a measurement |

- **Pull requests still open one after another** along the chain WP4, WP5, WP6, WP7, WP9. Each takes `staging` in after the one before has merged, runs the full suite and then opens. So the table "What each package needs merged before its pull request opens" in section 3 holds as it was.
- **Send order at WP1's merge:** WP4, WP2, WP3, WP5, WP6. The build session shares the six slices among them.
- No two of the five own the same file (briefs document, section 4).
- **Unchanged:** WP1 alone; WP7 after WP2, WP3, WP5 and WP6 have merged; WP9 after WP7 is sent; the suite design after WP3; the second campaign last.

**Considered, not proposed**

- **WP7 sent before WP5 and WP6 merge.** Its first three slices need only WP2 and WP3. But WP5 and WP7 both own `plugins/next/hooks/hooks.json`, and the standing rule is that no two live packages own the same file; and `next-step.sh` calls into four packages. Stage 2's brief check is reading what WP7 could build early. If it shows a clean split, that comes as its own amendment.
- **A second full test run, or a second build session.** The first collides on the cores; the second is the owner's decision of section 13.
- **Higher campaign caps** (`PIPELINE_CAMPAIGN_MAX_BC` 2, `PIPELINE_CAMPAIGN_MAX_AD` 5, in the host's `pipeline.config`). Each executor runs test chunks on the same cores; the overrun above was under a campaign.
- **WP8 beside the first campaign.** `docs/dev-structure.md` rules out a campaign beside a measurement.

**What the build session changes in WP1, which it is building now**

- Nothing it has built. WP1's brief (5.3 of the briefs document) is unchanged.
- From this amendment's merge its limit is 4 slices while the first campaign holds the lease, and 6 after. WP1's last three slices (doctor, init, the config example) may run at the same time.
- Slices that are running finish as they are. No slice is split again.
- The lead tells it in one message that quotes the whole limits bullet of `docs/dev-structure.md`, which carries the step-back rule. The message does not start with `ROLE:`, so the guard does not read it as a brief. The limit is text (rule R9): nothing waits for the main checkout to be level.

**Lead steps this adds**

1. When the owner has answered the four decisions: on four times yes, `gh pr ready <this pull request>`, then `merge-pr.sh`; on any no, back to this session first.
1. After this pull request merges: the message to the build session, above.
1. At WP1's merge: send WP4, WP2, WP3, WP5, WP6, each as its own brief.
1. When the first campaign has reported and `LEASE=free`: start the `lab` session with brief 5.10. On a turn that a report began, that is a card for the owner.

**Owner decisions**

| # | Decision | Recommendation |
|---|---|---|
| 1 | Slices: 6 at once in total, 4 while a campaign holds the lease | yes; back to 3 and 2 on the step-back rule |
| 2 | WP5 and WP6 are sent with WP4, at WP1's merge | yes |
| 3 | WP8 starts when the first campaign has reported; the second campaign waits for it | yes: WP8 is the heavy user (15 cells of at least 30 dispatches) and usage is doubled until Thursday; the second campaign is the lowest priority |
| 4 | The raised limits stay after Thursday | yes: the cores set them, not usage. The gate still stops a campaign at the weekly limit |

**Where it lands, in this pull request**

| File | Change |
|---|---|
| `docs/dev-structure.md` | packages side by side, not two; the limits bullet (6 and 4; what is not a slice; the step back); rule R9's "a slice over the limit" |
| `tests/test-dev-structure-doc.sh` | the two cases that pin the numbers, one for what is not a slice and one for the step back; "3 slices at once" joins the old limits that must be gone. A gate file: `merge-pr.sh` merges it and names it in a comment |
| this document | header; section 3 (order, departures); section 4 (the limits line, four rows, one bullet); section 13 (two lines); this section |
| the briefs document | 2.2 (limits, the step back), 2.11 (WP8's sessions), 2.12 (WP5 added; departures read again; who uses a stub); the start table's rows for the first campaign, WP5, WP6 and WP8; section 4's table; WP4's brief (5.6: keep the lock's output line, one case); WP5's brief (5.7: built beside WP4, one case on the merged script) |

**Verified**

- `bash tests/test-dev-structure-doc.sh` exits 0 with the new numbers.
- The guard's start check, dry run, allows the amended WP4, WP5 and WP6 briefs.
- WP4, WP5 and WP6 share no path in `OWNS`, nor do they with WP2 or WP3 (a script over the briefs' `OWNS` lines).
- `merge-pr.sh` does not hold a pull request for a gate file: it merges and posts a comment that names the file (lines 115 and 129 to 132).

**Not verified**

- That 6 slices and a full run fit on this host. No run at 6 exists.
- That one build session keeps five packages apart over a long turn. The state is in the briefs, the branches and the pull requests.
- How long WP8 measures, and so how long the second campaign waits.
- When "Thursday" ends: the owner's words, no time read from the app.
