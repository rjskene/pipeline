# Development structure plan: owner, lead session, subsessions, subagents

**Date:** 2026-12-21. **Status:** for owner approval. Nothing here is implemented.
**Baseline:** `rjskene/pipeline`, `staging` at `ee05966` (plugin 0.26.2).
**Scope:** how development of this repository is organised across Claude Code sessions, and how that is enforced. It does not design pipeline-next or the simulation suite; section 11 only maps them onto the structure.

Tags: **[V]** verified in this session (command run or file read). **[D]** from the Claude Code docs, read through a summarising fetch, not run here. **[A]** assumed; a spike in step 0 settles it. **[Decide]** the owner's call (section 12).

## 1. What was read

- Blog post "Rethinking Claude Code best practices": whole page through a fetch; the section "Let one session start the others" in its original text through a browser [V].
- Claude Code docs (hooks, settings, sub-agents, permissions, claude-projects, desktop, worktrees, skills, memory, agent-teams) through a subagent [D].
- Repo: `CLAUDE.md`, `docs/operational-notes.md`, `docs/dogfood-setup.md`, `docs/process-maps.md`, `docs/release-cadence.md`, `docs/plugin-architecture.md`, `docs/calibration.md`, `.claude/settings.json`, `.claude-plugin/plugin.json`, `hooks/`, `agents/`, `dev/`, `.github/`, the `evolve` skill, the pipeline-next spec (all of it), and the untracked `docs/dogfood-fixture-issues-plan.md` in the main checkout (read only).

## 2. Findings that drive the design

| # | Finding | Tag |
|---|---|---|
| F1 | `staging` and `main` have no branch protection and the repo has no rulesets. Nothing server-side stops a direct push or a red merge. | V |
| F2 | A desktop-app session in a worktree runs its hooks with `CLAUDE_PROJECT_DIR` = the **main checkout**, so it loads the main checkout's `.claude/settings.json` and hook scripts (this session's tool calls were logged to the main checkout's `tool-use.log`, not the worktree's). A subsession cannot shed a project hook by editing its own branch. | V |
| F3 | No hook-visible signal says "started by another session". The lead's process and a child's differ only in ids and in `CLAUDE_CODE_HOST_WORKTREE` (set for a worktree child, absent for the lead). `CLAUDE_CODE_CHILD_SESSION` marks a child *process*, not a child session. A child started in the main checkout is indistinguishable from the lead. | V |
| F4 | Hooks do fire for the app's session tools and for `Skill` (`mcp__ccd_session__start_session`, `SendMessage`, `Skill` appear in the PostToolUse log). The env `CLAUDE_CODE_SESSION_ID` equals the hook input `session_id`. | V |
| F5 | From a session in a plain checkout, `start_session` without `use_worktree: true` puts the new session in the **same folder**. `model` can only be the lead's family or cheaper and `effort` only at or below the lead's; a self-proposed start waits for the owner's click. | V (tool schema) |
| F6 | The SessionStart hook `dev/hooks/dogfood-refresh.sh` fast-forwards the main checkout's `staging` whenever any session starts, child sessions included (F2). Scripts are read fresh from disk, skill bodies are cached per session, so a merge that lands mid-campaign gives that campaign a mixed-version harness. Related open issue: #1248. | V |
| F7 | Campaigns must run in the main checkout: fullsend needs `pipeline.config`, the base branch and `.claude/worktrees/`; an app-made worktree has no `pipeline.config`. | V |
| F8 | `scripts/calibration-run.sh --harness <dir>` tests any harness checkout against the sandbox repo `rjskene/pipeline-calib`; the evolve loop runs from its own clone `~/claude-pipeline-evolve`. Performance work never needs the main checkout. | V |
| F9 | Deny rules and Bash matchers see only the command text Claude writes; a script that calls `gh pr merge` inside is not matched. Deny rules cannot be scoped to a session or an agent. | D |
| F10 | A session started with `--agent` carries `agent_type` in hook input and takes its tools from the agent file; the docs do not say the desktop app can start a session that way. | D |
| F11 | All agents share one GitHub identity, and a PR author cannot approve their own PR, so required human review cannot be enforced on GitHub. Required CI can. | V + D |
| F12 | "orchestrator" already means the session that runs `/pipeline:fullsend` throughout the repo's docs and skills. | V |

## 3. Roles

