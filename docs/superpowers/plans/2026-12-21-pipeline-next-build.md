# pipeline-next: build briefs

**Date:** 2026-12-21. **Status:** stage 1, for review. Drafted from documents only: no spike, headless run or workflow was started. Stage 2 adds the spike results and any brief amendments in a second pull request.
**Baseline:** `staging` at `5b3bf96` (PR 1781 merged).
**Sources:** the spec, [pipeline-next design](../specs/2026-12-20-pipeline-next-design.md) ("the spec"), and the [acceleration plan](2026-12-21-dev-acceleration-plan.md) ("the plan"), which holds the owner's decisions, the order and the usage rule. Roles, the brief format and the report format: [docs/dev-structure.md](../../dev-structure.md).

## 1. How to use this document

- Each block in section 5 is one brief. The lead copies a block as it is and fills nothing in.
- A `build` brief goes to the standing build session as one message. The `author`, `trunk` and `lab` briefs start a session. The suite-design brief goes to the standing `plan` session.
- When a brief goes out is in section 3. Which files it may change is in its `OWNS`; section 4 shows that briefs running together share none.
- Section 2 holds the rules every brief relies on. A brief points at it and does not repeat it.
- Tags in this document: **[Spec]** taken from the spec; **[Here]** chosen in this document, because the spec leaves it open or the order forces it.

## 2. Rules stated once

Every build brief's `CONTEXT` names this section. A builder reads it before the first slice.

### 2.1 Before the first slice

1. `gh run list --branch staging --workflow ci --limit 1 --json conclusion --jq '.[0].conclusion'` prints `success`. If not, report `blocked` and wait: a red `staging` hides the package's own failures.
2. Read the "Departures from the spec" section of every merged package (2.9).
3. Read the result rows of the package's spikes in section 6. A spike with no result row is run by the package first, as the spec's section 12 says, and recorded in its pull request.

### 2.2 Branch, folder, slices and tests

- One folder and one branch per package inside the build session's worktree, as the plan's section 13 describes. The brief names the branch `claude/<package>`.
- **Slice limits** (plan, sections 4 and 16): 6 slices at once in total across all packages, 4 while a campaign holds the lease, and one full test run at a time. If a full run overruns its 600 s cap, or passes only on the serial retry twice in a row, the build session goes back to 3 and 2 and says so in its report.
- Each brief says which slices may run at the same time. Slices that run together get disjoint files and their own slice worktree; the build session merges their commits.
- **[Here]** That holds for test files too. Where slices that run together have cases in one test file, the build session writes that file's frame first, and each slice puts its cases in its own fragment, `tests/fixtures/next-wp<n>/cases-<slice>.sh`, which the frame sources.
- **A slice runs only the test files named in its prompt,** each of them a `tests/test-next-*.sh` file of its package. It never runs `scripts/run-test-suite.sh`.
- **Only the build session runs the full suite:** `bash scripts/run-test-suite.sh`, once per package on the head it will open the pull request from, never two at once.
- Every test command needs the Bash tool's `timeout` set to 600000 (`hooks/enforce-test-timeout.py` refuses it otherwise).

### 2.3 Tests

- **[Spec]** Each package is tested by root `tests/test-next-*.sh` files. The suite runner unsets every `PIPELINE_*` variable except `PIPELINE_TEST_*`, so a test sets what it needs.
- **[Here]** Each line of a package's list in the spec's section 11 is one numbered case. The test prints `PASS: WP<n>-<k>` for line `k` of package `n`, counted from 1 in the spec's order; a line with several assertions prints several cases with the same number and a letter (`WP4-2a`). The briefs' `DONE` lines count these numbers.
- **[Here]** WP1 ships the shared helpers `tests/lib/next-*.sh` (a scratch repository, a `gh` stub). Later packages use them and do not change them; a helper one package needs goes in its own test file.
- **[Here]** Fixtures live in `tests/fixtures/next-wp<n>/`, one folder per package.

### 2.4 The config example

- **Owner:** WP1 owns `plugins/next/pipeline.config.example`. It declares every setting of the spec's section 8.1 at once, commented out: nine named settings, a model and an effort for each of the eight roles, the three keyword-fallback settings and `PIPELINE_NEXT_GATE_FLOOR`.
- **Forward check, on from WP1:** every `PIPELINE_NEXT_*` name used under `plugins/next/` is declared in the example. It is in `tests/test-next-config-names.sh`.
- **Reverse check, off until WP7:** every declared name is read somewhere under `plugins/next/` outside the example and the docs. WP1 writes it behind the switch `NEXT_REVERSE_CHECK=0` at the top of that test file. WP7 takes the file over and sets the switch to `1`, because it is the last package that adds a reader.
- **[Here]** This departs from the spec, which puts both directions in WP1: in WP1 nothing reads most settings yet.
- A package that needs a setting the spec does not name asks for a brief amendment (2.10). It does not edit the example.

### 2.5 Word budget

The spec caps the plugin's skills and agents at 6,000 words in total; WP1's `tests/test-next-words.sh` holds the cap. **[Here]** Per package:

| Package | Files | Words, at most |
|---|---|---|
| WP1 | skills `init`, `doctor` | 600 |
| WP3 | skills `create-issues`, `consolidate`, `repro`; agent `repro` | 1,700 |
| WP4 | agent `acceptance` | 500 |
| WP5 | agent `executor` | 600 |
| WP6 | agent `pr-eval` | 900 |
| WP7 | skills `run`, `status` | 1,100 |
| Reserve | released only by a brief amendment | 600 |
| **Total** | | **6,000** |

WP2, WP8 and WP9 ship no skill or agent text.

### 2.6 The dispatch record

WP5 writes it, WP2 reads it, and WP2 is built first, so the format is fixed here. **[Here]**

- **Path:** `.claude/scratch/pipeline-next/dispatches.jsonl` under the project's main checkout. One JSON object per line, appended by `next-on-agent-stop.py` for every `pipeline-next:` agent that stops.
- **Fields:**

  | Field | Value |
  |---|---|
  | `v` | `1` |
  | `ts` | UTC time, `YYYY-MM-DDTHH:MM:SSZ` |
  | `session` | the hook input's `session_id` |
  | `agent_id` | the hook input's `agent_id` |
  | `role`, `issue`, `attempt`, `task`, `reason` | from the `PN-DISPATCH` line |
  | `requested_model`, `requested_effort` | from the `PN-DISPATCH` line |
  | `actual_model` | from the agent's transcript; empty if it cannot be read |
  | `actual_effort` | the hook input's `effort.level`; empty if absent |
  | `match` | `true`, `false`, or `unknown` when an actual value is empty |

