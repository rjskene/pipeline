# Development structure plan: owner, lead session, subsessions, subagents

**Date:** 2026-12-21. **Status:** revision 3, after the owner's answers to D1–D9 and the follow-ups on D2 and D3; still for owner approval. Nothing here is implemented.
**Baseline:** `rjskene/pipeline`, `staging` at `ee05966` (plugin 0.26.2).
**Scope:** how development of this repository is organised across Claude Code sessions, and how that is enforced. It does not design pipeline-next or the simulation suite; section 11 only maps them onto the structure.

Tags: **[V]** verified in this session (command run or file read). **[D]** from the Claude Code docs, read through a summarising fetch, not run here. **[A]** assumed; a spike in step 0 settles it. **[Owner]** settled by the owner on 2026-12-21. **[Open]** still the owner's call (section 12).

## 1. What was read

- Blog post "Rethinking Claude Code best practices": whole page through a fetch; the section "Let one session start the others" in its original text through a browser [V].
- Claude Code docs (hooks, settings, sub-agents, permissions, claude-projects, desktop, worktrees, skills, memory, agent-teams) through a subagent [D].
- Repo: `CLAUDE.md`, `docs/operational-notes.md`, `docs/dogfood-setup.md`, `docs/process-maps.md`, `docs/release-cadence.md`, `docs/plugin-architecture.md`, `docs/calibration.md`, `.claude/settings.json`, `.claude-plugin/plugin.json`, `hooks/`, `agents/`, `dev/`, `.github/`, `scripts/back-sync-release.sh`, the `evolve` skill, the pipeline-next spec (all of it), and the untracked `docs/dogfood-fixture-issues-plan.md` in the main checkout (read only).

## 2. Findings that drive the design

| # | Finding | Tag |
|---|---|---|
| F1 | `staging` and `main` have no branch protection and the repo has no rulesets. | V |
| F2 | A desktop-app session in a worktree runs its hooks with `CLAUDE_PROJECT_DIR` = the **main checkout**, so it loads the main checkout's `.claude/settings.json` and hook scripts (this session's tool calls were logged to the main checkout's `tool-use.log`). A subsession cannot shed a project hook by editing its own branch. | V |
| F3 | No hook-visible signal says "started by another session". The lead's process and a child's differ only in ids and in `CLAUDE_CODE_HOST_WORKTREE` (set for a worktree child, absent for the lead). A child started in the main checkout is indistinguishable from the lead. | V |
| F4 | Hooks fire for the app's session tools and for `Skill` (both appear in the PostToolUse log). The env `CLAUDE_CODE_SESSION_ID` equals the hook input `session_id`. | V |
| F5 | From a session in a plain checkout, `start_session` without `use_worktree: true` puts the new session in the **same folder**. In the start call `model` can only be the caller's family or cheaper and `effort` only at or below the caller's. Afterwards the caller can raise both: the lead, on Opus 5.5 at medium, set this session to Fable 5.2 and high with `set_session_model` and `set_session_effort`, saw no prompt, and read the result back with `get_session`. | V (tool schema); the raise and the read-back were observed by the lead, not by this session |
| F6 | **Who may start a session, per the app's own instructions to this session:** a session whose turn was started by another session's message cannot start a session; it can only post a proposal card that the owner clicks. That binds a build session always, and the lead on any turn a subsession's message began. One exception: right after a subsession reports, the lead may start a step the owner already asked to have in its own session. Not tested by attempt. | V (instructions), A (behaviour) |
| F7 | The `Agent` tool can run a subagent in its own git worktree (`isolation: "worktree"`) and takes a `model` per dispatch. | V (tool schema) |
| F8 | The SessionStart hook `dev/hooks/dogfood-refresh.sh` fast-forwards the main checkout's `staging` whenever any session starts, child sessions included (F2). Scripts are read fresh from disk, skill bodies are cached per session, so a merge that lands mid-campaign gives that campaign a mixed-version harness. Related open issue: #1248. | V |
| F9 | Campaigns must run in the main checkout: fullsend needs `pipeline.config`, the base branch and `.claude/worktrees/`; an app-made worktree has no `pipeline.config`. | V |
| F10 | `scripts/calibration-run.sh --harness <dir>` tests any harness checkout against the sandbox repo; the evolve loop runs from its own clone. Performance work never needs the main checkout. | V |
| F11 | The Release PR that release-please opens carries **no CI checks** (#1772: empty check list). The release back-sync job **pushes directly to `staging`** as the Actions bot (fast-forward or a merge commit), and has been succeeding. Feature and promotion PRs carry `guard`, `changes`, `tests`. | V |
| F12 | Deny rules and Bash matchers see only the command text Claude writes; a script that calls `gh pr merge` inside is not matched. Deny rules cannot be scoped to a session or an agent. | D |
| F13 | All agents share one GitHub identity, so a required human review cannot be enforced on GitHub. | V + D |
| F14 | "orchestrator" already means the session that runs `/pipeline:fullsend` throughout the repo's docs and skills. | V |
| F15 | A session's transcript records the model of every assistant message and an `effort` value (this session's shows `claude-opus-5-5` then `claude-fable-5-2`, and `medium` then `high`). `hooks/capture_agent_cost.py` already reads a subagent's model from its transcript and the dispatch's `effort` argument from the tool input. | V |
| F16 | `scripts/back-sync-release.sh` runs without `set -e`: if its `git push origin staging` is rejected it still prints success and exits 0. Nothing else under `scripts/`, `skills/` or `hooks/` pushes to `staging` directly. | V |

## 3. Roles

Names [Owner]: the owner-facing session is the **lead**. The session that runs a campaign keeps the repo's name, **run orchestrator**, and is a subsession of type `trunk`.

