# pipeline-next: acceptance-first unattended pipeline

**Date:** 2026-12-20. **Status:** draft for implementation (drafted by one agent, checked and edited by a second).
**Baseline:** `rjskene/pipeline`, branch `staging` at `9f9cbfc` (plugin 0.26.0; 87 commits ahead of `main`, 0 behind). Work is cut from `staging`.

Tags used below:

- **[Decided]** an owner decision. Change it only with the owner.
- **[Proposed]** not an owner decision. The implementer may adjust it and must say so in the PR.
- **[Checked]** read in the repository at the baseline commit.
- **[Docs]** stated in the Claude Code documentation; not run here.
- **verify (Vn)** not confirmed anywhere; run the spike in section 12 first.

## 1. Summary

pipeline-next is a second plugin in the same repository. An issue carries acceptance cases that the owner reviewed when the issue was written. In a run, one agent turns the cases into failing tests and commits them, the test files are locked, one executor implements until the tests and the project's checks pass, one independent evaluator checks the result against the running app, and the PR merges when everything is green. Nothing asks a question after the run starts and nothing waits for a manual merge.

It replaces classify, plan, plan evaluation and the debug-first gate with the acceptance stage. It keeps the worktree, label, trust, scheduling, usage and merge scripts by copying them. The current plugin is not changed.

Size target [Proposed]: 7 skills, 4 agents, 4 new hooks and about 20 new scripts. The current plugin has 18 skill folders, 14 hook files and 123 scripts [Checked].

## 2. Goals and non-goals

Goals [Decided]

- A run completes unattended, through to merge. Everything that passes merges on green.
- Human input happens before the run only, in the attended authoring session.
- Bigger issues, grouped work, acceptance tests first, far less planning and evaluation.
- Lighter than the current harness: hooks, scripts and CI instead of prose; Claude Code built-ins for generic skill.
- The owner judges it by use on one project. There is no cutover rule and no calibration requirement.

Non-goals

- Changing the current plugin, or running both plugins in one project [Decided].
- Pixel-snapshot tests, a container requirement, per-path routing, screenshot handling [Decided].
- A way for the executor to challenge a test [Decided].
- Tuning models for cost or quality. The experiment in section 10 is about enforcement only [Decided].
- Routing to the next-major branch [Proposed]. The copied scripts still read `PIPELINE_NEXT_BRANCH` and `PIPELINE_NEXT_LABEL` with their existing meaning; intake holds any issue carrying that label rather than half-supporting it.

## 3. Principles

1. **No manual merges** [Decided]. pipeline-next never creates, applies or documents the `manual-merge` label and has no flag that holds a merge. The only thing that may wait for the owner is a failed issue with nothing mergeable.
2. **No questions after the run starts** [Decided]. A gap in the requirement is resolved by the conservative reading, recorded under Assumptions in the PR body.
3. **Mechanism over prose** [Decided]. If a rule matters, a hook, a script or CI enforces it. Skill and agent text stays short.
4. **Built-ins first** [Decided]. Verification, code review and app launching use Claude Code's own skills where they exist.
5. **Pass or fail** [Decided]. The executor cannot change, skip or dispute a locked test. If it believes a test is wrong it says so in its failure report. Nothing acts on that.
6. **Honest threat model** [Decided]. Every agent runs under the same GitHub identity. The lock and the gates stop shortcuts and mistakes, not an adversary with the same credentials.
7. **Every loop is bounded and every failure has an outcome** [Proposed]. Section 5.3 lists them. A state with no listed outcome is a bug in this document.
8. **Scripts print one token line** [Proposed], as the current scripts do, so the orchestrator copies results instead of interpreting them.

## 4. Reused, replaced, dropped

### 4.1 Copied unchanged

A build script copies these from the repository root into `plugins/next/`, and CI fails when a copy is stale (section 6.1). Paths are under `scripts/` unless they start with `hooks/`.

| Area | Files |
|---|---|
| Worktree | `setup-worktree.sh`, `cleanup-worktree.sh`, `hooks/enforce-base-branch.py` |
| Labels | `transition-issue.sh`, `finalize-issue-labels.sh` |
| Trust | `plan-issue-trust-gate.sh`, `refuse-untrusted-opener.sh`, `filter-trusted-comments.sh`, `fetch-issue-attachments.sh`, `hooks/enforce-comment-trust.py` |
| Scheduling | `plan-waves.sh`, `_extract-body-paths.sh`, `select-plan-comment.sh`, `plan-campaign.sh` |
| Usage | `usage-gate.sh`, `arm-usage-resume-cron.sh` |
| Preflight | `pr-eval-preflight.sh`, `check-branch-cruft.sh` |
| Merge | `auto-merge-gate.sh` (copied as `_auto-merge-gate-core.sh`), `fullsend-merge-loop.sh`, `fullsend-merge-green.sh`, `fullsend-merge-rebase.sh`, `evaluate-issue-pr-rebase-check.sh`, `detect-merge-overlap.sh`, `_fullsend-resolve-pr.sh`, `check-conventional-title.sh`, `check-capability-refusal.sh` |
| Models | `_high-uncertainty-match.sh`, `_effort.sh` |
| Other hooks | `hooks/check-ci-skip-markers.py`, `hooks/enforce-test-timeout.py`, `hooks/permission-bridge.py`, and the modules they import: `hooks/subagent_log_utils.py`, `hooks/command_mask.py`, `hooks/_pipeline_config.py`, `hooks/_deny_log.py` |
| Helpers | `_logging.sh`, `_resolve-config.sh`, `_helper-parallel.sh`, `lib/repo-contract-setup.sh` |

Notes [Checked]:

- The list is a starting point; a closure test is the authority. Its rule: any `*.sh` or `*.py` name that appears in a copied file and exists under the root `scripts/` or `hooks/` must also exist in `plugins/next/`, or be on a short exemption list with a reason. Following only `$SELF_DIR/...` references is not enough: `fullsend-merge-rebase.sh` names `evaluate-issue-pr-rebase-check.sh` through a variable.
- Every copied Python hook imports `subagent_log_utils`. Without it the hook dies with an import error, which Claude Code treats as a non-blocking hook failure [Docs], so the guard silently stops guarding.
- One exemption is known: `fullsend-merge-green.sh` references `rewrite-eval-screenshot-urls.sh`, used only when `PIPELINE_SCREENSHOT_REWRITE_ENABLED` is true. `next-step.sh` exports it as `false`.
- `plan-waves.sh` reads priority labels, `blocked by` and `depends on #N` lines, and file paths from the issue body when no plan comment exists. `plan-campaign.sh` treats an issue with no path label as class B, so the leg size is the existing `PIPELINE_CAMPAIGN_MAX_BC` (default 2).
- `enforce-comment-trust.py` is registered today only in the repository's own `.claude/settings.json`, not in the plugin manifest. pipeline-next registers it in its hooks file (verify V9).
- `arm-usage-resume-cron.sh` is marked dogfood-only but takes a generic `--resume-command`. Copying it is [Proposed].

### 4.2 Replaced at the same name

Copied callers find these by name, so pipeline-next ships its own file under the same name:

- `auto-merge-gate.sh`: a wrapper around the copied core (section 6.8).
- `fullsend-block-merge.sh`: the current one tells the owner to merge by hand and applies `manual-merge` [Checked]. The replacement parks the issue.
- `check-cross-cutting-guards.sh`: the current one runs this repository's own lint and test files. Copied as is, every sub-guard fails in a consumer project and preflight blocks every PR with `REASON=guards` [Checked]. The replacement exits 0; preflight runs `check-branch-cruft.sh` separately.
- `_resolve-plugin-root.sh`, only if the closure test shows a copied script needs it. The current one hardcodes the `pipeline` cache path [Checked].