- `next-run-summary.sh` reads the lines whose `session` is the run's and lists every line with `match` other than `true`.

### 2.7 Settings and the usage gate

- The root `usage-gate.sh` takes its switches and its threshold from the environment only, never from `pipeline.config`. The plan's section 5 shows what that costs: the same call printed `halt-7d` plain and `proceed reason=seven-day-muted` with the file sourced.
- **pipeline-next has two call sites.**
  1. `next-step.sh`, for the `pause-5h` and `halt-7d` rows of the spec's section 5.3.
  2. The cron prompt that the copied `arm-usage-resume-cron.sh` prints (its line 95). A model runs `bash "${CLAUDE_PLUGIN_ROOT}/scripts/usage-gate.sh"` at every firing, with no config loaded, and on `halt-7d` it deletes the cron and never resumes. No other copied file names the gate.
- **[Here] So the gate loads the config itself,** replaced at the same name as the spec's section 4.2 does for the merge gate. WP1 copies the root script as `_usage-gate-core.sh` and ships a hand-written `plugins/next/scripts/usage-gate.sh` that:
  - loads the main checkout's `pipeline.config` with every variable exported, keeping a value that is already set in the environment;
  - passes its arguments on to the core and prints the core's one line.
- Both call sites then read the same token, and neither has to load anything first.
- This departs from the spec's section 4.1, which copies `usage-gate.sh` unchanged and tags that line [Proposed]. WP1 records it under "Departures from the spec".
- `arm-usage-resume-cron.sh` stays an unchanged copy. Its prompt reaches the gate through `${CLAUDE_PLUGIN_ROOT}`, which the spec's section 6.1 says is absent from the Bash tool's environment. **[Here]** `next-step.sh` (WP7) therefore prints the cron arguments of its `PAUSE` line with that path made absolute.
- Cases: WP1 has one for the wrapper, WP7 one for each call site (their briefs, `DONE`). `plugins/next/docs/operations.md` (WP9) shows the gate call through the plugin's `usage-gate.sh` only.

### 2.8 WP1 and the first campaign

- The first campaign changes root files that WP1 copies (plan, section 3). WP1 builds and opens its pull request without waiting.
- `merge-pr.sh` prints `MERGE=wait reason=campaign` for WP1 while the campaign holds the lease.
- When the lead says the campaign has released the lease, WP1 takes `staging` in (`git fetch origin && git merge origin/staging`), runs `bash scripts/build-next-plugin.sh` again, commits the rebuilt copies, pushes and reports the new head. The review runs on that head.
- After WP1 has merged, any pull request that changes a copied root file must run the build script too; the `guard` job's `--check` step turns its CI red with `STALE: <dest>` otherwise.

### 2.9 Departures override the spec

- The spec lets an implementer change a **[Proposed]** item if the pull request says so. A **[Decided]** item changes only with the owner.
- Every package's pull request body has the heading `## Departures from the spec`, with one line per departure or the word `none`, and `## Spikes` with one line per spike it ran or `none`.
- Where a merged pull request's departure and the spec disagree, the departure holds. A later package builds on what merged. It lists them with:

      gh pr list --state merged --limit 100 --json number,title,body --jq '.[] | select(.title | test("\\(next\\): WP"))'

### 2.10 How a brief is amended

- **Before it is sent:** by a pull request from the `plan` session on this document. Stage 2 is the planned one: a brief changes there only where a spike needs the fallback the spec states (section 6).
- **After it is sent:** the build session does not edit its brief. It sends the lead one question with its recommendation. The `plan` session amends this document by pull request, and the lead sends the merged amendment to the build session as one message that quotes it.
- A change inside the spec's **[Proposed]** latitude is not an amendment: the builder makes it and records it under "Departures from the spec".

### 2.11 Where WP8's dispatches run

- The experiment measures hooks on the `Agent` tool. Inside this repository the development guard already checks every `Agent` call and would refuse a stub dispatch that lacks its prefix.
- **[Here]** So WP8 dispatches nothing through its own session's `Agent` tool. Every measured dispatch runs in a headless session (`claude -p --plugin-dir <stub plugin>`) whose working directory is a scratch git repository in a temp folder outside this repository. This repository's guard is registered in its own `.claude/settings.json`, so it is not loaded there, and the slice limits do not count those dispatches.
- The session is `lab`, in its own worktree. No campaign runs while it measures (section 3). It keeps at most 4 headless sessions going at a time (plan, section 16).

### 2.12 Pull requests

- One pull request per package, against `staging`, titled as its brief says: `<type>(next): WP<n> ...`, which passes `scripts/check-conventional-title.sh` and which the command in 2.9 finds.
- "It opens its pull request only after ..." (WP5, WP6, WP9) means: build beside the other package; once that package has merged, take `staging` in, read its "Departures from the spec" (step 2 of 2.1, again), run the checks again and open the pull request.
- Until then WP5 and WP6 test against a stub of what the earlier package ships, kept under their own `tests/fixtures/next-wp<n>/` and never at the real path under `plugins/next/`. WP5's brief names one case that runs the merged script and no stub. WP9 uses no stub: its docs test runs once WP7 has merged.

## 3. Start table

Copied from the plan's section 4. Section numbers in the table are the plan's unless they say "here". The six kinds of condition are the plan's:

1. A pull request or an issue, read with `gh`: its state, its body or its checks.
2. `LEASE=free`.
3. The usage-gate token, read with the config sourced (plan, section 5).
4. A git check: an ancestry check, or the main checkout level with `staging`.
5. A brief the lead sent itself, or a report it received.
6. **Owner's word**, marked so in the table: the owner's own words in the lead's conversation.