| Role | Count | Where | Does | Must not |
|---|---|---|---|---|
| Owner | 1 | the lead's conversation | sets goals, approves plans and releases, answers questions | — |
| **Lead** [Owner: coordinator only] | 1, started by the owner | main checkout, read-only | starts the sessions an approved plan names, copying each brief from it; relays questions, answers and reports word for word; runs the status and merge scripts and acts on their one-line result; dispatches the fixed review; merges PRs into `staging` when the merge script says so | analyse, recommend, decide or rewrite; edit or commit; run a campaign, hotfix, release or measurement; author issues; answer a session's question from its own judgment |
| `plan` session | as needed | own worktree | turns a goal into a plan document: the split into sessions, their order, and **one ready-to-copy brief per session**; all analysis and recommendations to the owner come from here | implement |
| `build` session | up to the cap | own worktree, own branch | one work package → one PR against `staging`; may fan work out to **slices** (below) | merge its own PR; touch files outside `OWNS`; touch the main checkout or another session's worktree |
| `author` session | 0–1, attended | main checkout, read-only on source | writes issues with the owner (`/pipeline:create-issues`); the owner talks to it directly. Only for work that will run through the pipeline (section 11) | edit source |
| `trunk` session | **at most 1**, holds the trunk lease | main checkout, `staging` | lease role `campaign` (fullsend/campaign on a slate), `release`, or `hotfix` | hand-edit tracked files in the main checkout; outlive its slate |
| `lab` session | 0–1 measuring at a time | own worktree, plus the sandbox clone or the evolve clone | calibration runs, evolve loop, tokenomics analysis; ends in a report, and files the issues it proposes | touch the main checkout or `staging`; merge |

**Where the lead's former judgment went.**

| Duty | Now done by |
|---|---|
| Splitting work, ordering it, choosing owned files | a `plan` session, or a spec that already has it (pipeline-next section 11) |
| Writing briefs | copied from the plan's brief blocks; the lead fills nothing in |
| Recommendations to the owner | the session that raises the question includes its own; the lead adds none |
| Answering a session's question | the owner; the lead may answer only by quoting an approved document or a recorded owner decision, with its source |
| Checking a result | `dev/scripts/merge-pr.sh` and `dev/scripts/dev-status.sh` print one token line; the report's fields are a fixed list |
| Reviewing a PR | a fresh review subagent with a fixed prompt; its verdict is a token the merge script reads |
| Deciding to merge | the merge script's conditions (section 7) |
| Choosing a model | the table in section 6, or the plan's brief block |

**Session, slice or subagent.**

- A **session** when the work outlives the caller's turn, ends in its own artifact (PR, document, campaign, report), or needs the trunk lease. Sessions are started by the lead from a plan the owner approved.
- A **slice** [Owner: a build session may split its work] is a subagent the build session runs in its own worktree to build one part, in parallel with other slices. The build session chooses the slices, gives each a disjoint set of files out of its own `OWNS`, merges their commits into its branch, runs the checks on the result and opens the one PR. Slices are subagents, not sessions, because of F6: a build session cannot start a session without the owner clicking a card, and the app also wants the owner's word before a child session's branch is merged into its parent. A slice that should be an owner-visible session is listed in the build session's report and started by the owner.
- A plain **subagent** for anything whose answer is needed in the same turn: search, a check, the review.

## 4. Communication

Standing process is written once (`docs/dev-structure.md`, step 1); a brief carries only the task and what the code does not show.

**Brief** (the `prompt` of `start_session`; written by a `plan` session, copied by the lead; G6 checks the labelled lines):

    ROLE: build | plan | author | trunk | lab
    GOAL: one sentence, the outcome
    CONTEXT: decisions and references the code does not show (spec section, merged PRs it depends on)
    OWNS: paths or globs this session may change        OFF-LIMITS: paths; gate files unless named here
    DONE: the checks, as commands or observable results
    LEASE: campaign | release | hotfix                  (trunk only, with the slate or the release)

