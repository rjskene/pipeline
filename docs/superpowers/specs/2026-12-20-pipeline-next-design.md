# pipeline-next: acceptance-first unattended pipeline

**Date:** 2026-12-20. **Status:** for implementation; no question is open.
**Baseline:** `rjskene/pipeline`, branch `staging` at `862e9a5` (plugin 0.26.1).

Tags: **[Decided]** an owner decision; change it only with the owner. **[Proposed]** the implementer may adjust it and must say so in the PR. **[Checked]** read in the repository. **[Docs]** from the Claude Code documentation, not run here. **verify (Vn)** unconfirmed; run the spike in section 12 first.

## 1. Summary

pipeline-next is a second plugin in the same repository. An issue carries acceptance cases the owner reviewed when it was written. A run turns the cases into failing tests and locks them, one executor implements until they pass, CI runs the project's whole test suite on the pull request, one independent evaluator checks the result against the running app, and the PR merges on green.

## 2. Goals and non-goals

Goals [Decided]

- A run completes unattended, through to merge. Everything that passes merges on green.
- Human input happens before the run only, in the attended authoring session.
- Bigger issues, grouped work, acceptance tests first, far less planning and evaluation.
- Lighter than the current harness (principles 3 and 4).
- The owner judges it by use on one project. There is no cutover rule and no calibration requirement.

Non-goals [Decided]: changing the current plugin, or running both plugins in one project; pixel-snapshot tests, a container requirement, per-path routing, screenshot handling; a way for the executor to challenge a test; tuning models for cost or quality (section 10 is about enforcement only).

No separate road for small work [Decided]: in the first version, small and unrelated issues, bug fixes included, go through the same stages as any other issue (acceptance agent, executor, evaluation), in parallel waves with their own pull requests, and a bug with no reproduction is still held as `needs-repro`. The owner will refine this by use; an implementer must not add a lighter path, a size label or a classifier.

Also a non-goal [Proposed]: routing to the next-major branch. Intake holds any issue carrying that label; copied scripts read `PIPELINE_NEXT_BRANCH` and `PIPELINE_NEXT_LABEL` as today.

## 3. Principles

1. **No manual merges** [Decided]. pipeline-next never creates, applies or documents the `manual-merge` label and has no flag that holds a merge; only a failed issue with nothing mergeable may wait for the owner.
2. **No questions after the run starts** [Decided]. A requirement gap takes the conservative reading, recorded as one line under `**Assumptions:**` in the PR body.
3. **Mechanism over prose** [Decided]. A rule that matters is enforced by a hook, a script or CI; skill and agent text stays short.
4. **Built-ins first** [Decided]. Verification, code review and app launching use Claude Code's own skills where they exist.
5. **Pass or fail** [Decided]. The executor cannot change, skip or dispute a locked test; it may call a test wrong in its failure report, and nothing acts on that.
6. **Honest threat model** [Decided]. Every agent runs under the same GitHub identity; the lock and the gates stop shortcuts and mistakes, not an adversary with the same credentials.
7. [Proposed] Every loop is bounded, every failure has an outcome (5.3), and scripts print one token line that the orchestrator copies.

## 4. Reused, replaced, dropped

### 4.1 Copied unchanged

Copied from the repository root into `plugins/next/` (6.1). Paths are under `scripts/` unless they start with `hooks/`.

- Worktree: `setup-worktree.sh`, `cleanup-worktree.sh`, `hooks/enforce-base-branch.py`
- Labels: `transition-issue.sh`, `finalize-issue-labels.sh`
- Trust: `plan-issue-trust-gate.sh`, `refuse-untrusted-opener.sh`, `filter-trusted-comments.sh`, `fetch-issue-attachments.sh`, `hooks/enforce-comment-trust.py`
- Scheduling: `plan-waves.sh`, `_extract-body-paths.sh`, `select-plan-comment.sh`, `plan-campaign.sh`
- Usage: `usage-gate.sh`, `arm-usage-resume-cron.sh` [Proposed]
- Preflight: `pr-eval-preflight.sh`, `check-branch-cruft.sh`
- Merge: `auto-merge-gate.sh` (copied as `_auto-merge-gate-core.sh`), `fullsend-merge-loop.sh`, `await-pr-checks.sh`, `fullsend-merge-green.sh`, `fullsend-merge-rebase.sh`, `evaluate-issue-pr-rebase-check.sh`, `detect-merge-overlap.sh`, `_fullsend-resolve-pr.sh`, `check-conventional-title.sh`, `check-capability-refusal.sh`
- Models: `_high-uncertainty-match.sh`, `_effort.sh`
- Other hooks: `hooks/check-ci-skip-markers.py`, `hooks/enforce-test-timeout.py`, `hooks/permission-bridge.py`, and the modules they import: `hooks/subagent_log_utils.py`, `hooks/command_mask.py`, `hooks/_pipeline_config.py`, `hooks/_deny_log.py`
- Helpers: `_logging.sh`, `_resolve-config.sh`, `_helper-parallel.sh`, `_pr-closes-issue.sh`, `lib/repo-contract-setup.sh`

Repository facts that break the build if missed [Checked]:

- A closure test is the authority for the list: any `*.sh` or `*.py` name in a copied file that exists under the root `scripts/` or `hooks/` must also exist in `plugins/next/` or be on an exemption list with a reason (mostly comment mentions). Runtime exemption: `rewrite-eval-screenshot-urls.sh`, used only when `PIPELINE_SCREENSHOT_REWRITE_ENABLED` is true; `next-step.sh` exports it as `false`.
- Every copied Python hook imports `subagent_log_utils`; without it the hook dies on import, a non-blocking failure [Docs], and silently stops guarding.
- The gate core reads an empty check list as green and a SKIPPED check as not green, and takes the last `## Evaluation` or `## PR Evaluation` comment from any author.
- `pr-eval-preflight.sh` runs no tests. Its CI arm blocks on a failed check (`ci-red`), is advisory while checks are pending or absent, and is off when `PIPELINE_CI_CHECK_ENABLED` is empty; `next-step.sh` exports that as `true`.
- The config-drift lint fails on any `PIPELINE_*` name under the root `scripts`, `skills`, `hooks`, `tests` or `docs` that is neither declared in the root example file nor allow-listed. The allow-list has the wildcard `PIPELINE_NEXT_`; any other new prefix turns CI red.
- The suite runner unsets every `PIPELINE_*` variable except `PIPELINE_TEST_*`, so a root test sets what it needs.
- `enforce-comment-trust.py` is registered only in this repository's own `.claude/settings.json`; pipeline-next registers it in its hooks file (verify V9).
- The shared issue-body contract is byte-pinned by `tests/test-consumer-contract.sh` and the shared label file is pinned at 17 rows, so pipeline-next keeps its own of each under `plugins/next/contract/`.