| Work | Session | Condition | Notes |
|---|---|---|---|
| Structure change (plan section 14) | `build`, sends | PR 1781 merged | its first package, alone |
| Briefs work, stage 1 | the `plan` session, sends | PR 1781 merged; that session idle | this document |
| #1722 split, the two pipeline issues and the note on #1763 (brief 5.1 here) | `author`, starts once, then standing | this document's pull request merged | done before the first campaign starts |
| Structure change, after-merge check (plan section 14) | `build`, sends | the structure-change pull request merged; the main checkout level with `staging` | one `deep` dispatch and the self-test, on the live guard; the lead runs the self-test too (plan section 13) |
| WP1 (5.3) | `build`, sends | the after-merge check has reported; this document's pull request merged | — |
| First campaign: #1722, #1763 to #1767, #1770 (5.2) | `trunk`, starts fresh | WP1 sent; `LEASE=free`; the split done; the usage gate, read with the config sourced, does not print `halt-7d` (before the weekly reset that needs the mute back); **owner's word** if before the weekly reset (plan section 5) | the build session runs at most 4 slices meanwhile |
| Briefs work, stage 2 | the `plan` session, sends | WP1 sent; **owner's word** if before the weekly reset (plan section 5) | — |
| WP1's merge | — | the first campaign has reported and `LEASE=free`; `staging` is an ancestor of WP1's branch; WP1's `guard` check is green on that head (it runs the build script's `--check`) | — |
| WP2, WP3, WP4 (5.4 to 5.6) | `build`, sends, in the order WP4, WP2, WP3 | WP1's pull request merged | side by side, within the slice limit |
| WP5 (5.7) | `build`, sends | WP1's pull request merged | it opens its pull request only after WP4's has merged |
| WP6 (5.8) | `build`, sends | WP1's pull request merged | it opens its pull request only after WP5's has merged |
| WP7 (5.9) | `build`, sends | the pull requests of WP2, WP3, WP5 and WP6 merged; #1722 closed, and its pull request (named in the first campaign's report) merged with base `staging` | — |
| WP8 (5.10) | `lab`, starts once, then standing | the first campaign has reported; `LEASE=free` | no campaign while it measures; at most 4 headless sessions at a time |
| WP9 (5.11) | `build`, sends | WP7 sent | it opens its pull request only after WP7's has merged |
| Simulation suite design (5.12) | the `plan` session, sends | WP3's pull request merged; that session idle | — |
| Second campaign: #1762, #1769, the new `next` issue, the two pipeline issues (5.13) | `trunk`, starts fresh | WP1's and #1722's pull requests merged; `LEASE=free`; WP8 not measuring | lowest priority; its first step brings `next` up to `staging` (plan section 3) |

    gh pr view <N> --json state,baseRefName                 # MERGED, and the base
    bash dev/scripts/trunk-lease.sh status                  # LEASE=free
    ( source ./pipeline.config && bash scripts/usage-gate.sh )   # the decision= token, read as a campaign reads it
    gh issue view 1722 --json state --jq .state             # CLOSED
    gh issue view 1722 --json body --jq .body               # the split: no default flip left in it
    gh issue list --label next --state open                 # the split: lists the new issue
    git fetch origin && git merge-base --is-ancestor origin/staging origin/claude/next-wp1 && echo current
    gh pr checks <WP1 PR>                                    # guard pass
    bash dev/scripts/dev-status.sh                          # level=yes: the main checkout is level with staging

**What changed from the plan's table**

| Row | Change | Why |
|---|---|---|
| WP8 | the session is `lab`, started once | the plan's row left the choice to this document; reason in 2.11 |
| every row | "this amendment's pull request" reads "PR 1781"; "the briefs document" reads "this document"; "this session" reads "the `plan` session"; brief numbers added | the same text read from another document |
| the ancestry command | `<WP1 branch>` reads `claude/next-wp1` | brief 5.3 names the branch |

No condition changed. The spec forced no change.

- Send order at WP1's merge (plan, section 16): WP4, WP2, WP3, WP5, WP6.
- The rows for the first campaign, WP5, WP6 and WP8 follow the plan's amendment of 2026-12-22 (its section 16).

## 4. Who owns which file

`OWNS` of each brief, shortened. Paths under `plugins/next/` are written from that folder.

| Brief | Owns |
|---|---|
| WP1 | all of `plugins/next/`; `scripts/build-next-plugin.sh`; the root files the spec lists; `tests/lib/next-*.sh`; its four test files |
| WP2 | `scripts/next-resolve-role.sh`, `scripts/next-run-summary.sh`; `tests/test-next-roles.sh` |
| WP3 | skills `create-issues`, `consolidate`, `repro`; `agents/repro.md`; `scripts/next-validate-issue-body.sh`; `contract/issue-body.md`; `tests/test-next-authoring.sh` |
| WP4 | `agents/acceptance.md`; `scripts/next-lock.sh`; `tests/test-next-lock.sh` |
| WP5 | `agents/executor.md`; `hooks/next-on-agent-stop.py`, `hooks/next-agent-guard.py`; `scripts/next-check.sh`, `scripts/next-verify-executor.sh`; `hooks/hooks.json`; two test files |
| WP6 | `agents/pr-eval.md`; `scripts/next-pr-eval-context.sh`, `next-eval-fix-check.sh`, `next-post-eval.sh`, `auto-merge-gate.sh`, `fullsend-block-merge.sh`; two test files |
| WP7 | skills `run`, `status`; `scripts/next-intake.sh`, `next-issue-brief.sh`, `next-waves.sh`, `next-step.sh`, `next-status.sh`; `hooks/next-run-guard.py`, `hooks/next-no-ask.py`; `hooks/hooks.json`; `pipeline.config.example`; `tests/test-next-config-names.sh`; two test files |
| WP8 | `dev/experiments/model-effort-enforcement/`; `docs/next-model-effort-enforcement.md` |
| WP9 | `plugins/next/README.md`, `plugins/next/docs/`; `tests/test-next-docs.sh`; four root documents |
| Suite design | one spec file under `docs/superpowers/specs/` |
| Stage 2 | this document |

**Briefs the start table lets run together, and what they share**

| Together | Shared files |
|---|---|
| WP2, WP3, WP4, WP5, WP6 | none |
| WP7, WP9 | none |
| WP8, with any package | none |
| the suite design or stage 2, with any package | none |
| a campaign, with any package | a campaign has no `OWNS`; see below |

**Hand-overs between packages that never run together**

| File | Passes |
|---|---|
| `plugins/next/hooks/hooks.json` | WP1 → WP5 → WP7 (spec section 11: only these three edit it) |
| `plugins/next/scripts/auto-merge-gate.sh`, `fullsend-block-merge.sh` | WP1 ships a placeholder of each → WP6 ships the real one (5.3) |
| `plugins/next/pipeline.config.example`, `tests/test-next-config-names.sh` | WP1 → WP7 (2.4) |

- WP1 owns the whole plugin folder because it creates it and runs beside no other package.
- **Campaigns.** The first campaign's issues change root files; WP1 changes five root files (5.3). An overlap shows as a merge conflict when WP1 takes `staging` in (2.8). The second campaign's #1762 edits `.github/workflows/ci.yml`, which is why it waits for WP1's merge.

## 5. The briefs