### 4.3 Not ported

[Decided]: classify, plan, plan-eval, the debug-first gate; paths and per-path caps; browser-check steps and the `needs-browser` label; the screenshot attach and URL-rewrite scripts and mock-web-eval; pixel-snapshot tests.

[Proposed]: `fullsend-dispatch-specs.sh`, `resolve-stage-model.sh`, `resolve-execute-dispatch.sh`, `check-ci-fix-loop.sh`, `verify-execute-completion.sh`, `retarget-pr.sh`, `doctor.sh`, `init.sh`, the logging and cost hooks, and `enforce-ci-wait.py` (it activates only for `/pipeline:fullsend` [Checked]).

### 4.4 Incident rules become mechanisms

[Decided]: rules learned from incidents are kept, as hooks or scripts, not as prose.

| Rule today | Mechanism in pipeline-next |
|---|---|
| Anchor git to the worktree; assert the branch before commit | `next-agent-guard.py` (PreToolUse on Bash, stage agents only): a mutating git command must resolve to a directory under `.claude/worktrees/`; commit and push are denied on the base branch |
| Never `git add -A` | same hook denies `git add -A`, `git add .` and `git add -u` |
| Never background a test run | same hook denies a backgrounded check or test command; the copied `enforce-test-timeout.py` requires the long timeout |
| Narrating a wait is failure | executor: the check on stop (6.7); orchestrator: `next-run-guard.py` (5.4) |
| Wait for CI properly | stage agents never wait for CI; `next-step.sh` and the merge loop do |
| PR targets the right base; no CI-skip markers; no raw comment reads | the copied hooks |
| Do not ask the user | `next-no-ask.py` (5.4) |
| Project-specific guards | belong in the project's check command, not in the plugin |

The owner's list ended with "etc.". WP7 includes one pass over the current skills' incident rules; each is mapped to a mechanism or named in the PR as dropped, with the reason [Proposed].

## 5. Flow

### 5.1 Roles

The owner (before the run only); the attended authoring session; the run orchestrator (the session running `/pipeline-next:run`, which loops over one script and dispatches agents); the acceptance agent; the executor and at most one fresh replacement; pr-eval; and scripts, hooks and CI, which hold regardless of what an agent says.

### 5.2 Stages

| # | Stage | Done by | Result |
|---|---|---|---|
| 0 | Authoring | owner with create-issues | issue with an Acceptance section; label `ready` |
| 1 | Intake | `next-intake.sh` | the slate; held and refused issues listed with the reason |
| 2 | Wave plan | `next-waves.sh` (calls `plan-waves.sh`) | waves and legs |
| 3 | Acceptance | acceptance agent, then `next-lock.sh record` | acceptance commit on the feature branch; `## Acceptance tests` comment with the lock manifest |
| 4 | Execute | executor, with the check loop | pushed branch and PR |
| 5 | Completion check | `next-verify-executor.sh` | `EXEC=` line; label `pr-open` |
| 6 | Preflight | `pr-eval-preflight.sh`, `next-lock.sh verify` | `PREFLIGHT=` line |
| 7 | Evaluate | pr-eval, then `next-post-eval.sh` | `## PR Evaluation` comment, verdict Approved or Flagged |
| 8 | Merge | `fullsend-merge-loop.sh` through the gate wrapper | merged; label `merged`; issue closed |

Labels move `ready`, `in-progress`, `pr-open`, `merged`, or to `block-failed` from any state, always through `transition-issue.sh` [Decided: transitions through a script].

### 5.3 Outcomes