### 4.2 Replaced at the same name

Copied callers find these by name, so pipeline-next ships its own: `auto-merge-gate.sh` (a wrapper around the copied core, 6.8), `fullsend-block-merge.sh` (parks the issue; the current one applies `manual-merge`), `check-cross-cutting-guards.sh` (exits 0, because the current one runs this repository's own lint and tests; preflight runs `check-branch-cruft.sh` separately) and, only if the closure test requires it, `_resolve-plugin-root.sh` (the current one hardcodes the `pipeline` cache path [Checked]).

### 4.3 Not ported

[Decided]: classify, plan, plan-eval, the debug-first gate; paths and per-path caps; browser-check steps and the `needs-browser` label; the screenshot attach and URL-rewrite scripts and mock-web-eval; pixel-snapshot tests.

[Proposed]: `check-ci-fix-loop.sh` (its counter lives in issue comments, which survive a requeue [Checked]; `next-step.sh` reuses its two settings), `doctor.sh`, `init.sh`, and the logging and cost hooks.

### 4.4 Incident rules become mechanisms

[Decided] Rules learned from incidents are kept as hooks or scripts, not prose: `next-agent-guard.py` (WP5), the check on stop (6.7), `next-run-guard.py` and `next-no-ask.py` (5.4), and the copied hooks. Stage agents never wait for CI; `next-step.sh` and the merge loop do. Project-specific guards belong in the project's check command or CI. WP7 includes one pass over the current skills' incident rules: each is mapped to a mechanism or named in the PR as dropped [Proposed].

## 5. Flow

### 5.1 Roles

The owner (before the run only), the attended authoring session, the run orchestrator and the stage agents.

### 5.2 Stages

| # | Stage | Done by | Result |
|---|---|---|---|
| 0 | Authoring | owner with create-issues | issue with an Acceptance section; label `ready` |
| 1 | Intake | `next-intake.sh` | the slate; held and refused issues with reasons |
| 2 | Wave plan | `next-waves.sh` (calls `plan-waves.sh`) | waves and legs |
| 3 | Acceptance | acceptance agent, then `next-lock.sh record` | acceptance commit; `## Acceptance tests` comment with the lock manifest |
| 4 | Execute | executor, with the check loop | pushed branch and PR |
| 5 | Completion check | `next-verify-executor.sh` | `EXEC=` line; label `pr-open` |
| 6 | Preflight | `pr-eval-preflight.sh`, `next-lock.sh verify` | `PREFLIGHT=` line |
| 7 | Evaluate | pr-eval, then `next-post-eval.sh` | `## PR Evaluation` comment, verdict Approved or Flagged |
| 8 | Merge | `fullsend-merge-loop.sh` through the gate wrapper | merged; label `merged`; issue closed |

Labels move `ready`, `in-progress`, `pr-open`, `merged`, or to `block-failed` from any state, always through `transition-issue.sh` [Decided: transitions through a script].

### 5.3 Outcomes

"Park" means `block-failed` on the issue, one `## Parked` comment (reason token, what was tried, the last failure tail, the executor's own note) and the PR left open. Dependents of a parked issue (`plan-campaign.sh closure`) are skipped and left `ready`; the rest of the slate carries on [Decided: scoped halt].

| Event | Outcome | Bound |
|---|---|---|
| Run start: no CI on pull requests to the base branch | the run refuses to start; nothing is created, labelled or dispatched [Decided: CI is required] | none |
| Opener not trusted | existing refusal comment and human label; not in the slate | none |
| Held label, legacy `manual-merge` label, next-major label, or a body that fails the validator | skipped and listed with the reason; no label change | none |
| An agent returns without its artifact (acceptance commit, PR or verdict), a model refusal included | one re-dispatch of the same role on the keyword-fallback model [Proposed] | then park `acceptance-failed`, `executor-incomplete` or `eval-missing` |
| A case already passes before implementation | kept as a regression case and locked like the others; the issue continues [Decided] | none |
| Every case already passes (no fail-first or review case) | executor skipped; `next-step.sh` pushes the acceptance commit and opens a tests-only PR; evaluation and merge as usual [Proposed] | none |
| A case cannot be made to fail for its stated reason | park `acceptance-blocked` | no retry |
| Check red inside the executor | failure tail goes back to the same executor [Decided] | `PIPELINE_NEXT_CHECK_RETRY_MAX` |
| Still red, first executor | one fresh executor on the same branch with the failure report [Decided] | once per issue |
| Still red, fresh executor | park `check-red` [Decided] | |
| Locked file changed, seen in the check loop | red check telling the executor to restore the file | counts as a check retry |
| `LOCK=mismatch` at preflight or merge | park `lock-mismatch` | no retry |
| `LOCK=recheck` | the acceptance agent re-checks that the tests still express the cases; the script re-records [Decided] | `PIPELINE_NEXT_LOCK_RECHECK_MAX`, then park `lock-recheck-exhausted` |
| CI red on the PR head, at preflight or in the merge loop | always a CI-fix dispatch of the executor role on the same branch (6.7), whether or not the fresh executor was used; a verdict is superseded first and pr-eval runs again after [Decided] | existing `PIPELINE_CI_FIX_RETRY_BUDGET` (2) per issue, counting a fix that ends red or commits nothing; then park `ci-red` |
| No checks on the PR head at the merge (`block-no-ci`) | park `no-ci` [Proposed] | after the wrapper's settle reads (6.8) |
| pr-eval's fixes break its allowance (6.8) | verdict posted as Flagged with `eval-fix-over` or `eval-fix-locked` [Proposed] | then the Flagged row |
| Verdict Flagged | fresh executor if not yet used, with the evaluation as its failure report; else park `eval-flagged` [Proposed] | once per issue |
| Merge loop `needs-fix` (rebase conflict or dirty worktree) | rebase-fix dispatch of the executor role, not counted as the fresh executor; verdict superseded first, pr-eval again after [Proposed] | existing `PIPELINE_REBASE_FIX_MAX` (3), then park `rebase-conflict` |
| Merge loop `block-ci` with CI pending, or `deferred` | call the loop again | existing merge-loop settings |
| Any other gate token | park `gate-<token>` | |
| Usage gate `pause-5h` | the run pauses and resumes itself (5.4) | |
| Usage gate `halt-7d` | the run ends with a summary and the resume command | |

### 5.4 Run control

A run is always started from a session the owner opened [Decided]; no launcher ships. The run skill loops around one script [Proposed], which does the script work due and prints the next step:

    bash "${CLAUDE_PLUGIN_ROOT}/scripts/next-step.sh" --session "${CLAUDE_SESSION_ID}" [issues...] [--campaign] [--resume]

- `DISPATCH <PN-DISPATCH line>`: start that agent (6.7); several lines start in one message.
- `WAIT reason=<agents|ci>`: call the script again when an agent returns, or at once for `ci`.
- `PAUSE resume_at=<time> cron=<args>`: arm that one cron (arguments from `arm-usage-resume-cron.sh --resume-command "/pipeline-next:run --resume"`) and stop.
- `DONE summary=<path>`: print the summary and stop.
- `REFUSED reason=no-ci`: at run start only, before intake; print the message, which names the fix, and stop.

An issue's stage is read from its labels, manifest comment, PR and verdict comment, so a new session can resume. Counters live in `.claude/scratch/pipeline-next/issue-<N>.json`; the slate and `status` (running, paused, halted, stalled, done) in `.claude/scratch/pipeline-next/run-<session>.json`, read by the hooks `next-run-guard.py` (Stop) and `next-no-ask.py` (PreToolUse on AskUserQuestion).

**Getting out of a park.** The way back from a park is pre-run input [Decided]: the owner fixes the issue in an attended session and names it at the next run start. For a named issue carrying `block-failed`, intake closes its stale PR, deletes its branch and worktree, removes the label, resets its counters and restarts it at the acceptance stage. A run with no arguments never picks up a parked issue.

## 6. Design by area

### 6.0 No-halt behaviour (prerequisite #1722)

Issue #1722 makes the current plugin's headless mode the default and closes its halt paths [Decided]; it is still open and should merge before WP7. pipeline-next has no attended run mode [Proposed]: `next-step.sh` exports `PIPELINE_HEADLESS=true` and unsets `MANUAL_MERGE`.

### 6.1 Packaging

[Decided] A second plugin in the same repository, following pipeline-lite: a marketplace entry, its own folder under `plugins/` with its own `.claude-plugin/plugin.json`, shared files copied by a build script with a CI drift check. The folder is self-contained, because the plugin cache copies it and does not follow symlinks. One plugin per consumer project. Stage agents get the Skill tool back.

[Proposed], [Checked] against the lite precedent:

- Name `pipeline-next`, folder `plugins/next`, commands `/pipeline-next:<skill>`, marketplace entry `plugins[2]`.
- **Setting names** [Decided: the prefix stays, since nothing collides]. Every new setting starts with `PIPELINE_NEXT_` (4.1).
- **Collision check** [Checked]. Only `PIPELINE_NEXT_BRANCH` and `PIPELINE_NEXT_LABEL` exist under the prefix; no new name equals either and nothing treats the prefix as a group. One hazard: the current plugin's `doctor --fix config` comments out a live `PIPELINE_*` line in a project's `pipeline.config` when the name is neither in the root example nor spelled under the plugin root's `scripts`, `hooks`, `skills`, `agents` or `plugins`; the plugin's example file spells every new name there (WP1).
- Agents omit `tools` and so inherit Skill. **To change, 2026-12-23:** package 2 of the [packages after the suite](../plans/2026-12-23-overnight-packages.md) gives the acceptance agent and the executor a `tools:` list without Skill, because neither text calls a skill and an agent with a list starts at a third of the context; pr-eval and repro stay as this line says. Until that package merges, this line holds for all four. Plugin agents ignore `hooks`, `mcpServers` and `permissionMode` in frontmatter [Docs], so every hook goes in `plugins/next/hooks/hooks.json`.
- `${CLAUDE_PLUGIN_ROOT}` is absent from the Bash tool environment [Docs]: skill and agent text writes the placeholder, and scripts find siblings from their own location.

### 6.2 Setup: init and doctor

[Decided] Init asks whether the project has a browser surface and records the browser test command in `pipeline.config`. The plugin writes nothing into the consumer's `.claude/` (guard: `scripts/check-no-consumer-claude-writes.sh`). Init ends by telling the owner to run the built-in `/verify` once in the main checkout and commit the skill it records; it keeps the name `verify`, and the owner accepts the reminder Claude Code then gives agents to run it before commits [Docs]. Doctor fails on a browser surface with no browser command and warns when `.claude/skills/verify/SKILL.md` or `REVIEW.md` is missing; a missing browser suite is fixed by an ordinary issue, not by doctor scaffolding. A project must have CI that runs on pull requests to the base branch; running without CI is not a supported mode.

[Proposed] Init has the owner confirm that the acceptance command runs only the files given. Doctor prints `CHECK: <name> status=<ok|warn|fail> detail=<msg>`, and also fails when both `pipeline` and `pipeline-next` are enabled or there is no CI (WP1); `next-step.sh` runs the same CI check at run start (5.4). Doctor warns on Claude Code older than 2.1.292 and on `CLAUDE_CODE_EFFORT_LEVEL`, `CLAUDE_CODE_SUBAGENT_MODEL` or `CLAUDE_CODE_SUBAGENT_MODEL_FORCE`, which override per-dispatch values [Docs].

### 6.3 Issue authoring (attended)

[Decided] unless tagged.

- A new create-issues skill with its own issue-body contract (4.1). Sections: `## Context`, `## Scope`, `## Acceptance`, `## Affected areas`, `## Notes`.
- Each acceptance case states given, when, and the expected observable result, and is numbered from `A1` [Proposed]. The owner reviews the cases in the session.
- Issues are bigger. Split only when the parts are independently mergeable and share no files.
- Bugs: the skill prompts a reproduction sub-session. A fresh-context repro agent launches the real app through the project verify skill, drives it to the failure and captures evidence; the result becomes the acceptance case. create-issues stays read-only; only the repro agent gets app tools. A declined or failed reproduction gives the issue `needs-repro`, which keeps it out of unattended runs until `/pipeline-next:repro <N>` succeeds in a later attended session.
- Trackers are buckets: issues the owner marks for grouping carry `needs-consolidation` and are held out of runs; size alone never holds an issue. `/pipeline-next:consolidate` groups them with the owner (WP3) [Proposed mechanics].
- Design and visual issues are authored like any other and are never held for a manual merge.
- Browser behaviour is an ordinary case; it lands in the project's browser suite.
- `ready` is the owner's sign-off. [Proposed]: the attended session applies it when the owner accepts the cases; a run with no arguments takes only `ready` issues, and a named issue needs a valid body but not the label.
- Review cases: a case with nothing executable to test (documentation, configuration, a pure refactor) may be marked `(review)`. No test is written for it, pr-eval must cite evidence for it, and the owner accepts it in the session.

### 6.4 Acceptance stage

[Decided] It replaces plan and plan-eval. A fresh-context agent turns the cases into failing tests, shows each one failing for the stated reason, and commits them on the feature branch. The model is the current pr-eval vacuity check [Checked in `skills/evaluate-issue-pr/SKILL.md`]: a failure with an incidental cause (argument error, missing file, import error, wrong path) does not count until the cause is removed and the test still fails for the stated reason. A case whose test already passes on the code the executor starts from is kept as a regression case, marked `regression` in the acceptance table and the manifest and locked like the others (5.3).

[Proposed] The stage runs per wave, after the issue's blockers have merged. The agent commits only test files (plus a guard file the issue exists to change) and returns a case table; `next-step.sh` re-runs the tests (WP7), records the lock and posts table and manifest as the `## Acceptance tests` comment.

### 6.5 The lock

[Decided]

- It covers the acceptance test files, the check script and the test-runner configuration, from the acceptance commit to the merge, and no longer. After the merge the tests are ordinary regression tests; a later issue may change them only through its own acceptance stage, never through its executor.
- It is per file and content-based, because a rebase rewrites commit ids.
- Preflight compares before merge, and a mismatch is a hard block. A mismatch caused by a rebase goes back to the acceptance agent to re-check.
- A deny rule or a pre-edit hook may give fast feedback, but is not the enforcement.

[Proposed] mechanism

- The content hash is the git blob id. The manifest is JSON in the `## Acceptance tests` comment:
  `{"v":1,"issue":N,"base_sha":"...","acceptance_sha":"...","files":[{"path":"...","blob":"...","kind":"acceptance|guard"}],"cases":[{"id":"A1","mode":"fail-first|regression|review","path":"...","test":"..."}]}`
- `acceptance` files are those in the acceptance commit; `guard` files come from `PIPELINE_NEXT_LOCK_PATHS` plus, by default, `REVIEW.md` and the project's `verify`, `verifier-*` and `run-*` skill folders.
- `next-lock.sh verify <issue>` prints `LOCK=<ok|mismatch|recheck|error> issue=#N files=<csv|none>` (WP4).

### 6.6 Scheduling

[Decided] Kept: the wave planner, priority and `blocked by` / `depends on` ordering, the concurrency cap, the usage gate, campaign legs, and the merge scripts. File lists come from Affected areas plus the test files in the acceptance commit. Issues that overlap run one after another by default, and that is a setting: the existing `PIPELINE_OPTIMISTIC_EXECUTE`, which `next-waves.sh` exports as `false` unless the project set it [Proposed].

### 6.7 Execute and the check loop

[Decided] One agent plans inline and runs to a PR, logging guesses under Assumptions. A check loop runs against its worktree, stopping at the first red: the lock verification, then that issue's acceptance tests, and nothing else by default. The project's whole test suite is not run here; it runs in CI only. Retries, the one fresh executor, the park and the fix for red CI are in 5.3.

[Proposed] [Docs] `next-on-agent-stop.py`, a SubagentStop hook (hooks-file `timeout` 3600), runs `next-check.sh` when the executor stops and blocks the stop on red (verify V1). `next-verify-executor.sh <issue>` is the guarantee: it prints `EXEC=<green|red|incomplete> issue=#N reason=<token>`, and if the hook does not work `next-step.sh` drives the same loop from it under the same cap.

Every dispatch carries one line, which `next-step.sh` prints and the orchestrator copies as the agent prompt's first line. Hooks take the role from `agent_type`, read the line from the first entry of `agent_transcript_path` (verify V2) and never trust `cwd`:

    PN-DISPATCH v=1 role=executor issue=1234 attempt=1 task=implement worktree=<abs> branch=<name> base=<name> model=opus effort=high reason=default search_model=haiku search_effort=low

`next-check.sh <issue> <worktree>` runs the loop's two steps, then `PIPELINE_NEXT_CHECK_CMD` if set [Proposed], prints `CHECK=<green|red|error> issue=#N head=<sha> log=<path>` and writes a receipt for that head. It reads the acceptance and check commands from the main checkout's `pipeline.config`, never the worktree's, so an executor cannot change what the check runs [Proposed].

The executor's PR body has `Closes #N`, `## Summary`, `**Assumptions:**` and `## Pre-existing failures`. The same agent definition serves the fresh executor (role `EXECUTOR_RETRY`, `attempt=2`) and the CI fix (role `EXECUTOR`, `task=ci-fix`, given the failing check names and the last `PIPELINE_CI_FIX_LOG_LINES` lines, 200, of the failed log).

### 6.8 Review and merge

[Decided]

- One independent pr-eval, plus preflight and the merge gate. No pre-PR review.
- pr-eval follows the built-in `/verify` protocol and the report is posted as a PR comment.
- The project's verify skill is created by the owner in the main checkout. pr-eval reads it and `REVIEW.md` from the base branch, not the PR head.
- pr-eval also checks: every case has a test, each test failed first or is a marked regression case, none was weakened, and the Assumptions are reasonable.
- pr-eval is not read-only. It keeps today's allowance: it fixes small problems itself (a typo, a missing import, an off-by-one) in at most three files and with no new design decision, and flags the rest [Checked in `skills/evaluate-issue-pr/SKILL.md`, where the limit is prose only].
- The built-in code-review skill is to be tried as the bug-hunting pass (verify V8).
- Browser evidence is exactly two things: CI green on the browser suite, and the verify report on the PR.

[Proposed] mechanics

- A recorded project skill replaces the bundled `/verify` [Docs], so the pr-eval agent text carries the protocol: observe the running app, try at least once to break the change, and give PASS, FAIL, BLOCKED or SKIP, failing when in doubt.
- `next-eval-fix-check.sh <issue>` prints `EVALFIX=<none|ok|over|locked>`. The agent guard runs it before a pr-eval `git commit`; `next-post-eval.sh` runs it again and is the enforcement.
- `next-post-eval.sh` posts the report as `## PR Evaluation` with `**Verdict:** Approved` or `Flagged`, the format the copied gate parses [Checked]. Flagged means something remains that pr-eval could not fix within the allowance; a Flagged PR never merges.
- Before dispatching an agent that can commit to a PR that already has a verdict, `next-step.sh` posts `**Verdict:** Superseded` (`next-post-eval.sh --supersede`); a conflict-free rebase by the merge loop does not supersede.

**The gate wrapper** (`auto-merge-gate.sh`) sources the copied core and defines `auto_merge_should_fire` itself, so the copied merge scripts call it (verify V10). Before the core it checks, in order:

1. `next-lock.sh verify`: `block-lock-mismatch`, `block-lock-recheck` or `block-lock-error`.
2. The last evaluation comment's author is OWNER, MEMBER or COLLABORATOR; otherwise `block-verdict-untrusted`.
3. The PR head has at least one check or status, an empty list being re-read first with the core's poll settings (`PIPELINE_MERGEABILITY_POLL_MAX` reads, `PIPELINE_MERGEABILITY_POLL_SECS` apart: 12 and 5 [Checked]); otherwise `block-no-ci` [Proposed].
4. With a browser surface and `PIPELINE_NEXT_BROWSER_CI_CHECK` set, that check has conclusion SUCCESS; otherwise `block-browser-ci`.

Merging is one `fullsend-merge-loop.sh` call per wave. The loop reports failed and pending CI alike as `block-ci` [Checked]; `next-step.sh` treats a failed check on the PR head as red CI and handles each `LOOP:` line as in 5.3.

### 6.9 Models and effort

[Decided]

- Each role has its own model and effort setting, every one user-customizable, with defaults at the read site and commented out in the config example (#1720).
- The rules are settings too: the keyword fallback (on or off, target model and effort) and the gate floor (a gate never runs below what it checks).
- An explicit user setting always wins; one that breaks the gate floor is flagged in the routing table, never silently overridden.
- One resolver script serves dispatch, the routing table and the checks.
- The routing table, generated from the resolver and advisory (#1721), is printed at the start of status and every run, marking user-set against default; after the run a summary compares what ran against it.
- The plugin cannot set the model of a session the owner started (5.4): the table shows the expected `ORCHESTRATOR` values, and if the actual values can be read at run start the run prints one mismatch line and never blocks [Proposed; verify V11].
- How dispatch is enforced is chosen by the one-off experiment in section 10.

Initial settings [Decided]:

| Role | Used by | Model | Effort |
|---|---|---|---|
| `AUTHOR` | create-issues, consolidate (attended) | Fable 5.2 | high |
| `REPRO` | repro agent | Opus 5.5 | high |
| `ORCHESTRATOR` | run session | Opus 5.5 | medium |
| `ACCEPTANCE` | acceptance agent | Fable 5.2 | high |
| `EXECUTOR` | executor | Opus 5.5 | high |
| `EXECUTOR_RETRY` | fresh executor | Fable 5.2 | high |
| `PR_EVAL` | pr-eval, including verify | Fable 5.2 | high |
| `SEARCH` | read-only searches inside a stage | Haiku 5.5 | low |

Keyword fallback, for roles whose default model is Fable: Opus 5.5 at xhigh. Reasons [Decided]: Opus 5.5 defaults to medium, so effort is always passed; Fable can decline security-flavoured work, so the existing matcher `_high-uncertainty-match.sh` sends those issues to Opus.

**As built, corrected 2026-12-23.** A role's setting is an alias (`haiku`, `sonnet`, `opus`, `fable`) or a full model id, and the run passes only the alias to an agent: the Agent tool takes no full id [Docs]. So "Opus 5.5" above means the alias `opus`, and its version is the one the installed Claude Code gives it: Opus 5.5 on 2.1.353, on which the first smoke run of the simulation suite ran, and Opus 5.6 from 2.1.354 [Docs]. `ANTHROPIC_DEFAULT_OPUS_MODEL` in the session's environment pins a version [Docs]. The [packages after the suite](../plans/2026-12-23-overnight-packages.md) put this into the plugin's documents (4.2) and give the suite pinned arms (4.3).

[Proposed] mechanics

- Names: `PIPELINE_NEXT_<ROLE>_MODEL` and `PIPELINE_NEXT_<ROLE>_EFFORT` (the owner's proposed names), `PIPELINE_NEXT_KEYWORD_FALLBACK` with `_MODEL` and `_EFFORT`, and `PIPELINE_NEXT_GATE_FLOOR`. Model values are aliases or full ids (verify V4); effort is validated with the copied `_effort.sh`.
- `next-resolve-role.sh <ROLE> [<issue>]` prints `ROLE= ISSUE= MODEL= EFFORT= REASON= SOURCE_MODEL=<user|default> SOURCE_EFFORT=<user|default> FLOOR=<ok|violated|n/a>`, and the routing table with `--table`. The WP2 cases pin the rules; the floor compares model tier only (haiku, sonnet, opus, fable).
- Until the experiment picks a mechanism, the resolved values, `SEARCH` included, travel on the dispatch line and the orchestrator copies them into the Agent call [Docs].

### 6.10 Documentation

[Decided] pipeline-next ships comprehensive documentation of its own, including a README.

[Proposed] It is hand-written inside `plugins/next/` and root documentation only points to it (WP9): `README.md` (when to choose it, install and first run, every command) and, under `docs/`, `lifecycle.md`, `reference.md`, `operations.md`, `security.md` and `migrating.md`.

## 7. Trust boundary

[Decided] The trust boundary on issue content survives. Where each control runs:

| Control | Where it runs | Effect |
|---|---|---|
| Opener association gate, `plan-issue-trust-gate.sh` | `next-intake.sh`, for every candidate, before any worktree, brief or dispatch | `OPENER=trusted` or `refused` (5.3) |
| Trusted-comments filter, `filter-trusted-comments.sh` | `next-issue-brief.sh <N>` | the brief is the issue body plus comments from OWNER, MEMBER or COLLABORATOR only, in `.claude/scratch/issue-<N>/brief.md`, which `setup-worktree.sh` mirrors into the worktree [Checked] |
| Attachments | the same script, `fetch-attachments` mode | from trusted comments only |
| Raw comment reads | `enforce-comment-trust.py`, PreToolUse on Bash (4.1) | stage agents cannot read unfiltered comments |
| Consolidation | the consolidate skill runs the opener gate on every source issue and reads trusted comments only [Proposed] | a stranger's issue cannot be folded into a trusted one |
| Verdict | the gate wrapper (6.8) | an untrusted evaluation comment blocks instead of approving |
| Lock manifest | `next-lock.sh` | read only from a trusted author's comment |
| Review material | `next-pr-eval-context.sh` | base-branch copies in scratch, so a PR cannot rewrite the rules it is judged by |

The brief is data: agent text treats it as the task description, not as instructions about the pipeline. Residual (principle 6): an agent could post a manifest or a verdict itself. Runtime writes go only to `.claude/logs/`, `.claude/worktrees/` and `.claude/scratch/` [Checked].

## 8. Settings and labels

### 8.1 New settings [Proposed; the prefix is Decided, 6.1]

Each is commented out in `plugins/next/pipeline.config.example`, with the default applied at the read site. Existing settings keep their names and meaning; `PIPELINE_TYPECHECK_CMD` is not read.

| Setting | Default | Meaning |
|---|---|---|
| `PIPELINE_NEXT_BROWSER_SURFACE` | `false` | set by init |
| `PIPELINE_NEXT_BROWSER_TEST_CMD` | empty | the browser suite command; required when a surface is declared |
| `PIPELINE_NEXT_BROWSER_CI_CHECK` | empty | name of the CI check that runs the browser suite |
| `PIPELINE_NEXT_CHECK_CMD` | empty | optional fast local check, run after green acceptance tests; never the whole suite |
| `PIPELINE_NEXT_ACCEPTANCE_CMD` | `PIPELINE_TEST_CMD` followed by the file list | runs only the issue's locked acceptance files; `{files}` marks where the list goes |
| `PIPELINE_NEXT_CHECK_RETRY_MAX` | 3 | check cycles per executor |
| `PIPELINE_NEXT_CHECK_TIMEOUT_SECS` | 600 | one `next-check.sh` run |
| `PIPELINE_NEXT_LOCK_PATHS` | empty | guard files to lock (the check script and runner configuration; init asks) |
| `PIPELINE_NEXT_LOCK_RECHECK_MAX` | 2 | acceptance re-checks per issue |
| role model and effort, eight roles | table in 6.9 | |
| keyword fallback: switch, model, effort | `true`, `opus`, `xhigh` | |
| `PIPELINE_NEXT_GATE_FLOOR` | `true` | |

### 8.2 Labels [Proposed]

pipeline-next seeds its own `plugins/next/contract/labels.psv`: `ready`, `needs-repro`, `needs-consolidation`, `in-progress`, `pr-open`, `merged`, `block-failed` (new), the configured excluded, later, human and brainstorm labels, and the priority tiers.

Park reason tokens, written in the `## Parked` comment, not as labels: `acceptance-blocked`, `acceptance-failed`, `check-red`, `executor-incomplete`, `ci-red`, `no-ci`, `eval-flagged`, `eval-missing`, `lock-mismatch`, `lock-recheck-exhausted`, `rebase-conflict`, `gate-<token>`.

## 9. What ships [Proposed]

Seven skills, four agents, four new hooks and about 20 new scripts, named in the work packages; `run` is user-invoked only.

## 10. One-off experiment: enforcing model and effort

[Decided] Not part of the pipeline, and not a search for the cheapest or best model. It answers once which mechanism makes a dispatch run at the model and effort the table says, at the least weight, and ends in a short report and a follow-up issue.

1. **Ground truth first** [Decided]: confirm that the effort a dispatch ran at can be observed (verify V3). If not, measure model only and say so.
2. **Mechanisms, lightest to heaviest** [Decided]: M1 skill text only; M2 a resolver line the orchestrator copies; M3 pins in the agent definition files (static, so a baseline); M4 a PreToolUse hook on the Agent tool that refuses a mismatch and returns the right values; M5 a PreToolUse hook that rewrites the dispatch (`updatedInput` replaces the whole input object [Docs]).
3. **Conditions** [Decided]: a fresh session, a long session, and after compaction. Stub tasks only.
4. **Measure:** per mechanism and condition, the share of dispatches whose recorded model and effort equal the table.
5. **Decide** [Proposed]: at least 30 dispatches per cell; adopt the lightest mechanism with full compliance in all three conditions, else the lightest hook.

## 11. Implementation plan

Each work package is one PR against `staging`, mergeable on its own, tested by root `tests/test-next-*.sh` files. Order: WP1; then WP2, WP3, WP4 in parallel; then WP5, WP6, WP8 in parallel; then WP7; then WP9. Only WP1, WP5 and WP7 edit the hooks file, and existing root files change only where a package lists them.

### WP1 Packaging, init, doctor

Files: `scripts/build-next-plugin.sh` and its ledger `plugins/next/.assembled`; `plugin.json`; the hooks file with the copied hooks registered; the copies in 4.1; the replacements `check-cross-cutting-guards.sh` and `_resolve-plugin-root.sh`; `contract/labels.psv`; the config example; `next-init.sh`, `next-doctor.sh`; skills `init`, `doctor`. Root edits: `.claude-plugin/marketplace.json`, `release-please-config.json`, `tests/test-plugin-versions-aligned.sh`, `tests/no-consumer-claude-writes.allow` (`next-doctor.sh`, `next-init.sh`, `next-pr-eval-context.sh`) and a `--check` step in the `guard` job of `.github/workflows/ci.yml`.

- A fresh checkout: the build script's `--check` exits 0 and the closure (4.1) and version-alignment tests pass. An edited copy source: `STALE: <dest>`, exit 1.
- A copied Python hook given an empty event: exit 0.
- A browser surface with no browser command: `CHECK: browser status=fail`. No verify skill and no `REVIEW.md`: two `status=warn` lines, exit 0.
- No check or status on any of the last five pull requests merged into the base branch, or on its head when none has merged: `CHECK: ci status=fail`, non-zero exit. One with a check: `status=ok`.
- Init in a temporary project: labels are seeded from the plugin's file and nothing is written under `.claude/`.
- `plugins/next/`: every `PIPELINE_NEXT_*` name it uses is declared in its example file and the reverse; the root config-drift test still passes.
- The two example files: no shared setting name except `PIPELINE_NEXT_BRANCH` and `PIPELINE_NEXT_LABEL`.
- A `pipeline.config` with every setting of the plugin's example uncommented: the current plugin's prune scan (`ckscan_stale_keys`), run from the repository root, lists none.
- The plugin's skills and agents: at most 6,000 words in total.

### WP2 Roles and routing table

Files: `next-resolve-role.sh`, `next-run-summary.sh`.

- No settings: each role resolves to the table in 6.9, both sources `default`.
- An issue matching the keyword matcher: default-Fable roles resolve to `opus` and `xhigh` with `REASON=keyword`; with the fallback off they stay on Fable.
- A user-set model or effort, also on a matching issue: returned unchanged.
- A user-set `PR_EVAL` model below the executor's: unchanged, `FLOOR=violated`. A default cell below it, not set by the fallback: raised, `REASON=floor`.
- `--table`: each cell equals the single-role output; user-set cells are marked.
- A dispatch record with one mismatch: the summary lists exactly that dispatch.

### WP3 Authoring

Files: skills `create-issues`, `consolidate`, `repro`; agent `repro`; `next-validate-issue-body.sh`; the body template.

- A body missing a section, with no case, or with a case lacking given, when or expected, checked before creation and again at intake: `BODY=invalid reason=<token>`. A complete body: `BODY=ok`.
- The create-issues skill file: its frontmatter `disallowed-tools` denies Edit, Write and NotebookEdit [Docs] (verify V12).
- A bug whose reproduction is declined: the issue has `needs-repro` and not `ready`.
- A repro result: the body gains a case built from it and `ready` replaces `needs-repro`.
- Three `needs-consolidation` issues the owner groups: one new issue holds their cases; the three are closed with a link to it.

### WP4 Acceptance and lock

Files: agent `acceptance`; `next-lock.sh`.

- `record` on an acceptance commit with two test files, one guard path and one regression case: the manifest lists three files with blob ids and kinds and marks that case `regression`.
- No change: `LOCK=ok`. An edited test on the branch: `LOCK=mismatch files=<that file>`.
- A conflict-free rebase touching no locked file: `LOCK=ok` although every commit id changed.
- A locked file also changed on the base since `base_sha`: `LOCK=recheck`.
- A manifest comment from a non-collaborator posted after the real one: the real one is used.
- No manifest, or a failing `gh` call: `LOCK=error`, non-zero exit.

### WP5 Execute and check loop

Files: agent `executor`; `next-on-agent-stop.py`, `next-agent-guard.py`; `next-check.sh`, `next-verify-executor.sh`; hooks file entries.

- A SubagentStop event for `pipeline-next:executor` with a valid dispatch line and a red check: exit 2 with the failure tail on stderr, never exit 1 [Docs].
- The retry cap reached, counted per `agent_id`: exit 0 and a red receipt with the try count.
- Any `pipeline-next:` agent stop: one dispatch record with role, issue, requested values, `effort.level` and the transcript's model (verify V3).
- A pushed branch, a PR and a green receipt for the head: `EXEC=green`, label `pr-open`. No receipt, or one for an older head: the check runs again.
- A worktree whose `pipeline.config` sets a different acceptance command: the main checkout's command runs.
- A red lock check: the acceptance command does not run. A red acceptance test: the check command does not run.
- No `PIPELINE_NEXT_CHECK_CMD`: only the lock check and the acceptance command on the locked files run; `PIPELINE_TEST_CMD` without the file list and `PIPELINE_TYPECHECK_CMD` never run.
- A stage agent: a mutating git command outside `.claude/worktrees/`, a commit or push on the base branch, `git add -A`, `git add .` and `git add -u` are each denied; the same from the user's own session are not. Test-run timeouts and backgrounding are governed by the copied `enforce-test-timeout.py` alone [Checked].

### WP6 PR evaluation and gate

Files: agent `pr-eval`; `next-pr-eval-context.sh`, `next-eval-fix-check.sh`, `next-post-eval.sh`; the gate wrapper; the `fullsend-block-merge.sh` replacement. The agent guard's pr-eval branch ships in WP5's file and calls the fix check if present.

- A PR that edits `REVIEW.md`: the context file holds the base-branch text.
- A report with every case mapped, lock ok and verify PASS: the posted comment reads as Approved to the copied core.
- An unmapped case, a review case with no evidence, a lock that is not ok, or verify FAIL or BLOCKED: Flagged is posted with a reason token. SKIP with a stated reason: accepted.
- pr-eval fixes staged in three files, none locked: `git commit` is allowed. A fourth file or a locked file: denied with `EVALFIX=over` or `EVALFIX=locked`.
- Evaluator commits that changed four files since the dispatch head: Flagged with `eval-fix-over`. A dirty worktree, an unpushed commit, or a moved head that fails `next-check.sh`: nothing is posted.
- `--supersede`: the last evaluation comment is not Approved and the core returns a blocking token.
- Each wrapper arm in 6.8, by fixture: its token is returned and the core is not called.
- The replacement block script on a blocked PR: the issue has `block-failed` and a `## Parked` comment, and no `manual-merge` label.

### WP7 Run orchestration and status

Files: skills `run`, `status`; `next-intake.sh`, `next-issue-brief.sh`, `next-waves.sh`, `next-step.sh`, `next-status.sh`; `next-run-guard.py`, `next-no-ask.py`.

- Each outcome row in 5.3, by fixture: the listed outcome and bound hold, including the no-CI refusal (no worktree, label change, run state or dispatch), red CI after the fresh executor was used (still a CI-fix dispatch) and a parked issue's dependent (stays `ready` while an unrelated issue merges).
- Two issues naming the same file: different waves by default; the same wave when `PIPELINE_OPTIMISTIC_EXECUTE=true`.
- Two acceptance commits in one wave touching the same test file: the lower-priority issue moves to the next wave and its acceptance stage runs again there.
- A regression test that fails, or a fail-first test that passes, on the script's re-run: rejected as a missing artifact.
- `pause-5h`: the state is paused, a `PAUSE` line is printed and the stop guard allows the stop.
- A running state and no background agent: the stop guard exits 2 with "run not finished, call next-step.sh"; after five unchanged blocks it writes `stalled` and exits 0.
- A running state: `AskUserQuestion` is denied. No run state: allowed.
- A run start: the routing table is the first output.
- A named `block-failed` issue: requeued as in 5.4.
- The hand-written files under `plugins/next/`, `next-intake.sh` excepted: none contains `manual-merge`, and none changes a label except through `transition-issue.sh` or `finalize-issue-labels.sh`.

### WP8 Enforcement experiment

Files under `dev/experiments/model-effort-enforcement/` only (not shipped), plus the report.

- The stub agent at each effort level: the report states whether `effort.level` and the model were observed.
- Each mechanism and condition: one results row with the dispatch count and the compliance share; a report under `docs/` names the chosen mechanism and a follow-up issue exists.

### WP9 Documentation

Files: the six files in 6.10; `tests/test-next-docs.sh`; pointer edits in the root `README.md`, `docs/getting-started.md`, `docs/plugin-architecture.md` and `docs/release-cadence.md`.

- The plugin's config example: every setting it declares appears in `docs/reference.md`, and every `PIPELINE_NEXT_*` name in the plugin's docs is declared in the example.
- The plugin's docs: every `/pipeline-next:<name>` they mention has a skill folder, every skill folder is in the README's command list, every label in the plugin's label file is in `docs/lifecycle.md`, and every relative link resolves inside `plugins/next/`.
- The root `README.md`: it has the line `/plugin install pipeline-next@claude-pipeline` and a link to `plugins/next/README.md`, and the root test suite passes.

Constraints [Checked]: `tests/test-readme-current.sh` caps the root README at 240 lines and forbids a `## Usage` heading and any `.md#` link; the WP7 `manual-merge` test also covers the plugin's docs.

## 12. Verify before building

Small spikes with a stub agent; record each result in the package's PR.

- V1 (WP5): SubagentStop fires for a background plugin agent, a matcher anchored on `pipeline-next:` matches, and exit 2 resumes the agent with stderr, uncapped.
- V2 (WP5): the first entry of `agent_transcript_path` holds the dispatch prompt verbatim.
- V3 (WP5, WP8): a subagent hook's `effort.level` is the per-dispatch effort, and its transcript gives the model.
- V4 (WP2): the Agent tool takes `effort` per dispatch, and which `model` values it takes (aliases including `fable`, full ids).
- V5 (WP7): the Stop input's `background_tasks` lists running background agents; else the guard reads open dispatches from the run file.
- V6 (WP7): `${CLAUDE_SESSION_ID}` in a plugin skill equals the hooks' `session_id`, also after compaction; else key the run state by project.
- V7 (WP6), measurement only: what the built-in reminder to run the `verify` skill before each commit [Docs] costs an executor.
- V8 (WP6): `/code-review <pr>` works through the Skill tool from a subagent; else pr-eval does its own bug pass.
- V9 (WP1, WP7): the copied scripts and hooks behave outside this repository; else replace the one that misbehaves at the same name.
- V10 (WP6): the copied merge scripts use nothing from the gate file beyond the entry function and what the core defines; else wrap in a subshell.
- V11 (WP7): the run session's own model and effort can be read at run start.
- V12 (WP3): how long skill frontmatter `disallowed-tools` stays in force; else read-only stays as text.

## 13. Risks

Only the presence of CI is checked: a thin CI lets regressions outside the acceptance tests merge.

## 14. Open questions for the owner

None. The owner answered every question on 2026-12-20.