### 5.1 `author`: the #1722 split and three issue edits

    ROLE: author
    GOAL: #1722 is split so that its default flip waits on the `next` branch, two pipeline follow-ups exist as issues, and #1763 carries one more observation, all before the first campaign plans them.
    CONTEXT: The owner decided the split ("agree with split 1722 as well"); the details are in docs/superpowers/plans/2026-12-21-dev-acceleration-plan.md, sections 3 and 13. Issues only: change no file. New bodies follow shared/consumer-contract/issue-body.md. In this order:
      1. New issue A, titled `feat(headless)!: PIPELINE_HEADLESS defaults to true`, label `next`. It takes Scope item 6 of #1722 (the default flip), the parts of items 7 and 8 that state or pin the default, the Note on the flip, and anything else in the body that concerns only the default. Its body has the line `Depends on #1722`.
      2. #1722: remove what step 1 took and trim Affected areas to match; keep Scope items 1 to 5 and the rest of items 7 and 8; add to Notes the line `Split: the default flip moved to #<A>`. New title: `feat(headless): close the remaining halt paths: plan-stage Stop coverage, campaign entry, requirement-ambiguity default with an Assumptions log, ask-tool block`. It gets no `next` label.
      3. New issue B, titled `docs(usage-gate): show the gate call with pipeline.config loaded`. skills/fullsend/references/usage-gate.md shows the call without loading the file, and scripts/usage-gate.sh reads only its environment. Evidence: section 5 of that plan.
      4. New issue C, titled `fix(evaluate-issue-pr-fetch-plan): an Approve must not print a Revise line as PLAN-AMENDMENTS`. Reproduce it first from scripts/evaluate-issue-pr-fetch-plan.sh and the plan comments on #1768. If it does not reproduce, ask the lead for the drill's trunk report and do not create the issue.
      5. #1763: its body has no Notes section; add `## Notes` at the end with the line `Observed 2026-12-21 on #1768: the harness moved the executor's foreground suite run to the background at 180s, not at the 600s cap; the executor waited and read the real exit code.`
    OWNS: no file; the bodies and titles of #1722 and #1763, and the new issues A, B and C
    OFF-LIMITS: every file; every other issue; labels other than `next` on issue A
    DONE: `gh issue list --label next --state open --json title --jq '.[].title'` prints exactly `feat(headless)!: PIPELINE_HEADLESS defaults to true`
      - `gh issue list --label next --state open --json body --jq '.[0].body' | grep -c 'Depends on #1722'` prints `1`
      - `gh issue view 1722 --json body --jq .body | grep -c '^Split: the default flip moved to #'` prints `1`
      - `gh issue view 1722 --json body --jq .body | grep -c 'defaults to `true` at every read site'` prints `0`
      - `gh issue view 1722 --json labels --jq '[.labels[].name] | index("next")'` prints `null`
      - `gh issue list --state open --search '"show the gate call with pipeline.config loaded" in:title' --json number --jq length` prints `1`
      - `gh issue list --state open --search '"an Approve must not print a Revise line as PLAN-AMENDMENTS" in:title' --json number --jq length` prints `1`, or the report says issue C did not reproduce
      - `gh issue view 1763 --json body --jq .body | grep -c 'background at 180s'` prints `1`

### 5.2 `trunk`: the first campaign

    ROLE: trunk
    GOAL: run issues #1722, #1763, #1764, #1765, #1766, #1767 and #1770 through the pipeline to merged pull requests.
    CONTEXT: The owner's decision 5 in docs/superpowers/plans/2026-12-21-dev-acceleration-plan.md; its section 5 holds the usage rule. Work in this order.
      1. `( source ./pipeline.config && bash scripts/usage-gate.sh )`. If it prints `decision=halt-7d`, report that line and end; take no lease.
      2. `bash dev/scripts/trunk-lease.sh acquire --role campaign --slate "1722 1763 1764 1765 1766 1767 1770"`. Stop and report if it does not print `LEASE=held`.
      3. Run `/pipeline:fullsend --campaign 1722 1763 1764 1765 1766 1767 1770`. Its own gates decide and merge. If it holds for the operator, park the issue with the reason and go on.
      4. For each merged issue, `bash scripts/cleanup-worktree.sh <issue number>`, never with `--force`. Keep a worktree that refuses and name it in the report.
      5. Bring the checkout level: `git fetch origin staging`, then `git merge --ff-only origin/staging` if it is behind.
      6. `bash dev/scripts/trunk-lease.sh release` as the last step, also when an earlier step failed. A build package waits on this lease.
      The report names the pull request of #1722 by number; a later package waits for it.
    OFF-LIMITS: tracked files in the main checkout by hand; the untracked files already there; other issues; pull requests the campaign did not open; every `claude/` branch and its worktree
    DONE: for each of the seven issues, `gh issue view <N> --json state --jq .state` prints `CLOSED` and its pull request was merged by the pipeline's own gate, or the issue is parked with the reason
      - `gh pr view <the pull request the report names for #1722> --json state,baseRefName --jq '"\(.state) \(.baseRefName)"'` prints `MERGED staging`, or #1722 is parked
      - `git status --porcelain --untracked-files=no` prints nothing, and `git rev-list --left-right --count HEAD...origin/staging` prints two zeros
      - `bash dev/scripts/trunk-lease.sh status` prints `LEASE=free`
    LEASE: campaign, slate "1722 1763 1764 1765 1766 1767 1770"