"Park" means: `block-failed` on the issue, one `## Parked` comment (reason token, what was tried, the last failure tail, the executor's own note if any), the PR left open and unmerged. Issues that depend on a parked issue are found with `plan-campaign.sh closure`, skipped and left `ready`; the rest of the slate carries on [Decided: scoped halt].

| Event | Outcome | Bound |
|---|---|---|
| Opener not trusted | existing refusal comment and human label; not in the slate | none |
| Held label, legacy `manual-merge` label, next-major label, or a body that fails the validator | skipped and listed with the reason; no label change | none |
| An agent returns without its artifact (no acceptance commit, no PR, no verdict; includes a model refusal) | one re-dispatch of the same role on the keyword-fallback model [Proposed] | then park `acceptance-failed`, `executor-incomplete` or `eval-missing` |
| A case cannot be shown failing for its stated reason | park `acceptance-blocked` | no retry |
| Check red inside the executor | failure tail goes back to the same executor [Decided] | `PIPELINE_NEXT_CHECK_RETRY_MAX` |
| Still red, first executor | one fresh executor on the same branch with the failure report [Decided] | once per issue |
| Still red, fresh executor | park `check-red` [Decided] | |
| Locked file changed, seen in the check loop | red check that tells the executor to restore the file | counts as a check retry |
| `LOCK=mismatch` at preflight or merge | park `lock-mismatch` | no retry |
| `LOCK=recheck` | acceptance agent re-checks; the script re-records [Decided] | `PIPELINE_NEXT_LOCK_RECHECK_MAX`, then park `lock-recheck-exhausted` |
| CI red on the PR | fresh executor if not yet used, else park `ci-red` [Proposed] | |
| Verdict Flagged | fresh executor if not yet used, else park `eval-flagged` [Proposed] | |
| Merge loop `needs-fix` (rebase conflict or dirty worktree) | rebase-fix dispatch of the executor role; it does not use the fresh-executor life; the verdict is superseded first and pr-eval runs again after [Proposed] | existing `PIPELINE_REBASE_FIX_MAX` (3), then park `rebase-conflict` |
| Merge loop `block-ci` while CI is pending, or `deferred` | call the loop again | existing merge-loop settings |
| Any other gate token | park `gate-<token>` | |
| Usage gate `pause-5h` | the run pauses and resumes itself (5.4) | |
| Usage gate `halt-7d` | the run ends with a summary and the resume command | |

### 5.4 Run control

The run skill is a loop around one script [Proposed]:

    bash "${CLAUDE_PLUGIN_ROOT}/scripts/next-step.sh" --session "${CLAUDE_SESSION_ID}" [issues...] [--campaign] [--resume]

`next-step.sh` does every piece of script work that is due (intake, waves, worktrees, lock, completion check, preflight, posting, merge loop, label moves, usage gate) and prints what the orchestrator must do next:

- `DISPATCH <PN-DISPATCH line>`: start that agent (6.7). Several lines: start them in one message.
- `WAIT reason=<agents|ci>`: call the script again when an agent returns, or at once for `ci` (the script blocks up to the merge loop's wall budget, so the skill calls it with the Bash tool's maximum timeout).
- `PAUSE resume_at=<time> cron=<args>`: usage pause.
- `DONE summary=<path>`: print the summary and stop.

**State.** Labels, the manifest comment, the PR and the verdict comment say which stage an issue is in, so a new session can resume a run. Counters (executor attempts, lock re-checks, re-dispatches) live in `.claude/scratch/pipeline-next/issue-<N>.json`. If that file is lost the counters restart; the cost is at most one extra retry.

**Staying alive.** `next-run-guard.py` is a Stop hook. `next-step.sh` writes `.claude/scratch/pipeline-next/run-<session>.json` with the slate and `status` (running, paused, halted, stalled, done). The hook reads the file for its `session_id` [Docs: hooks receive it; verify V6]. No file, or any status but running: allow the stop. Running, and the hook input's `background_tasks` shows a running agent: allow, because the session is woken when the agent returns (verify V5). Otherwise block with "run not finished, call next-step.sh". After five blocks in a row with no change in the state file it writes `stalled` and allows the stop. Claude Code itself stops honouring Stop blocks after eight in a row without a tool call [Docs].

**Questions.** `next-no-ask.py` denies `AskUserQuestion` while the session's run state is running, with the reason "take the conservative reading and record it under Assumptions". Subagents do not have that tool at all [Docs], so no agent-side block is needed.

**Usage pause.** The copied `usage-gate.sh` prints a decision (`proceed`, `pause-5h`, `halt-7d`, `skip`) and a `resume_at` [Checked]. `next-step.sh` calls it before each wave and each dispatch batch.

- `pause-5h` in an interactive session: the script sets `paused` and prints the `CronCreate` arguments from `arm-usage-resume-cron.sh --resume-command "/pipeline-next:run --resume"`. The orchestrator arms that one recurring cron and stops. The cron re-enters the run; the first pass that may proceed removes it. This is the current plugin's mechanism [Checked].
- `pause-5h` under the launcher (section 9): the session ends; the launcher sleeps until `resume_at` and starts a new session with `--resume`, which continues the slate in the latest run file.
- `halt-7d`: the run ends with the summary and the resume command. Nothing is scheduled. This is an account limit, not a gate.

**Getting out of a park.** A parked issue waits for the owner [Decided]. The way back is pre-run input [Proposed]: the owner fixes the issue in an attended session and names it at the next run start. For a named issue carrying `block-failed`, intake closes its stale PR, deletes its branch and worktree, removes the label and restarts it at the acceptance stage. A run with no arguments never picks up a parked issue.

## 6. Design by area

### 6.0 No-halt behaviour (prerequisite #1722)

Issue #1722 makes the current plugin's headless mode the default and closes its halt paths [Decided]. It is still open, and the current Stop guard activates only for `/pipeline:fullsend` [Checked], so pipeline-next cannot lean on it. pipeline-next therefore has no attended run mode [Proposed]: a run is always no-halt, enforced by the two hooks in 5.4 and the check loop in 6.7. `next-step.sh` exports `PIPELINE_HEADLESS=true` and unsets `MANUAL_MERGE` so the copied scripts take their script-decided branches. #1722 should merge before WP7 so the copies are taken after its changes; it does not block WP1 to WP6.

Requirement gaps take the conservative reading, one line each under `**Assumptions:**` in the PR body [Decided]. pr-eval judges whether they were reasonable. A destructive reading is never the default [Proposed].

### 6.1 Packaging

[Decided] A second plugin in the same repository, following pipeline-lite: a marketplace entry, its own folder under `plugins/` with its own `.claude-plugin/plugin.json`, shared files copied by a build script with a CI drift check. The folder is self-contained, because the plugin cache copies it and does not follow symlinks. One plugin per consumer project. Stage agents get the Skill tool back.

[Proposed] details, each [Checked] against the lite precedent:

- Name `pipeline-next`, folder `plugins/next`, commands `/pipeline-next:<skill>`, marketplace entry `plugins[2]` with source `./plugins/next`.
- `scripts/build-next-plugin.sh` at the root, with its own list and its own ledger `plugins/next/.assembled`; copy mode only. `--check` prints `STALE: <dest>` and exits 1. One added step in the CI `guard` job.
- `release-please-config.json` gains `$.plugins[2].version` and the new `plugin.json`. `tests/test-plugin-versions-aligned.sh` hard-codes its list of version locations and needs the new file added.
- `tests/no-consumer-claude-writes.allow` gains whole-file entries for `next-doctor.sh`, `next-init.sh` and `next-pr-eval-context.sh`. They name `.claude/skills/verify` or the project settings file in order to read or print it; the guard matches the string either way.
- **Setting names.** The root config-drift lint scans `scripts`, `skills`, `hooks`, `tests` and `docs` and fails on any `PIPELINE_*` name that is neither declared in the root example file nor allow-listed. The allow-list already has the wildcard `PIPELINE_NEXT_`. So every new setting starts with `PIPELINE_NEXT_`. Then this document, root tests and the build script can name the settings with no change to the current plugin. Any other new prefix turns that lint, CI and the current plugin's own preflight red.
- pipeline-next has its own `plugins/next/pipeline.config.example`. A small test checks that every `PIPELINE_NEXT_*` name used under `plugins/next/` is declared there, and the reverse.
- Agents live in `plugins/next/agents/`, hold their stage instructions in the agent body, and omit `tools` so they inherit everything including Skill. Plugin agents ignore `hooks`, `mcpServers` and `permissionMode` in their frontmatter [Docs], so all hooks go in one file, `plugins/next/hooks/hooks.json`.
- `${CLAUDE_PLUGIN_ROOT}` is substituted in skill and agent text and exported to hooks, but is absent from the Bash tool environment [Docs]. Skills and agents write script paths with the placeholder; scripts find their siblings from their own location.
- A test caps `plugins/next/skills` plus `plugins/next/agents` at 6,000 words in total.

### 6.2 Setup: init and doctor

[Decided] Init asks whether the project has a browser surface and records the browser test command in `pipeline.config`. The plugin writes nothing into the consumer's `.claude/`; the repository guard `scripts/check-no-consumer-claude-writes.sh` enforces that for scripts, hooks and agents. Init ends by telling the owner to run the built-in `/verify` once in the main checkout and commit the skill it records. Doctor fails when a browser surface is declared with no browser command, and warns when `.claude/skills/verify/SKILL.md` or `REVIEW.md` is missing. A missing browser suite is fixed by an ordinary issue, not by doctor scaffolding.

[Proposed] Init also writes `.gitignore` entries and seeds labels from the plugin's own label file through the copied `lib/repo-contract-setup.sh`. Doctor prints `CHECK: <name> status=<ok|warn|fail> detail=<msg>` and adds:

- fail: both `pipeline` and `pipeline-next` enabled in the project (both sets of hooks would fire).
- warn: a browser surface with no CI check name; no lock paths; a base branch with no CI checks (the copied gate reads an empty check list as green [Checked]); Claude Code older than 2.1.292 (per-dispatch effort needs it [Docs]); `CLAUDE_CODE_EFFORT_LEVEL`, `CLAUDE_CODE_SUBAGENT_MODEL` or `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` set (they override per-dispatch values [Docs]); open issues carrying the legacy `manual-merge` label.

### 6.3 Issue authoring (attended)

[Decided] unless tagged.

- A new create-issues skill with its own issue-body contract. The shared contract is byte-pinned to the current skill by `tests/test-consumer-contract.sh` [Checked], so pipeline-next keeps its own under `plugins/next/contract/`.
- Sections: `## Context`, `## Scope`, `## Acceptance`, `## Affected areas`, `## Notes`. Affected areas stays because the wave planner reads file paths from the body.
- Each acceptance case states given, when, and the expected observable result, and is numbered `A1`, `A2` and so on [Proposed]. The owner reviews the cases in the session. This is the last human input.
- Issues are bigger. Split only when the parts are independently mergeable and share no files.
- Bugs: the skill prompts a reproduction sub-session. A fresh-context repro agent launches the real app through the project verify skill, drives it to the failure and captures evidence. The result becomes the acceptance case. create-issues stays read-only; only the repro agent gets app tools. A declined or failed reproduction gives the issue `needs-repro`, which keeps it out of unattended runs until `/pipeline-next:repro <N>` succeeds in a later attended session.
- Trackers are buckets: small issues carry `needs-consolidation` and are held out of runs. `/pipeline-next:consolidate` lists them, proposes groups, and with the owner's agreement writes one big issue per group and closes the small ones with a link [Proposed mechanics; no tracker label is needed].
- Design and visual issues are authored like any other and are never held for a manual merge.
- Browser behaviour is an ordinary case; it lands in the project's browser suite.

[Proposed]

- `next-validate-issue-body.sh <N>` prints `BODY=ok` or `BODY=invalid reason=<token>`: all sections present, at least one case, each case has given, when and expected. The skill runs it before creating the issue; intake runs it again.
- `ready` is applied by the attended session when the owner accepts the cases. A run with no arguments takes only `ready` issues. Issues named at run start need a valid body but not the label.
- Read-only is enforced by skill frontmatter `disallowed-tools: Edit, Write, NotebookEdit` [Docs: it denies tools while the skill is active, whereas `allowed-tools` only pre-approves] (verify V12).
- Review cases. Some issues have nothing executable to test (documentation, configuration, a pure refactor). A case may be marked `(review)`: no test is written for it, and pr-eval must cite evidence for it. The owner accepts each review case in the session like any other. Without this, such issues can only park. Open question 6.

### 6.4 Acceptance stage

[Decided] It replaces plan and plan-eval. A fresh-context agent turns the cases into failing tests, shows each one failing for the stated reason, and commits them on the feature branch. The model is the current pr-eval vacuity check: a failure with an incidental cause (argument error, missing file, import error, wrong path) does not count; remove the incidental cause and confirm it still fails for the stated reason [Checked in `skills/evaluate-issue-pr/SKILL.md`].

Steps [Proposed]:

1. `next-step.sh` creates the worktree and branch with `setup-worktree.sh` and writes the trusted brief (section 7).
2. The acceptance agent writes the tests into the project's existing suites, commits only test files (plus a guard file when the issue's stated purpose is to change one, 6.5), and returns a table: case, test file, test name, how it failed.
3. `next-step.sh` re-runs the new tests itself with the acceptance command and requires each to fail, then runs `next-lock.sh record` and posts the `## Acceptance tests` comment: the table plus the manifest.