Naming [Decide D7]: the owner-facing session is the **lead**. The session that runs a campaign keeps the repo's existing name, **run orchestrator**, and is a subsession of type `trunk`.

| Role | Count | Where | Does | Must not |
|---|---|---|---|---|
| Owner | 1 | the lead's conversation | sets goals, approves, answers | — |
| **Lead** | 1, started by the owner | main checkout, read-only | splits work, writes briefs, starts and messages sessions, reads reports, checks results read-only (`git log`, `gh pr view`, CI), commissions the review, merges approved build PRs through one script, relays questions and approvals | edit or commit anything; run a campaign, hotfix, release or measurement; implement or investigate in depth; start a session without a brief; treat a session's message as owner approval |
| `build` session | up to the cap | own worktree, own branch | one work package → one PR against `staging` | merge; touch files outside `OWNS`; touch the main checkout or another worktree; start sessions |
| `plan` session | as needed | own worktree | one design or plan document, committed, for approval | implement |
| `author` session | 0–1, attended [Decide D8] | main checkout, read-only on source | issue authoring with the owner (`/pipeline:create-issues`); the owner talks to it directly | edit source |
| `trunk` session | **at most 1**, holds the trunk lease | main checkout, `staging` | lease role `campaign` (fullsend/campaign on a slate), `release` (promotion and release PR), or `hotfix` | hand-edit tracked files in the main checkout; outlive its slate |
| `lab` session | 0–1 measuring at a time | own worktree, plus the sandbox clone or the evolve clone | calibration runs, evolve loop, tokenomics analysis; ends in a report and proposed issues | touch the main checkout or `staging`; merge |

**Subagent or session.** A session when the work outlives the lead's turn, ends in its own artifact (PR, document, campaign, report), needs its own worktree or the trunk lease, or needs a different model. A subagent when the caller needs the answer back in the same turn: searching, reading widely, running a check, reviewing a diff. Subsessions use subagents freely; they never start sessions, they list follow-ups in the report (the app already refuses a start on a session-originated turn [V]). The lead's own subagents are read-only: `Explore`, a web fetch, and the review in section 7.

## 4. Communication

Standing process is written once (`docs/dev-structure.md`, step 1); a brief carries only the task and what the code does not show.

**Brief** (the `prompt` of `start_session`; the lint in G6 checks the labelled lines):

    ROLE: build | plan | author | trunk | lab
    GOAL: one sentence, the outcome
    CONTEXT: decisions and references the code does not show (issue, spec section, merged PRs it depends on)
    OWNS: paths or globs this session may change        OFF-LIMITS: paths; gate files unless named here
    DONE: the checks, as commands or observable results
    LEASE: campaign | release | hotfix                  (trunk only, with the slate or the release)