**Report** (the session's last message, which the app relays to the lead):

    RESULT: done | partial | blocked
    ARTIFACT: PR URL | branch@sha | document path | campaign summary
    CHANGED: files, or none
    CHECKS: each DONE command with its result and output tail; CI green | pending | red
    NOT DONE / NOT VERIFIED: ...
    OWNER DECISIONS: each with the session's recommendation, or none
    FOLLOW-UPS: proposed, not started, or none

- A report missing a field or its check output goes back to the session (blog: "If one reports back without the output of the check, send it back"). That is a field check, not a judgment.
- **Questions.** A session that cannot proceed sends the lead one question with its own recommendation and ends its turn. The lead passes it to the owner unchanged and passes the answer back in the owner's words.
- **Approvals from the owner:** a plan (which is also the go-ahead to start its sessions), a release, a waiver of any rule here. **Not** a merge into `staging` [Owner]. A message between sessions is never approval. A permission prompt waits inside the session that raised it; the lead tells the owner which session is waiting.
- **Starting sessions.** Because of F6, the owner's go-ahead on a plan names the sessions and their order ("start WP2, WP3 and WP4 when WP1 has merged"); the lead then starts each as its dependency merges. Anything the plan did not name is a card for the owner.
- **Blocked or silent.** Other sessions continue. `dev-status.sh` shows each session branch's last commit; a working session with no commit and no report past the time its brief allows gets one nudge, then the lead tells the owner.
- **State.** Session-lane work is tracked by the approved plan or spec and by the PRs (`dev-status.sh` lists them); pipeline-lane work by its issues, as today. No board file, no auto-memory.

## 5. Isolation and concurrency

- **The main checkout is the live plugin. Nobody edits it by hand.** It changes only by fast-forward from `origin/staging`. Every writer works in a worktree.
- **Worktrees and branches.** `build`, `plan`, `lab`: `use_worktree: true`, branch cut from `staging`, named by the app (`claude/<slug>`). Slice worktrees live **under the build session's own worktree directory**, so "inside my worktree" stays a simple path test. Pipeline stage agents keep `wt-<N>-<slug>` / `feature/*`. `trunk` and `author` share the main checkout.
- **File ownership.** Between sessions: `OWNS` in the brief, set by the plan; no two live sessions own the same file; `dev-status.sh` prints overlaps between open PRs. Between slices: the build session's own split, and its own job to integrate.
- **Trunk lease.** One JSON file in the main checkout's `.claude/scratch/dev/`, taken by the trunk session with its `session_id` and released in its last step. It names the one session allowed to operate on the main checkout, caps trunk sessions at one, and signals "campaign in flight".
- **Campaigns and development.**
  - While a `campaign` lease is held, the merge script delays a build PR whose diff touches the live plugin (`skills/ scripts/ hooks/ agents/ shared/ .claude-plugin/`) until the lease is released; every other PR merges at once [Open O6]. `dogfood-refresh.sh` skips its fast-forward during the lease; the campaign advances the checkout itself.
  - One campaign is one fresh trunk session, so its skill bodies are never stale (replaces the hand-driving workaround in `docs/operational-notes.md` §3).
  - Lab measurements run against the sandbox with `--harness <lab worktree>`; they never see the main checkout.
- **Limits:** 3 working subsessions; 1 trunk; 1 lab measurement; no campaign and measurement at the same time (shared usage budget; latency is confounded); at most 2 build sessions beside a campaign. Slices do not count as sessions; a build session runs at most 3 at once by default. The app has no setting for any of this (R9).

## 6. Model and effort

| Role | Model | Effort | Reason |
|---|---|---|---|
| Lead [Open O1] | Opus 5.5 | medium | it relays and runs scripts; this is the spec's `ORCHESTRATOR` row. A start call cannot name a higher model, but the lead can raise a child afterwards and read it back (F5), so the lead need not be as high as its children. It is what the lead runs at today |
| `plan`, `author` | Fable 5.2 | high | the owner's instruction for structure planning; the spec's `AUTHOR` |
| `build` | Opus 5.5 | high | the spec's `EXECUTOR`; Opus 5.5 defaults to medium, so effort is always passed. A plan may name Fable 5.2 high for one package in its brief block, with the reason |
| Slice (subagent of a build session) | same as its build session | same | a slice does the build session's own work |
| Review subagent | Fable 5.2 | high | a gate never runs below what it checks (spec 6.9) |
| `trunk` | Opus 5.5 | medium | the spec's `ORCHESTRATOR`; stage agents take the plugin's own pins |
| `lab` | Opus 5.5 | high | runs scripts and reads numbers; a diagnosis that needs more goes to a `plan` session |
| Search subagents, in any session | Haiku 5.5 | low | the spec's `SEARCH` |

Every row but the lead's is agreed by the owner, who wants the table enforced: section 8.1.

## 7. Done, verification, merge

| Session | Done when | Who merges |
|---|---|---|
| `build` | PR open against `staging` with a conventional title; `bash scripts/check-cross-cutting-guards.sh` and the tests named in `DONE` pass, output in the report; **CI green on the PR**; report complete | the lead, when `dev/scripts/merge-pr.sh <PR>` prints `MERGE=ok`. No owner approval [Owner]. Never the author session |
| `plan` | document committed on its branch; verified facts separated from assumed; one brief block per session; owner decisions listed with recommendations | merged like a build PR once the owner approves the plan |
| `author` | issues filed in the contract format; the owner accepted them in the session | — |
| `trunk` campaign | every slate issue merged or parked with a reason; main checkout clean and level with `origin/staging`; lease released; summary in the report | the pipeline's auto-merge gate, as today |
| `trunk` release | steps of `docs/release-cadence.md` done; lease released | the trunk session, on the owner's instruction for that release |
| `lab` | report with the run artifacts and the comparison; proposed issues filed | nothing |

**The merge script** is the whole merge decision. `MERGE=ok` needs all of: base is `staging`; the head has at least one check and every check succeeded; GitHub reports it mergeable and clean; the title passes `scripts/check-conventional-title.sh`; the last `## Review` comment is `**Verdict:** Approved` for the current head, from a review that ran at the table's model (section 8.1) [Open O2]; no campaign delay (section 5). Anything else prints `MERGE=wait` or `MERGE=refused` with a reason token. On `ok` the lead runs it again with `--merge` (merge-commit, per #459), which also posts a one-line comment listing any gate files the PR touched, and tells the owner in one line.

**The review** [Open O2] mirrors the pipeline's own gate, where an independent evaluator's verdict plus CI decides the merge. The lead dispatches one fresh subagent with the fixed prompt in `dev/briefs/review.md`, the PR number and the brief's `DONE`; nothing from the author's report. The subagent posts `## Review` with `**Verdict:** Approved` or `Flagged` and its findings; it changes no code. On `Flagged` the lead sends the comment to the author session unchanged; the author fixes or rebuts in a PR comment, and the review runs again. After two `Flagged` rounds the script prints `reason=review-rounds` and the lead tells the owner. No step needs the lead's opinion or the owner's time while it passes.

**Gate files** decide what passes: `.github/`, `.claude/settings.json`, `dev/hooks/`, `tests/*.allow`, the structure's own tests. A session changes one only when its brief names it. They merge under the same rule as everything else; the merge comment and the lead's one-line notice name them, so the owner sees it after the fact.

## 8. Enforcement, rule by rule

One dev-only hook, `dev/hooks/session-guard.py`, registered in `.claude/settings.json` (never in the published manifest). It is **inert unless** `<main checkout>/.claude/scratch/dev/guard.on` exists, so the evolve clone, the calibration sandbox, CI and other clones are unaffected, and the owner has a switch. It decides from the target path, the hook `cwd`, the hook `session_id` and the lease files; it reuses `hooks/command_mask.py` and `hooks/_deny_log.py`. It guards against drift and mistakes, not against a session that sets out to defeat it (spec principle 6).

Can the mechanism tell lead from subsession? Rules marked *path* never need to. Rules marked *lease* tell the trunk session from everyone else in the main checkout. Rules marked *pin* need the lead to have claimed the lead pin; G6 makes that self-enforcing.

| # | Rule | Mechanism | Keyed on | Catches | Does not catch |
|---|---|---|---|---|---|
| R1 | Every change into `staging` and `main` goes through a pull request; trunk history is not rewritten [Owner] | GitHub ruleset, rules listed below | nothing (server-side) | every actor, including a session that gets past the guard | a wrong change that is green; a merge on red, unless the checks rule is on |
| R2 | No hand edits to tracked files in the main checkout | guard G1 on `Edit`, `Write`, `NotebookEdit`: deny when the target is in the main checkout's tree, not in a linked worktree and not git-ignored; also deny direct edits of `.claude/settings*.json` and `.claude/scratch/dev/` | *path* [V] | every session and subagent, lead included | writes made by Bash (`sed -i`, redirects). Backstop: `dev-status.sh` reports a dirty or diverged main checkout |
| R3 | A worktree session and its slices stay inside its worktree directory | guard G2: deny `Edit`/`Write` into the main checkout or a path outside the session's own worktree directory | *path* prefix + `CLAUDE_CODE_HOST_WORKTREE` [V in the CLI process; A in hook env] | edits to a sibling session's worktree or the main checkout | Bash writes; if the variable disappears the rule goes silent and the self-test shows it |
| R4 | Only the trunk session mutates the main checkout's git state, pushes to `staging` included | guard G3 on `Bash`: a mutating git head (`commit merge rebase reset checkout switch restore stash cherry-pick revert pull push clean apply`, `worktree add/remove`, `branch -d/-D/-m`) whose effective directory is the main checkout needs the lease; `git push` naming `staging` or `main` is denied in every other session | *path* + *lease* | the lead or a child committing or pushing on trunk | git run inside a script; a command `command_mask` cannot parse falls back to the whole-text scan |
| R5 | Only the trunk session runs the pipeline's mutating entry points | guard G4 on `Skill` and `Agent`: `pipeline:fullsend`, `campaign`, `hotfix`, `execute-issue-plan`, `plan-issue`, `classify-issue`, `evaluate-issue-plan`, `evaluate-issue-pr`, `evolve`, `init`, and any `pipeline:*` agent type, need the lease (in the evolve clone the guard is inert) | *lease* | the lead or a build session starting a campaign in place | the same procedure driven by hand through raw scripts; G3 still stops the git half |
| R6 | A PR merges only through a gate | guard G5: raw `gh pr merge` needs the lease; `permissions.deny` for `gh pr merge` with `--admin` in every session. The lead merges only with `dev/scripts/merge-pr.sh --merge`, which re-checks every condition in section 7 at merge time and refuses when run from a worktree session | *lease*; the script checks state | author self-merge; a merge on red, pending or absent CI; a merge without an Approved review for the head; a live-path merge during a campaign | a verdict comment posted by the author itself (same identity); a green CI that tests too little |
| R7 | Every session starts from a proper brief, in the right place | guard G6 on `mcp__ccd_session__start_session`: caller must hold the lead pin; `prompt` must carry `ROLE`, `GOAL`, `DONE` (and `OWNS` for build and plan); `build`/`plan`/`lab` need `use_worktree: true`; `trunk` needs a free lease; fails open if the tool's input shape is not recognised | *pin* [PostToolUse on this tool V; PreToolUse A] | an unbriefed start, a writer started in the main checkout (F5), a second trunk session | a brief that is well-formed but poor; sessions the owner starts by hand |
| R8 | The lead does not take the trunk lease or author issues | `dev/scripts/trunk-lease.sh acquire` refuses the pinned lead; G4 denies `pipeline:create-issues` to the pinned lead | *pin* | role drift by the lead | a lead that releases its pin first (a logged, deliberate act) |
| R9 | Parallel limits | text; the lease enforces trunk = 1; `scripts/usage-gate.sh` already pauses campaigns near the plan limit | — | a second trunk session | a fourth build session; too many slices |
| R10 | Model and effort per role [Owner: enforce] | guards G6–G9 and the merge script, section 8.1 | the brief's `ROLE`, the transcript, the hook's `effort` | see 8.1 | see 8.1 |
| R11 | The enforcement cannot be removed quietly | `tests/test-dev-session-guard.sh` in CI fails if the guard's registration, the deny rule or the hook file is removed; the merge comment names gate files | CI; diff at merge | removal through a PR | a PR that weakens the guard and its test together |
| R12 | Each session knows its role without growing `CLAUDE.md` | guard on `SessionStart` prints three lines by location: main checkout ("read-only; the lead claims the pin; trunk work needs the lease") or worktree ("subsession; rules and report format in `docs/dev-structure.md`") | *path* | — | it is context, not enforcement |

**The ruleset (R1), rule by rule.** Nothing is applied in this phase.

| Branch | Rule | Fits autonomous merging | Fits releases |
|---|---|---|---|
| `staging` | changes only through a pull request, with zero approvals required [Owner] | yes: the lead's script and the pipeline's gate both merge PRs, and no approval is asked | the release back-sync needs a route (below) |
| `staging` | no force-push, no deletion | yes | yes |
| `staging` | `guard` and `tests` must be green before a PR merges; only together with back-sync route A [Open O3] | yes: both run on every PR into `staging`, and the lead merges only after CI anyway | only with route A |
| `main` | changes only through a pull request, with zero approvals required | not involved: the lead never merges into `main` | yes: the promotion PR and the Release PR are both PRs |
| `main` | no force-push, no deletion | not involved | yes |

Not proposed: *required CI checks on `main`* (the Release PR carries no checks, F11, so it could never merge) and a *required approving review* anywhere (one identity, F13, and it would end autonomous merging).

**How the release back-sync gets through.** Today it pushes straight to `staging` (F11). Under the PR rule GitHub rejects that push, and because of F16 the job would still report success while `staging` silently misses the release commit. Both routes therefore first make a rejected push fail the job.

- **Route A, proposed: an exemption.** The back-sync workflow checks out and pushes with a deploy key that has write access, and the ruleset lets deploy keys bypass it. The script's merge logic is unchanged. The key is an Actions secret that no session can read; creating it is an owner-run setup script. This route also allows the required-checks rule on `staging`. It depends on a personal repository offering that bypass [A, spike S10].
- **Route B, fallback: no exemption.** The script stops pushing to `staging`. It always makes its merge on a `release-back-sync/<sha>` branch, as its conflict path does today, opens a PR into `staging` and merges that PR itself with the job's token. No secret, no bypass. The cost: it changes tested release machinery (`scripts/back-sync-release.sh`, its tests, `docs/release-cadence.md`), and a PR opened with the job's token gets no CI run (as on the Release PR), so the required-checks rule cannot be on for `staging`; "CI before merge" then stays with the two merge gates.
- **Order.** The workflow file runs from `main`, so the back-sync change must reach `main` through a release before the PR rule on `staging` is switched on.

### 8.1 Model and effort [Owner: enforce the table]

One file, `dev/roles.json`, holds the table (role → model, effort). The guard, the start lint and a docs test read it, so the table exists once.

| What | When | Mechanism | Catches | Does not catch |
|---|---|---|---|---|
| Session, requested | at start | G6 denies a `start_session` whose `model` or `effort` is missing or differs from the row for its `ROLE` | a start with no values (as this session's was) or the wrong ones | a start the app lowers because the row is above the lead's own level (F5); the next row catches that |
| Session, actual | every tool call, for the whole session | guard G7 in the child: role from the brief's `ROLE:` line at the top of its transcript, actual model from the latest assistant message in the transcript, actual effort from the hook input (F15). On a mismatch it denies every tool except a message to the lead, and says what it needs | a wrong value at start; a change afterwards by the lead, the owner or the app; the lead itself, checked against its own row once pinned | a turn with no tool call; a session the owner started by hand with no `ROLE` line; headless runs that a lab script launches in the sandbox |
| Session, repair | on a G7 denial, and as the standing order of every start | the lead starts the session, calls `set_session_model` and `set_session_effort`, reads back with `get_session`, and only then sends "begin" (F5) | — | this is procedure; G7 is what holds when it is skipped |
| Subagent, requested | at dispatch | guard G8 on `Agent`, in the lead and in any session with a `ROLE`: the prompt's first line is `DEV-AGENT: review`, `slice` or `search`, and `model` and `effort` must be given and equal that row (a slice takes its session's row); a mismatch is denied with the right values. Exempt: `pipeline:*` agents and the trunk session, which follow the plugin's own pins, and the built-in fetch and guide agents | a dispatch at the wrong or default model or effort | dispatches in a session with no role |
| Subagent, actual | when it stops | guard G9 on `SubagentStop`: reads the subagent's transcript the way `capture_agent_cost.py` does, compares with the row, and writes one audit record; `dev-status.sh` lists mismatches. A review's record carries its PR and head, and `merge-pr.sh` needs a matching record, else `reason=review-model` | a review or slice that ran at another model than requested | it cannot undo the run, only refuse to count it; effort, if a subagent's transcript does not record it (spike S9). A subagent cannot change model mid-run, so there is no "afterwards" case |

The `Agent` call takes model aliases (`opus`, `fable`, `haiku`), so a subagent's row is compared by family. A deliberate exception goes through `dev/scripts/role-override.sh` (session, model, effort, reason): the lead runs it only on the owner's quoted instruction, the guard honours it, and it is logged. A plan may also put `MODEL:` and `EFFORT:` lines in a brief block. Spikes S8 and S9 here also answer V2 and V3 of the pipeline-next spec.

**Text only** (in `docs/dev-structure.md`, because no mechanism can see them): the lead relays without adding or deciding; brief quality; honest reports; file ownership before a PR exists; the session and slice limits; stopping and asking when a gate file looks wrong.

**Considered and not used.** A `--agent` lead with a tool list that has no `Edit` or `Write`: the strongest form of R2 for the lead, but the docs do not show the desktop app can start it, and an `agent` key in settings would turn every session into the lead (F2). A Stop hook that runs the suite: the suite exceeds a hook's budget, and CI is the gate. CODEOWNERS with required review: F13. Project agents or skills under `.claude/`: not needed. A board file or session registry: plans, PRs and the app's session list already hold that state. Slices as sessions: F6.

## 9. Effect on what exists

| Existing | Effect |
|---|---|
| `CLAUDE.md` design principle 1, "Issues are the unit of work … specs get converted to issues" | conflicts with building pipeline-next from its spec without issues [Open O5]. Reword to two lanes: issues are the unit of *pipeline* work; session-built work is driven by an approved spec or plan under `docs/superpowers/` |
| `CLAUDE.md` design principle 2, "Human gates matter" | consistent for the pipeline lane; for the session lane the human gate is plan approval, and merge is automatic after CI and review [Owner] |
| `CLAUDE.md` "Branches": "The orchestrator session runs here" | reword to "the run orchestrator (a `trunk` session holding the lease) runs here"; add a three-line pointer to `docs/dev-structure.md`. Net growth at most six lines, since stage agents load this file too |
| `CLAUDE.md` "Emergency lane" and `skills/hotfix` | unchanged text; hotfix runs in a trunk session with a `hotfix` lease, not in the lead |
| `docs/operational-notes.md` §3 (hand-driving because of stale skill bodies) | mostly redundant: one fresh trunk session per campaign. Keep the env recipe, add one line |
| `dev/hooks/dogfood-refresh.sh` | conflicts with campaign stability (F8); gains a lease check |
| `scripts/back-sync-release.sh`, `.github/workflows/back-sync-release.yml` | conflict with the PR rule on `staging`: a rejected push must fail the job (F16), and the push gets route A or B (section 8) |
| `docs/dogfood-setup.md` "When do edits go live" | one line: a campaign lease holds the fast-forward |
| `docs/release-cadence.md` | one line: releases run in a trunk session with a `release` lease |
| `hooks/enforce-base-branch.py`, `hooks/enforce-comment-trust.py` | unchanged and already apply to subsessions (F2); build PRs are already forced to `--base staging` |
| `.claude/settings.json` | one more dogfood-only hook registration and one deny rule; its `_comment` updated |
| `tests/no-consumer-claude-writes.allow` | no change: the lint scans `scripts hooks agents .claude-plugin plugins/*`, not `dev/` [V] |
| Published plugin | no change. Everything new is under `dev/`, `docs/`, `tests/` and `.claude/settings.json`; `tests/test-dogfood-published-manifest-clean.sh` already forbids `dev/hooks/` in the manifest |
| Auto-memory | unchanged rule: the structure is documented in the repo |

## 10. Implementation plan

One `build` session, one PR against `staging` (the files overlap). Its brief is the block at the end of this section; the lead copies it.

**Step 0. Spikes** (results recorded in the PR; each has a fallback):

- S1: `PreToolUse` fires for `mcp__ccd_session__start_session`, `Skill` and `Agent`, with the brief text and `use_worktree` in `tool_input`. Else G6 becomes a PostToolUse warning.
- S2: in a hook process, `CLAUDE_CODE_HOST_WORKTREE` is set in a worktree child and absent in the main checkout; `cwd` is the shell's; a subagent's events carry the parent's `session_id`. Else G2 keys on `cwd` and the lease check on the transcript's session.
- S3: whether a merged change to `.claude/settings.json` reaches a running session (the docs say live reload; `docs/operational-notes.md` §17 says restart). Sets the restart instruction.
- S4: `session_id` survives compaction and resume. Else the pin and lease are re-claimed at `SessionStart`.
- S5: where `Agent` with `isolation: "worktree"` puts its worktree, and on which branch. If not under the session's own worktree directory, slices use `git worktree add` under it instead.
- S6: what copies ignored `.claude/` files (30 MB of logs) into app worktrees, and whether `.worktreeinclude` narrows it to `pipeline.config`.
- S7: F6 from the lead's side: after a subsession's report, the lead can start the next session a plan named without a click.
- S8: the first entry of a session's transcript holds the brief with its `ROLE:` line; the transcript already shows the current turn's model when the first `PreToolUse` fires (else G7 uses the `SessionStart` `model` for the first turn); the hook's `effort` follows a `set_session_effort`; `set_session_model` on a child raises no prompt the owner must answer.
- S9: `SubagentStop` fires for foreground and background subagents; the subagent's transcript gives its model, and its effort or not; which model each `Agent` alias resolves to; whether an Opus lead may dispatch a `fable` subagent.
- S10: a ruleset on a personal repository can let a deploy key bypass it. Else back-sync route B.

| Step | Files | Accepted when |
|---|---|---|
| 1. Standing process | `docs/dev-structure.md` (roles, the duty table, brief and report templates, protocol, done table, model table, rule table, glossary); `dev/briefs/review.md` (the fixed review prompt); `dev/roles.json` (the model and effort table); `CLAUDE.md` pointer and rewording | every role and rule in sections 3–8 appears once; a test fails when the doc's table and `dev/roles.json` differ; `CLAUDE.md` grows by at most six lines; the repo's doc tests and the config-drift lint still pass |
| 2. Lease | `dev/scripts/trunk-lease.sh` (`acquire --role`, `release`, `status`, `claim-lead`, `release-lead`); `tests/test-dev-trunk-lease.sh` | second `acquire` fails while one is held; `acquire` by the pinned lead fails; `release` by a non-holder fails without `--force`; files land only in the main checkout's `.claude/scratch/dev/` even when run from a worktree |
| 3. Guard | `dev/hooks/session-guard.py`; `dev/scripts/guard-selftest.sh`; registration and deny rule in `.claude/settings.json`; `tests/test-dev-session-guard.sh` | no marker: every fixture exits 0 silently. With the marker: one allow and one deny fixture per rule G1–G9 behave as sections 8 and 8.1 say (a session at the wrong model or effort is denied every tool but a message to the lead; an `Agent` call without the row's `model` and `effort` is denied; a subagent that ran at another model gets a failing audit record), including a write into a slice worktree under the session's own directory (allowed) and into a sibling session's (denied); a deny exits 2 with a one-line reason that names the right way; a malformed event exits 0; each denial appends to `hook-denials.jsonl`; the manifest-clean test passes; the test fails if the registration is deleted |
| 4. Refresh | `dev/hooks/dogfood-refresh.sh`; `tests/test-dogfood-refresh-hook.sh` | with a `campaign` lease the fast-forward is skipped and the symlink heal still runs; without one, behaviour is unchanged |
| 5. Lead tools | `dev/scripts/dev-status.sh` (lease, pin, main checkout clean and level with `origin/staging`, open PRs with file overlaps, session branches with last-commit age); `dev/scripts/merge-pr.sh`; tests for both | fixtures: red, pending or absent checks → `reason=ci`; no review, a `Flagged` review, or an `Approved` one for an older head → `reason=review`; an `Approved` review with no matching audit record, or one at the wrong model → `reason=review-model`; third round → `reason=review-rounds`; campaign lease with a live-path diff → `MERGE=wait reason=campaign`, with a non-live diff → `ok`; base not `staging` → `refused`; all good → `MERGE=ok`, and `--merge` performs a merge-commit and posts the comment naming gate files; two PRs sharing a file → one `OVERLAP:` line |
| 6. Docs | the one-line edits in section 9 | the repo's doc tests pass |
| 7. Back-sync and ruleset | `scripts/back-sync-release.sh` and `.github/workflows/back-sync-release.yml` (fail on a rejected push; route A or B per S10), their tests, `docs/release-cadence.md`. The ruleset itself is applied through `gh api` by a later session on the owner's word, after the back-sync change has reached `main` | a fixture with a rejected push exits non-zero. Once applied: reading the ruleset back shows exactly the rules of section 8; a direct push of a throwaway commit to `staging` and to `main` is rejected; a build PR still merges by script with no approval; the next release's back-sync lands by the chosen route |
| 8. Arm | the owner creates the marker in the main checkout; the lead restarts and claims the pin | `dev-status.sh` shows guard on, lead pinned, lease free |

**Proof before real development** (a drill with throwaway content; no pipeline-next or suite work):

| Drill | Pass |
|---|---|
| `dev/scripts/guard-selftest.sh` (feeds synthetic events through the real hook with the live session's own environment), run in the lead and in a child | each prints the role it was detected as and the expected decision for every rule |
| Lead writes a scratch file under `docs/` in the main checkout | denied, logged |
| Lead calls `start_session` with no `DONE:`; then a `build` brief without `use_worktree: true`; then one without `model` and `effort` | all three denied |
| A child is started and left at the wrong effort; then set right; later its effort is changed mid-task and restored | its tool calls are denied until the values match, each time; `get_session` agrees with what the guard saw |
| A build session dispatches a slice with no `model`; the lead dispatches the review at the table values, then once at a lower model | first denied with the right values; the correct review leaves a passing audit record; the lower one leaves a failing record and `merge-pr.sh` prints `reason=review-model` |
| A throwaway `build` session fixes one real typo using two slices, tries to write into the main checkout, opens a PR, reports | slice writes allowed, main-checkout write denied; one PR; report has every field with check output; CI green |
| Lead runs `merge-pr.sh`, dispatches the review, runs it again, merges | `reason=review` first; the review comment is posted; `MERGE=ok`; the PR merges with **no owner step**; the owner gets one line |
| A second throwaway PR with a planted defect | the review returns `Flagged`; the author session fixes it; the next round is `Approved`; it merges |
| A `trunk` session takes a `campaign` lease and runs one small open bug issue end to end [Owner: agreed]; meanwhile the lead runs `merge-pr.sh` on a PR that touches `scripts/` and on one that touches only `docs/`, and tries a second trunk brief | first `MERGE=wait reason=campaign`, second `MERGE=ok`; second trunk start denied; the campaign's own PR auto-merges; lease released; main checkout level with `origin/staging` |
| The first trunk session also removes the 21 leftover `wt-17xx` worktrees with `scripts/cleanup-worktree.sh`, each only after its branch is confirmed merged [Owner: agreed] | `git worktree list` shows none of them; no unmerged branch was removed |
| A child asks a question it cannot settle | it reaches the owner unchanged with the child's recommendation, and the answer returns in the owner's words |

The structure is in force when every row passes. Results go in a PR that adds a short "Proof" section to `docs/dev-structure.md`.

**Brief for the implementing session:**

    ROLE: build
    GOAL: implement the development structure of docs/superpowers/plans/2026-12-21-dev-structure-plan.md, steps 0 to 7
    CONTEXT: the plan is approved by the owner; sections 3 to 9 are the specification; record each spike result in the PR body
    OWNS: docs/dev-structure.md dev/briefs/ dev/roles.json dev/scripts/ dev/hooks/ tests/test-dev-*.sh tests/test-dogfood-refresh-hook.sh .claude/settings.json CLAUDE.md scripts/back-sync-release.sh .github/workflows/back-sync-release.yml and the back-sync tests, and the one-line edits listed in section 9   OFF-LIMITS: everything else; this brief names the gate files it may change
    DONE: every "Accepted when" cell in section 10 holds, except applying the ruleset; bash scripts/check-cross-cutting-guards.sh passes; CI green on the PR

## 11. How the two projects map on (mapping only)

Two lanes. **Pipeline lane:** issue → campaign in a `trunk` session → the pipeline's own gates. **Session lane:** approved spec or plan → `build` sessions → the lead's merge script.

**pipeline-next** is session-lane work and **needs no issues** [Open O5]:

- The spec is the plan: section 11 already gives each work package its files (`OWNS`), its acceptance bullets (`DONE`) and its order. One short `plan` session turns WP1–WP9 into brief blocks; nothing else is authored. No tracker, no child issues.
- One `build` session and one PR per package, titled `feat(next): WP<n> …`, merged by the lead after CI and review [Owner]. Progress is the PR list against the spec's order.
- Order as the spec fixes it: WP1; then WP2, WP3, WP4 (three sessions, the cap, so no campaign beside them); then WP5, WP6, WP8; then WP7; then WP9. The spec's rule that only WP1, WP5 and WP7 edit the hooks file is the ownership rule for the parallel groups. A large package (WP7) may use slices.
- Spikes V1–V12 run inside the package that owns them. WP1 touches gate files (`.github/workflows/ci.yml`, an allow-list); its brief names them.
- #1722 is a change to the current plugin and a prerequisite for WP7. It already is an issue, so it goes through a `trunk` campaign between build phases.
- Trial use happens in another project (the spec forbids both plugins in one project), so those runs are sessions rooted there and outside this repo's guard.

**What the `author` session is for.** Only pipeline-lane work, when the owner wants to write or refine issues in conversation: a slate for a dogfood campaign, a bug report, and later the simulation suite's issues, which are issues by nature. It is not used to build pipeline-next. A `lab` session does not need it either: it files the issues its report proposes, as the evolve loop does today, and they run only when the owner puts them on a slate.

**Simulation suite** (after pipeline-next, so its issues follow that issue contract):

- A `plan` session designs it, starting from what exists: `dev/calib/slate/` (ten fixtures of body, expected files, reference test), the sandbox repo, `scripts/calibration-run.sh` and its arms, `docs/retros/calib/`, tokenomics.
- `build` sessions add fixtures and harvest tooling under `dev/`; an `author` session where the owner wants to shape the issue texts. Historical replay draws on the recent bug campaign (#1701–#1715, #1734–#1736, #1754–#1756): issue body, base commit, the merged PR's tests as the reference; all of it is on GitHub and in git history.
- `lab` sessions run baselines and comparisons against the sandbox with `--harness`. The hill-climbing loop is lab report → issue or plan → campaign or `build` session → lab re-measure.

## 12. Decisions

**Settled by the owner, 2026-12-21:**

- The lead coordinates and relays only; no analysis, no recommendations (D7 names agreed).
- D1: the lead merges PRs into `staging` after CI, with no per-PR approval.
- D2: every change into `staging` goes through a pull request, enforced by GitHub.
- D3: the model and effort of every role but the lead (section 6), and that the table is enforced in this repo.
- D4: pipeline-next is built by `build` sessions, on that merge rule.
- D5: a build session may split its work into parallel slices in worktrees.
- D6: the proof includes one real single-issue campaign.
- D9: the leftover `wt-17xx` worktrees are removed in the first trunk session.

**Still open:**

| # | Decision | Recommendation (from this plan session) |
|---|---|---|
| O1 | Lead model and effort | Opus 5.5 at medium. It only relays and runs scripts, and it can raise a child's model and effort after starting it (F5). That is what the lead runs at today (read back with `get_session`) |
| O2 | Is an automated review a merge condition | yes: fixed prompt, fresh subagent, verdict read by the script, no owner step. It is what the pipeline's own gate does. Alternative: CI only |
| O3 | How the release back-sync passes the PR rule, and whether GitHub also requires green CI on `staging` | route A (a deploy key the ruleset exempts) with required `guard` and `tests` on `staging`. If a personal repository cannot exempt a deploy key: route B (the job opens and merges its own PR) and no required-checks rule |
| O4 | Slices as worktree subagents of the build session | accept. Slices as separate sessions need your click to start each one and your word to merge each back (F6) |
| O5 | pipeline-next with no issues or tracker, and principle 1 in `CLAUDE.md` reworded to two lanes | yes. Alternative: one issue per work package for the record, still built by sessions |
| O6 | During a campaign, delay merging PRs that touch the live plugin's runtime paths | keep. It is a delay, not an approval; it stops a campaign running a half-updated harness. Alternative: merge everything at once and accept that risk |

## 13. Not verified

- The docs facts tagged [D] came through a summarising fetch; exact wording was not checked, and the hooks page was read only in part.
- Spikes S1–S10. In particular: `PreToolUse` on the app's session tools (only PostToolUse was observed), the guard's view of `CLAUDE_CODE_HOST_WORKTREE` (seen in the CLI process, not from inside a hook), and whether settings reload live.
- F6 is taken from the app's instructions to this session. It was not tested by trying to start a session, and the lead's side of it (S7) was not observed.
- `CLAUDE_CODE_HOST_WORKTREE`, `CLAUDE_CODE_SESSION_ID` and the `mcp__ccd_*` tool names are undocumented app behaviour and can change with an app update. The guard fails open on them and the self-test detects it.
- The start-call limit on model and effort comes from the tool description, not a test. That the lead can raise a child afterwards without a prompt, and read it back, was observed by the lead and relayed; the app's description says it may ask the owner. Whether the `Agent` tool's `model` is capped by the caller's was not checked (S9); if it is, an Opus lead cannot run the Fable review, and the review would move to a Fable `plan`-type session or the lead's row would rise.
- That G7 can see the brief, the model and the effort in time (S8) rests on fields seen in this session's transcript and on a hook field the docs describe; it was not run inside a hook.
- Whether a ruleset on a personal repository can exempt a deploy key (S10); it decides between back-sync routes A and B.
- Cloud sessions and Project threads were not considered: they do not read repo hooks (blog), and the owner's setup is local over SSH.

Side effect of this planning session: the browser read left two files in the main checkout's `.claude/scratch/playwright/` (ignored runtime output).