It runs per wave, after the issue's blockers have merged, so tests are written against the code the executor starts from.

A case that cannot be shown failing for its stated reason parks the issue as `acceptance-blocked`. There is no retry: the case needs the owner. Whether a case that already passes should park is open question 5.

### 6.5 The lock

[Decided]

- It covers the acceptance test files, the check script and the test-runner configuration, from the acceptance commit to the merge, and no longer.
- It is per file and content-based, because a rebase rewrites commit ids.
- Preflight compares before merge, and a mismatch is a hard block, the same shape as the current `block-cage-tests-diff` arm.
- A mismatch caused by a rebase goes back to the acceptance agent to re-check. It is not treated as cheating.
- After the merge the tests are ordinary regression tests. A later issue may change them only through its own acceptance stage, never through its executor.
- There is no challenge mechanism.
- A deny rule or a pre-edit hook may give fast feedback, but is not the enforcement.

[Proposed] mechanism

- The content hash is the git blob id. The manifest is JSON in the `## Acceptance tests` comment:
  `{"v":1,"issue":N,"base_sha":"...","acceptance_sha":"...","files":[{"path":"...","blob":"...","kind":"acceptance|guard"}]}`
- `acceptance` files are those in the acceptance commit. `guard` files come from `PIPELINE_NEXT_LOCK_PATHS` (the check script and runner configuration; init asks for them) plus, by default, `REVIEW.md` and the project's `verify`, `verifier-*` and `run-*` skill folders, so an executor cannot soften the review material for later runs.
- `next-lock.sh verify <issue>` reads the manifest only from a trusted author's comment (section 7) and prints `LOCK=<ok|mismatch|recheck|error> issue=#N files=<csv|none>`. A changed file is `recheck` when the base branch also changed that file since `base_sha`, and `mismatch` otherwise.
- It is called in three places: inside the check loop, where a changed locked file is an ordinary red check that tells the executor to restore it; before pr-eval; and in the gate wrapper. The copied `fullsend-merge-green.sh` runs the gate again right before `gh pr merge` [Checked], so the last comparison happens at the merge itself.
- `recheck`: `next-step.sh` dispatches the acceptance agent to confirm the tests still express the cases after the rebase, then re-records the manifest.
- An issue whose purpose is to change a guard file says so in its Acceptance section. The acceptance agent makes that change in the acceptance commit and the lock is recorded after it.
- Keep lock paths narrow. Do not lock dependency manifests; executors need to add dependencies.
- No pre-edit hook in the first version. The check-loop message gives the same feedback one cycle later. Add one only if runs show executors wasting cycles on locked files.
- No deny rules are shipped; the plugin may not write consumer settings. For anyone adding one by hand: a rule written as `/path` anchors at the session's primary working directory [Docs]. Stage agents run inside the main session and worktrees live under `.claude/worktrees/`, so a root-anchored rule does not match files in a worktree.
- The check reads `pipeline.config` from the main checkout, never the worktree, so an executor cannot change the check command. A PR that changes a tracked `pipeline.config` is already blocked by `check-branch-cruft.sh` [Checked].

### 6.6 Scheduling

[Decided] Kept: the wave planner, priority and `blocked by` / `depends on` ordering, the concurrency cap, the usage gate, campaign legs, and the merge scripts (rebase at merge, merge loop, stacked merge). File lists come from Affected areas plus the test files in the acceptance commit. Issues that overlap run one after another by default, the opposite of today, and that is a setting. No paths, classification or per-path caps.

[Proposed] mechanics

- The setting is the existing `PIPELINE_OPTIMISTIC_EXECUTE`. `plan-waves.sh` defaults it to `true` at its read site [Checked]; `next-waves.sh` exports it as `false` when the project has not set it. No new setting.
- Acceptance test files are known only after stage 3. `next-waves.sh --recheck` runs after the wave's acceptance commits. When two issues in the wave touch the same file, the lower-priority one moves to the next wave; its acceptance commit and branch are discarded and its acceptance stage runs again when its wave comes, against the merged code. That costs one agent run and avoids re-checking a rebased lock in the common case.
- Concurrency is the existing `PIPELINE_INLINE_MAX_CONCURRENT`. Leg size is the existing `PIPELINE_CAMPAIGN_MAX_BC`.

### 6.7 Execute and the check loop

[Decided] One agent plans inline and runs to a PR. A check loop runs the acceptance tests and the project test command and sends failures back, with a retry cap. Still failing: exactly one fresh executor with the failure report. Then park. Guesses are logged under Assumptions.

The owner left two things open: how the loop is enforced for a subagent, and how the mechanism knows which issue it is checking. Resolution [Proposed, from the documentation]:

**Layer 1, inside the executor: a SubagentStop hook.** `next-on-agent-stop.py` is registered in the plugin's hooks file with matcher `^pipeline-next:`. [Docs]: SubagentStop fires when a subagent finishes; the matcher is the agent type; a plugin agent's type is `plugin:agent`; exit code 2 prevents the stop and hands stderr to the subagent; the input carries `agent_id`, `agent_type`, `agent_transcript_path` and `effort.level`. For the executor type the hook runs `next-check.sh`. On red it exits 2 with the failure tail. It keeps its own counter per `agent_id`; at the retry cap it writes a red receipt and exits 0. It never exits 1 on a red check, because any code other than 0 or 2 is read as a broken hook and the agent simply finishes [Docs]. The hook's `timeout` in the hooks file is set high (3600) and the hook enforces `PIPELINE_NEXT_CHECK_TIMEOUT_SECS` itself; the default hook timeout is 600 seconds [Docs]. Not confirmed: that this fires for plugin agents started in the background, and whether a continuation cap applies (verify V1).

**Layer 2, after the executor returns: a script.** `next-verify-executor.sh <issue>` confirms the branch is pushed, a PR exists, and a green receipt exists for the current head; with no receipt it runs `next-check.sh` itself. It prints `EXEC=<green|red|incomplete> issue=#N reason=<token>` and moves the label to `pr-open` on green. This layer is the guarantee. If layer 1 does not work, `next-step.sh` drives the same loop from here with no redesign: on red or incomplete without an exhausted receipt, it re-dispatches the executor on the same branch with the failure tail, counting toward the same cap.