### 5.3 `build`: WP1, packaging, init and doctor

    ROLE: build
    GOAL: the `pipeline-next` plugin exists as a self-contained folder that CI keeps in step with its sources, with working `init` and `doctor`.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP1 in section 11, with sections 4.1, 4.2, 6.1, 6.2 and 8. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; read 2.4, 2.5, 2.7 and 2.8 first. Branch `claude/next-wp1`. Follow the lite precedent: scripts/build-lite-plugin.sh and tests/test-lite-plugin-*.sh.
      - Slices. First, alone: the build script, its ledger, the copies, the closure test, the replacements, plugin.json, the hooks file and the root edits. Then, at the same time: (a) next-doctor.sh and the `doctor` skill, (b) next-init.sh, the `init` skill and contract/labels.psv, (c) the config example with tests/test-next-config-names.sh and tests/test-next-words.sh.
      - Placeholders: plugins/next/scripts/auto-merge-gate.sh and fullsend-block-merge.sh each print `not built yet: WP6` on stderr and exit 2, so the closure test finds them. The build script never writes those two names.
      - The usage gate is replaced at the same name (2.7): the copy is plugins/next/scripts/_usage-gate-core.sh and usage-gate.sh is hand-written. It goes with the first slice.
      - Spike V9 is this package's: run the copied scripts and hooks in a scratch project outside this repository and record the result under `## Spikes`.
      - The gate files in OWNS are named on purpose: the spec lists them.
    OWNS: plugins/next/**; scripts/build-next-plugin.sh; .claude-plugin/marketplace.json; release-please-config.json; tests/test-plugin-versions-aligned.sh; tests/no-consumer-claude-writes.allow; .github/workflows/ci.yml; tests/lib/next-*.sh; tests/test-next-build.sh; tests/test-next-setup.sh; tests/test-next-config-names.sh; tests/test-next-words.sh; tests/fixtures/next-wp1/**
    OFF-LIMITS: everything else; every other gate file; the root scripts and hooks the copies come from
    DONE: pull request open against staging, titled `feat(next): WP1 packaging, init and doctor`; CI green
      - `for t in build setup config-names words; do bash tests/test-next-$t.sh; done | grep -o 'PASS: WP1-[0-9]*' | sort -u | wc -l` prints `9`, and each of the four scripts exits 0
      - `bash tests/test-next-build.sh | grep -c 'PASS: usage gate loads the config'` prints `1`: in a scratch project whose pipeline.config has `PIPELINE_USAGE_GATE_SEVEN_DAY_ENABLED="false"`, with a stubbed weekly reading of 100 and no `PIPELINE_*` variable set, `bash plugins/next/scripts/usage-gate.sh` prints `decision=proceed reason=seven-day-muted`
      - `bash scripts/build-next-plugin.sh --check` exits 0
      - `bash tests/test-plugin-versions-aligned.sh` and `bash tests/test-config-drift-clean.sh` exit 0
      - `cat plugins/next/skills/init/SKILL.md plugins/next/skills/doctor/SKILL.md | wc -w` prints at most `600`
      - `grep -c '^NEXT_REVERSE_CHECK=0' tests/test-next-config-names.sh` prints `1`
      - `bash scripts/run-test-suite.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`
      second report, after the lead says the first campaign has released the lease:
      - `git merge-base --is-ancestor origin/staging HEAD` exits 0, and `bash scripts/build-next-plugin.sh --check` exits 0 on that head; CI green

### 5.4 `build`: WP2, roles and routing table

    ROLE: build
    GOAL: one resolver gives every role its model and effort, and a run summary lists the dispatches that did not match.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP2 in section 11, with section 6.9. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; the dispatch record is in 2.6 and its writer does not exist yet, so test with fixture lines. Branch `claude/next-wp2`. Spike V4.
      - Slices, one after the other: next-resolve-role.sh with cases 1 to 5, then next-run-summary.sh with case 6.
    OWNS: plugins/next/scripts/next-resolve-role.sh; plugins/next/scripts/next-run-summary.sh; tests/test-next-roles.sh; tests/fixtures/next-wp2/**
    OFF-LIMITS: everything else; gate files; plugins/next/pipeline.config.example
    DONE: pull request open against staging, titled `feat(next): WP2 roles and routing table`; CI green
      - `bash tests/test-next-roles.sh | grep -o 'PASS: WP2-[0-9]*' | sort -u | wc -l` prints `6`, and the script exits 0
      - `bash tests/test-next-config-names.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.5 `build`: WP3, authoring

    ROLE: build
    GOAL: the attended authoring skills write issues that carry acceptance cases, and one validator accepts or refuses a body.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP3 in section 11, with sections 6.3 and 7. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; word budget in 2.5. Branch `claude/next-wp3`. Spike V12; its fallback keeps read-only as skill text.
      - Slices. First, alone: next-validate-issue-body.sh and contract/issue-body.md with case 1. Then, at the same time: (a) the `create-issues` skill, (b) the `repro` skill and agent, (c) the `consolidate` skill.
    OWNS: plugins/next/skills/create-issues/**; plugins/next/skills/consolidate/**; plugins/next/skills/repro/**; plugins/next/agents/repro.md; plugins/next/scripts/next-validate-issue-body.sh; plugins/next/contract/issue-body.md; tests/test-next-authoring.sh; tests/fixtures/next-wp3/**
    OFF-LIMITS: everything else; gate files; shared/consumer-contract/
    DONE: pull request open against staging, titled `feat(next): WP3 authoring`; CI green
      - `bash tests/test-next-authoring.sh | grep -o 'PASS: WP3-[0-9]*' | sort -u | wc -l` prints `5`, and the script exits 0
      - `cat plugins/next/skills/create-issues/SKILL.md plugins/next/skills/consolidate/SKILL.md plugins/next/skills/repro/SKILL.md plugins/next/agents/repro.md | wc -w` prints at most `1700`
      - `bash tests/test-next-words.sh`, `bash tests/test-next-config-names.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.6 `build`: WP4, acceptance and lock

    ROLE: build
    GOAL: an acceptance agent turns cases into failing tests, and one script records and verifies the lock on them.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP4 in section 11, with sections 6.4, 6.5 and 7. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; word budget in 2.5. Branch `claude/next-wp4`. No spike. WP5 is built beside this package against the output line of `next-lock.sh verify` as the spec's 6.5 gives it ([Proposed] there): keep that line and its exit codes. If it has to change, send the lead one question first (2.10); do not record it as a departure.
      - Slices, at the same time: (a) next-lock.sh with its six cases, (b) the `acceptance` agent.
    OWNS: plugins/next/agents/acceptance.md; plugins/next/scripts/next-lock.sh; tests/test-next-lock.sh; tests/fixtures/next-wp4/**
    OFF-LIMITS: everything else; gate files
    DONE: pull request open against staging, titled `feat(next): WP4 acceptance and lock`; CI green
      - `bash tests/test-next-lock.sh | grep -o 'PASS: WP4-[0-9]*' | sort -u | wc -l` prints `6`, and the script exits 0
      - `bash tests/test-next-lock.sh | grep -c 'PASS: verify prints the line of spec 6.5'` prints `1`: for each of the four states the whole output of `next-lock.sh verify <issue>` matches `^LOCK=(ok|mismatch|recheck|error) issue=#[0-9]+ files=[^ ]+$`
      - `wc -w < plugins/next/agents/acceptance.md` prints at most `500`
      - `bash tests/test-next-words.sh`, `bash tests/test-next-config-names.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.7 `build`: WP5, execute and the check loop

    ROLE: build
    GOAL: an executor that cannot stop on a red check, a guard on what stage agents may run, and a script that proves an executor finished.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP5 in section 11, with sections 4.4, 5.3 and 6.7. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; the dispatch record this package writes is fixed in 2.6; word budget in 2.5. Branch `claude/next-wp5`. Build beside WP4, but open the pull request only after WP4's has merged and `staging` is taken in (2.12): next-check.sh calls `next-lock.sh verify <issue>`, whose output line is the spec's 6.5 ([Proposed] there; WP4's brief keeps it); until then test against a stub of it under tests/fixtures/next-wp5/, and after WP4's merge read WP4's departures first. Spikes V1, V2 and V3; V1's fallback is the spec's: next-verify-executor.sh drives the loop under the same cap. The agent guard's pr-eval branch ships here and calls next-eval-fix-check.sh only if that file exists.
      - Slices. At the same time: (a) next-check.sh and next-verify-executor.sh, (b) next-agent-guard.py, (c) the `executor` agent. Then: next-on-agent-stop.py and the hooks file entries, which need (a).
    OWNS: plugins/next/agents/executor.md; plugins/next/hooks/next-on-agent-stop.py; plugins/next/hooks/next-agent-guard.py; plugins/next/hooks/hooks.json; plugins/next/scripts/next-check.sh; plugins/next/scripts/next-verify-executor.sh; tests/test-next-check.sh; tests/test-next-agent-guard.sh; tests/fixtures/next-wp5/**
    OFF-LIMITS: everything else; gate files; the copied hooks
    DONE: pull request open against staging, titled `feat(next): WP5 execute and check loop`; CI green
      - `for t in check agent-guard; do bash tests/test-next-$t.sh; done | grep -o 'PASS: WP5-[0-9]*' | sort -u | wc -l` prints `8`, and both scripts exit 0
      - `bash tests/test-next-check.sh | grep -c 'PASS: next-check runs the shipped next-lock.sh'` prints `1`: with plugins/next/scripts/next-lock.sh and no stub, next-check.sh prints `CHECK=green` on a fixture whose lock is ok and `CHECK=red` on one whose lock is a mismatch
      - `bash tests/test-next-check.sh | grep -c 'PASS: WP5-3.*dispatches.jsonl'` prints at least `1`
      - `wc -w < plugins/next/agents/executor.md` prints at most `600`
      - `bash tests/test-next-words.sh`, `bash tests/test-next-config-names.sh`, `bash tests/test-next-build.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.8 `build`: WP6, PR evaluation and the gate

    ROLE: build
    GOAL: one evaluator's report becomes a verdict the copied merge gate reads, and the gate wrapper blocks what the spec says it must.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP6 in section 11, with sections 6.8 and 7. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; word budget in 2.5; "opens only after" in 2.12. Branch `claude/next-wp6`. Build beside WP4 and WP5, but open the pull request only after WP5's has merged and `staging` is taken in: the tests need next-check.sh and the agent guard. Spikes V8 and V10, with the spec's fallbacks (pr-eval's own bug pass; the wrapper in a subshell). V7 is a measurement: record it under `## Spikes`. The two wrapper files replace WP1's placeholders.
      - Slices, at the same time: (a) next-pr-eval-context.sh, (b) next-eval-fix-check.sh and next-post-eval.sh, (c) the gate wrapper and the block-merge replacement. The `pr-eval` agent goes with any of them.
    OWNS: plugins/next/agents/pr-eval.md; plugins/next/scripts/next-pr-eval-context.sh; plugins/next/scripts/next-eval-fix-check.sh; plugins/next/scripts/next-post-eval.sh; plugins/next/scripts/auto-merge-gate.sh; plugins/next/scripts/fullsend-block-merge.sh; tests/test-next-eval.sh; tests/test-next-gate.sh; tests/fixtures/next-wp6/**
    OFF-LIMITS: everything else; gate files; plugins/next/scripts/_auto-merge-gate-core.sh and every other copy; plugins/next/hooks/
    DONE: pull request open against staging, titled `feat(next): WP6 PR evaluation and gate`; CI green
      - `for t in eval gate; do bash tests/test-next-$t.sh; done | grep -o 'PASS: WP6-[0-9]*' | sort -u | wc -l` prints `8`, and both scripts exit 0
      - `grep -c 'not built yet: WP6' plugins/next/scripts/auto-merge-gate.sh plugins/next/scripts/fullsend-block-merge.sh` prints `0` for both files
      - `wc -w < plugins/next/agents/pr-eval.md` prints at most `900`
      - `bash tests/test-next-words.sh`, `bash tests/test-next-config-names.sh`, `bash tests/test-next-build.sh`, `bash tests/test-next-agent-guard.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.9 `build`: WP7, run orchestration and status

    ROLE: build
    GOAL: `/pipeline-next:run` takes a slate from intake to merge unattended, with every outcome of the spec's section 5.3 reached by a fixture.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP7 in section 11, with sections 4.4, 5, 6.0, 6.6 and 7. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; read 2.4, 2.6 and 2.7 first; word budget in 2.5. Branch `claude/next-wp7`. Spikes V5, V6 and V11, with the spec's fallbacks (open dispatches from the run file; run state keyed by project; no mismatch line).
      - The incident-rule pass (spec 4.4): start from the inventory in section 6 of that document if stage 2 has merged it, else read the current skills yourself. Re-read skills/fullsend, skills/execute-issue-plan and skills/evaluate-issue-pr, which #1722 changed. The pull request body has `## Incident rules`: each rule with its mechanism, or dropped with the reason.
      - This package turns the reverse config check on (2.4) and may edit the config example to make it pass.
      - Case WP7-10 (no `manual-merge`, labels only through the two scripts) goes in tests/test-next-guards.sh: WP9 runs that file against its documents.
      - Slices. At the same time: (a) next-intake.sh and next-issue-brief.sh, (b) next-waves.sh, (c) next-run-guard.py, next-no-ask.py and the hooks file entries. Then next-step.sh, which needs (a) and (b). Then next-status.sh and the skills `run` and `status`.
    OWNS: plugins/next/skills/run/**; plugins/next/skills/status/**; plugins/next/scripts/next-intake.sh; plugins/next/scripts/next-issue-brief.sh; plugins/next/scripts/next-waves.sh; plugins/next/scripts/next-step.sh; plugins/next/scripts/next-status.sh; plugins/next/hooks/next-run-guard.py; plugins/next/hooks/next-no-ask.py; plugins/next/hooks/hooks.json; plugins/next/pipeline.config.example; tests/test-next-config-names.sh; tests/test-next-run.sh; tests/test-next-guards.sh; tests/fixtures/next-wp7/**
    OFF-LIMITS: everything else; gate files; every script and hook another package shipped
    DONE: pull request open against staging, titled `feat(next): WP7 run orchestration and status`; CI green
      - `for t in run guards; do bash tests/test-next-$t.sh; done | grep -o 'PASS: WP7-[0-9]*' | sort -u | wc -l` prints `10`, and both scripts exit 0
      - `bash tests/test-next-run.sh | grep -c -E 'PASS: WP7-1[a-z]'` prints at least `22`: one lettered case for each row of the table in the spec's section 5.3
      - `bash tests/test-next-run.sh | grep -c 'PASS: usage gate reads the config at a wave'` prints `1`: with `PIPELINE_USAGE_GATE_SEVEN_DAY_ENABLED="false"` in the fixture's pipeline.config, a stubbed weekly reading of 100 and no `PIPELINE_*` variable set, next-step.sh does not end the run
      - `bash tests/test-next-run.sh | grep -c 'PASS: usage gate reads the config on resume'` prints `1`: on the same fixture, the gate command inside the cron prompt of the `PAUSE` line, run as printed in a shell with no `PIPELINE_*` and no `CLAUDE_PLUGIN_ROOT` variable, prints `decision=proceed reason=seven-day-muted`
      - `grep -c '^NEXT_REVERSE_CHECK=1' tests/test-next-config-names.sh` prints `1`, and `bash tests/test-next-config-names.sh` exits 0
      - `cat plugins/next/skills/run/SKILL.md plugins/next/skills/status/SKILL.md | wc -w` prints at most `1100`
      - `bash tests/test-next-words.sh`, `bash tests/test-next-build.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes|Incident rules)$'` prints `3`

### 5.10 `lab`: WP8, the enforcement experiment

    ROLE: lab
    GOAL: one report that names the lightest mechanism which makes a dispatch run at the model and effort the table says.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, section 10 and WP8 in section 11. Where the dispatches run: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2.11; dispatch nothing through your own Agent tool. Stub tasks only. Branch `claude/next-wp8`. Ground truth first (spike V3): if the effort a dispatch ran at cannot be observed, measure the model only and say so. Results go in results.tsv, tab-separated, with the header `mechanism condition dispatches compliant share` and one row for each of M1 to M5 in each of the conditions `fresh`, `long`, `compacted`. The follow-up issue proposes building the chosen mechanism; you file it.
    OWNS: dev/experiments/model-effort-enforcement/**; docs/next-model-effort-enforcement.md
    OFF-LIMITS: everything else; gate files; plugins/next/; the main checkout
    DONE: pull request open against staging, titled `chore(next): WP8 model and effort enforcement experiment`; CI green
      - `awk -F'\t' 'NR>1 && $3>=30' dev/experiments/model-effort-enforcement/results.tsv | wc -l` prints `15`
      - `grep -c -E '^Effort observed: (yes|no)$' docs/next-model-effort-enforcement.md` prints `1`
      - `grep -c -E '^Chosen mechanism: M[1-5]$' docs/next-model-effort-enforcement.md` prints `1`
      - `gh issue list --state open --search '"pipeline-next: enforce dispatch model and effort" in:title' --json number --jq length` prints `1`
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`

### 5.11 `build`: WP9, documentation

    ROLE: build
    GOAL: pipeline-next has its own README and five documents, checked against the plugin by a test, and the root documents point to them.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP9 in section 11, with section 6.10. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; 2.7 for how operations.md shows the usage gate; "opens only after" in 2.12. Branch `claude/next-wp9`. Draft beside WP7, but open the pull request only after WP7's has merged and `staging` is taken in: the docs test reads the skill folders. Write what merged, departures included (2.9). WP7's tests/test-next-guards.sh forbids the word `manual-merge` in these documents. tests/test-readme-current.sh caps the root README at 240 lines and forbids a `## Usage` heading and any `.md#` link.
      - Slices. At the same time: (a) README.md, docs/lifecycle.md and docs/reference.md, (b) docs/operations.md, docs/security.md and docs/migrating.md. Then: tests/test-next-docs.sh and the four root pointer edits.
    OWNS: plugins/next/README.md; plugins/next/docs/**; tests/test-next-docs.sh; README.md; docs/getting-started.md; docs/plugin-architecture.md; docs/release-cadence.md
    OFF-LIMITS: everything else; gate files; skills, agents, scripts and hooks under plugins/next/
    DONE: pull request open against staging, titled `docs(next): WP9 documentation`; CI green
      - `bash tests/test-next-docs.sh | grep -o 'PASS: WP9-[0-9]*' | sort -u | wc -l` prints `3`, and the script exits 0
      - `grep -c '/plugin install pipeline-next@claude-pipeline' README.md` prints `1`
      - `bash tests/test-readme-current.sh` and `bash tests/test-next-guards.sh` exit 0
      - `bash scripts/run-test-suite.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.12 `plan`: the simulation suite's design

    ROLE: plan
    GOAL: one design document for the simulation suite that the owner can approve or correct section by section.
    CONTEXT: The owner's decision 9 in docs/superpowers/plans/2026-12-21-dev-acceleration-plan.md starts this once WP3 has merged, so the suite's issues can follow pipeline-next's issue contract (plugins/next/contract/issue-body.md). Start from what exists, listed in docs/superpowers/plans/2026-12-21-dev-structure-plan.md, section 11: dev/calib/slate/, the sandbox repository, scripts/calibration-run.sh and its arms, docs/retros/calib/, tokenomics, and the bug campaign's issues as replay material. Design only: no code, fixture, issue or campaign. What the owner wants the suite to answer is not recorded anywhere; put every such point under "Decisions for the owner" with a recommendation and do not assume it.
    OWNS: docs/superpowers/specs/2026-12-21-simulation-suite-design.md
    OFF-LIMITS: everything else; gate files; dev/calib/
    DONE: pull request open against staging, titled `docs(specs): simulation suite design`; CI green
      - `grep -c -E '^## (Goals|What exists today|Fixtures|Historical replay|Runs and measures|Work packages|Decisions for the owner)$' docs/superpowers/specs/2026-12-21-simulation-suite-design.md` prints `7`
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`

### 5.13 `trunk`: the second campaign

    ROLE: trunk
    GOAL: run #1762, #1769 and the three issues the `author` session created through the pipeline to merged pull requests, the `next` issue into the `next` branch.
    CONTEXT: docs/superpowers/plans/2026-12-21-dev-acceleration-plan.md, section 3 ("The `next` branch") and section 5. Work in this order.
      Before step 1: (a) `( source ./pipeline.config && bash scripts/usage-gate.sh )`; if it prints `decision=halt-7d`, report that line and end with no lease. (b) Find the three issues: A with `gh issue list --label next --state open --json number --jq '.[].number'`; B and C with `gh issue list --state open --search '"<title>" in:title' --json number --jq '.[].number'` for the titles `show the gate call with pipeline.config loaded` and `an Approve must not print a Revise line as PLAN-AMENDMENTS`. A must be exactly one issue; stop and report otherwise. If C does not exist, go on without it. (c) `bash dev/scripts/trunk-lease.sh acquire --role campaign --slate "1762 1769 <A> <B> <C>"`; stop and report if it does not print `LEASE=held`.
      1. Bring `next` up to `staging`: `git fetch origin`, then `git merge-base --is-ancestor origin/next origin/staging`. If that exits non-zero, release the lease, report and end: `next` has commits `staging` lacks and the owner decides. If it exits 0: `git push origin origin/staging:refs/heads/next`, never with `--force`, and note the commit pushed.
      2. Run `/pipeline:fullsend --campaign 1762 1769 <A> <B> <C>`. Its own gates decide and merge; issue A's pull request targets `next`. If it holds for the operator, park the issue with the reason and go on.
      3. For each merged issue, `bash scripts/cleanup-worktree.sh <issue number>`, never with `--force`. Keep a worktree that refuses and name it in the report.
      4. Bring the checkout level: `git fetch origin staging`, then `git merge --ff-only origin/staging` if it is behind.
      5. `bash dev/scripts/trunk-lease.sh release` as the last step, also when an earlier step failed.
    OFF-LIMITS: tracked files in the main checkout by hand; the untracked files already there; other issues; pull requests the campaign did not open; every `claude/` branch and its worktree; a forced push to any branch
    DONE: for each slate issue, `gh issue view <N> --json state --jq .state` prints `CLOSED` and its pull request was merged by the pipeline's own gate, or the issue is parked with the reason
      - `git fetch origin && git merge-base --is-ancestor <the commit pushed in step 1> origin/next` exits 0, and the report names that commit
      - `gh pr list --state merged --base next --search "<A> in:body" --json number --jq length` prints `1`, or A is parked
      - `git status --porcelain --untracked-files=no` prints nothing, and `git rev-list --left-right --count HEAD...origin/staging` prints two zeros
      - `bash dev/scripts/trunk-lease.sh status` prints `LEASE=free`
    LEASE: campaign, slate "1762 1769 and the three issues found before step 1"

## 6. Spikes, fallbacks and the inventory

Stage 2 fills the result columns and adds the incident-rule inventory below the table. Until a row has a result, rule 2.1 step 3 applies.

| Spike | Brief | Fallback the spec states | Known before stage 2 | Result | Fallback needed |
|---|---|---|---|---|---|
| V1 | WP5 | `next-step.sh` drives the check loop from `next-verify-executor.sh` | — | | |
| V2 | WP5 | none stated | this repository's guard reads a subagent's first prompt from `agent_transcript_path` and has written audit records from it; not tried with a plugin agent | | |
| V3 | WP5, WP8 | WP8 measures the model only | the same guard records a subagent's model and effort (PR 1774, spike S9; audit records for PRs 1775 and 1776) | | |
| V4 | WP2 | none stated | a headless run on 2026-12-21 took `effort` per dispatch and the alias `opus`; other values not tried | | |
| V5 | WP7 | the guard reads open dispatches from the run file | — | | |
| V6 | WP7 | key the run state by project | — | | |
| V7 | WP6 | a measurement, no fallback | stays in WP6 | in WP6's pull request | — |
| V8 | WP6 | pr-eval does its own bug pass | — | | |
| V9 | WP1, WP7 | replace the script that misbehaves at the same name | stays in WP1: it needs the copies | in WP1's pull request | — |
| V10 | WP6 | wrap in a subshell | — | | |
| V11 | WP7 | none: the mismatch line is left out | — | | |
| V12 | WP3 | read-only stays as skill text | — | | |

## 7. Verified

- The brief blocks of section 5: each run through `dev/hooks/session-guard.py --dry-run` as a start by the lead at its role's row. All are allowed; each `build` and `plan` block is refused without `OWNS:`.
- No path is in the `OWNS` of two briefs that section 4 lists as running together: checked by a script over the blocks (path and glob-prefix comparison).
- Read at `5b3bf96`: the lite precedent (`scripts/build-lite-plugin.sh`, its ledger and `--check`, the `guard` job's freshness step); `release-please-config.json` and the marketplace file, which today hold two plugins; `scripts/usage-gate.sh`, which takes its settings from the environment, has no `source` line and takes a canned reading with `--fixture`; `scripts/arm-usage-resume-cron.sh`, whose printed prompt calls the gate at line 95 and which is the only file on the spec's copy list that names the gate; `scripts/_resolve-config.sh`; the title pattern in `scripts/check-conventional-title.sh`; the guard's start check (`GOAL`, `DONE`, and `OWNS` for `build` and `plan`).
- #1722's body has eight Scope items, item 6 being the default flip; #1763's body does not contain "180s"; no open issue has the `next` label.
- `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`.

## 8. Not verified

- Nothing in the briefs was built or run. File names not in the spec (test files, the helpers, the experiment's report and results file, the placeholders) are this document's choices.
- The case counts in the `DONE` lines follow the spec's lists as counted here: WP1 9, WP2 6, WP3 5, WP4 6, WP5 8, WP6 8, WP7 10, WP9 3, and 22 rows in the table of section 5.3.
- Whether a root test, lint or registry needs an entry for each new `tests/test-next-*.sh` file. Stage 2's brief check looks.
- The spec's [Checked] facts and its copy list against today's `staging`: 46 files under `scripts hooks skills agents` changed since its baseline. Stage 2's brief check looks, and again after the first campaign.
- That a full local run of `scripts/run-test-suite.sh` ends inside the Bash tool's 600-second limit on this host. #1763 is about exactly that.
- The second campaign's push of `staging` to `next`: that the guard lets the lease holder make it, and that no branch rule on GitHub refuses it.
- That issue C reproduces; brief 5.1 checks before it creates the issue.
- That `${CLAUDE_PLUGIN_ROOT}` is absent from the Bash environment of a cron firing. It is the spec's [Docs] statement; the absolute path of 2.7 is harmless if the variable is there.
- That headless sessions can reach the experiment's "long" and "compacted" conditions (WP8), and which hooks of plugins installed for the user load in them.
- The author brief's issue texts were not put to the owner one by one; the owner decided the split and where each follow-up belongs.