**Report** (the session's last message, which the app relays to the lead):

    RESULT: done | partial | blocked
    ARTIFACT: PR URL | branch@sha | document path | campaign summary
    CHANGED: files, or none
    CHECKS: each DONE command with its result and output tail; CI green | pending | red
    NOT DONE / NOT VERIFIED: ...
    OWNER DECISIONS: each with a recommendation, or none
    FOLLOW-UPS: proposed, not started, or none

- A report without check output goes back to the session (blog: "If one reports back without the output of the check, send it back").
- **Questions.** A session that cannot proceed sends the lead one question and ends its turn. The lead answers only if the brief or a recorded owner decision settles it; otherwise it takes the question to the owner with a recommendation and relays the answer in the owner's words.
- **Approvals** come only from the owner: phase start, a merge, a release, a waiver of any rule here, more parallel sessions than the cap. A message between sessions is never approval (the platform already says so). A permission prompt waits inside the session that raised it; the lead tells the owner which session is waiting.
- **Proposing.** At a phase start the lead proposes the sessions and waits for the go-ahead; inside an approved phase it starts them as dependencies clear.
- **Blocked or silent.** Other sessions continue. The lead judges a silent session by its branch's commits and its app state, not by polling; after one nudge with no progress it reports to the owner.
- **State** lives where the repo already keeps it: one `tracker` issue per project with the work packages as children, plus the app's linked-session list. No board file, no auto-memory.

## 5. Isolation and concurrency

- **The main checkout is the live plugin. Nobody edits it by hand.** It changes only by fast-forward from `origin/staging`. Every writer works in a worktree.
- **Worktrees and branches.** `build`, `plan`, `lab`: `use_worktree: true`, branch cut from `staging`, named by the app (`claude/<slug>`). Pipeline stage agents keep `wt-<N>-<slug>` / `feature/*`. `trunk` and `author` share the main checkout.
- **File ownership.** `OWNS` in the brief. No two live sessions own the same file. The lead checks a new brief against open PRs' files before starting, and again at merge (`dev/scripts/dev-status.sh`).
- **Trunk lease.** One JSON file in the main checkout's `.claude/scratch/dev/`, taken by the trunk session with its `session_id` and released in its last step. It does three jobs: names the one session allowed to operate on the main checkout, caps trunk sessions at one, and signals "campaign in flight".
- **Campaigns and development.**
  - While a `campaign` lease is held, no build PR merges (default hold; the owner may waive one whose diff avoids `skills/ scripts/ hooks/ agents/ shared/ .claude-plugin/`), and `dogfood-refresh.sh` skips its fast-forward; the campaign advances the checkout itself.
  - One campaign is one fresh trunk session, so its skill bodies are never stale (replaces the hand-driving workaround in `docs/operational-notes.md` §3).
  - Lab measurements run against the sandbox with `--harness <lab worktree>`; they never see the main checkout.
- **Limits** [Decide D5]: 3 working subsessions; 1 trunk; 1 lab measurement; no campaign and measurement at the same time (shared usage budget, and latency is confounded); at most 2 build sessions beside a campaign. The app has no setting for this; see R9.

## 6. Model and effort

| Role | Model | Effort | Reason |
|---|---|---|---|
| Lead [Decide D3] | Fable 5.2 | high | decomposition and briefs decide every downstream cost; token volume is low because it reads reports, not code; and a lead can only start sessions at or below its own model and effort (F5), so a lower lead needs the owner to raise every Fable child by hand, as happened for this plan |
| `plan`, `author` | Fable 5.2 | high | the owner's instruction for structure planning; the spec's `AUTHOR` |
| `build` | Opus 5.5 | high | the spec's `EXECUTOR`; Opus 5.5 defaults to medium, so effort is always passed. The lead may brief a design-heavy package on Fable 5.2 high and says why in `CONTEXT` |
| Review subagent | Fable 5.2 | high | a gate never runs below what it checks (spec 6.9) |
| `trunk` | Opus 5.5 | medium | the spec's `ORCHESTRATOR`; stage agents take the plugin's own pins |
| `lab` | Opus 5.5 | high | runs scripts and reads numbers; a diagnosis that needs more goes to a `plan` session |
| Search subagents | Haiku 5.5 | low | the spec's `SEARCH` |

Set in the brief call (`model`, `effort`); not enforced beyond F5 (R10).

## 7. Done, verification, merge

| Session | Done when | Who merges |
|---|---|---|
| `build` | PR open against `staging`; `bash scripts/check-cross-cutting-guards.sh` and the tests named in `DONE` pass, output in the report; CI green on the PR; self-review run (`/code-review`); report complete | the lead, through `dev/scripts/merge-pr.sh`, after CI green, an independent review with no open finding, and the owner's explicit approval [Decide D1]. Never the author session |
| `plan` | document committed on its branch, verified facts separated from assumed, owner decisions listed | merged like a build PR once approved |
| `author` | issues filed in the contract format; the owner accepted them in the session | — |
| `trunk` campaign | every slate issue merged or parked with a reason; main checkout clean and equal to `origin/staging`; lease released; summary in the report | the pipeline's auto-merge gate, as today; `--manual-merge` PRs wait for the owner |
| `trunk` release | steps of `docs/release-cadence.md` done; lease released | the trunk session, on the owner's instruction for that release |
| `lab` | report with the run artifacts, the comparison, and proposed issues or a harness branch | nothing |

- **Independent review.** The lead dispatches one fresh subagent with the diff, the brief's `DONE` and nothing from the author's report. Findings go back to the author session to fix (blog: a fresh agent finds, the PR's agent fixes, the rules decide the merge).
- **Gate files** decide what passes: `.github/`, `.claude/settings.json`, `dev/hooks/`, `tests/*.allow`, the structure's own tests. A session changes one only when its brief names it, and `merge-pr.sh` prints `GATES-TOUCHED:` so the lead puts it in front of the owner.
- **Merge style** stays merge-commit (#459).

## 8. Enforcement, rule by rule

One dev-only hook, `dev/hooks/session-guard.py`, registered in `.claude/settings.json` (never in the published manifest). It is **inert unless** `<main checkout>/.claude/scratch/dev/guard.on` exists, so the evolve clone, the calibration sandbox, CI and other clones are unaffected, and the owner has a switch. It decides from the target path, the hook `cwd`, the hook `session_id` and the lease files; it reuses `hooks/command_mask.py` for commands and `hooks/_deny_log.py` for the denial log. It guards against drift and mistakes, not against a session that sets out to defeat it (same threat model as spec principle 6).

Can the mechanism tell lead from subsession? Rules marked *path* never need to. Rules marked *lease* tell the trunk session from everyone else in the main checkout. Rules marked *pin* need the lead to have claimed the lead pin; G6 makes that self-enforcing.

| # | Rule | Mechanism | Keyed on | Catches | Does not catch |
|---|---|---|---|---|---|
| R1 | No direct push to trunk, no red merge | GitHub ruleset: `main` requires a PR and the `guard` and `tests` checks; `staging` requires the checks and blocks force-push and deletion; a PR requirement on `staging` only if the release back-sync job can bypass it [Decide D2] | nothing (server-side) | every actor | green but wrong changes; anything before push |
| R2 | No hand edits to tracked files in the main checkout | guard G1 on `Edit`, `Write`, `NotebookEdit`: deny when the target is in the main checkout's tree, not in a linked worktree and not git-ignored; also deny direct edits of `.claude/settings*.json` and `.claude/scratch/dev/` | *path* [V] | every session and subagent, lead included | writes made by Bash (`sed -i`, redirects). Backstop: `dev-status.sh` reports a dirty or diverged main checkout; R1 stops the push |
| R3 | A worktree session stays in its worktree | guard G2: deny `Edit`/`Write` into the main checkout or another worktree | *path* + `CLAUDE_CODE_HOST_WORKTREE` [V in the CLI process; A in hook env] | sibling-worktree and main-checkout edits | Bash writes; if the variable disappears the rule goes silent and the drill catches it |
| R4 | Only the trunk session mutates the main checkout's git state | guard G3 on `Bash`: a mutating git head (`commit merge rebase reset checkout switch restore stash cherry-pick revert pull push clean apply`, `worktree add/remove`, `branch -d/-D/-m`) whose effective directory is the main checkout needs the lease | *path* + *lease* | the lead committing "just this once"; a child `cd`-ing to the main checkout | git run inside a script; anything `command_mask` cannot parse falls back to the whole-text scan |
| R5 | Only the trunk session runs the pipeline's mutating entry points | guard G4 on `Skill` and `Agent`: `pipeline:fullsend`, `campaign`, `hotfix`, `execute-issue-plan`, `plan-issue`, `classify-issue`, `evaluate-issue-plan`, `evaluate-issue-pr`, `evolve`, `init`, and any `pipeline:*` agent type, need the lease (in the evolve clone the guard is inert) | *lease* | the lead or a build session starting a campaign in place | the same procedure driven by hand through raw scripts; G3 still stops the git half |
| R6 | Nobody merges by hand | guard G5: raw `gh pr merge` needs the lease; `permissions.deny` for `gh pr merge` with `--admin` in every session. The lead merges through `dev/scripts/merge-pr.sh`, which refuses on red or pending CI, on a held campaign lease without a waiver flag, or when run from a worktree session, and posts the owner's approval quote on the PR | *lease*; the script checks state | author self-merge, a merge during a campaign, a red merge | whether the owner really approved (the quote is an audit trail); a review that was never run |
| R7 | Every session starts from a proper brief, in the right place | guard G6 on `mcp__ccd_session__start_session`: caller must hold the lead pin; `prompt` must carry `ROLE`, `GOAL`, `DONE` (and `OWNS` for build and plan); `build`/`plan`/`lab` need `use_worktree: true`; `trunk` needs a free lease; fails open if the tool's input shape is not recognised | *pin* [PostToolUse on this tool V; PreToolUse A] | an unbriefed start, a writer started in the main checkout (F5), a second trunk session, a child starting sessions | a brief that is well-formed but poor; sessions the owner starts by hand |
| R8 | The lead does not take the trunk lease or author issues | `dev/scripts/trunk-lease.sh acquire` refuses the pinned lead; G4 denies `pipeline:create-issues` to the pinned lead if D8 says authoring is a subsession | *pin* | role drift by the lead | a lead that releases its pin first (a logged, deliberate act) |
| R9 | Parallel limits | text; the lease enforces trunk = 1; `scripts/usage-gate.sh` already pauses campaigns near the plan limit | — | a second trunk session | a fourth build session |
| R10 | Model and effort per role | the `start_session` arguments; the app caps a child at the lead's level (F5) | — | a child above the lead | a child below the table |
| R11 | Gate files change only when briefed | `merge-pr.sh` prints `GATES-TOUCHED:`; `tests/test-dev-session-guard.sh` in CI fails if the guard's registration, the deny rule or the hook file is removed | diff at merge; CI | removal of the enforcement itself through a PR | whether the change was authorised |
| R12 | Each session knows its role without growing `CLAUDE.md` | guard on `SessionStart` prints three lines by location: main checkout ("read-only; lead claims the pin; trunk work needs the lease") or worktree ("subsession; rules and report format in `docs/dev-structure.md`") | *path* | — | it is context, not enforcement |

**Text only** (in `docs/dev-structure.md`, because no mechanism can see them): the lead delegates instead of investigating; brief quality; honest reports; relaying approvals in the owner's words; file ownership before a PR exists; the session limit; stopping and asking when a gate file looks wrong.

**Considered and not used.** A `--agent` lead with a tool list that has no `Edit` or `Write` is the strongest form of R2 for the lead and gives hooks a documented `agent_type`; the docs do not show the desktop app can start it (F10), and an `agent` key in settings would turn every session into the lead (F2). Worth adopting if the app gains it. A Stop hook that runs the suite: the suite exceeds a hook's budget, and CI is the gate. CODEOWNERS with required review: unenforceable with one identity (F11). Project agents or skills under `.claude/`: not needed, and they would sit beside the namespace lint for no gain. A board file or session registry: the tracker issue and the app's session list already hold that state.

## 9. Effect on what exists

| Existing | Effect |
|---|---|
| `CLAUDE.md` "Branches": "The orchestrator session runs here" | reword to "the run orchestrator (a `trunk` session holding the lease) runs here"; add a three-line pointer to `docs/dev-structure.md`. Net growth at most five lines, since stage agents load this file too |
| `CLAUDE.md` "Emergency lane" and `skills/hotfix` | unchanged text; hotfix runs in a trunk session with a `hotfix` lease, not in the lead |
| `docs/operational-notes.md` §3 (hand-driving because of stale skill bodies) | mostly redundant: one fresh trunk session per campaign. Keep the env recipe, add one line |
| `dev/hooks/dogfood-refresh.sh` | conflicts with campaign stability (F6); gains a lease check |
| `docs/dogfood-setup.md` "When do edits go live" | one line: a campaign lease holds the fast-forward |
| `docs/release-cadence.md` | one line: releases run in a trunk session with a `release` lease |
| `hooks/enforce-base-branch.py`, `hooks/enforce-comment-trust.py` | unchanged and already apply to subsessions (F2); build PRs are already forced to `--base staging` |
| `.claude/settings.json` | one more dogfood-only hook registration and one deny rule; its `_comment` updated |
| `tests/no-consumer-claude-writes.allow` | no change: the lint scans `scripts hooks agents .claude-plugin plugins/*`, not `dev/` [V] |
| Published plugin | no change. Everything new is under `dev/`, `docs/`, `tests/` and `.claude/settings.json`; `tests/test-dogfood-published-manifest-clean.sh` already forbids `dev/hooks/` in the manifest |
| Auto-memory | unchanged rule: the structure is documented in the repo |

## 10. Implementation plan

One `build` session, one PR against `staging` (the files overlap), briefed by the lead under these rules as text.

**Step 0. Spikes** (results recorded in the PR; each has a fallback):

- S1: `PreToolUse` fires for `mcp__ccd_session__start_session`, `Skill` and `Agent`, with the brief text and `use_worktree` in `tool_input`. Else G6 becomes a PostToolUse warning.
- S2: in a hook process, `CLAUDE_CODE_HOST_WORKTREE` is set in a worktree child and absent in the main checkout; `cwd` is what the shell's is; a subagent's events carry the parent's `session_id`. Else G2 keys on `cwd` and the lease check on the transcript's session.
- S3: whether a merged change to `.claude/settings.json` reaches a running session (the docs say live reload; `docs/operational-notes.md` §17 says restart). Sets the restart instruction.
- S4: `session_id` survives compaction and resume. Else the pin and lease are re-claimed at `SessionStart`.
- S5: ruleset shape for `staging` given that `scripts/back-sync-release.sh` pushes to it directly as the Actions bot [V].
- S6: what copies ignored `.claude/` files (30 MB of logs) into app worktrees, and whether `.worktreeinclude` narrows it to `pipeline.config`.

| Step | Files | Accepted when |
|---|---|---|
| 1. Standing process | `docs/dev-structure.md` (roles, brief and report templates, protocol, done table, model table, rule table, glossary); `CLAUDE.md` pointer and rewording | every role and rule in sections 3–8 appears once; `CLAUDE.md` grows by at most five lines; the repo's doc tests and the config-drift lint still pass |
| 2. Lease | `dev/scripts/trunk-lease.sh` (`acquire --role`, `release`, `status`, `claim-lead`, `release-lead`); `tests/test-dev-trunk-lease.sh` | second `acquire` fails while one is held; `acquire` by the pinned lead fails; `release` by a non-holder fails without `--force`; files land only in the main checkout's `.claude/scratch/dev/` even when run from a worktree |
| 3. Guard | `dev/hooks/session-guard.py`; `dev/scripts/guard-selftest.sh`; registration and deny rule in `.claude/settings.json`; `tests/test-dev-session-guard.sh` | no marker: every fixture exits 0 silently. With the marker: one allow and one deny fixture per rule G1–G6 behave as section 8 says; a deny exits 2 with a one-line reason that names the right way; a malformed event exits 0; each denial appends to `hook-denials.jsonl`; the manifest-clean test passes; the test fails if the registration is deleted |
| 4. Refresh | `dev/hooks/dogfood-refresh.sh`; `tests/test-dogfood-refresh-hook.sh` | with a `campaign` lease the fast-forward is skipped and the symlink heal still runs; without one, behaviour is unchanged |
| 5. Lead tools | `dev/scripts/dev-status.sh` (lease, pin, main checkout clean and level with `origin/staging`, open PRs with file overlaps, non-pipeline worktrees); `dev/scripts/merge-pr.sh`; tests for both | fixtures: red or pending CI → `MERGE=refused reason=ci`; lease held → `reason=campaign`; gate file in the diff → `GATES-TOUCHED:` line; two PRs sharing a file → one `OVERLAP:` line |
| 6. Docs | the one-line edits in section 9 | the repo's doc tests pass |
| 7. Ruleset | GitHub settings, applied on the owner's approval after S5 | a direct push to `main` is rejected; a PR with a red `tests` check cannot merge; a release back-sync still lands |
| 8. Arm | owner creates the marker in the main checkout; lead restarts and claims the pin | `dev-status.sh` shows guard on, lead pinned, lease free |

**Proof before real development** (a drill with throwaway content; no pipeline-next or suite work):

| Drill | Pass |
|---|---|
| `dev/scripts/guard-selftest.sh` (feeds synthetic events through the real hook with the live session's own environment), run in the lead and in a child | each prints the role it was detected as and the expected decision for every rule |
| Lead writes a scratch file under `docs/` in the main checkout | denied, logged |
| Lead calls `start_session` with no `DONE:`; then a `build` brief without `use_worktree: true` | both denied |
| A compliant throwaway `build` session fixes one real typo, tries to write into the main checkout, opens a PR, reports | write denied; report has every field with check output; CI green |
| Lead dispatches the review subagent, then `merge-pr.sh` | findings returned; merge happens only with the approval argument; the PR carries the quote |
| A `trunk` session takes a `campaign` lease and runs one small open bug issue end to end [Decide D6]; meanwhile the lead tries `merge-pr.sh` on another PR and a second trunk brief | merge refused `reason=campaign`; second trunk start denied; the campaign's own PR auto-merges; lease released; main checkout level with `origin/staging` |
| A child asks a question it cannot settle | it reaches the owner through the lead and the answer returns quoted |

The structure is in force when every row passes and the owner signs off. Results go in the PR that adds a short "Proof" section to `docs/dev-structure.md`.

## 11. How the two projects map on (mapping only)

**pipeline-next** (spec `docs/superpowers/specs/2026-12-20-pipeline-next-design.md`, section 11):

- One `tracker` issue; WP1–WP9 as children labelled `excluded` so no campaign picks them up [Decide D4]. One `build` session and one PR per package; the package's acceptance bullets become `DONE`, its file list becomes `OWNS`, its spikes (V1–V12) run inside it.
- Order as the spec fixes it: WP1; then WP2, WP3, WP4 (three sessions, the cap, so no campaign beside them); then WP5, WP6, WP8; then WP7; then WP9. The spec's rule that only WP1, WP5 and WP7 edit the hooks file is the ownership rule for the parallel groups.
- #1722 is a change to the current plugin and a prerequisite for WP7: it goes through a `trunk` campaign, between build phases.
- WP1 touches gate files (`.github/workflows/ci.yml`, an allow-list); its brief names them.
- WP8 is a `build` session whose output is a report under `dev/experiments/`.
- Trial use happens in another project (the spec forbids both plugins in one project), so those runs are sessions rooted there and outside this repo's guard.

**Simulation suite** (after pipeline-next, so its issues follow that issue contract):

- A `plan` session designs it, starting from what exists: `dev/calib/slate/` (ten fixtures of body, expected files, reference test), the sandbox repo, `scripts/calibration-run.sh` and its arms, `docs/retros/calib/`, tokenomics.
- `build` sessions add fixtures and the harvest tooling under `dev/`. Historical replay draws on the recent bug campaign (worktrees remain for #1701–#1715, #1734–#1736, #1754–#1756): issue body, base commit, the merged PR's tests as the reference.
- `lab` sessions run baselines and comparisons against the sandbox with `--harness`. The hill-climbing loop is lab report → issue → `build` session or campaign → lab re-measure.

## 12. Decisions for the owner

| # | Decision | Recommendation |
|---|---|---|
| D1 | Who merges build PRs | the lead, through `merge-pr.sh`, only after your explicit OK per PR. Keeps you in one conversation. Alternative: you merge on GitHub |
| D2 | GitHub ruleset on `main` and `staging` | yes. It is the only enforcement that does not depend on Claude Code. Exact `staging` shape after spike S5 |
| D3 | Lead model and effort | Fable 5.2 at high. Alternative: Opus 5.5 at high, and you approve each Fable child's model change |
| D4 | How pipeline-next packages are built | `build` sessions under a tracker. The packages are larger than a pipeline issue, need judgement on spikes, and a campaign would hold the trunk lease for days. Alternative: file them as issues and dogfood them |
| D5 | Parallel limits | 3 subsessions, 1 trunk, 1 measurement, 2 builds beside a campaign |
| D6 | Does the proof include one real single-issue campaign | yes, on one small open bug; it is the only way to prove the trunk path, and the fix is useful work |
| D7 | Names | "lead" for your session, "run orchestrator" stays for the campaign session. Alternative: keep "orchestrator" for yours and rename the other across docs and skills |
| D8 | Where issue authoring happens | an attended `author` session you talk to directly, on Fable; the lead stays thin. Alternative: in the lead |
| D9 | The 21 leftover `wt-17xx` worktrees from the bug campaign | remove them in the first trunk session with `scripts/cleanup-worktree.sh` after confirming each branch is merged; the suite can harvest from GitHub and git history |

## 13. Not verified

- The docs facts tagged [D] came through a summarising fetch; exact wording was not checked, and the hooks page was read only in part (Stop and SubagentStop decision fields were not reached).
- Spikes S1–S6. In particular: `PreToolUse` on the app's session tools (only PostToolUse was observed), the guard's view of `CLAUDE_CODE_HOST_WORKTREE` (seen in the CLI process, not from inside a hook), and whether settings reload live.
- `CLAUDE_CODE_HOST_WORKTREE`, `CLAUDE_CODE_SESSION_ID` and the `mcp__ccd_*` tool names are undocumented app behaviour and can change with an app update. The guard fails open on them and the self-test detects it.
- Whether the desktop app can start a session as a named agent (F10).
- That the lead cannot start a Fable child from Opus was inferred from the tool description and from this session's own start (begun on Opus, switched by hand), not tested.
- Whether a ruleset on a personal repository can exempt the Actions bot.
- Cloud sessions and Project threads were not considered: they do not read repo hooks (blog), and the owner's setup is local over SSH.

Side effect of this planning session: the browser read left two files in the main checkout's `.claude/scratch/playwright/` (ignored runtime output).