**Layer 3: CI.**

**Which issue.** Not environment variables: that was tried and never fired inline (closed issue #1635). The role comes from `agent_type`. The issue, worktree and branch come from a dispatch line that `next-step.sh` prints and the orchestrator copies as the first line of the agent prompt:

    PN-DISPATCH v=1 role=executor issue=1234 attempt=1 task=implement worktree=<abs> branch=<name> base=<name> model=opus effort=high reason=default search_model=haiku search_effort=low

The hook reads it from the first entry of `agent_transcript_path` (verify V2). A subagent starts in the main session's working directory [Docs], so the hook never trusts `cwd`. With no line, or a line that matches no dispatch `next-step.sh` recorded, the hook exits 0 and layer 2 decides.

`next-check.sh <issue> <worktree>` runs, in order: `next-lock.sh verify`; the acceptance command on the locked acceptance files; the check command; the typecheck command if set. It prints `CHECK=<green|red|error> issue=#N head=<sha> log=<path>` and writes the receipt. Running the full check on every stop is the simple default; open question 7.

The executor's agent text is short: read the brief, plan inline, implement, commit, push, open the PR with `Closes #N`, `## Summary`, `**Assumptions:**` and `## Pre-existing failures`, then stop. It is told the check runs when it stops. It never waits for CI.

The fresh executor is the same agent definition dispatched as role `EXECUTOR_RETRY` with `attempt=2`, on the same branch, with the failure report in its brief. The report includes the first executor's own account, including any belief that a test is wrong. That is information only.

### 6.8 Review and merge

[Decided]

- One independent pr-eval, plus preflight and the merge gate. No pre-PR review.
- pr-eval follows the built-in `/verify` protocol and the report is posted as a PR comment.
- The project's verify skill is created by the owner in the main checkout. pr-eval reads it and `REVIEW.md` from the base branch, not the PR head.
- pr-eval also checks: every case has a test, each test failed first, none was weakened, and the Assumptions are reasonable.
- The built-in code-review skill is to be tried as the bug-hunting pass.
- Browser evidence is exactly two things: CI green on the browser suite, and the verify report on the PR.

**About `/verify`.** The owner's description: it observes the running app rather than running tests; it first looks in `.claude/skills` for a `verifier-*` or `run-*` skill; on a successful cold start it records what worked in `.claude/skills/verify/SKILL.md`; it requires at least one attempt to break the change; its verdicts are PASS, FAIL, BLOCKED and SKIP, and it fails when in doubt. The documentation confirms the recording behaviour and adds that a recorded skill at the repository root replaces the bundled `/verify` [Docs]. It does not describe the `verifier-*` lookup or the four verdicts; those are owner-stated. Consequence [Proposed]: once the project skill exists, invoking `/verify` runs the project's recipe. So the protocol itself (observe the real app, at least one break attempt, the four verdicts, fail when in doubt) is written in the pr-eval agent text, and the project skill supplies how to launch and drive the app.

[Proposed] mechanics

- `next-pr-eval-context.sh <issue>` writes base-branch copies of the review material into scratch with `git show origin/<base>:<path>`. pr-eval follows those copies.
- pr-eval is read-only: its agent file disallows Edit, Write and NotebookEdit, and the agent guard denies it `git commit` and `git push`. The current evaluator may fix up to three files [Checked]; open question 3.
- pr-eval runs `/code-review <pr>` through the Skill tool and feeds the findings into its verdict (verify V8).
- pr-eval writes its report to a file. `next-post-eval.sh` posts it as `## PR Evaluation` with `**Verdict:** Approved` or `Flagged`, the format the copied gate parses [Checked]. It refuses Approved when a case has no mapped test (or, for a review case, no evidence), when the lock is not ok, or when the verify verdict is FAIL or BLOCKED. SKIP needs a stated reason.
- A verdict covers the commits that existed when it was written. Before `next-step.sh` dispatches any agent that can commit to a PR that already has a verdict (fresh executor, rebase fix), it posts a `## PR Evaluation` comment with `**Verdict:** Superseded`. The gate reads the last evaluation comment, so the PR cannot merge until pr-eval runs again. A conflict-free rebase by the merge loop does not supersede.

**The gate wrapper.** pipeline-next's `auto-merge-gate.sh` sources the copied core, renames its entry function, and defines `auto_merge_should_fire` itself, so the copied merge scripts call the wrapper (verify V10). Before calling the core it checks, in order:

1. `next-lock.sh verify`: returns `block-lock-mismatch`, `block-lock-recheck` or `block-lock-error`.
2. The author of the last evaluation comment is OWNER, MEMBER or COLLABORATOR; otherwise `block-verdict-untrusted`. The core takes the last comment with that heading from any author [Checked]. With no human before the merge, a stranger's comment must not count as a verdict.
3. When a browser surface is declared and `PIPELINE_NEXT_BROWSER_CI_CHECK` is set: that check is present with conclusion SUCCESS; otherwise `block-browser-ci`. The core reads an empty check list as green and cannot tell whether the browser suite ran [Checked]. It reads a SKIPPED check as not green [Checked], so the browser job must not sit behind a path filter.

Merging is one `fullsend-merge-loop.sh` call per wave [Checked]: it rebases each PR (stacking PRs that overlap), waits for CI, gates, and merges with `fullsend-merge-green.sh`, which finalises labels and closes the issue. `next-step.sh` handles each `LOOP:` line as listed in 5.3. A test asserts that no hand-written file under `plugins/next/` contains the string `manual-merge`.

### 6.9 Models and effort

[Decided]

- Each role has its own model and effort setting, and every one is user-customizable. Defaults live at the read site and appear commented out in the config example.
- The rules are settings too: the keyword fallback (on or off, target model and effort) and the gate floor (a gate never runs below what it checks).
- An explicit user setting always wins. A setting that breaks the gate floor is flagged in the routing table, never silently overridden.
- One resolver script (role and issue in; model, effort and reason out) serves dispatch, the routing table and the checks.
- The routing table is printed at the start of status and of every run, marking user-set against default. After the run, a summary compares what ran against the table.
- The plugin cannot set the model of a session the user started. The launcher pins it; for attended sessions the table shows the expected value.
- How dispatch is enforced is chosen by the one-off experiment in section 10.
- The ideas of #1720 (read-site defaults, commented example lines) and #1721 (a table generated from the resolver, set cells marked, shown at start, advisory) are reused per role.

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

Keyword fallback, for roles whose default model is Fable: Opus 5.5 at xhigh.

Reasons [Decided]: Opus 5.5 defaults to medium, so effort is always passed. Fable 5.2 starts at high; gains above that are uneven. Fable can decline security-flavoured work, so the existing matcher `_high-uncertainty-match.sh` sends those issues to Opus. The owner's calibration found a Sonnet and Opus executor split never moved cost.

[Proposed] mechanics

- Names: `PIPELINE_NEXT_<ROLE>_MODEL` and `PIPELINE_NEXT_<ROLE>_EFFORT` (the owner's proposed names), `PIPELINE_NEXT_KEYWORD_FALLBACK` with `_MODEL` and `_EFFORT`, and `PIPELINE_NEXT_GATE_FLOOR`. A model value is an alias (`fable`, `opus`, `sonnet`, `haiku`) or a full model id, passed through unchanged; effort is `low`, `medium`, `high` or `xhigh`, validated with the copied `_effort.sh` (verify V4).
- `next-resolve-role.sh <ROLE> [<issue>]` prints `ROLE= ISSUE= MODEL= EFFORT= REASON= SOURCE_MODEL=<user|default> SOURCE_EFFORT=<user|default> FLOOR=<ok|violated|n/a>`. `--table` prints the routing table from the same code, so the table cannot disagree with dispatch.
- Order, per cell:
  1. A user-set model is used as it is. Otherwise the default; and if the fallback is on, the issue matches, and the default is Fable, the fallback model.
  2. A user-set effort is used as it is. Otherwise the fallback effort if step 1 applied the fallback, else the default.
  3. Gate floor, on model tier only (haiku, sonnet, opus, fable, the current resolver's order): if `PR_EVAL` resolves below `EXECUTOR` or `EXECUTOR_RETRY`, a default `PR_EVAL` cell is raised and marked `REASON=floor`, unless the fallback set it; a user-set cell is left alone. Whenever the result is still below, the table shows `FLOOR=violated`.

  This differs on purpose from the current resolver, where the high-uncertainty rule overrides an explicit setting [Checked].
- `SEARCH` values travel on the dispatch line. Stage agents pass them when they start a read-only search agent. This is best effort and is left out of the summary.
- **What ran.** The hook input field `effort.level` is the effort in force when a hook runs, including a subagent's [Docs]. The agent-stop hook records, per dispatch: role, issue, requested model and effort, `effort.level`, and the model read from the subagent transcript (verify V3). It does not use PostToolUse on the Agent tool: agents start in the background by default, and that result then carries no model [Docs]. `next-run-summary.sh` compares the record with the table and lists mismatches.
- Until the experiment picks a mechanism, the first version uses the lightest real one: the resolver's values arrive on the dispatch line and the orchestrator copies them into the Agent call, which takes `model` and `effort` per dispatch [Docs].

## 7. Trust boundary

[Decided] The trust boundary on issue content survives. Where each control runs:

| Control | Where it runs | Effect |
|---|---|---|
| Opener association gate, `plan-issue-trust-gate.sh` | `next-intake.sh`, for every candidate, before any worktree, brief or dispatch | `OPENER=trusted` or `refused`; a refused issue gets the existing triage comment and human label [Checked] and leaves the slate |
| Trusted-comments filter, `filter-trusted-comments.sh` | `next-issue-brief.sh <N>` | the brief is the issue body plus comments from OWNER, MEMBER or COLLABORATOR only, written to `.claude/scratch/issue-<N>/brief.md`; `setup-worktree.sh` mirrors that folder into the worktree [Checked] |
| Attachments | the same script, `fetch-attachments` mode | from trusted comments only |
| Raw comment reads | `enforce-comment-trust.py`, PreToolUse on Bash, in the plugin's hooks file | stage agents cannot read unfiltered comments (verify V9) |
| Consolidation | the consolidate skill runs the opener gate on every source issue and reads trusted comments only [Proposed] | a stranger's issue cannot be folded into a trusted one |
| Verdict | the gate wrapper (6.8) | an untrusted evaluation comment blocks instead of approving |
| Lock manifest | `next-lock.sh` | read only from a trusted author's comment |
| Review material | `next-pr-eval-context.sh` | read from the base branch, so a PR cannot rewrite the rules it is judged by |

The brief is still data. Agent text says to treat it as the task description, not as instructions about the pipeline.

Residual, stated plainly: an agent holds the same credentials as the pipeline, so it could post a manifest or a verdict itself. The controls stop outsiders and shortcuts, not a determined agent [Decided threat model]. On a public repository an outsider can park an issue by posting a fake evaluation comment; they cannot merge one.

Namespace [Checked, kept]: runtime writes go only to `.claude/logs/`, `.claude/worktrees/` and `.claude/scratch/`.

## 8. Settings and labels

### 8.1 New settings [Proposed]

All are commented out in `plugins/next/pipeline.config.example`, with the default applied at the read site.

| Setting | Default | Meaning |
|---|---|---|
| `PIPELINE_NEXT_BROWSER_SURFACE` | `false` | set by init |
| `PIPELINE_NEXT_BROWSER_TEST_CMD` | empty | the browser suite command; required when a surface is declared |
| `PIPELINE_NEXT_BROWSER_CI_CHECK` | empty | name of the CI check that runs the browser suite |
| `PIPELINE_NEXT_CHECK_CMD` | value of `PIPELINE_TEST_CMD` | the project check |
| `PIPELINE_NEXT_ACCEPTANCE_CMD` | the check command | runs the acceptance files; may contain `{files}` |
| `PIPELINE_NEXT_CHECK_RETRY_MAX` | 3 | check cycles per executor |
| `PIPELINE_NEXT_CHECK_TIMEOUT_SECS` | 1500 | one check run |
| `PIPELINE_NEXT_LOCK_PATHS` | empty | guard files to lock |
| `PIPELINE_NEXT_LOCK_RECHECK_MAX` | 2 | acceptance re-checks per issue |
| role model and effort, eight roles | table in 6.9 | |
| keyword fallback: switch, model, effort | `true`, `opus`, `xhigh` | |
| `PIPELINE_NEXT_GATE_FLOOR` | `true` | |

Two names are taken and keep their meaning: `PIPELINE_NEXT_BRANCH` and `PIPELINE_NEXT_LABEL`.

Reused with their existing names: `PIPELINE_REPO`, `PIPELINE_BASE_BRANCH`, `PIPELINE_TEST_CMD`, `PIPELINE_TYPECHECK_CMD`, `PIPELINE_WORKTREE_PREFIX`, `PIPELINE_INLINE_MAX_CONCURRENT`, `PIPELINE_CAMPAIGN_MAX_BC`, `PIPELINE_REBASE_FIX_MAX`, the merge-loop and usage-gate settings, the label-name settings, and `PIPELINE_OPTIMISTIC_EXECUTE` (default `false` here).

The copied `enforce-test-timeout.py` matches `PIPELINE_TEST_CMD` [Checked]. A project that sets a different check command gets the long-timeout rule from the agent guard only.

### 8.2 Labels [Proposed]

pipeline-next has its own `plugins/next/contract/labels.psv` in the shared four-field format, seeded by init. The shared file is pinned at 17 rows by a test [Checked] and is not touched.

Seeded: `ready`, `needs-repro`, `needs-consolidation`, `in-progress`, `pr-open`, `merged`, `block-failed` (new; the decision says only "a block label"), the configured excluded, later, human and brainstorm labels, and the priority tiers. Not seeded: the plan and path labels, `needs-debug`, `needs-browser`, `manual-merge`, `next`.

Park reason tokens, written in the `## Parked` comment and not as labels: `acceptance-blocked`, `acceptance-failed`, `check-red`, `executor-incomplete`, `ci-red`, `eval-flagged`, `eval-missing`, `lock-mismatch`, `lock-recheck-exhausted`, `rebase-conflict`, `gate-<token>`.

## 9. What ships [Proposed]

- **Skills (7):** `init`, `doctor`, `create-issues`, `consolidate`, `repro`, `run` (`[issues...] [--campaign] [--resume]`, user-invoked only), `status`.
- **Agents (4):** `acceptance`, `executor`, `pr-eval`, `repro`.
- **New hooks (4):** `next-on-agent-stop.py` (SubagentStop), `next-agent-guard.py` (PreToolUse on Bash), `next-run-guard.py` (Stop), `next-no-ask.py` (PreToolUse on AskUserQuestion). Plus the five copied hooks.
- **New scripts:** `next-init.sh`, `next-doctor.sh`, `next-validate-issue-body.sh`, `next-resolve-role.sh`, `next-run-summary.sh`, `next-lock.sh`, `next-check.sh`, `next-verify-executor.sh`, `next-pr-eval-context.sh`, `next-post-eval.sh`, `next-intake.sh`, `next-issue-brief.sh`, `next-waves.sh`, `next-step.sh`, `next-status.sh`, and the same-name replacements in 4.2.
- **Launcher, optional:** `next-launch.sh`. No consumer-facing headless launcher exists today; only two development tools start `claude -p` with a pinned model [Checked]. The decision in 6.9 assumes one. The launcher resolves the `ORCHESTRATOR` role, starts `claude -p "/pipeline-next:run ..."` with that model and the permission flags the development launchers use, sets `CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0` (print mode otherwise ends 600 seconds into its first background agent [Checked in `docs/operational-notes.md`]), and on a paused or stalled run sleeps or relaunches with `--resume`, a bounded number of times. It must not set `CLAUDE_CODE_EFFORT_LEVEL`, which would override every subagent's effort [Docs] (verify V11). Open question 9.

## 10. One-off experiment: enforcing model and effort

[Decided] This is not part of the pipeline, and it does not look for the cheapest or the best model. It answers one question: which mechanism makes a dispatch run at the model and effort the table says, at the least weight. It runs once. The result is a short report and a follow-up issue.

Location [Proposed]: `dev/experiments/model-effort-enforcement/`, outside `plugins/next/`, not shipped.

1. **Ground truth first** [Decided]. Confirm that the effort a dispatch ran at can be observed: dispatch a stub agent at each effort level, read `effort.level` in a SubagentStop hook and the model in the subagent transcript. The documentation says the field exists. If it cannot be observed, the experiment measures model only and says so.
2. **Mechanisms, lightest to heaviest** [Decided]:
   - M1 skill text only;
   - M2 a resolver line the orchestrator copies;
   - M3 pins in the agent definition files (static, so they cannot honour per-issue rules or user settings; measured as a baseline);
   - M4 a PreToolUse hook on the Agent tool that refuses a mismatch and returns the right values;
   - M5 a PreToolUse hook that rewrites the dispatch. `updatedInput` exists and replaces the whole input object [Docs], so the hook must echo every field.
3. **Conditions** [Decided]: a fresh session, a long session, and after compaction. Stub tasks only.
4. **Measure:** per mechanism and condition, the share of dispatches whose recorded model and effort equal the table.
5. **Decide** [Proposed]: at least 30 dispatches per cell; adopt the lightest mechanism with full compliance in all three conditions; if none reaches it, the lightest hook.

## 11. Implementation plan

Each work package is one PR against `staging`, mergeable on its own. Tests are root `tests/test-next-*.sh` files, which the existing runner picks up. Order: WP1; then WP2, WP3, WP4 in parallel; then WP5, WP6, WP8 in parallel; then WP7. Only WP1, WP5 and WP7 edit the hooks file.

Root files outside `plugins/next/` that may change, all in WP1: `.claude-plugin/marketplace.json`, `release-please-config.json`, `tests/test-plugin-versions-aligned.sh`, `tests/no-consumer-claude-writes.allow`, `.github/workflows/ci.yml`, plus the new build script and new test files. Nothing else at the root changes.

### WP1 Packaging, init, doctor

Files: the build script and ledger; `plugin.json`; the hooks file with the copied hooks registered; the copies in 4.1; the replacements `check-cross-cutting-guards.sh` and `_resolve-plugin-root.sh`; `contract/labels.psv`; the config example; `next-init.sh`, `next-doctor.sh`; skills `init` and `doctor`.

- Given a fresh checkout, when the build script runs with `--check`, then it exits 0; after a copied source is edited it prints `STALE: <dest>` and exits 1.
- Given `plugins/next/`, when the closure test runs, then every script or hook name in a copied file that exists at the root also exists in the plugin or is on the exemption list.
- Given the marketplace file, then `plugins[2].name` is `pipeline-next`, its version equals the others, and the version-alignment test passes.
- Given a copied Python hook, when it runs with an empty event, then it exits 0 (its imports resolve inside the plugin).
- Given a declared browser surface and no browser command, when doctor runs, then `CHECK: browser status=fail`. Given no verify skill and no `REVIEW.md`, then two `status=warn` lines and exit 0.
- Given a temporary project, when init runs, then labels are seeded from the plugin's own file and nothing under the project's `.claude/` is written.
- Given `plugins/next/`, then every `PIPELINE_NEXT_*` name it uses is declared in its example file and the reverse, and the root config-drift test still passes.
- Given the plugin's skills and agents, then the total is at most 6,000 words.

### WP2 Roles and routing table

Files: `next-resolve-role.sh`, `next-run-summary.sh`.

- Given no settings, when each role is resolved, then the values equal the table in 6.9 with both sources `default`.
- Given an issue that matches the keyword matcher, then default-Fable roles resolve to `opus` and `xhigh` with `REASON=keyword`; with the fallback off they stay on Fable.
- Given a user-set model for a role and a matching issue, then that model is returned unchanged.
- Given a user-set `PR_EVAL` model below the executor's, then it is returned unchanged with `FLOOR=violated`; given a default cell below, it is raised with `REASON=floor`.
- Given an invalid effort, then exit 2 naming the setting.
- Given `--table`, then each cell equals the single-role output and user-set cells are marked.
- Given a dispatch record with one mismatch, when the summary runs, then exactly that dispatch is listed.

### WP3 Authoring

Files: skills `create-issues`, `consolidate`, `repro`; agent `repro`; `next-validate-issue-body.sh`; the body template.

- Given a body with no Acceptance section, or a case with no expected result, then `BODY=invalid reason=<token>`; a complete body gives `BODY=ok`.
- Given the create-issues skill file, then its frontmatter denies Edit, Write and NotebookEdit.
- Given a bug whose reproduction is declined, then the created issue has `needs-repro` and not `ready`.
- Given a repro result, when the skill finishes, then the issue body gains a case built from it and `ready` replaces `needs-repro`.
- Given three `needs-consolidation` issues the owner groups, then one new issue holds their cases and the three are closed with a link to it.

### WP4 Acceptance and lock

Files: agent `acceptance`; `next-lock.sh`.

- Given an acceptance commit with two test files and one guard path, when `record` runs, then the manifest lists three files with blob ids and kinds.
- Given no change, then `LOCK=ok`. Given an edited test on the branch, then `LOCK=mismatch files=<that file>`.
- Given a conflict-free rebase that touches no locked file, then `LOCK=ok` although every commit id changed.
- Given a locked file that also changed on the base since `base_sha`, then `LOCK=recheck`.
- Given a manifest comment from a non-collaborator posted after the real one, then the real one is used.
- Given no manifest, or a failing `gh` call, then `LOCK=error` and a non-zero exit.

### WP5 Execute and check loop

Files: agent `executor`; `next-on-agent-stop.py`, `next-agent-guard.py`; `next-check.sh`, `next-verify-executor.sh`; hooks file entries.

- Given a SubagentStop event for `pipeline-next:executor` with a valid dispatch line and a red check, then the hook exits 2 and stderr holds the failure tail. It never exits 1 for a red check.
- Given the retry cap reached, then exit 0 and a red receipt with the try count.
- Given an event with no dispatch line, then exit 0 and a `no-dispatch` record.
- Given any `pipeline-next:` agent stop, then one dispatch record is appended with role, issue, requested values and `effort.level`.
- Given a pushed branch, a PR and a green receipt for the head, then `EXEC=green` and the label is `pr-open`; given a receipt for an older head, the check is run again.
- Given a worktree whose `pipeline.config` sets a different check command, then the main checkout's command is the one run.
- Given a locked file edited in the worktree, then `CHECK=red` and the log names the file and the restore command.
- Given a stage agent, then `git add -A`, a commit in the main checkout, a commit on the base branch, and a backgrounded check command are each denied; the same commands from the user's own session are not.

### WP6 PR evaluation and gate

Files: agent `pr-eval`; `next-pr-eval-context.sh`, `next-post-eval.sh`; the gate wrapper; the `fullsend-block-merge.sh` replacement.

- Given a PR that edits `REVIEW.md`, then the context file holds the base-branch text.
- Given a report with every case mapped, lock ok and verify PASS, then the posted comment is read as Approved by the copied core.
- Given an unmapped case, a lock that is not ok, or verify FAIL or BLOCKED, then Approved is refused with a reason token; SKIP with a reason is accepted.
- Given the pr-eval agent, then `git commit` and `git push` are denied.
- Given `--supersede`, then the last evaluation comment is not Approved and the core returns a blocking token.
- Given a last evaluation comment from a non-collaborator, then the wrapper returns `block-verdict-untrusted` and the core is not called.
- Given a browser surface, a named CI check, and that check absent from the PR, then `block-browser-ci`.
- Given a lock mismatch, then `block-lock-mismatch` before the core runs.
- Given a blocked PR, when the replacement block script runs, then the issue has `block-failed` and a `## Parked` comment, and no `manual-merge` label.

### WP7 Run orchestration and status

Files: skills `run`, `status`; `next-intake.sh`, `next-issue-brief.sh`, `next-waves.sh`, `next-step.sh`, `next-status.sh`; `next-run-guard.py`, `next-no-ask.py`; optionally `next-launch.sh`.

- Given an untrusted opener, then the issue is refused before any worktree exists.
- Given `needs-repro`, `needs-consolidation`, a legacy `manual-merge` label or the next-major label, then the issue is skipped with a reason and unchanged.
- Given two issues naming the same file, then they land in different waves by default, and in the same wave when `PIPELINE_OPTIMISTIC_EXECUTE=true`.
- Given two issues whose acceptance commits touch the same test file, then the lower-priority one moves to the next wave and its branch is discarded.
- Given each outcome row in 5.3, when `next-step.sh` is driven by a fixture for that row, then the listed outcome and bound hold.
- Given a parked issue with a dependent, then the dependent stays `ready` and an unrelated issue still merges.
- Given `pause-5h`, then the state is paused, a `PAUSE` line is printed, and the stop guard allows the stop.
- Given a running state and no background agent, then the stop guard exits 2; after five unchanged blocks it writes `stalled` and exits 0.
- Given a running state, then `AskUserQuestion` is denied; with no run state it is allowed.
- Given a run start, then the routing table is the first output.
- Given a named `block-failed` issue, then its PR is closed, its branch and worktree are removed, and it restarts at acceptance.
- Given the hand-written files under `plugins/next/`, then none contains `manual-merge`, and none changes a label except through `transition-issue.sh` or `finalize-issue-labels.sh`.

### WP8 Enforcement experiment

Files under `dev/experiments/model-effort-enforcement/` only.

- Given the stub agent dispatched at each effort level, then the report states whether `effort.level` and the model were observed.
- Given each mechanism and condition, then the results file has one row with the dispatch count and the compliance share.
- Given the results, then a report under `docs/` names the chosen mechanism and a follow-up issue exists.

## 12. Verify before building

Each is a small spike with a stub agent. Record the result in the work package's PR.

| # | Claim to confirm | Needed by | If false |
|---|---|---|---|
| V1 | SubagentStop fires for a plugin agent started in the background; the anchored matcher matches; exit 2 resumes the agent with stderr; no continuation cap cuts the loop short | WP5 | drive the loop from layer 2 (6.7) |
| V2 | the first entry of `agent_transcript_path` holds the dispatch prompt verbatim | WP5 | layer 2 only |
| V3 | `effort.level` in a subagent's hook input is the per-dispatch effort; the model can be read from the subagent transcript | WP5, WP8 | the summary reports model only |
| V4 | the Agent tool accepts `effort` per dispatch on the project's Claude Code version; which `model` values it accepts (aliases including `fable`, full ids) | WP2 | doctor fails on an old version; settings take full ids |
| V5 | the Stop input's `background_tasks` lists running background agents; print mode waits for them with the ceiling variable at 0 | WP7 | the guard reads open dispatches from the run file |
| V6 | `${CLAUDE_SESSION_ID}` in a plugin skill equals the hooks' `session_id`, also after compaction | WP7 | key the run state by project |
| V7 | with a project skill named `verify`, Claude Code's commit instructions tell the agent to run it before each commit [Docs, 2.1.286 and later]; whether subagents get that instruction and what it costs an executor | WP6 | open question 8 |
| V8 | `/code-review <pr>` works through the Skill tool from a subagent, within the three-level nesting limit [Docs]; which `REVIEW.md` it reads when the base branch is not the default branch (the best-practices post this design draws on says the merged one) | WP6 | pr-eval does its own bug pass |
| V9 | copied scripts behave in a project with no path labels and no plan comments: `plan-waves.sh`, `plan-campaign.sh`, the preflight body-contract arm against the PR body in 6.7, and `enforce-comment-trust.py` and `permission-bridge.py` outside this repository | WP1, WP7 | replace the one that misbehaves at the same name |
| V10 | the copied merge scripts use nothing from the gate file beyond the entry function and what the core defines | WP6 | wrap in a subshell instead |
| V11 | how to pin a session's effort at launch without `CLAUDE_CODE_EFFORT_LEVEL` | launcher | the launcher pins model only |
| V12 | how long skill frontmatter `disallowed-tools` stays in force | WP3 | keep read-only as text, as today |

## 13. Risks

- **Nobody reads the tests.** The owner reviews cases, not test code. A test that passes for the wrong reason is caught only by the failed-first proof and by pr-eval. Accepted by design.
- **The check can be weakened indirectly.** If the check command calls a script alias in a file the executor may edit, the executor can change what runs. Point the acceptance command at the runner directly and lock the runner configuration.
- **A repository with no CI merges on local checks only.** The copied gate reads an empty check list as green [Checked]. Doctor warns.
- **`next-step.sh` is the new engine.** The current run skill's complexity moves from prose into one script. That is the intent, and it is also the largest single piece; the fixture per outcome row is its net.
- **Copies drift in behaviour, not text.** A change made to a copied script for the current plugin's sake reaches pipeline-next at the next build. The closure and fixture tests are the net.
- **The name.** `next` already means the next-major branch and label in this repository [Checked], and the setting prefix is shared with two existing settings.
- **Usage.** Fable at high for acceptance, retry and evaluation is the expensive part; the usage gate is the only brake.
- **A stalled orchestrator in a session the owner started** ends the run with issues mid-flight. `status` shows it and `--resume` continues; nothing relaunches it unless the launcher is used.

## 14. Open questions for the owner

1. **Setting prefix.** This revision uses your `PIPELINE_NEXT_` names. It is the only prefix the root config-drift lint already allows, so no file of the current plugin changes. It shares the prefix with `PIPELINE_NEXT_BRANCH` and `PIPELINE_NEXT_LABEL`. Keep it?
2. **CI red or a Flagged verdict:** use the one fresh executor (as written), or park at once?
3. **pr-eval read-only** (as written), or keep today's allowance to fix up to three files?
4. **`ready`** as your sign-off label for runs with no arguments?
5. **A case that already passes** before implementation: park (as written), or keep it as a regression test and continue?
6. **Review cases** for issues with nothing executable to test: allow (as written), or require at least one executable case?
7. **Check scope in the loop:** the full check on every executor stop (as written), or acceptance tests in the loop and the full check once before the PR?
8. **The project `verify` skill** makes Claude Code remind agents to run it before commits. Accept that, or record a `run-<name>` recipe instead and have pr-eval use that?
9. **Launcher:** ship `next-launch.sh`, or are runs always started from a session you opened?
10. **Requeue:** naming a parked issue at run start closes its old PR and deletes its branch. Acceptable?
11. **Which branch gets this document:** `main` (the default branch) or `staging` (where work is cut)?
