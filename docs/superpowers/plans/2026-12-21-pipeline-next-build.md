# pipeline-next: build briefs

**Date:** 2026-12-21. **Status:** stage 1 was drafted from documents only. Stage 2, on 2026-12-22, added section 6: the results of eight spikes, two brief amendments they caused, the incident-rule inventory and the brief check. An amendment of the same day (6.5) fixed the brief check's rows, put the eight proposed mechanisms of 6.3 into briefs and the alias rule of spike V4 into brief 5.4; its seven decisions are the owner's, and its pull request merges only after they are answered. A second amendment (6.6) put three gaps of the inventory, rows 20, 55 and 118, into briefs 5.9 and 5.11; it changes no brief that was sent.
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
4. Read each copied file the package calls or wraps as it is under `plugins/next/` on the package's branch. The first campaign's issues name six of the copied sources, so these may change after this document was written: `hooks/enforce-test-timeout.py`, `scripts/check-conventional-title.sh`, `scripts/fullsend-merge-loop.sh`, `scripts/fullsend-block-merge.sh`, `scripts/pr-eval-preflight.sh` and `scripts/_fullsend-resolve-pr.sh`. Where a token or a line this document quotes no longer fits the copy, the copy holds, and the pull request says so under "Departures from the spec".

### 2.2 Branch, folder, slices and tests

- One folder and one branch per package inside the build session's worktree, as the plan's section 13 describes. The brief names the branch `claude/<package>`.
- **Slice limits** (plan, sections 4 and 16): 6 slices at once in total across all packages, 4 while a campaign holds the lease, and one full test run at a time. If a full run overruns its 600 s cap, or passes only on the serial retry twice in a row, the build session goes back to 3 and 2 and says so in its report.
- Each brief says which slices may run at the same time. Slices that run together get disjoint files and their own slice worktree; the build session merges their commits.
- **[Here]** That holds for test files too. Where slices that run together have cases in one test file, the build session writes that file's frame first, and each slice puts its cases in its own fragment, `tests/fixtures/next-wp<n>/cases-<slice>.sh`, which the frame sources.
- **A slice runs only the test files named in its prompt,** each of them a `tests/test-next-*.sh` file of its package. It never runs `scripts/run-test-suite.sh`.
- **Only the build session runs the full suite:** `bash scripts/run-test-suite.sh`, once per package on the head it will open the pull request from, never two at once.
- **In chunks, if the whole suite does not fit the 600 s cap** (#1763 says it does not on this host): `bash scripts/run-test-suite.sh --chunk k/n` for every `k` from 1 to `n`, one call after another. Every chunk prints `RESULT=pass`. That meets a brief's line "`bash scripts/run-test-suite.sh` exits 0". A chunk that overruns counts as an overrun for the limits above.
- **The leak guard.** The suite fails with a line `LEAK: worktree=<path> branch=<name>` when a worktree appears while it runs, and another slice or session can cause that. If every `LEAK:` line names a worktree the run did not make, run again. If it happens twice, run once with `PIPELINE_TEST_LEAK_GUARD_REPO=""` and say so in the report.
- Every test command needs the Bash tool's `timeout` set to 600000 (`hooks/enforce-test-timeout.py` refuses it otherwise).

### 2.3 Tests

- **[Spec]** Each package is tested by root `tests/test-next-*.sh` files. The suite runner unsets every `PIPELINE_*` variable except `PIPELINE_TEST_*`, so a test sets what it needs.
- **[Here]** Each line of a package's list in the spec's section 11 is one numbered case. The test prints `PASS: WP<n>-<k>` for line `k` of package `n`, counted from 1 in the spec's order; a line with several assertions prints several cases with the same number and a letter (`WP4-2a`). The briefs' `DONE` lines count these numbers.
- **[Here]** WP1 ships the shared helpers in `tests/_lib/`, the repository's helper folder: `next-assert.sh` (`next_check <id> <description> <command>` and `next_done`), `next-repo.sh` (`next_repo <dir>`, a scratch project with a bare origin) and `next-gh.sh` (`next_gh_stub`, `next_gh_rule` and `next_gh_reset`, a `gh` stub answered from rules). Later packages use them and do not change them; a helper one package needs goes in its own test file or fixture folder.
- **[Here]** Fixtures live in `tests/fixtures/next-wp<n>/`, one folder per package.
- **[Here] Handed-over files.** A test asserts neither the exact content of a file that passes to a later package (section 4) nor the absence of a file a later package ships. It names what it needs: "the five copied hooks are registered", not "there are five hooks".
- **[Here] Three generic cases of WP1 cover every later package,** which is why each build brief's `DONE` runs WP1's test files.
  - In `tests/test-next-build.sh`: every command in `plugins/next/hooks/hooks.json` names a file the plugin ships.
  - In `tests/test-next-build.sh`, the label scan: no hand-written file under `plugins/next/` (a file the build ledger `.assembled` does not list) contains `manual-merge`, `--add-label` or `--remove-label`. Two files are excepted by name, whether or not they exist yet: `scripts/next-intake.sh`, which reads the legacy label, and `hooks/next-agent-guard.py`, which must spell the two flags to deny them. Labels change only through the copied `transition-issue.sh` and `finalize-issue-labels.sh`. Case 10 of WP7's list stays WP7's.
  - In `tests/test-next-words.sh`: every `skills/*/SKILL.md` and `agents/*.md` opens with frontmatter that has a `name` and a `description`.
- **Lints that reach the new files.** `tests/test-no-pipefail-filter-pipe-grep-q.sh` scans `tests/test*.sh`, `tests/_lib/*.sh`, `scripts/*.sh` and `scripts/lib/*.sh`: no `| grep -q` in a file that sets pipefail. It does not reach `plugins/next/`; one case of WP1 applies the same rule to the hand-written scripts there.
- **The consumer-write allow file,** `tests/no-consumer-claude-writes.allow`. `scripts/check-no-consumer-claude-writes.sh` flags a file under the plugin's `scripts/`, `hooks/` or `agents/` that spells a path under a project's `.claude/` skills, scripts, hooks or agents (skill text is not scanned), and `tests/test-hooks-removal-invariant.sh` fails on an entry whose file does not exist. **[Here]** So an entry arrives with its file: WP1 adds its own, WP4 the one for `next-lock.sh`, WP6 the one for `next-pr-eval-context.sh`. Each entry has a comment line that says what the file reads there and that it writes nothing. The file is a gate file, named in those three briefs' `OWNS` on purpose. WP6 adds its line only after it has taken `staging` in (2.12), so no two packages edit the file at once. No other package may add an entry, so an agent or hook file never spells such a path: it says "the project's verify skill".

### 2.4 The config example

- **Owner:** WP1 owns `plugins/next/pipeline.config.example`. It declares every setting of the spec's section 8.1 at once, commented out: nine named settings, a model and an effort for each of the eight roles, the three keyword-fallback settings and `PIPELINE_NEXT_GATE_FLOOR`.
- **Forward check, on from WP1:** every `PIPELINE_NEXT_*` name used under `plugins/next/` is declared in the example. It is in `tests/test-next-config-names.sh`.
- **Reverse check, off until WP7:** every declared name is read somewhere under `plugins/next/` outside the example and the docs. WP1 writes it behind the switch `NEXT_REVERSE_CHECK=0` at the top of that test file. WP7 takes the file over and sets the switch to `1`, because it is the last package that adds a reader.
- **[Here]** This departs from the spec, which puts both directions in WP1: in WP1 nothing reads most settings yet.
- A package that needs a setting the spec does not name asks for a brief amendment (2.10). It does not edit the example.
- The example also declares `PIPELINE_NEXT_BRANCH` and `PIPELINE_NEXT_LABEL`. They are settings of the current plugin that two copies read; they are not among the 29, and they are the only names the two example files share.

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
- `arm-usage-resume-cron.sh` stays an unchanged copy. It needs `--resume-command` and `--resume-at`, and it prints a block of 24 lines (a schedule, a marker and a prompt), not one value. Its prompt reaches the gate through `${CLAUDE_PLUGIN_ROOT}`, which the spec's section 6.1 says is absent from the Bash tool's environment.
- **[Here] So the `PAUSE` line names a file:** `PAUSE resume_at=<time> cron=<path>`. `next-step.sh` (WP7) writes the emitter's block to that file under `.claude/scratch/pipeline-next/`, with the gate's path in the prompt made absolute, and the `run` skill makes the one cron call from the file. This departs from the spec's 5.4, where `cron=` carries the arguments; WP7 records it.
- Cases: WP1 has one for the wrapper, WP7 one for each call site (their briefs, `DONE`). `plugins/next/docs/operations.md` (WP9) shows the gate call through the plugin's `usage-gate.sh` only.
- **Stand-ins for those cases.** The gate looks for a credentials file before it reads anything, also with `--fixture`; without one it prints `decision=skip reason=no-credentials`. So each case writes `.claude/.credentials.json` under a scratch `HOME`. The reading comes from the gate's own `--fixture <file>` where the case passes arguments, and from a `curl` stub first on `PATH` where the command must run as printed (the cron prompt): the stub writes the reading to the file named after `-o` and prints `200`.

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
- "It opens its pull request only after ..." (WP3, WP5, WP6, WP9) means: build beside the other package; once that package has merged, take `staging` in, read its "Departures from the spec" (step 2 of 2.1, again), run the checks again and open the pull request.
- Until then WP3, WP5 and WP6 test against a stub of what the earlier package ships, kept under their own `tests/fixtures/next-wp<n>/` and never at the real path under `plugins/next/`. A test that needs the stub beside the plugin's own files copies `plugins/next/` to a temp folder and puts the stub there. Each of the three briefs names one case that runs the merged script and no stub. WP9 uses no stub: its docs test runs once WP7 has merged.

### 2.13 What one package calls in another

Packages built side by side meet at these calls, so they are fixed here. **[Here]**, inside the spec's [Proposed] latitude unless a line says it departs. A builder who must change one sends the lead one question first (2.10).

- **`next-lock.sh` (WP4),** called by WP5, WP6 and WP7.
  - It is run with the issue's worktree as the working directory, and it reads the working files, so an edit that is not committed yet reads as a mismatch.
  - `verify <issue>`: the one line of the spec's 6.5. Callers read the token on that line, not the exit code alone.
  - `files <issue> [--kind acceptance|guard]`: the manifest's locked paths, one per line, relative to the repository root; exit 0, also for an empty list. With no manifest or a failing `gh` call it prints nothing on stdout and exits non-zero.
  - It is the only reader of the manifest. `next-check.sh`, `next-eval-fix-check.sh` and `next-waves.sh` take the list from `files`.
- **`next-eval-fix-check.sh <issue>` (WP6),** called by `next-agent-guard.py` (WP5) and by `next-post-eval.sh`.
  - Working directory: the worktree named on the dispatch line. One line on stdout, `EVALFIX=<none|ok|over|locked>`.
  - The dispatch head is the pull request's head when pr-eval was dispatched. It is the value of `eval_dispatch_head` in `.claude/scratch/pipeline-next/issue-<N>.json` under the main checkout; `next-step.sh` (WP7) writes it when it prints the pr-eval `DISPATCH` line. The script counts the files changed since that commit, staged changes included.
  - The guard calls it before a pr-eval `git commit`, and only if the file exists in the plugin's `scripts/` folder. It denies the commit on `over`, on `locked`, on any other output and on a non-zero exit, and quotes the line.
- **Parking.** `next-step.sh` (WP7) is the only place that parks. WP6's `fullsend-block-merge.sh` changes nothing: for each `<N>:<token>` argument it prints `BLOCK: issue=#<N> pr=#<P> reason=<token> comment=skipped label=skipped` and exits 0. The copied merge loop calls that script for every blocking token before the run reads the `LOOP:` line, and for `block-lock-recheck` the spec's 5.3 does not park. This departs from the spec's 4.2 and from the last line of WP6's list, which have the replacement park.
- **Labels.** Every label change goes through the copied `transition-issue.sh <N> --to <label> [--from <label>] [--comment <text>]`, which takes any label name, or through `finalize-issue-labels.sh` at the merge.
- **The dispatch record** is in 2.6. WP7 has the case that joins its writer and its reader.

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
| WP2, WP3, WP4 (5.4 to 5.6) | `build`, sends, in the order WP4, WP2, WP3 | WP1's pull request merged | side by side, within the slice limit; WP3 opens its pull request only after WP2's has merged |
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
| WP2, WP3, WP4 | WP3 opens its pull request only after WP2's has merged | its `repro` skill calls WP2's resolver (6.4, row B11) |
| second campaign | the three issues are named: #1785, #1786, #1787 | the `author` brief has been carried out |

No condition for sending changed. The spec forced no change.

- Send order at WP1's merge (plan, section 16): WP4, WP2, WP3, WP5, WP6.
- The rows for the first campaign, WP5, WP6 and WP8 follow the plan's amendment of 2026-12-22 (its section 16).

## 4. Who owns which file

`OWNS` of each brief, shortened. Paths under `plugins/next/` are written from that folder.

| Brief | Owns |
|---|---|
| WP1 | all of `plugins/next/`; `scripts/build-next-plugin.sh`; the root files the spec lists; `tests/_lib/next-*.sh`; its four test files |
| WP2 | `scripts/next-resolve-role.sh`, `scripts/next-run-summary.sh`; `tests/test-next-roles.sh` |
| WP3 | skills `create-issues`, `consolidate`, `repro`; `agents/repro.md`; `scripts/next-validate-issue-body.sh`; `contract/issue-body.md`; `tests/test-next-authoring.sh` |
| WP4 | `agents/acceptance.md`; `scripts/next-lock.sh`; `tests/test-next-lock.sh`; one entry in the allow file |
| WP5 | `agents/executor.md`; `hooks/next-on-agent-stop.py`, `hooks/next-agent-guard.py`; `scripts/next-check.sh`, `scripts/next-verify-executor.sh`; `hooks/hooks.json`; two test files |
| WP6 | `agents/pr-eval.md`; `scripts/next-pr-eval-context.sh`, `next-eval-fix-check.sh`, `next-post-eval.sh`, `auto-merge-gate.sh`, `fullsend-block-merge.sh`; two test files; one entry in the allow file |
| WP7 | skills `run`, `status`; `scripts/next-intake.sh`, `next-issue-brief.sh`, `next-waves.sh`, `next-step.sh`, `next-status.sh`; `hooks/next-run-guard.py`, `hooks/next-no-ask.py`; `hooks/hooks.json`; one call in each of WP5's two hooks; `pipeline.config.example`; `tests/test-next-config-names.sh`; two test files |
| WP8 | `dev/experiments/model-effort-enforcement/`; `docs/next-model-effort-enforcement.md` |
| WP9 | `plugins/next/README.md`, `plugins/next/docs/`; `tests/test-next-docs.sh`; four root documents |
| Suite design | one spec file under `docs/superpowers/specs/` |
| Stage 2 | this document |

**Briefs the start table lets run together, and what they share**

| Together | Shared files |
|---|---|
| WP2, WP3, WP4, WP5, WP6 | none edited at the same time. WP4 and WP6 both own the allow file; WP6 adds its line only after WP4 and WP5 have merged (2.3) |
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
| `tests/no-consumer-claude-writes.allow` | WP1 → WP4 → WP6: each adds the entry for its own file (2.3) |
| `plugins/next/hooks/next-agent-guard.py`, `next-on-agent-stop.py` | WP5 → WP7: WP7 adds the denial-record call and nothing else (6.6, row 20) |

- WP1 owns the whole plugin folder because it creates it and runs beside no other package.
- **Campaigns.** The first campaign's issues change root files; WP1 changes five root files (5.3). An overlap shows as a merge conflict when WP1 takes `staging` in (2.8). The second campaign's #1762 edits `.github/workflows/ci.yml`, which is why it waits for WP1's merge.

## 5. The briefs

### 5.1 `author`: the #1722 split and three issue edits

Carried out on 2026-12-21: issue A is #1785, B is #1786 and C is #1787. The block stays as the record.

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
      - `gh issue view 1722 --json labels --jq 'any(.labels[].name; . == "next")'` prints `false`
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
    DONE: for each of the seven issues, `gh issue view <N> --json state,labels --jq '"\(.state) \(any(.labels[].name; . == "merged"))"'` prints `CLOSED true`; for an issue the campaign held, the report quotes the campaign's own line that names the reason
      - `gh pr view <the pull request the report names for #1722> --json state,baseRefName --jq '"\(.state) \(.baseRefName)"'` prints `MERGED staging`, or the report quotes the line the campaign held #1722 with
      - `git status --porcelain --untracked-files=no` prints nothing, and `git rev-list --left-right --count HEAD...origin/staging` prints two zeros
      - `bash dev/scripts/trunk-lease.sh status` prints `LEASE=free`
    LEASE: campaign, slate "1722 1763 1764 1765 1766 1767 1770"

### 5.3 `build`: WP1, packaging, init and doctor

    ROLE: build
    GOAL: the `pipeline-next` plugin exists as a self-contained folder that CI keeps in step with its sources, with working `init` and `doctor`.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP1 in section 11, with sections 4.1, 4.2, 6.1, 6.2 and 8. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; read 2.3, 2.4, 2.5, 2.7 and 2.8 first. Branch `claude/next-wp1`. Follow the lite precedent: scripts/build-lite-plugin.sh and tests/test-lite-plugin-*.sh.
      - Slices. First, alone: the build script, its ledger, the copies, the closure test, the replacements, plugin.json, the hooks file and the root edits. Then, at the same time: (a) next-doctor.sh and the `doctor` skill, (b) next-init.sh, the `init` skill and contract/labels.psv, (c) the config example with tests/test-next-config-names.sh and tests/test-next-words.sh.
      - Placeholders: plugins/next/scripts/auto-merge-gate.sh and fullsend-block-merge.sh each print `not built yet: WP6` on stderr and exit 2, so the closure test finds them. The build script never writes those two names. No other placeholder: a file a later package ships arrives with that package, and its allow-list entry with it (2.3).
      - The usage gate is replaced at the same name (2.7): the copy is plugins/next/scripts/_usage-gate-core.sh and usage-gate.sh is hand-written. It goes with the first slice.
      - Spike V9 is this package's: run the copied scripts and hooks in a scratch project outside this repository and record the result under `## Spikes`. The two merge scripts stop at the gate placeholder: record them as left to WP6.
      - The gate files in OWNS are named on purpose: the spec lists them.
      - Settings a copy stops without: `PIPELINE_REPO`, `PIPELINE_BASE_BRANCH`, `PIPELINE_WORKTREE_PREFIX`, `PIPELINE_INSTALL_CMD` and `PIPELINE_SEED_CMD`. Init writes all five, the last two even when empty. Doctor's config check fails when one of the five is not set and, as it does today, when the repository or the base branch is empty; the install and seed commands may be set and empty. `PIPELINE_TEST_CMD` is not one of them: no copy stops without it, and init writes it only when the owner names a test command.
      - Cases that later packages rely on (2.3): the five copied hooks are checked by name and only those five are run; every registered hook names a file the plugin ships; the label scan, with its two excepted files; the frontmatter check.
      - Three rules of the inventory (6.3, rows 37, 39 and 40), one case each: no `$0` to `$9` in a bash fence of a skill; no pipe into `grep -q` in a hand-written script under plugins/next/ that sets pipefail; init leaves every line of an existing pipeline.config as it was.
      - Test helpers go in tests/_lib/, the repository's helper folder, under the names in 2.3.
    OWNS: plugins/next/**; scripts/build-next-plugin.sh; .claude-plugin/marketplace.json; release-please-config.json; tests/test-plugin-versions-aligned.sh; tests/no-consumer-claude-writes.allow; .github/workflows/ci.yml; tests/_lib/next-*.sh; tests/test-next-build.sh; tests/test-next-setup.sh; tests/test-next-config-names.sh; tests/test-next-words.sh; tests/fixtures/next-wp1/**
    OFF-LIMITS: everything else; every other gate file; the root scripts and hooks the copies come from
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(next): WP1 packaging, init and doctor`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `for t in build setup config-names words; do bash tests/test-next-$t.sh; done | grep -o 'PASS: WP1-[0-9]*' | sort -u | wc -l` prints `9`, and each of the four scripts exits 0
      - `bash tests/test-next-build.sh | grep -c 'PASS: usage gate loads the config'` prints `1`: in a scratch project whose pipeline.config has `PIPELINE_USAGE_GATE_SEVEN_DAY_ENABLED="false"`, with a credentials file under a scratch HOME, a weekly reading of 100 given through `--fixture` and no `PIPELINE_*` variable set, `bash plugins/next/scripts/usage-gate.sh --fixture <file>` prints `decision=proceed reason=seven-day-muted`
      - `bash tests/test-next-build.sh | grep -c -E 'PASS: (WP1-[0-9a-z]+ )?(the five copied hooks are registered|every registered hook names a file the plugin ships|no manual-merge and no label edit in a hand-written file|no pipe into grep -q under pipefail)'` prints `4`
      - `bash tests/test-next-words.sh | grep -c -E 'PASS: (WP1-[0-9a-z]+ )?(every skill and agent has a name and a description|no positional reference in a skill)'` prints `2`
      - `bash tests/test-next-setup.sh | grep -c -E 'PASS: (WP1-[0-9a-z]+ )?(the config has the defaults, and the install and seed commands though empty|an existing config keeps its text, and only missing keys are appended|doctor fails on a config that lacks a setting a copy needs)'` prints `3`: the first shows that init writes the five settings, the third that doctor fails on each of the five when it is not set, and passes a config that init wrote with no test command
      - `git ls-files tests/lib plugins/next/scripts/next-pr-eval-context.sh | wc -l` prints `0`
      - `bash scripts/build-next-plugin.sh --check` exits 0
      - `bash tests/test-plugin-versions-aligned.sh` and `bash tests/test-config-drift-clean.sh` exit 0
      - `cat plugins/next/skills/init/SKILL.md plugins/next/skills/doctor/SKILL.md | wc -w` prints at most `600`
      - `grep -c '^NEXT_REVERSE_CHECK=0' tests/test-next-config-names.sh` prints `1`
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 2.2)
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`
      second report, after the lead says the first campaign has released the lease:
      - `git merge-base --is-ancestor origin/staging HEAD` exits 0, and `bash scripts/build-next-plugin.sh --check` exits 0 on that head; the checks line above prints `0` on that head

### 5.4 `build`: WP2, roles and routing table

    ROLE: build
    GOAL: one resolver gives every role its model and effort, and a run summary lists the dispatches that did not match.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP2 in section 11, with section 6.9. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; the dispatch record is in 2.6 and its writer does not exist yet, so test with fixture lines. Branch `claude/next-wp2`. Spike V4.
      - Slices, one after the other: next-resolve-role.sh with cases 1 to 5, then next-run-summary.sh with case 6.
      - Spike V4 (section 6.1): the Agent tool takes only the aliases sonnet, opus, haiku and fable as `model` and refuses a full id. So `MODEL=` is always one of those four. A role setting that holds a full id is refused or mapped to its alias: your choice, with one case, recorded as a departure from the spec's 6.9.
      - WP3 is built beside this package and reads the output line of `next-resolve-role.sh <ROLE>` as the spec's 6.9 gives it ([Proposed] there): keep the names `MODEL=` and `EFFORT=`. If they have to change, send the lead one question first (2.10).
    OWNS: plugins/next/scripts/next-resolve-role.sh; plugins/next/scripts/next-run-summary.sh; tests/test-next-roles.sh; tests/fixtures/next-wp2/**
    OFF-LIMITS: everything else; gate files; plugins/next/pipeline.config.example
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(next): WP2 roles and routing table`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-next-roles.sh | grep -o 'PASS: WP2-[0-9]*' | sort -u | wc -l` prints `6`, and the script exits 0
      - `bash tests/test-next-roles.sh | grep -c -E 'PASS: (WP2-[0-9a-z]+ )?a full model id in a role setting never reaches MODEL='` prints `1`
      - `bash tests/test-next-build.sh`, `bash tests/test-next-words.sh`, `bash tests/test-next-config-names.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 2.2)
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.5 `build`: WP3, authoring

    ROLE: build
    GOAL: the attended authoring skills write issues that carry acceptance cases, and one validator accepts or refuses a body.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP3 in section 11, with sections 6.3 and 7. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; word budget in 2.5; "opens only after" in 2.12. Branch `claude/next-wp3`. Spike V12; its fallback keeps read-only as skill text.
      - Slices. First, alone: next-validate-issue-body.sh and contract/issue-body.md with case 1. Then, at the same time: (a) the `create-issues` skill, (b) the `repro` skill and agent, (c) the `consolidate` skill.
      - Spike V12 (section 6.1): the fallback is needed in part. `disallowed-tools` holds for the turn that invokes the skill, and never for a write through Bash. So keep the key and keep read-only in the skill's text; the case on the key claims the invoking turn only. A `repro` agent dispatched in that turn has no Edit, Write or NotebookEdit, whatever its own `tools` says.
      - The `repro` skill takes the agent's model and effort from `next-resolve-role.sh REPRO` (WP2) and passes both on the Agent call. Build beside WP2, but open the pull request only after WP2's has merged and `staging` is taken in (2.12); until then test against a stub of the resolver under tests/fixtures/next-wp3/, and after WP2's merge read WP2's departures first.
    OWNS: plugins/next/skills/create-issues/**; plugins/next/skills/consolidate/**; plugins/next/skills/repro/**; plugins/next/agents/repro.md; plugins/next/scripts/next-validate-issue-body.sh; plugins/next/contract/issue-body.md; tests/test-next-authoring.sh; tests/fixtures/next-wp3/**
    OFF-LIMITS: everything else; gate files; shared/consumer-contract/
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(next): WP3 authoring`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-next-authoring.sh | grep -o 'PASS: WP3-[0-9]*' | sort -u | wc -l` prints `5`, and the script exits 0
      - `bash tests/test-next-authoring.sh | grep -c -E 'PASS: (WP3-[0-9a-z]+ )?(the repro skill reads the line the shipped next-resolve-role.sh prints|the repro agent names what it returns)'` prints `2`: the first runs plugins/next/scripts/next-resolve-role.sh and no stub; the second finds in agents/repro.md the steps, the evidence and the case it must return
      - `cat plugins/next/skills/create-issues/SKILL.md plugins/next/skills/consolidate/SKILL.md plugins/next/skills/repro/SKILL.md plugins/next/agents/repro.md | wc -w` prints at most `1700`
      - `bash tests/test-next-build.sh`, `bash tests/test-next-words.sh`, `bash tests/test-next-config-names.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 2.2)
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.6 `build`: WP4, acceptance and lock

    ROLE: build
    GOAL: an acceptance agent turns cases into failing tests, and one script records and verifies the lock on them.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP4 in section 11, with sections 6.4, 6.5 and 7. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; what other packages call in next-lock.sh is in 2.13; word budget in 2.5. Branch `claude/next-wp4`. No spike. WP5 is built beside this package against the output line of `next-lock.sh verify` as the spec's 6.5 gives it ([Proposed] there): keep that line and its exit codes. If it has to change, send the lead one question first (2.10); do not record it as a departure.
      - Slices, at the same time: (a) next-lock.sh with its six cases, (b) the `acceptance` agent.
      - next-lock.sh has a third mode, `files <issue>` (2.13): WP5, WP6 and WP7 take the locked paths from it, because only this script reads the manifest.
      - The allow file in OWNS is a gate file, named on purpose: next-lock.sh names the project's skill folders, which the consumer-write lint flags. Add one entry for plugins/next/scripts/next-lock.sh with a comment line that says what it reads (2.3), and nothing else in that file.
    OWNS: plugins/next/agents/acceptance.md; plugins/next/scripts/next-lock.sh; tests/test-next-lock.sh; tests/fixtures/next-wp4/**; tests/no-consumer-claude-writes.allow
    OFF-LIMITS: everything else; every other gate file
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(next): WP4 acceptance and lock`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-next-lock.sh | grep -o 'PASS: WP4-[0-9]*' | sort -u | wc -l` prints `6`, and the script exits 0
      - `bash tests/test-next-lock.sh | grep -c 'PASS: verify prints the line of spec 6.5'` prints `1`: for each of the four states the whole output of `next-lock.sh verify <issue>` matches `^LOCK=(ok|mismatch|recheck|error) issue=#[0-9]+ files=[^ ]+$`
      - `bash tests/test-next-lock.sh | grep -c -E 'PASS: (WP4-[0-9a-z]+ )?(files prints the locked paths, one per line|the acceptance agent names what it returns)'` prints `2`: the second finds in agents/acceptance.md the case table it must return
      - `bash scripts/check-no-consumer-claude-writes.sh` and `bash tests/test-hooks-removal-invariant.sh` exit 0
      - `wc -w < plugins/next/agents/acceptance.md` prints at most `500`
      - `bash tests/test-next-build.sh`, `bash tests/test-next-words.sh`, `bash tests/test-next-config-names.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 2.2)
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.7 `build`: WP5, execute and the check loop

    ROLE: build
    GOAL: an executor that cannot stop on a red check, a guard on what stage agents may run, and a script that proves an executor finished.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP5 in section 11, with sections 4.4, 5.3 and 6.7. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; the dispatch record this package writes is fixed in 2.6; what it calls in other packages is in 2.13; word budget in 2.5. Branch `claude/next-wp5`. Build beside WP4, but open the pull request only after WP4's has merged and `staging` is taken in (2.12): next-check.sh calls `next-lock.sh verify <issue>`, whose output line is the spec's 6.5 ([Proposed] there; WP4's brief keeps it); until then test against a stub of it under tests/fixtures/next-wp5/, and after WP4's merge read WP4's departures first. Spikes V1, V2 and V3. V1 needs no fallback (section 6.1): the hook stays, within the limits its row gives.
      - Slices. At the same time: (a) next-check.sh and next-verify-executor.sh, (b) next-agent-guard.py, (c) the `executor` agent. Then: next-on-agent-stop.py and the hooks file entries, which need (a).
      - The agent guard's pr-eval branch ships here. It calls next-eval-fix-check.sh, a file of WP6, only if that file exists, and as 2.13 fixes the call. One case runs the branch against a stub of that script, in a temp copy of the plugin (2.12).
      - The guard also denies, from a stage agent: `gh pr merge`, `gh issue close`, and any label change (`--add-label`, `--remove-label`, transition-issue.sh, finalize-issue-labels.sh). Only the run's own scripts do those (inventory, 6.3, row 70). The guard may spell the two flags: WP1's label scan excepts this file by name (2.3).
      - next-check.sh runs the acceptance command once for each locked acceptance file and stops at the first red. Only when `PIPELINE_NEXT_ACCEPTANCE_CMD` contains `{files}` does it make one call, with the list in that place. A runner that takes one file and ignores the rest would otherwise read green (inventory, row 71). Record it as a departure from the default in the spec's 8.1. The file list comes from `next-lock.sh files <issue> --kind acceptance`.
      - Backgrounded test runs: the copied enforce-test-timeout.py lets them through, and it matches only the suite runner, `tests/test*.sh` and `PIPELINE_TEST_CMD`. Add nothing for that; the check on stop is the guarantee. Say in the pull request that the spec's [Checked] line on that hook holds in part.
    OWNS: plugins/next/agents/executor.md; plugins/next/hooks/next-on-agent-stop.py; plugins/next/hooks/next-agent-guard.py; plugins/next/hooks/hooks.json; plugins/next/scripts/next-check.sh; plugins/next/scripts/next-verify-executor.sh; tests/test-next-check.sh; tests/test-next-agent-guard.sh; tests/fixtures/next-wp5/**
    OFF-LIMITS: everything else; gate files; the copied hooks
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(next): WP5 execute and check loop`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `for t in check agent-guard; do bash tests/test-next-$t.sh; done | grep -o 'PASS: WP5-[0-9]*' | sort -u | wc -l` prints `8`, and both scripts exit 0
      - `bash tests/test-next-check.sh | grep -c 'PASS: next-check runs the shipped next-lock.sh'` prints `1`: with plugins/next/scripts/next-lock.sh and no stub, next-check.sh prints `CHECK=green` on a fixture whose lock is ok and `CHECK=red` on one whose lock is a mismatch
      - `bash tests/test-next-check.sh | grep -c 'PASS: WP5-3.*dispatches.jsonl'` prints at least `1`
      - `bash tests/test-next-check.sh | grep -c -E 'PASS: (WP5-[0-9a-z]+ )?(the acceptance command runs once for each locked file|with \{files\} the acceptance command runs once|the executor agent names what it returns)'` prints `3`: the third finds in agents/executor.md the pull request body's four parts of the spec's 6.7
      - `bash tests/test-next-agent-guard.sh | grep -c -E 'PASS: (WP5-[0-9a-z]+ )?(a pr-eval commit is denied when the fix check prints over|a stage agent may not merge, close an issue or change a label)'` prints `2`
      - `jq -r '.hooks[][].hooks[].command' plugins/next/hooks/hooks.json | grep -o -E 'next-(on-agent-stop|agent-guard)\.py' | sort -u | wc -l` prints `2`
      - `wc -w < plugins/next/agents/executor.md` prints at most `600`
      - `bash tests/test-next-words.sh`, `bash tests/test-next-config-names.sh`, `bash tests/test-next-build.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 2.2)
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.8 `build`: WP6, PR evaluation and the gate

    ROLE: build
    GOAL: one evaluator's report becomes a verdict the copied merge gate reads, and the gate wrapper blocks what the spec says it must.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP6 in section 11, with sections 6.8 and 7. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; what this package calls and is called by is in 2.13; word budget in 2.5; "opens only after" in 2.12. Branch `claude/next-wp6`. Build beside WP4 and WP5, but open the pull request only after WP5's has merged and `staging` is taken in: the tests need next-check.sh and the agent guard. Spikes V8 and V10, with the spec's fallbacks (pr-eval's own bug pass; the wrapper in a subshell). V7 is a measurement: record it under `## Spikes`. The two wrapper files replace WP1's placeholders.
      - Slices, at the same time: (a) next-pr-eval-context.sh, (b) next-eval-fix-check.sh and next-post-eval.sh, (c) the gate wrapper and the block-merge replacement. The `pr-eval` agent goes with any of them.
      - Spike V10 (section 6.1): the subshell is needed. The wrapper and the core both define `auto_merge_should_fire`, so the wrapper's function calls the core as `( source <the core>; auto_merge_should_fire "$@" )`, parentheses included, or through a renamed copy of the core's function. Only definitions at the wrapper's file scope: no `set`, `trap` or `exit`. Add one case, beside the eight, that calls the function twice in one shell.
      - Spike V9 for the two merge scripts is yours: WP1 could not run fullsend-merge-loop.sh and fullsend-merge-green.sh, which stop at its gate placeholder. Run both with the real wrapper in a scratch project outside this repository and record the result under `## Spikes`.
      - The block-merge replacement parks nothing (2.13): it prints its `BLOCK:` line and writes nothing. The copied merge loop calls it for every blocking token before next-step.sh reads the `LOOP:` line, and for `block-lock-recheck` the spec's 5.3 does not park. So the last case of WP6's list reads: no label, no comment, no `gh` write. Record it as a departure from the spec's 4.2.
      - next-eval-fix-check.sh is called by WP5's guard and by next-post-eval.sh, as 2.13 fixes it; the dispatch head comes from the issue file named there.
      - The allow file in OWNS is a gate file, named on purpose. After `staging` is taken in, add one entry for plugins/next/scripts/next-pr-eval-context.sh with a comment line that says what it reads (2.3), and nothing else in that file.
    OWNS: plugins/next/agents/pr-eval.md; plugins/next/scripts/next-pr-eval-context.sh; plugins/next/scripts/next-eval-fix-check.sh; plugins/next/scripts/next-post-eval.sh; plugins/next/scripts/auto-merge-gate.sh; plugins/next/scripts/fullsend-block-merge.sh; tests/test-next-eval.sh; tests/test-next-gate.sh; tests/fixtures/next-wp6/**; tests/no-consumer-claude-writes.allow
    OFF-LIMITS: everything else; every other gate file; plugins/next/scripts/_auto-merge-gate-core.sh and every other copy; plugins/next/hooks/
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(next): WP6 PR evaluation and gate`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `for t in eval gate; do bash tests/test-next-$t.sh; done | grep -o 'PASS: WP6-[0-9]*' | sort -u | wc -l` prints `8`, and both scripts exit 0
      - `bash tests/test-next-gate.sh | grep -c -E 'PASS: (WP6-[0-9a-z]+ )?(the gate function called twice checks twice|the block script prints its line and writes nothing|the wrapper runs the shipped next-lock.sh)'` prints `3`: the third uses plugins/next/scripts/next-lock.sh and no stub
      - `bash tests/test-next-eval.sh | grep -c -E 'PASS: (WP6-[0-9a-z]+ )?(the fix check reads the dispatch head from the issue file|the pr-eval agent names what it returns)'` prints `2`: the second finds in agents/pr-eval.md the four results PASS, FAIL, BLOCKED and SKIP
      - `grep -c 'not built yet: WP6' plugins/next/scripts/auto-merge-gate.sh plugins/next/scripts/fullsend-block-merge.sh` prints `0` for both files
      - `bash scripts/check-no-consumer-claude-writes.sh` and `bash tests/test-hooks-removal-invariant.sh` exit 0
      - `wc -w < plugins/next/agents/pr-eval.md` prints at most `900`
      - `bash tests/test-next-words.sh`, `bash tests/test-next-config-names.sh`, `bash tests/test-next-build.sh`, `bash tests/test-next-agent-guard.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 2.2)
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`, and `gh pr view <PR> --json body --jq .body | grep -c -E '^- V(7|9)[ :(]'` prints `2`

### 5.9 `build`: WP7, run orchestration and status

    ROLE: build
    GOAL: `/pipeline-next:run` takes a slate from intake to merge unattended, with every outcome of the spec's section 5.3 reached by a fixture.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP7 in section 11, with sections 4.4, 5, 6.0, 6.6 and 7. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; read 2.4, 2.6, 2.7 and 2.13 first; word budget in 2.5. Branch `claude/next-wp7`. Spikes V5, V6 and V11 hold (section 6.1): build on their rows. V9 is yours as well: run the scripts this package calls in a scratch project outside this repository and record it under `## Spikes`.
      - The incident-rule pass (spec 4.4): start from the inventory in section 6.3 of that document. Re-read skills/fullsend, skills/execute-issue-plan and skills/evaluate-issue-pr, which #1722 changed. The pull request body has `## Incident rules`: each rule with its mechanism, or dropped with the reason.
      - This package turns the reverse config check on (2.4) and may edit the config example to make it pass.
      - Case WP7-10 (no `manual-merge`, labels only through the two scripts) goes in tests/test-next-guards.sh: WP9 runs that file against its documents. Like WP1's label scan (2.3) it excepts hooks/next-agent-guard.py for the two label flags, which that guard spells in order to deny them.
      - Slices. At the same time: (a) next-intake.sh and next-issue-brief.sh, (b) next-waves.sh, (c) next-run-guard.py, next-no-ask.py and the hooks file entries. Then next-step.sh, which needs (a) and (b). Then next-status.sh and the skills `run` and `status`.
      - Parking (2.13): next-step.sh is the only place that parks. It reads each `LOOP:` line and applies the table of the spec's 5.3; WP6's block script changes nothing. When the rebase fixes are used up the copied loop reports `block-mergeable`, not a rebase token: tell the two apart by the `REBASE: pr=#<P> repeat=` line in the log that `LOOP: log=` names, and park that one as `rebase-conflict`.
      - The `PAUSE` line names a file that holds the cron block (2.7). When next-step.sh prints the pr-eval `DISPATCH` line it writes `eval_dispatch_head` to the issue file (2.13).
      - Legs: the copied plan-campaign.sh counts every issue without a path label as class B and caps a leg at `PIPELINE_CAMPAIGN_MAX_BC`, default 2. Keep that; one case pins that three issues make legs of two and one.
      - Waves: the copied plan-waves.sh reads file paths from the issue body (it prefers a plan comment, which pipeline-next never posts). It never sees an acceptance commit. So next-waves.sh makes the comparison of the third line of WP7's list itself, from `next-lock.sh files <issue>`.
      - Requeue of a named `block-failed` issue: the copied cleanup-worktree.sh closes the issue and adds `merged`, so do not call it. Close the pull request with `gh`, remove the worktree and the branch with git, and relabel with `transition-issue.sh <N> --to ready --from block-failed`.
      - next-issue-brief.sh puts into the brief the full command for reading comments, with the absolute path of the plugin's filter-trusted-comments.sh: the copied enforce-comment-trust.py names a path that exists only in this repository.
      - Two rules of the inventory (6.3, rows 121 and 122). next-no-ask.py is also registered for PermissionRequest and answers deny while the run state is running, unless `PIPELINE_PERMISSION_BRIDGE_DIR` is set, when the copied bridge answers. First show with a headless stub that such a deny ends the prompt, for the session and for a stage agent, and record it under `## Spikes`; if it does not, leave that entry out and say so. And the `run` skill tells the session to call next-step.sh in the foreground with the Bash timeout at 600000.
      - One case joins the two ends of the dispatch record (2.6): a line next-on-agent-stop.py wrote, with `match` false, is the line next-run-summary.sh lists.
      - Three gaps of the inventory (6.3, rows 118, 55 and 20; section 6.6 says why each is here).
      - Row 118, the agent type. next-step.sh names it on the line the session reads: `DISPATCH agent=<type> <PN-DISPATCH line>`. `<type>` is `pipeline-next:` and the name of an agent file; the fresh executor and the CI fix run as `pipeline-next:executor` (spec 6.7). The `run` skill copies `agent=` into the Agent call's `subagent_type`. next-run-guard.py is also registered for PreToolUse on the `Agent` tool: a call whose prompt opens with `PN-DISPATCH ` is denied unless its `subagent_type` is the type next-step.sh names for that line, and the message names the right type. A call with no dispatch line passes. How the guard knows the type (the run state, or one table both read) is yours to choose. Show once with a headless stub that a plugin hook sees that call's `subagent_type` and prompt and that its deny stops it; record that under `## Spikes`, and `agent=` as a departure from the line of the spec's 5.4.
      - Row 55, a leak into the main checkout. When next-step.sh ends a call with agents out, it records the main checkout's `git status --porcelain --untracked-files=all` and a checksum of its pipeline.config, which is git-ignored and which next-check.sh reads. The flag lists every untracked file, so a new file in a folder that was already untracked shows. At the start of its next call it compares. A difference goes into the run state, and the file the `DONE` line names lists it as `LEAK: issues=<csv> paths=<csv>`, with every issue whose agent was out. The script repairs nothing, stashes nothing and does not stop the run: a path the owner changed looks the same. It does not see every write, and the pull request says so under `## Incident rules`: a write to a git-ignored path other than `pipeline.config`, the run's own state folder `.claude/scratch/pipeline-next/` included; a second write to a path that was already changed; a write outside the repository. Do not add a checksum of the state folder: the stop hook appends the dispatch record there while agents are out (2.6), so it would report a leak on every run.
      - Row 20, denial records. Each of the four new hooks calls `log_denial` of the copied hooks/_deny_log.py just before it denies or blocks a stop, imported as the copied hooks import it (a no-op when the import fails). That module writes only when `PIPELINE_LOGS_ENABLED` is true. Two of the four are WP5's files: add that call to them and change nothing else there.
    OWNS: plugins/next/skills/run/**; plugins/next/skills/status/**; plugins/next/scripts/next-intake.sh; plugins/next/scripts/next-issue-brief.sh; plugins/next/scripts/next-waves.sh; plugins/next/scripts/next-step.sh; plugins/next/scripts/next-status.sh; plugins/next/hooks/next-run-guard.py; plugins/next/hooks/next-no-ask.py; plugins/next/hooks/next-agent-guard.py; plugins/next/hooks/next-on-agent-stop.py; plugins/next/hooks/hooks.json; plugins/next/pipeline.config.example; tests/test-next-config-names.sh; tests/test-next-run.sh; tests/test-next-guards.sh; tests/fixtures/next-wp7/**
    OFF-LIMITS: everything else; gate files; every script and hook another package shipped, but for the one call in the two hooks of WP5 that OWNS names
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(next): WP7 run orchestration and status`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `for t in run guards; do bash tests/test-next-$t.sh; done | grep -o 'PASS: WP7-[0-9]*' | sort -u | wc -l` prints `10`, and both scripts exit 0
      - `bash tests/test-next-run.sh | grep -o -E 'PASS: WP7-1[a-z]' | sort -u | wc -l` prints `22`: one lettered case for each row of the table in the spec's section 5.3
      - `bash tests/test-next-run.sh | grep -c 'PASS: usage gate reads the config at a wave'` prints `1`: with `PIPELINE_USAGE_GATE_SEVEN_DAY_ENABLED="false"` in the fixture's pipeline.config, the stand-ins of 2.7 giving a weekly reading of 100 and no `PIPELINE_*` variable set, next-step.sh does not end the run
      - `bash tests/test-next-run.sh | grep -c 'PASS: usage gate reads the config on resume'` prints `1`: on the same fixture, the gate command inside the prompt in the file the `PAUSE` line names, run as printed in a shell with no `PIPELINE_*` and no `CLAUDE_PLUGIN_ROOT` variable and the `curl` stub of 2.7 on PATH, prints `decision=proceed reason=seven-day-muted`
      - `bash tests/test-next-run.sh | grep -c -E 'PASS: (WP7-[0-9a-z]+ )?(the PAUSE line names a file with the cron block|three issues make legs of two and one|the pr-eval dispatch writes its head to the issue file|the summary lists a mismatch the stop hook wrote|the brief names the comment filter by its full path)'` prints `5`
      - `bash tests/test-next-guards.sh | grep -c -E 'PASS: (WP7-[0-9a-z]+ )?the run skill calls next-step.sh with the 600000 timeout'` prints `1`
      - `bash tests/test-next-guards.sh | grep -c -E 'PASS: (WP7-[0-9a-z]+ )?a permission request is denied while a run is running'` prints `1`, or the pull request's `## Spikes` says a deny does not end the prompt
      - `jq -r '.hooks[][].hooks[].command' plugins/next/hooks/hooks.json | grep -o -E 'next-(run-guard|no-ask)\.py' | sort -u | wc -l` prints `2`
      - `jq -r '.hooks.PreToolUse[] | select((.matcher // "") | test("Agent")) | .hooks[].command' plugins/next/hooks/hooks.json | grep -c 'next-run-guard\.py'` prints `1`
      - `bash tests/test-next-run.sh | grep -c -E 'PASS: (WP7-[0-9a-z]+ )?(every agent type on a DISPATCH line is an agent the plugin ships|a file written into the main checkout while an agent was out is listed with its issue|a new file in a folder that was already untracked is listed|a changed pipeline.config while an agent was out is listed)'` prints `4`
      - `bash tests/test-next-guards.sh | grep -c -E 'PASS: (WP7-[0-9a-z]+ )?(a dispatch line sent to another agent type is denied|each of the four new hooks writes a denial record)'` prints `2`: the first also passes the same line with the type next-step.sh printed, and an Agent call with no dispatch line; the second sets `PIPELINE_LOGS_ENABLED=true`, drives each hook to a deny (in a temp copy of the plugin where a hook needs a red check, 2.12) and finds its name in `.claude/logs/hook-denials.jsonl`
      - `grep -c '^NEXT_REVERSE_CHECK=1' tests/test-next-config-names.sh` prints `1`, and `bash tests/test-next-config-names.sh` exits 0
      - `cat plugins/next/skills/run/SKILL.md plugins/next/skills/status/SKILL.md | wc -w` prints at most `1100`
      - `bash tests/test-next-words.sh`, `bash tests/test-next-build.sh` and `bash scripts/build-next-plugin.sh --check` exit 0
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 2.2)
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes|Incident rules)$'` prints `3`

### 5.10 `lab`: WP8, the enforcement experiment

    ROLE: lab
    GOAL: one report that names the lightest mechanism which makes a dispatch run at the model and effort the table says.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, section 10 and WP8 in section 11. Where the dispatches run: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2.11; dispatch nothing through your own Agent tool. Stub tasks only. Branch `claude/next-wp8`. Ground truth first (spike V3; what stage 2 saw of it is in section 6.1 of that document): if the effort a dispatch ran at cannot be observed, measure the model only and say so. Results go in results.tsv, tab-separated, with the header `mechanism condition dispatches compliant share` and one row for each of M1 to M5 in each of the conditions `fresh`, `long`, `compacted`. A cell a headless session cannot reach keeps its row with `0` dispatches, and the report names it. The pull request body has the two headings of section 2.9 of that document. The follow-up issue proposes building the chosen mechanism; you file it.
    OWNS: dev/experiments/model-effort-enforcement/**; docs/next-model-effort-enforcement.md
    OFF-LIMITS: everything else; gate files; plugins/next/; the main checkout
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging chore(next): WP8 model and effort enforcement experiment`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `awk -F'\t' 'NR>1 {print $1 "\t" $2}' dev/experiments/model-effort-enforcement/results.tsv | sort -u | wc -l` prints `15`
      - `grep -c -E '^Cells not reached: ' docs/next-model-effort-enforcement.md` prints `1`, and `awk -F'\t' 'NR>1 && $3<30 {print $1 "/" $2}' dev/experiments/model-effort-enforcement/results.tsv` prints only cells that line names
      - `grep -c -E '^Effort observed: (yes|no)$' docs/next-model-effort-enforcement.md` prints `1`
      - `grep -c -E '^Chosen mechanism: M[1-5]$' docs/next-model-effort-enforcement.md` prints `1`
      - `gh issue list --state open --search '"pipeline-next: enforce dispatch model and effort" in:title' --json number --jq length` prints `1`
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.11 `build`: WP9, documentation

    ROLE: build
    GOAL: pipeline-next has its own README and five documents, checked against the plugin by a test, and the root documents point to them.
    CONTEXT: Spec: docs/superpowers/specs/2026-12-20-pipeline-next-design.md, WP9 in section 11, with section 6.10. Common rules: docs/superpowers/plans/2026-12-21-pipeline-next-build.md, section 2; 2.7 for how operations.md shows the usage gate; "opens only after" in 2.12. Branch `claude/next-wp9`. Draft beside WP7, but open the pull request only after WP7's has merged and `staging` is taken in: the docs test reads the skill folders. Write what merged, departures included (2.9). WP7's tests/test-next-guards.sh forbids the word `manual-merge` in these documents. tests/test-readme-current.sh caps the root README at 240 lines and forbids a `## Usage` heading and any `.md#` link. tests/test-plan-issue-namespace.sh flags `/pipeline-next:<skill>` in the root README: the root README names the install line and the link, and no command.
      - Slices. At the same time: (a) README.md, docs/lifecycle.md and docs/reference.md, (b) docs/operations.md, docs/security.md and docs/migrating.md. Then: tests/test-next-docs.sh and the four root pointer edits.
      - Three things the documents must say, found by the brief check. docs/security.md: the copied enforce-comment-trust.py binds the owner's own session too, not only stage agents. docs/reference.md: a leg holds at most `PIPELINE_CAMPAIGN_MAX_BC` issues, default 2. docs/operations.md: three unchanged copies print text about the current plugin (`/pipeline:execute-issue-plan <N>`, `(issue #546)`, "before this issue is auto-planned"); list them as known wording.
      - Two more, from the amendment of 6.6, both in docs/operations.md: what a `LEAK:` line in a run's summary means (a path in the main checkout changed while those agents were out; nothing was repaired) and what the comparison does not see (a git-ignored path other than `pipeline.config`, the run's state folder included), and where a hook's denial is recorded (`.claude/logs/hook-denials.jsonl`, only with `PIPELINE_LOGS_ENABLED` true).
    OWNS: plugins/next/README.md; plugins/next/docs/**; tests/test-next-docs.sh; README.md; docs/getting-started.md; docs/plugin-architecture.md; docs/release-cadence.md
    OFF-LIMITS: everything else; gate files; skills, agents, scripts and hooks under plugins/next/
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging docs(next): WP9 documentation`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-next-docs.sh | grep -o 'PASS: WP9-[0-9]*' | sort -u | wc -l` prints `3`, and the script exits 0
      - `grep -c '/plugin install pipeline-next@claude-pipeline' README.md` prints `1`
      - `grep -l 'plugins/next/' docs/getting-started.md docs/plugin-architecture.md docs/release-cadence.md | wc -l` prints `3`
      - `grep -c 'PIPELINE_CAMPAIGN_MAX_BC' plugins/next/docs/reference.md` prints at least `1`, and `grep -c 'issue #546' plugins/next/docs/operations.md` prints at least `1`
      - `grep -c 'LEAK:' plugins/next/docs/operations.md` prints at least `1`, `grep -c 'git-ignored' plugins/next/docs/operations.md` prints at least `1`, and `grep -c 'hook-denials.jsonl' plugins/next/docs/operations.md` prints at least `1`
      - `bash tests/test-readme-current.sh`, `bash tests/test-plan-issue-namespace.sh` and `bash tests/test-next-guards.sh` exit 0
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 2.2)
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - `gh pr view <PR> --json body --jq .body | grep -c -E '^## (Departures from the spec|Spikes)$'` prints `2`

### 5.12 `plan`: the simulation suite's design

    ROLE: plan
    GOAL: one design document for the simulation suite that the owner can approve or correct section by section.
    CONTEXT: The owner's decision 9 in docs/superpowers/plans/2026-12-21-dev-acceleration-plan.md starts this once WP3 has merged, so the suite's issues can follow pipeline-next's issue contract (plugins/next/contract/issue-body.md). Start from what exists, listed in docs/superpowers/plans/2026-12-21-dev-structure-plan.md, section 11: dev/calib/slate/, the sandbox repository, scripts/calibration-run.sh and its arms, docs/retros/calib/, tokenomics, and the bug campaign's issues as replay material. Design only: no code, fixture, issue or campaign. What the owner wants the suite to answer is not recorded anywhere; put every such point under "Decisions for the owner" with a recommendation and do not assume it.
    OWNS: docs/superpowers/specs/2026-12-21-simulation-suite-design.md
    OFF-LIMITS: everything else; gate files; dev/calib/
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging docs(specs): simulation suite design`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `grep -c -E '^## (Goals|What exists today|Fixtures|Historical replay|Runs and measures|Work packages|Decisions for the owner)$' docs/superpowers/specs/2026-12-21-simulation-suite-design.md` prints `7`
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`

### 5.13 `trunk`: the second campaign

    ROLE: trunk
    GOAL: run #1762, #1769, #1785, #1786 and #1787 through the pipeline to merged pull requests, #1785 into the `next` branch.
    CONTEXT: docs/superpowers/plans/2026-12-21-dev-acceleration-plan.md, section 3 ("The `next` branch") and section 5. #1785, #1786 and #1787 are the three issues the `author` session created. Work in this order.
      Before step 1: (a) `( source ./pipeline.config && bash scripts/usage-gate.sh )`; if it prints `decision=halt-7d`, report that line and end with no lease. (b) `gh issue view 1785 --json labels --jq 'any(.labels[].name; . == "next")'` prints `true`; stop and report otherwise. (c) `bash dev/scripts/trunk-lease.sh acquire --role campaign --slate "1762 1769 1785 1786 1787"`; stop and report if it does not print `LEASE=held`.
      1. Bring `next` up to `staging`: `git fetch origin`, then `git merge-base --is-ancestor origin/next origin/staging`. If that exits non-zero, release the lease, report and end: `next` has commits `staging` lacks and the owner decides. If it exits 0: `git push origin origin/staging:refs/heads/next`, never with `--force`, and note the commit pushed.
      2. Run `/pipeline:fullsend --campaign 1762 1769 1785 1786 1787`. Its own gates decide and merge; #1785's pull request targets `next`. If it holds for the operator, park the issue with the reason and go on.
      3. For each merged issue, `bash scripts/cleanup-worktree.sh <issue number>`, never with `--force`. Keep a worktree that refuses and name it in the report.
      4. Bring the checkout level: `git fetch origin staging`, then `git merge --ff-only origin/staging` if it is behind.
      5. `bash dev/scripts/trunk-lease.sh release` as the last step, also when an earlier step failed.
    OFF-LIMITS: tracked files in the main checkout by hand; the untracked files already there; other issues; pull requests the campaign did not open; every `claude/` branch and its worktree; a forced push to any branch
    DONE: for each of the five issues, `gh issue view <N> --json state,labels --jq '"\(.state) \(any(.labels[].name; . == "merged"))"'` prints `CLOSED true`; for an issue the campaign held, the report quotes the campaign's own line that names the reason
      - `git fetch origin && git merge-base --is-ancestor <the commit pushed in step 1> origin/next` exits 0, and the report names that commit
      - `gh pr list --state merged --base next --search "1785 in:body" --json number --jq length` prints `1`, or the report quotes the line the campaign held #1785 with
      - `git status --porcelain --untracked-files=no` prints nothing, and `git rev-list --left-right --count HEAD...origin/staging` prints two zeros
      - `bash dev/scripts/trunk-lease.sh status` prints `LEASE=free`
    LEASE: campaign, slate "1762 1769 1785 1786 1787"

## 6. Spikes, fallbacks and the inventory

Stage 2 ran on 2026-12-22 as the three workflows of the plan's section 7: spikes (eight agents and one refuter), the incident-rule inventory (three readers and one merger) and the brief check (three checkers).

- **Every spike result is from headless Claude Code 2.1.353** (`claude -p` with a stub plugin in a scratch repository). The desktop app and an interactive terminal were not tried.
- A package reads its spikes' rows here (rule 2.1 step 3). V2, V3, V7 and V9 were not stage 2 spikes: the package runs them and records them in its pull request.
- "Fallback needed" answers the fallback the spec states for that spike.

### 6.1 Spike results

| Spike | Brief | Holds | Evidence | Fallback needed | What the builder takes from it |
|---|---|---|---|---|---|
| V1 | WP5 | partial | 8 runs, and 6 by the refuter. SubagentStop fires for a plugin agent in the foreground and in the background. A matcher `^pipeline-next:` is matched against the input's `agent_type`; it fires for `pipeline-next:worker` and not for a built-in agent. On exit 2 the agent works on and sees the hook's stderr: a token only the hook knew was written to a file by the agent. **Not uncapped:** with no tool call between stops, the 9th block in a row is ignored (the parent got `ACK 8`; the hook's log shows `stop=9 block`). With a tool call between, 9 of 9 blocks resumed (refuter: 12 of 12). A stderr of 12,027 and of 30,000 characters arrived whole; 60,075 came with `[10316 characters truncated]` in the middle. An entry with `"timeout": 3600` loaded and ran; a hook running past 600 s was not tried. | no (spec: `next-step.sh` drives the loop from `next-verify-executor.sh`) | The hook route stays. The hook counts its own blocks: `PIPELINE_NEXT_CHECK_RETRY_MAX` (3) is under the harness's 8 in a row. Keep the failure tail in stderr under 12,000 characters. Anchor the matcher: the compaction summariser raises SubagentStop with an empty `agent_type`, and an entry with no matcher fires for it. |
| V2 | WP5 | not a stage 2 spike | Known before: this repository's guard reads a subagent's first prompt from `agent_transcript_path` and has written audit records from it. Seen in passing: V1's SubagentStop input for a plugin agent carries `agent_transcript_path`. The first entry was not read. | none stated | WP5 runs it and records it in its pull request. |
| V3 | WP5, WP8 | not a stage 2 spike | Known before: the same guard records a subagent's model and effort (PR 1774, spike S9). Seen in passing: V1's SubagentStop input carries `model` and `effort.level`; in V4 each dispatched effort showed as the subagent transcript's `effort` and as the hook's `effort.level`. | spec: WP8 measures the model only; not shown to be needed | WP5 and WP8 run it and record it. |
| V4 | WP2 | partial | 6 runs. **Effort per dispatch holds:** `low`, `medium`, `high`, `xhigh` and `max` each showed as the subagent transcript's `effort` and the SubagentStop `effort.level`. **Model values: aliases only.** `sonnet`, `opus`, `haiku` and `fable` are accepted. Every full id is refused at dispatch: `InputValidationError ... "path": ["model"], "message": "Invalid option: expected one of \"sonnet\"\|\"opus\"\|\"haiku\"\|\"fable\""`. A full id works only in an agent's frontmatter `model:`. Values at dispatch beat the frontmatter, each on its own. With no effort given, a subagent on another model than its parent ran at `medium`. | none stated, so brief 5.4 is not amended (6.2) | The `model` of a dispatch is an alias, never a full id. The spec's 6.9 lets a role setting hold "aliases or full ids": a full id cannot go to the Agent tool as it is, so `next-resolve-role.sh` refuses such a setting or maps it to an alias. Which of the two is the builder's choice; the pull request records it as a departure from 6.9. Passing `effort` on every dispatch is already the spec, and this run shows why: without it the subagent ran at `medium`. |
| V5 | WP7 | yes | 9 runs, and the refuter's. Every Stop input carries `background_tasks`: `[]` with none running, and one entry for each running background agent, `{"id": ..., "type": "subagent", "status": "running", "description": ..., "agent_type": "pipeline-next:sleeper"}`; the array shrinks as agents finish. A background Bash command sits in the same array with `"type": "shell"`. Headless `claude -p` waits for its background agents, and Stop fires again when each finishes. After an exit 2 the next Stop shows `"stop_hook_active": true`. | no (spec: the guard reads open dispatches from the run file) | Count the entries with `type == "subagent"`. Keep the run-file read for a missing key only: the docs say the key is "present when the task registry is reachable". The guard's five blocks are under the harness's 8 in a row. |
| V6 | WP7 | yes | 5 runs, and the refuter's. `${CLAUDE_SESSION_ID}` is replaced before the model sees the skill. Its value equalled the hooks' `session_id` and the `session_id` of `out.json` in a new session, after `--resume`, after `--continue`, after a manual `/compact` and (refuter) after automatic compaction. `--fork-session` gave a new id in the skill and the hooks alike. There is no `CLAUDE_SESSION_ID` environment variable; `CLAUDE_CODE_SESSION_ID` holds the id in the Bash tool and in hook processes. | no (spec: key the run state by project) | Key the run state by the session id. SessionStart fires again with `source=resume` or `source=compact` under the same id: a hook must not reset the run state on those. `/clear` was not tried. |
| V7 | WP6 | a measurement, no fallback | stays in WP6 | — | in WP6's pull request |
| V8 | WP6 | yes | 6 runs in a temp clone, on pull request 1784; the sixth was added after the first review of this pull request. From a general-purpose subagent, from a plugin agent with no `tools` line (the spec's design) and from one whose `tools` lists Skill, the Skill call with `code-review` and `low 1784` runs a forked reviewer and returns its last text under the line `Skill "code-review" completed (forked execution).`; here that text was `(none)`. `(none)` at `low` and `[]` at `medium` mean no findings; a `medium` run returned four as a JSON array. A plugin agent whose `tools` line leaves Skill out reported "I have no Skill tool." Nothing was posted and nothing was denied. A `low` run took 10 to 23 s and 0.10 to 0.18 USD on Sonnet. | no (spec: pr-eval does its own bug pass) | The spec's line holds: an agent that omits `tools` has Skill, with every other tool. An agent that does carry a `tools` line must list Skill. `(none)` is a result, not a failure. The agent's own bug pass stays for the error path only: the call errors, or the result opens with "Could not read GitHub pull request". Levels `high` and above were not tried. |
| V9 | WP1, WP7 | not a stage 2 spike | stays in WP1: it needs the copies | spec: replace the script that misbehaves at the same name | in WP1's pull request. Row B3 of 6.4 bears on it. |
| V10 | WP6 | partial | A reading of the copied scripts and a run in a temp tree with stub `gh` and `git`; the refuter did both again. Only `fullsend-merge-loop.sh` (line 74) and `fullsend-merge-green.sh` (line 48) source the gate file. They use nothing from it but `auto_merge_should_fire`, always as `X=$(auto_merge_should_fire ...)`: the claim holds. **But the wrapper and the core define the same name.** A wrapper that sources the core and then calls that name calls itself without end: with `FUNCNEST=25` set to bound the run, `auto_merge_should_fire: maximum function nesting level exceeded`; without it bash ends in a segmentation fault (exit 139). With the core sourced inside a subshell, the unchanged loop printed `LOOP: issue=#101 pr=#7 outcome=block-lock-mismatch` and made no `gh` write. | yes, for the shared name (spec: wrap in a subshell); brief 5.8 is amended (6.2) | The wrapper's function calls the core as `( source "$dir/_auto-merge-gate-core.sh"; auto_merge_should_fire "$@" )`, with the parentheses. The refuter also ran a renamed copy of the core's function with no subshell. Without either, a second direct call skips the wrapper's checks. The wrapper is sourced into the loop: no `set`, `trap` or `exit` at its file scope. |
| V11 | WP7 | yes | 6 runs. The inputs of PreToolUse, PostToolUse and Stop carry `model` (a full id) and `effort.level`; those of SessionStart and UserPromptSubmit do not. The Bash tool's environment has `CLAUDE_EFFORT` and no variable for the model. The session's transcript, found from the session id alone, already held an assistant line with `message.model` and `effort` at the skill's first Bash call in 7 of 7 calls; that is a race. After `/model` and `/effort` in mid-session, every reading showed the new values on the next turn. | none stated; the mismatch line stays | Effort: `$CLAUDE_EFFORT` in the script's own environment. Model: a file that a PreToolUse hook of the plugin writes for the session, or else the transcript's last assistant line. Compare full ids, not aliases. The `run` skill carries no `model:` or `effort:` frontmatter, or the reading shows the pin. |
| V12 | WP3 | partial | 8 runs. The key is `disallowed-tools`. After the skill is invoked, by a slash command or through the Skill tool, `Write`, `Edit` and `NotebookEdit` are refused for the rest of that turn ("Permission to use Write has been denied."): also after other tool calls, after two automatic compactions, and in a subagent dispatched in that turn. **In the next turn of the same session the write succeeds.** A write through Bash (`echo x > f.txt`) is never covered. A skill without the key writes freely. | yes, in part (spec: read-only stays as skill text); brief 5.5 is amended (6.2) | Keep the frontmatter and keep read-only in the skill's text: `create-issues` runs over several turns. The acceptance case claims the invoking turn only. A `repro` agent dispatched in that turn has no `Edit`, `Write` or `NotebookEdit`, whatever its own `tools` says. |

**The refuter** ran V1, V5, V6 and V10 again from its own stubs before it read the first results.

| Spike | Agrees | Its own result | Difference |
|---|---|---|---|
| V1 | yes | partial | none of substance. It adds the 30,000-character stderr and the summariser's empty `agent_type`. |
| V5 | yes | yes | none. It adds: an agent that finished in mid-turn is absent from the next Stop's array. |
| V6 | yes | yes | none. It adds automatic compaction and `--fork-session`, which the first run had not tried. |
| V10 | partly | yes | The facts match. It judges the claim as written to hold, and shows that a renamed copy of the core's function works without a subshell. |

### 6.2 Briefs amended by a spike

Stage 2 changes a brief only where a spike needs the fallback the spec states (rule 2.10). Two spikes do. Each amendment is one new line under the brief's `CONTEXT`. No `OWNS` or `DONE` line changed.

| Brief | Spike | What the new line says |
|---|---|---|
| 5.5, WP3 | V12 | the fallback is needed in part: the frontmatter key and the read-only text both stay; the case claims the invoking turn only; what that means for a `repro` agent dispatched in the same turn |
| 5.8, WP6 | V10 | the subshell is needed, because the wrapper and the core share the function's name; nothing at the wrapper's file scope; one case calls the function twice |

Not amended:

- 5.4, WP2: V4 holds in part, but the spec states no fallback for it. The builder reads row V4 (rule 2.1 step 3). The amendment of 6.5 later put the alias rule into the brief.
- 5.7, WP5: V1 needs no fallback; its limits are in its row.
- 5.8, WP6, for V8: it holds.
- 5.9, WP7: V5, V6 and V11 hold.

### 6.3 The incident-rule inventory

The pass of the spec's section 4.4, over 38 files: the 18 `SKILL.md` files, the 16 reference files under `skills/`, the three files under `agents/` and `docs/operational-notes.md`, at `staging` `3180582`. No reader returned a rule from `skills/worktree-sync/SKILL.md`; the other 37 files have rows.

- **433 rules found, in 211 rows.** Rules that say the same thing are one row that names every source. Each reader row is in exactly one row: the sources sum to 433.
- **121 rows have a mechanism the spec names**: 116 with the package that ships it, and 5 (rows 207 to 211) that the spec leaves to the project's own check command or CI. **82 are dropped**, each with its reason. **8 matter to pipeline-next and no mechanism in the spec carries them**: each has a proposed mechanism and package, below.
- Checked here: every source path and line exists (a script over the 211 rows), and 12 rows were read against their source line. The mapping itself is the merger's reading of the spec; WP7's own pass (brief 5.9) starts from it and re-reads the three skills #1722 changes.
- "Spec" numbers in the table are line numbers of the spec. `/` joins lines of one source.

| Package | Rows | With a mechanism | Proposed, not in the spec | Dropped |
|---|---|---|---|---|
| WP1 | 43 | 39 | 4 | — |
| WP2 | 3 | 3 | — | — |
| WP3 | 3 | 3 | — | — |
| WP4 | 4 | 4 | — | — |
| WP5 | 18 | 16 | 2 | — |
| WP6 | 15 | 15 | — | — |
| WP7 | 38 | 36 | 2 | — |
| the project's own check command or CI | 5 | 5 | — | — |
| dropped | 82 | — | — | 82 |
| **Total** | 211 | 121 | 8 | 82 |

Dropped, by reason: the thing it guards is not ported (spec 4.3), 33 rows; dogfood-only or advice about this repository, 20; the stage, path, skill or lane it binds does not exist in pipeline-next, 15; superseded by a design choice of the spec, 14.

**The eight rows with a proposed mechanism.** The amendment of 6.5 put them into briefs 5.3, 5.7 and 5.9.

| Row | Rule | Proposed mechanism | Package |
|---|---|---|---|
| 37 | No positional or awk field reference (`$0` to `$9`) in a skill's bash fence; the harness rewrites them at load. | one case in `tests/test-next-words.sh`, which already reads the plugin's skill and agent text | WP1 |
| 38 | A registered hook must exist: a dangling registration denies every matched tool call. | one case in `tests/test-next-build.sh`: every command in the plugin's `hooks.json` resolves to a file in the plugin | WP1 |
| 39 | Never pipe into `grep -q` in a file that runs under pipefail. | the root lint's scan, over `plugins/next/scripts/next-*.sh`, as a case in `tests/test-next-build.sh` | WP1 |
| 40 | Init never overwrites an existing `pipeline.config`. | `next-init.sh` changes only the `PIPELINE_NEXT_*` lines it sets and leaves every other line as it was; one case | WP1 |
| 70 | Stage agents never merge, close issues or change lifecycle labels; only the run's scripts do. | `next-agent-guard.py` also denies `gh pr merge`, `gh issue close` and label edits from a stage agent; one case each | WP5 |
| 71 | One test file per runner call: `bash a.sh b.sh` runs only `a.sh` and reads green. | `next-check.sh` runs the acceptance command once per locked file unless the setting contains `{files}` | WP5 |
| 121 | A permission denial is final and bounded: skip the step, record it, go on; never hang. | `next-no-ask.py` also answers a permission request with deny while the run state is running | WP7 |
| 122 | A long orchestrator script call runs in the foreground with the Bash timeout at 600000. | the `run` skill's `next-step.sh` call passes that timeout, pinned by one case | WP7 |

**Gaps the merger noted inside rows that do have a mechanism**

- Row 55: `next-agent-guard.py` denies git that changes state outside the worktrees. A stage agent's file writes outside its worktree are not denied.
- Row 118: the dispatch line carries `role=`, while every hook keys on `agent_type`. A dispatch made with another agent type runs without the guard and the check on stop; `next-verify-executor.sh` is then the only backstop.
- Row 27: the spec leaves backgrounded test runs to the copied `enforce-test-timeout.py`, which exempts `run_in_background` (also row B32 of 6.4).
- Row 20: the four new hooks are not said to write denial records through the copied `_deny_log.py`.

Rows 55, 118 and 20 went into brief 5.9 through the amendment of 6.6. Row 27 was settled in 6.5 (row B32).

**The full inventory**

| # | Rule | Sources | Enforced today | In pipeline-next | Reason, spec line or proposal | Package |
|---|---|---|---|---|---|---|
| 1 | Reuse the shared campaign scripts unchanged; do not fork them. | skills/campaign/SKILL.md:46 | text only | `build-next-plugin.sh --check` | spec 155, 358 (copies are checked for drift in CI) | WP1 |
| 2 | The plugin writes nothing into the consumer's .claude/ skills, hooks, scripts, agents or settings. | docs/operational-notes.md:202-216, skills/tokenomics/SKILL.md:134 | script check-no-consumer-claude-writes.sh with its allow-list | `check-no-consumer-claude-writes.sh` and the init case | spec 167, 356, 362 | WP1 |
| 3 | Auto-merge only when the verdict is Approved and every check is SUCCESS, MERGEABLE and CLEAN; otherwise one block token. | skills/fullsend/SKILL.md:90-99, skills/fullsend/references/auto-merge-gate.md:7-11 | script auto-merge-gate.sh | copied `_auto-merge-gate-core.sh` | spec 50, 59; the wrapper's arms run first (244-249); a block token parks (127) | WP1 |
| 4 | The PR base must equal the base branch (next branch only with the next label); an empty base fails closed. | skills/fullsend/references/auto-merge-gate.md:13/21/38 | scripts auto-merge-gate.sh, fullsend-merge-green.sh; hook enforce-base-branch.py | copied `_auto-merge-gate-core.sh` | spec 50; next-labelled issues are held at intake (26, 110) | WP1 |
| 5 | A PR that changes a tests/test-cage-invariant-*.sh file is hard-blocked from auto-merge. | skills/fullsend/references/auto-merge-gate.md:19 | script auto-merge-gate.sh; test | copied `_auto-merge-gate-core.sh` | spec 50 (arm copied unchanged; its token parks, 127); the files are this repository's, so the arm is inert elsewhere | WP1 |
| 6 | Derive each issue's PR from its worktree branch, never from context; none or more than one open PR blocks. | skills/fullsend/references/pr-eval-preflight.md:5, skills/fullsend/references/auto-merge-gate.md:25 | scripts _fullsend-resolve-pr.sh, fullsend-preflight.sh; test | copied `_fullsend-resolve-pr.sh` | spec 50 | WP1 |
| 7 | Scripts resolve the main checkout and the PIPELINE_* config themselves; callers need no per-call environment prefix. | skills/fullsend/SKILL.md:21-24, skills/campaign/SKILL.md:21-24, skills/status/SKILL.md:137 | tests on skill Boot text; script _resolve-config.sh | copied `_resolve-config.sh` | spec 53, 163; the run skill calls one script (135) | WP1 |
| 8 | Each resume-cron firing re-runs the gate: proceed deletes the cron and resumes; halt-7d deletes it and never resumes. | skills/fullsend/references/usage-gate.md:31-33 | prompt text printed by arm-usage-resume-cron.sh; carried out by the model | copied `arm-usage-resume-cron.sh` | spec 48, 139 | WP1 |
| 9 | A skip decision at a cron firing does not resume a paused run before resume_at plus 10 minutes. | skills/fullsend/references/usage-gate.md:34, skills/evolve/SKILL.md:108 | prompt text printed by arm-usage-resume-cron.sh; no check | copied `arm-usage-resume-cron.sh` | spec 48, 139 | WP1 |
| 10 | Stray .claude/migration-cleanup-* files are never committed. | docs/operational-notes.md:98-100 | script check-branch-cruft.sh | copied `check-branch-cruft.sh` | spec 49, 68 (preflight runs it separately) | WP1 |
| 11 | Block the merge when a dispatched agent's logged output shows a capability refusal. | skills/fullsend/references/auto-merge-gate.md:17 | script check-capability-refusal.sh, called by the gate | copied `check-capability-refusal.sh` | spec 50; the core's arm is a no-op unless the caller sets its sources setting, and the spec names no caller that does | WP1 |
| 12 | The PR title is a conventional-commit title checked by check-conventional-title.sh; it becomes the changelog line. | skills/execute-issue-plan/SKILL.md:118 | scripts derive-pr-title.sh, check-conventional-title.sh; the re-check is text only | copied `check-conventional-title.sh` | spec 50; the copied merge loop only warns on it, and `derive-pr-title.sh` is not copied | WP1 |
| 13 | Clean merged worktrees through cleanup-worktree.sh, which refuses an open or missing PR without --force; no extra confirmation. | skills/status/SKILL.md:60/62, skills/status/references/housekeeping.md:89/100-104 | script cleanup-worktree.sh; test | copied `cleanup-worktree.sh` | spec 44; a requeue deletes the worktree at intake (145) | WP1 |
| 14 | Rebase only when the rebase-check helper prints REBASE=needed; read mergeability there. | skills/evaluate-issue-pr/SKILL.md:108/112 | script evaluate-issue-pr-rebase-check.sh; acting on it text only | copied `evaluate-issue-pr-rebase-check.sh` | spec 50; rebases belong to the merge loop (125, 242) | WP1 |
| 15 | Never squash-merge; merge with --merge --delete-branch. | skills/fullsend/SKILL.md:107 | test (no squash command in skills); merge scripts use --merge | copied `fullsend-merge-green.sh` | spec 50; hand merges are gone (30) | WP1 |
| 16 | Re-gate and re-read the base immediately before gh pr merge; a moved head never merges on a stale token. | skills/fullsend/references/auto-merge-gate.md:37-38 | script fullsend-merge-green.sh; test | copied `fullsend-merge-green.sh` | spec 50; its re-gate calls the wrapper's entry function (244) | WP1 |
| 17 | Merge synchronously, never --auto; on a head-out-of-date refusal re-gate and retry up to PIPELINE_MERGE_RETRY_MAX. | skills/fullsend/references/auto-merge-gate.md:39 | script fullsend-merge-green.sh | copied `fullsend-merge-green.sh` | spec 50 | WP1 |
| 18 | After the merge finalize labels through finalize-issue-labels.sh and close the issue explicitly; Closes #N fails off the default branch. | skills/fullsend/references/auto-merge-gate.md:42-43, skills/hotfix/SKILL.md:138/141/161 | scripts fullsend-merge-green.sh, finish-manual-merge.sh | copied `fullsend-merge-green.sh` | spec 45, 50, 98 | WP1 |
| 19 | A merged PR that only Refs the issue strips lifecycle labels, adds no merged label and leaves the issue open. | skills/fullsend/references/auto-merge-gate.md:44 | script fullsend-merge-green.sh; test | copied `fullsend-merge-green.sh` | spec 50, 53 (`_pr-closes-issue.sh`); executor PR bodies carry Closes #N (223) | WP1 |
| 20 | Every denying hook appends a record to hook-denials.jsonl, so a block is traced to a hook or to the harness. | docs/operational-notes.md:33-37 | hooks/_deny_log.py; test | copied `hooks/_deny_log.py` | spec 52 (copied as a module of the copied hooks); the four new hooks are not said to use it | WP1 |
| 21 | Never put a literal bracketed CI-skip marker in a commit message, PR title or PR body. | skills/execute-issue-plan/SKILL.md:87, skills/plan-issue/SKILL.md:78, skills/hotfix/SKILL.md:180 | hook check-ci-skip-markers.py | copied `hooks/check-ci-skip-markers.py` | spec 52 | WP1 |
| 22 | A PR off the worktree base is denied, except the exact release promotion shape with --head. | docs/operational-notes.md:28-32 | hook enforce-base-branch.py; test | copied `hooks/enforce-base-branch.py` | spec 44 | WP1 |
| 23 | gh pr create always passes --base and is refused when that is not the expected base branch. | skills/execute-issue-plan/SKILL.md:118/121, skills/hotfix/SKILL.md:113/181 | hook enforce-base-branch.py; gate block-base-mismatch | copied `hooks/enforce-base-branch.py` | spec 44 | WP1 |
| 24 | Work must not start from the wrong base branch: PRs would target the wrong base. | skills/status/references/housekeeping.md:15-18 | ask and abort are text only; hook enforce-base-branch.py | copied `hooks/enforce-base-branch.py` | spec 44; worktrees are cut from the fetched base by `setup-worktree.sh`; the question is gone (31) | WP1 |
| 25 | Fetch issue attachments only through filter-trusted-comments.sh fetch-attachments; a direct fetch-issue-attachments.sh call is denied. | skills/fullsend/SKILL.md:111, skills/plan-issue/SKILL.md:63/74 | hook enforce-comment-trust.py (this repository's settings only); test | copied `hooks/enforce-comment-trust.py` | spec 46, 63 (registered in the plugin's hooks file), 300 | WP1 |
| 26 | Read issue and PR comments only through filter-trusted-comments.sh; never a raw gh --json comments fetch. | skills/plan-issue/SKILL.md:42/179, skills/plan-issue/references/classification.md:5, skills/classify-issue/SKILL.md:48/61, skills/evolve/SKILL.md:70 | script filter-trusted-comments.sh; hook enforce-comment-trust.py (this repository's settings only) | copied `hooks/enforce-comment-trust.py` | spec 46, 63, 299, 301 | WP1 |
| 27 | Never background a test run or narrate a wait and yield; run tests in the foreground. | skills/fullsend/references/dispatch-routing.md:70, docs/operational-notes.md:87-96, skills/execute-issue-plan/SKILL.md:99 | hook enforce-test-timeout.py exempts run_in_background; wording pinned by tests; backstop verify-execute-completion.sh | copied `hooks/enforce-test-timeout.py` | spec 411 makes it the only rule on backgrounding, and it exempts `run_in_background`; the yield is caught by `next-on-agent-stop.py` and `next-verify-executor.sh` (215, 407) | WP1 |
| 28 | Every test-running Bash call passes Bash timeout 600000. | skills/execute-issue-plan/SKILL.md:75, skills/evaluate-issue-pr/SKILL.md:106, agents/stage-reader.md:7, agents/stage-executor.md:7, agents/tdd-implementer.md:39 | hook enforce-test-timeout.py | copied `hooks/enforce-test-timeout.py` | spec 52, 411 | WP1 |
| 29 | Preflight's body-contract fix only appends; an unreadable or empty PR body is a fatal block with no write. | skills/fullsend/references/pr-eval-preflight.md:23 | script pr-eval-preflight.sh | copied `pr-eval-preflight.sh` | spec 49, 96 | WP1 |
| 30 | A PR body claims standing failures only on a qualifier such as pre-existing, never on a bare fail. | skills/fullsend/references/pr-eval-preflight.md:23 | script pr-eval-preflight.sh | copied `pr-eval-preflight.sh` | spec 49 | WP1 |
| 31 | Untouched failing tests are listed under Pre-existing failures in the PR body; a subject test is never pre-existing. | skills/execute-issue-plan/SKILL.md:99, skills/evaluate-issue-pr/SKILL.md:50 | scripts pr-eval-preflight.sh (body-contract arm), evaluate-issue-pr-subject.sh; verdict text only | copied `pr-eval-preflight.sh` | spec 49, 223; the subject check is not copied: a locked acceptance test must be green in `next-check.sh` (213) | WP1 |
| 32 | Call setup-worktree.sh with an allowed-prefix branch and the bare issue number, never the number alone. | skills/fullsend/SKILL.md:176/182 | script setup-worktree.sh rejects it | copied `setup-worktree.sh` | spec 44 | WP1 |
| 33 | Keep worktrees under .claude/worktrees/; no //-prefixed paths and no substring path matching. | docs/operational-notes.md:25-27, skills/hotfix/SKILL.md:179 | text only | copied `setup-worktree.sh` | spec 44, 307 | WP1 |
| 34 | A worktree run must find its config: pipeline.config is gitignored and may be missing there. | docs/operational-notes.md:129-145 | script setup-worktree.sh copies the file; the derive fallback is text only | copied `setup-worktree.sh` | spec 44; `next-check.sh` reads the main checkout's file anyway (221) | WP1 |
| 35 | Lifecycle label flips go through transition-issue.sh, never a raw gh issue edit. | skills/fullsend/SKILL.md:146, skills/fullsend/references/dispatch-routing.md:38-46, skills/evaluate-issue-plan/SKILL.md:145/147 | scripts transition-issue.sh, fullsend-approve.sh; test | copied `transition-issue.sh` | spec 45, 100, 439 | WP1 |
| 36 | The usage gate is fail-open: call it with \|\| true; a skip decision continues the run. | skills/fullsend/references/usage-gate.md:10-13/18 | script usage-gate.sh; test | copied `usage-gate.sh` | spec 48; briefs 2.7 wraps it at the same name | WP1 |
| 37 | No positional or awk field reference ($0-$9) in a skill's bash fence; the harness rewrites them at load. | docs/operational-notes.md:260-267, skills/evolve/SKILL.md:33/96 | test test-skill-fence-positional-args.sh (root skills/ only) | proposed, not in the spec | one case in WP1's tests/test-next-words.sh, which already reads the plugin's skill and agent text, failing on $0-$9 inside a fence | WP1 |
| 38 | A registered hook must exist: a dangling registration denies every matched tool call; retire a hook through a fail-open stub. | docs/operational-notes.md:345-357 | test test-plugin-manifest-hooks-exist.sh (root and lite manifests only) | proposed, not in the spec | one case in tests/test-next-build.sh: every command in plugins/next/hooks/hooks.json resolves to a file in the plugin; it then covers WP5's and WP7's entries | WP1 |
| 39 | Never pipe into grep -q in a file that runs under pipefail. | docs/operational-notes.md:369-376/403-416 | test test-no-pipefail-filter-pipe-grep-q.sh (tests/ and root scripts/ only) | proposed, not in the spec | the same scan over plugins/next/scripts/next-*.sh as a case in tests/test-next-build.sh, so later packages' scripts are covered | WP1 |
| 40 | Init never overwrites an existing pipeline.config. | skills/init/SKILL.md:52-53/78 | script init.sh refuses without --force | proposed, not in the spec | `next-init.sh` changes only the `PIPELINE_NEXT_*` lines it sets and leaves every other line byte-identical; one WP1 case (spec 167 says only that init records in the file) | WP1 |
| 41 | Do not hardcode CLAUDE_PLUGIN_ROOT; resolve the plugin root at run time. | skills/doctor/SKILL.md:70-71 | script doctor.sh check | replaced `_resolve-plugin-root.sh` | spec 68, 163 | WP1 |
| 42 | Keep defaulted settings commented out in the config example; the read site owns the default. | skills/doctor/SKILL.md:137, skills/visualize/SKILL.md:62 | test test-doctor-golden-seed-set.sh | the plugin's config example and its names test | spec 257, 313, 363 | WP1 |
| 43 | The load-bearing guard hooks must be registered; a missing or drifted registration is surfaced. | skills/status/references/housekeeping.md:20/24, skills/doctor/SKILL.md:58/92 | scripts check-base-branch-hook-wiring.sh, doctor.sh | the plugin's hooks file and the closure test | spec 57-58, 162, 356, 359 | WP1 |
| 44 | One resolver decides every dispatch's model and effort; no skill hand-applies or duplicates the decision. | skills/fullsend/references/dispatch-routing.md:94, skills/campaign/SKILL.md:48 | script resolve-execute-dispatch.sh; test | `next-resolve-role.sh` | spec 260, 283 | WP2 |
| 45 | PR evaluation runs on its pinned model and is never gated down. | skills/fullsend/references/dispatch-routing.md:106, skills/evaluate-issue-pr/SKILL.md:23 | scripts resolve-stage-model.sh, resolve-execute-dispatch.sh | `next-resolve-role.sh` (gate floor) | spec 258-259, 375 | WP2 |
| 46 | High-uncertainty issues (concurrency, auth, lock, security, crypto, migration, data-loss) are routed to Opus. | skills/fullsend/references/dispatch-routing.md:103 | scripts resolve-execute-dispatch.sh, _high-uncertainty-match.sh | `next-resolve-role.sh` (keyword fallback) | spec 278, 373 | WP2 |
| 47 | Issue bodies match the body contract exactly. | skills/create-issues/SKILL.md:141/164 | test test-consumer-contract.sh (byte comparison) | body validator `next-validate-issue-body.sh` | spec 64, 175, 383 | WP3 |
| 48 | create-issues never edits source, writes files or drafts an implementation plan. | skills/create-issues/SKILL.md:32/40-43, skills/create-issues/SKILL.md:48 | frontmatter allowed-tools omits Write and Edit; the Bash limits are text only | create-issues frontmatter `disallowed-tools` | spec 178, 384 (V12); writes through Bash stay text | WP3 |
| 49 | Default to one issue when slices overlap files; split only on independent surfaces. | skills/create-issues/SKILL.md:49-53 | test (phrase presence only) | create-issues skill, with the owner present | spec 177 [Decided]; overlapping issues are serialized anyway (209, 431) | WP3 |
| 50 | A RED must fail for its stated reason, not an incidental one (argument error, missing file, import error, wrong path). | skills/evaluate-issue-pr/SKILL.md:45, skills/evaluate-issue-plan/SKILL.md:49, agents/tdd-implementer.md:27/33 | text only (wording pinned by test) | acceptance agent's fixed steps | spec 187; `next-step.sh` re-runs the tests (189, 433) and pr-eval checks again (232) | WP4 |
| 51 | The executor edits no test outside those sanctioned; a test it thinks wrong is reported, never worked around. | skills/fullsend/references/dispatch-routing.md:70 | text only | the lock, `next-lock.sh` | spec 34, 195, 394 | WP4 |
| 52 | Take the pipeline's own artifact comment only from a trusted author; trust beats recency. | skills/execute-issue-plan/SKILL.md:45/47/53, skills/evaluate-issue-pr/SKILL.md:54, skills/evaluate-issue-plan/SKILL.md:58 | scripts *-fetch-plan.sh through filter-trusted-comments.sh; tests | the lock, `next-lock.sh` | spec 304, 397 (the plan comment's place is taken by the lock manifest) | WP4 |
| 53 | No production code before a failing test exists. | agents/tdd-implementer.md:17/19/48 | text only; audit-compliance.sh reports afterwards | the lock, `next-lock.sh` | spec 10, 187-189 (the acceptance commit is locked before the executor starts) | WP4 |
| 54 | Stray commits on the local base branch are detected after each batch; unsafe drift halts. | skills/fullsend/references/post-dispatch-verification.md:31-40, skills/fullsend/references/campaign-mode.md:25/27-31 | script check-base-ref-drift.sh; running it is text only | `next-agent-guard.py` | spec 411 (the commit is denied; the drift check itself is not copied) | WP5 |
| 55 | A subagent's git leak into the main checkout is detected per dispatch and attributed to that agent. | skills/fullsend/references/post-dispatch-verification.md:42-50, skills/fullsend/references/post-dispatch-verification.md:54-62/66, skills/fullsend/references/post-dispatch-verification.md:63-64 | script verify-execute-completion.sh --clean-main; stash discipline text only | `next-agent-guard.py` | spec 411 (mutating git outside the worktrees is denied); no after-dispatch clean check is ported, and file writes outside the worktree are not denied | WP5 |
| 56 | Stage only explicit paths; never git add -A, git add . or git add -u. | skills/fullsend/references/dispatch-routing.md:70, skills/execute-issue-plan/SKILL.md:152 | text only; check-branch-cruft.sh is a backstop on the committed diff | `next-agent-guard.py` | spec 411 | WP5 |
| 57 | Commit only on the feature branch inside the worktree; never stage or commit in the main checkout. | skills/fullsend/references/dispatch-routing.md:70, skills/fullsend/references/dispatch-routing.md:70, skills/execute-issue-plan/SKILL.md:153 | text only (wording pinned by tests); clean-main detects afterwards | `next-agent-guard.py` | spec 411 (mutating git outside .claude/worktrees/ and a commit on the base branch are denied) | WP5 |
| 58 | On unexpected changes report the observed facts and stop; never blame a concurrent writer nobody observed. | skills/fullsend/references/dispatch-routing.md:70, skills/execute-issue-plan/SKILL.md:154 | text only (wording pinned by test) | `next-agent-guard.py` | spec 411 (the cause, unanchored git in the main checkout, is denied) | WP5 |
| 59 | Never commit to the base or release branch; issue work goes through a worktree, a feature branch and a PR. | skills/execute-issue-plan/SKILL.md:87, agents/tdd-implementer.md:54, skills/status/SKILL.md:123/125 | text only | `next-agent-guard.py` | spec 411 (stage agents only; the owner's own session is not denied) | WP5 |
| 60 | The check runs the project's own test command, never a plugin script, with no agent-set PIPELINE_* values. | skills/fullsend/references/dispatch-routing.md:70 | text only (wording pinned by test) | `next-check.sh` | spec 221, 408 | WP5 |
| 61 | Test and monitor output goes to a known path inside the project, never the system temp dir. | docs/operational-notes.md:20-24, skills/execute-issue-plan/SKILL.md:98 | text only; fullsend-dispatch-specs.sh emits OUTDIR= | `next-check.sh` | spec 221 (`log=<path>`), 404 (the failure tail is handed back) | WP5 |
| 62 | A re-dispatched worker that builds an unrelated feature must not get through. | docs/operational-notes.md:69-85 | text only | `next-check.sh` | spec 213 (the locked acceptance tests must pass), 232; the salvage steps are operator advice and are not kept | WP5 |
| 63 | Test runs are sequential and bounded; never an unbounded sweep or concurrent suite runs. | skills/execute-issue-plan/SKILL.md:93/155 | text only; a test checks the configured command has a stdin guard | `next-check.sh` | spec 213, 323 (`PIPELINE_NEXT_CHECK_TIMEOUT_SECS`), 410 | WP5 |
| 64 | Tests are green before work is offered as a PR; never commit past a red test. | skills/fullsend/references/dispatch-routing.md:70, skills/execute-issue-plan/SKILL.md:98 | text only | `next-on-agent-stop.py` | spec 213, 215, 404 (it runs `next-check.sh` and blocks the stop on red) | WP5 |
| 65 | No output pipes on gating commands and no inline sleep or grep polling loops. | skills/fullsend/references/dispatch-routing.md:70, skills/execute-issue-plan/SKILL.md:156, skills/status/references/anti-patterns.md:3 | script wait-for-sentinel.sh; lint of SKILL.md text only | `next-on-agent-stop.py` | spec 215, 221 (the hook runs the check and reads its exit code itself); agents never wait for CI (78) | WP5 |
| 66 | A refused Write or Edit is no reason to stop or hand back; continue another way. | skills/execute-issue-plan/SKILL.md:75, agents/tdd-implementer.md:44 | text only (wording pinned by test) | `next-on-agent-stop.py` | spec 215, 404 (an executor cannot stop on a red check; bounded, 115-117) | WP5 |
| 67 | After each dispatch compare the expected with the observed model; report a mismatch, never halt. | skills/fullsend/references/post-dispatch-verification.md:23-29 | script verify-execute-completion.sh --verify-dispatch; running it text only | `next-on-agent-stop.py` (dispatch record) | spec 406, 261, 377 | WP5 |
| 68 | An executor is finished only when a script verifies branch pushed, PR open and label set, never on its report. | skills/fullsend/references/post-dispatch-verification.md:3-9, skills/fullsend/references/dispatch-routing.md:70 | script verify-execute-completion.sh; wording pinned by tests | `next-verify-executor.sh` | spec 215, 407 | WP5 |
| 69 | The executor stops once its PR is open; no re-check, cleanup, wait or poll loop. | skills/execute-issue-plan/SKILL.md:149/158 | text only (wording pinned by test) | `next-verify-executor.sh` | spec 95, 407 (the script sets pr-open); agents never wait for CI (78) | WP5 |
| 70 | Stage agents never merge, close issues or flip lifecycle labels; only the run's scripts do. | skills/fullsend/SKILL.md:103/107, skills/fullsend/references/pr-eval-preflight.md:27, skills/fullsend/references/auto-merge-gate.md:5, skills/execute-issue-plan/SKILL.md:157, skills/evaluate-issue-pr/SKILL.md:140/145 | test on skill wiring; the gate script does not merge; the agent's restraint is text only | proposed, not in the spec | `next-agent-guard.py` also denies `gh pr merge`, `gh issue close` and label edits from a stage agent, one WP5 case each; spec 411 lists git commands only, and 251 and 241 say who merges and posts, not who may not | WP5 |
| 71 | One test file per runner call: bash a.sh b.sh runs only a.sh and reads green. | skills/fullsend/references/dispatch-routing.md:70, skills/plan-issue/SKILL.md:129, agents/tdd-implementer.md:56 | test test-one-test-file-per-bash.sh (skill and agent fences only) | proposed, not in the spec | `next-check.sh` runs the acceptance command once per locked file unless the setting contains `{files}`, and the re-run in `next-step.sh` does the same; the default of spec 321 appends the whole list to `PIPELINE_TEST_CMD` | WP5 |
| 72 | A blocked PR gets one comment and leaves the merge path without stopping its siblings. | skills/fullsend/references/auto-merge-gate.md:46-48 | script fullsend-block-merge.sh (adds manual-merge) | `fullsend-block-merge.sh` replacement | spec 68, 424 (it parks; no manual-merge label) | WP6 |
| 73 | No checks is never CI green; an empty rollup just after a push must not greenlight. | skills/fullsend/references/pr-eval-preflight.md:38, skills/fullsend/references/pr-eval-preflight.md:42-46 | scripts evaluate-issue-pr-checks.sh, pr-eval-preflight.sh, auto-merge-gate.sh | gate wrapper | spec 248 (arm 3, `block-no-ci`, with the settle reads), 108, 122 | WP6 |
| 74 | block-ci and pending are transient: CI reaches a terminal state before the PR counts as blocked. | skills/fullsend/SKILL.md:245 | scripts fullsend-merge-loop.sh, check-ci-fix-loop.sh | merge loop | spec 126, 251 | WP6 |
| 75 | A pending block-ci gets one bounded wait and a failed one a single rerun of the failed jobs. | skills/fullsend/references/auto-merge-gate.md:26 | script fullsend-merge-loop.sh | merge loop | spec 50, 126 | WP6 |
| 76 | block-mergestate and block-mergeable are re-gated until they settle, then deferred a bounded number of times. | skills/fullsend/references/auto-merge-gate.md:46 | scripts fullsend-merge-loop.sh, auto-merge-gate.sh | merge loop | spec 126, 248 | WP6 |
| 77 | A repeated needs-fix, or one past PIPELINE_REBASE_FIX_MAX, is blocked and gets no further rebase fix. | skills/fullsend/references/auto-merge-gate.md:55 | script fullsend-merge-loop.sh | merge loop | spec 125 (then park `rebase-conflict`) | WP6 |
| 78 | After an evaluator push, CI is waited for to a terminal state before a verdict counts. | skills/evaluate-issue-pr/SKILL.md:88/101, skills/evaluate-issue-pr/references/rebase-reeval.md:19 | hook enforce-ci-wait.py; script await-pr-checks.sh | merge loop | spec 78 (agents never wait), 251; a moved head that fails the check posts nothing (421) | WP6 |
| 79 | The evaluator fixes only small problems, in at most three files with no new design decision; it flags the rest. | skills/evaluate-issue-pr/SKILL.md:27 | text only | `next-eval-fix-check.sh` | spec 233, 240, 420-421 | WP6 |
| 80 | An evaluating agent writes only scratch files and its allowed fix commits. | agents/stage-reader.md:7 | text only | `next-eval-fix-check.sh` | spec 240, 420 (run by the agent guard before a pr-eval commit) | WP6 |
| 81 | Planned work that is missing from the tree counts as missing. | skills/evaluate-issue-pr/SKILL.md:69 | text only | `next-post-eval.sh` | spec 232, 419 (an unmapped case posts Flagged) | WP6 |
| 82 | The verdict is posted as an evaluation comment on the PR only. | skills/evaluate-issue-pr/SKILL.md:114 | script auto-merge-gate.sh reads PR comments only; the no-mirror rule is text only | `next-post-eval.sh` | spec 241 | WP6 |
| 83 | The evaluator reads the project's rules and the issue's scratch files before scoring. | skills/evaluate-issue-pr/SKILL.md:65 | text only | `next-pr-eval-context.sh` | spec 231, 305 | WP6 |
| 84 | Every guard claim is executed with a negative control; an unexecuted claim is never reported as verified. | skills/evaluate-issue-pr/SKILL.md:41/43/46/48/77, skills/evaluate-issue-plan/SKILL.md:45/47/50/52/98 | text only (block pinned by test) | pr-eval agent's fixed steps | spec 232, 239 | WP6 |
| 85 | The evaluator judges from the issue, the diff and the code, never from the executor's logs. | skills/evaluate-issue-pr/SKILL.md:143 | text only | pr-eval agent's fixed steps | spec 229 (one independent pr-eval), 232 | WP6 |
| 86 | Never mock the system under test. | agents/tdd-implementer.md:55 | text only | pr-eval agent's fixed steps | spec 239 (verify observes the running app), 232 | WP6 |
| 87 | Tracker issues are coordination artifacts: never planned, executed or given a PR. | skills/execute-issue-plan/SKILL.md:112, skills/status/SKILL.md:170, skills/status/references/tracker-filter.md:5/30, skills/create-issues/SKILL.md:167/194 | script derive-pr-title.sh; test on the status filter fence | `next-intake.sh` | spec 182 (only `ready` issues run), 179 (grouping issues carry needs-consolidation), 110 | WP7 |
| 88 | Run the opener-association gate first; an untrusted opener gets one refusal comment and the human label, nothing else. | skills/evaluate-issue-plan/SKILL.md:62/67, skills/plan-issue/SKILL.md:36/180, skills/classify-issue/SKILL.md:29/62, skills/classify-issue/SKILL.md:29/63 | scripts plan-issue-trust-gate.sh, refuse-untrusted-opener.sh; tests | `next-intake.sh` | spec 46, 109, 298 | WP7 |
| 89 | Issues labelled human, brainstorm, later or excluded never enter an autonomous run. | skills/status/SKILL.md:97/168, skills/create-issues/SKILL.md:195 | status filter fence; tests | `next-intake.sh` | spec 110, 332 | WP7 |
| 90 | Next-labelled issues are handled by rule, not by a manual gate or by switching the orchestrator's branch. | skills/status/references/housekeeping.md:35/56 | text only | `next-intake.sh` | spec 26, 110 (held at intake) | WP7 |
| 91 | Read the issue's ingested attachments once before working; never re-fetch them. | skills/execute-issue-plan/SKILL.md:57, skills/plan-issue/references/classification.md:89 | text only | `next-issue-brief.sh` | spec 299-300 (brief and attachments in scratch, mirrored into the worktree) | WP7 |
| 92 | Attachments are fetched at one sanctioned step; status and discovery never fetch. | skills/status/SKILL.md:193, skills/status/references/status-table.md:79 | text only | `next-issue-brief.sh` | spec 300 | WP7 |
| 93 | Unattended, no agent ends a turn on a question; it takes the documented default and continues. | skills/fullsend/SKILL.md:76, skills/fullsend/references/dispatch-routing.md:70, docs/operational-notes.md:242-249 | hook enforce-ci-wait.py in part; wording pinned by test | `next-no-ask.py` | spec 31, 143, 436; with `next-run-guard.py` on Stop (435) | WP7 |
| 94 | The orchestrator waits for PR CI itself and never yields or backgrounds the wait. | skills/fullsend/SKILL.md:82, docs/operational-notes.md:251-258 | hook enforce-ci-wait.py (headless only, cap 40) | `next-run-guard.py` | spec 78, 138 (`WAIT reason=ci`), 435 | WP7 |
| 95 | A PR that is not green is never merged and nobody is asked; the green ones merge. | skills/fullsend/SKILL.md:78, skills/fullsend/SKILL.md:264 | text only; fullsend-merge-green.sh refuses a non-green re-gate | `next-step.sh` | spec 30, 127, 251 | WP7 |
| 96 | On red CI retry within the budget, then flag the issue and continue the wave. | skills/fullsend/SKILL.md:80 | script check-ci-fix-loop.sh; continuing is text only | `next-step.sh` | spec 121, 74 (it reuses that script's two settings), 104 | WP7 |
| 97 | Each wave's worktree is cut from the fetched base tip, so it holds earlier waves' merges. | skills/fullsend/SKILL.md:152/182 | script setup-worktree.sh --base; passing the flag is text only | `next-step.sh` | spec 133 (it does the script work), 189, 219 (`base=`) | WP7 |
| 98 | Dispatch only the current wave's issues, in one message; no cross-wave concurrency. | skills/fullsend/SKILL.md:183/185 | text only | `next-step.sh` | spec 137, 189 | WP7 |
| 99 | CI gating must not switch on or off through the spelling of a default. | skills/fullsend/SKILL.md:195 | test test-ci-gating-default-agreement.sh | `next-step.sh` | spec 60 (it exports `PIPELINE_CI_CHECK_ENABLED=true`), 108 | WP7 |
| 100 | Preflight runs before evaluation; on a block no evaluator is dispatched. | skills/fullsend/SKILL.md:204-206, skills/fullsend/references/pr-eval-preflight.md:34-35 | scripts fullsend-preflight.sh, pr-eval-preflight.sh; obeying the line is text only | `next-step.sh` | spec 96, 121 | WP7 |
| 101 | Wave N's PRs merge before wave N+1 is set up; the base advances by fetch only, never checkout or pull. | skills/fullsend/SKILL.md:235-239, skills/fullsend/references/campaign-mode.md:26 | text only (wording pinned by test) | `next-step.sh` | spec 133, 189 | WP7 |
| 102 | A blocked PR halts only its dependency closure; independent issues proceed; merged work is never rolled back. | skills/fullsend/SKILL.md:243-248, skills/fullsend/references/campaign-mode.md:90-96 | scripts plan-waves.sh --emit-edges, plan-campaign.sh closure; applying it is text only | `next-step.sh` | spec 104, 430 | WP7 |
| 103 | On pause-5h arm the resume cron and stop without asking; labels untouched; the gate runs only between waves. | skills/fullsend/references/usage-gate.md:4/19, skills/fullsend/references/usage-gate.md:28 | text only | `next-step.sh` | spec 128, 139, 434 | WP7 |
| 104 | On halt-7d stop with no schedule and report the manual resume command; never auto-resume. | skills/fullsend/references/usage-gate.md:35, skills/evolve/SKILL.md:112 | script usage-gate.sh decides; obeying it is text only | `next-step.sh` | spec 129 | WP7 |
| 105 | An evaluator that returns without a posted verdict has failed. | skills/fullsend/references/pr-eval-preflight.md:27 | wording pinned by test; hook enforce-ci-wait.py | `next-step.sh` | spec 111 (one re-dispatch, then park `eval-missing`) | WP7 |
| 106 | The evaluator re-runs none of preflight's checks and reads no CI rollup. | skills/fullsend/references/pr-eval-preflight.md:27/33, skills/evaluate-issue-pr/SKILL.md:80/82/85/86 | test; hook enforce-ci-wait.py | `next-step.sh` | spec 78, 96; `enforce-ci-wait.py` is not copied, so the wedge it caused is gone | WP7 |
| 107 | A preflight write to the PR body is surfaced in the run's output. | skills/fullsend/references/pr-eval-preflight.md:36 | text only | `next-step.sh` | spec 36, 96 (the `PREFLIGHT=` line is copied by the orchestrator) | WP7 |
| 108 | A dropped-out agent is not resumed or re-prompted: one fresh dispatch, then the issue is recorded and the wave continues. | skills/fullsend/references/post-dispatch-verification.md:14-19, skills/fullsend/references/post-dispatch-verification.md:17/21 | text only (wording pinned by test) | `next-step.sh` | spec 111, 104 | WP7 |
| 109 | A capability-refused block is routed to an outcome, not left standing. | skills/fullsend/references/auto-merge-gate.md:49 | text only | `next-step.sh` | spec 127 (any other gate token parks `gate-<token>`) | WP7 |
| 110 | On needs-fix, conflict or dirty worktree, one executor dispatch rebases, resolves and pushes. | skills/fullsend/references/auto-merge-gate.md:54, skills/fullsend/references/auto-merge-gate.md:54 | prompt wording pinned by test; script fullsend-merge-rebase.sh reports the files | `next-step.sh` | spec 125 | WP7 |
| 111 | A rebased PR is evaluated again after a fresh preflight. | skills/fullsend/references/auto-merge-gate.md:54 | text only | `next-step.sh` | spec 125, 242 (verdict superseded first, then pr-eval again) | WP7 |
| 112 | PR evaluation is always a separate agent, never the executor. | skills/fullsend/references/dispatch-routing.md:66/68/92 | text only (wording pinned by test) | `next-step.sh` | spec 97, 229 | WP7 |
| 113 | A CI fix works on the existing PR: no new PR, no label change, a follow-up commit. | skills/execute-issue-plan/references/ci-fix-mode.md:3 | text only (clauses pinned by test) | `next-step.sh` | spec 121, 223 (`task=ci-fix`) | WP7 |
| 114 | A red PR never receives an Approved verdict. | skills/evaluate-issue-pr/SKILL.md:80/99 | hook enforce-ci-wait.py; scripts pr-eval-preflight.sh, auto-merge-gate.sh | `next-step.sh` | spec 121 (red CI: a CI-fix dispatch, the verdict superseded first), 59-60 | WP7 |
| 115 | Resume only through the one recurring cron whose arguments the script prints; never ScheduleWakeup, never hand-built arguments. | skills/fullsend/references/usage-gate.md:5/19, skills/fullsend/references/usage-gate.md:6/21-27, skills/evolve/SKILL.md:109 | script arm-usage-resume-cron.sh; test; the CronCreate call is model-made | `next-step.sh` (`PAUSE` line) | spec 139 | WP7 |
| 116 | Every dispatch and re-dispatch passes a resolved model and effort; an unpinned dispatch inherits the session's. | skills/fullsend/SKILL.md:122/134/140/211/215, skills/fullsend/references/dispatch-routing.md:48/95 | script resolve-stage-model.sh; passing the values is text only | `next-step.sh` (PN-DISPATCH line) | spec 219, 284; how it is enforced is WP8's experiment (263) | WP7 |
| 117 | Prompts name the branch setup-worktree.sh printed, never the one requested. | skills/fullsend/SKILL.md:182 | text only (wording pinned by test) | `next-step.sh` (PN-DISPATCH line) | spec 219 (`branch=`) | WP7 |
| 118 | A dispatch names the exact agent type; a guessed name is not in the registry and fails. | skills/fullsend/references/dispatch-routing.md:9-12/90 | tests on skill text | `next-step.sh` (PN-DISPATCH line) | spec 137, 217, 219; the line carries `role=`, not the agent type, and the hooks key on `agent_type` | WP7 |
| 119 | Slash-command arguments reach a script only if the skill text passes them. | skills/plan-issue/SKILL.md:21/23 | text only | `next-step.sh` (the run skill's one call) | spec 135, 163 | WP7 |
| 120 | Every dispatch stage runs under the concurrency caps; never a flat parallel blast, even of read-only agents. | skills/fullsend/references/campaign-mode.md:7/11, docs/operational-notes.md:185-190 | script plan-campaign.sh caps execute legs only; the rest is text | `next-waves.sh` | spec 92, 209; the acceptance stage runs per wave (189) | WP7 |
| 121 | A permission denial is final and bounded: skip the step, record it, continue; never hang or retry in a loop. | skills/fullsend/SKILL.md:81, skills/evolve/SKILL.md:111 | text only; hook permission-bridge.py denies on timeout, but only when a launcher sets its queue dir | proposed, not in the spec | `next-no-ask.py` also answers a PermissionRequest with deny while the run state is running; the step then ends through spec 111. No launcher ships (133), so nothing sets the copied bridge's queue dir and a prompt would wait unanswered | WP7 |
| 122 | A long orchestrator script call runs in the foreground with Bash timeout 600000, once per wave. | skills/fullsend/SKILL.md:222 | text only (call sites pinned by test) | proposed, not in the spec | the run skill's `next-step.sh` call passes timeout 600000, pinned by one WP7 case, and `next-step.sh` prints `WAIT reason=ci` before that bound; spec 251 puts the merge loop's waits inside the call and names no bound | WP7 |
| 123 | Script output the owner must see is relayed verbatim; Bash stdout alone is not shown. | skills/status/SKILL.md:193/222, skills/status/references/status-table.md:60/77 | tests (prose guard) | run and status skills over `next-step.sh` and `next-status.sh` | spec 140, 261, 437 | WP7 |
| 124 | Status is read-only: it never dispatches, merges or starts a run. | skills/status/SKILL.md:35/81/226 | tests on allowed-tools and on the skill body | `run` is user-invoked only | spec 338, 428 | WP7 |
| 125 | Headless: a config key with no read site is not a contradiction; ignore it and continue. | skills/fullsend/SKILL.md:79 | text only (site name pinned by test) | dropped | superseded by 5.4: the orchestrator only loops `next-step.sh` and has no decision sites (31, 133) | — |
| 126 | No separate classify agent; the planner classifies inline. | skills/fullsend/SKILL.md:117 | text only (wording pinned by test) | dropped | not ported, 4.3: classify, plan | — |
| 127 | PATH D runs collapsed in one agent, outside the plan dispatch, with no subagent. | skills/fullsend/SKILL.md:117, skills/fullsend/references/dispatch-routing.md:92, skills/execute-issue-plan/references/collapsed-inline-d.md:7/8, skills/plan-issue/SKILL.md:155/157 | text only (wording pinned by tests) | dropped | not ported, 4.3: paths; no lighter path (24) | — |
| 128 | Zero trusted plan comments after planning means re-run the planner once, then skip the issue. | skills/fullsend/SKILL.md:126-131 | text only; post-plan.sh verifies on the planner's side | dropped | not ported, 4.3: plan; a missing artifact is spec 111 | — |
| 129 | The plan evaluator's model never lands below the planner's. | skills/fullsend/SKILL.md:138, skills/evaluate-issue-plan/SKILL.md:25 | script resolve-stage-model.sh | dropped | not ported, 4.3: plan-eval; the gate floor keeps the idea for pr-eval (258) | — |
| 130 | Cap the re-plan loop at 3 iterations. | skills/fullsend/SKILL.md:140 | text only | dropped | not ported, 4.3: plan, plan-eval | — |
| 131 | Revise rounds carry exact prescriptions, applied verbatim; no scope widening and no alternatives. | skills/fullsend/SKILL.md:142, skills/evaluate-issue-plan/SKILL.md:138/140, skills/evaluate-issue-plan/SKILL.md:153, skills/plan-issue/SKILL.md:48/174 | text only | dropped | not ported, 4.3: plan, plan-eval | — |
| 132 | Write the clean-main baseline file to a temp path, not the gated logs tree. | skills/fullsend/references/post-dispatch-verification.md:55 | text only | dropped | superseded by WP5's guard (411): the leak is denied, and the baseline check is not on the copy list | — |
| 133 | Evaluate and approve every plan up front; do not re-plan per leg. | skills/fullsend/references/campaign-mode.md:13 | text only | dropped | not ported, 4.3: plan, plan-eval; acceptance runs per wave (189) | — |
| 134 | The usage read-out is advisory: no hold, queue or pacing on it. | skills/fullsend/references/campaign-mode.md:32-36, skills/status/references/housekeeping.md:116 | text only | dropped | superseded by 5.3: only the gate acts (128-129); the read-out script is not on the copy list (48) | — |
| 135 | Campaign bugs are filed once, at campaign end, serialized and deduplicated, through the non-interactive create-issues subset. | skills/fullsend/references/campaign-mode.md:37, skills/fullsend/references/campaign-mode.md:48/54-56/88, skills/campaign/SKILL.md:47 | script plan-campaign.sh aggregate-signals; the rest text only | dropped | superseded by 6.3: issues are authored attended and `ready` is the owner's sign-off (182); a run files none | — |
| 136 | Signal folding: capped, first in first out, high-uncertainty skipped, one fold wave, nothing lost. | skills/fullsend/references/campaign-mode.md:40-46, skills/fullsend/references/campaign-mode.md:47, skills/fullsend/references/campaign-mode.md:49-50, skills/fullsend/references/campaign-mode.md:52 | script plan-campaign.sh fold-select; the rest text only | dropped | superseded by 6.3: a run adds no issue to its slate (182) | — |
| 137 | Path markers and hints: where they count, their precedence, and that a label outranks them. | skills/fullsend/references/campaign-mode.md:66/82-84, skills/plan-issue/references/classification.md:57, skills/plan-issue/references/classification.md:59, skills/plan-issue/references/classification.md:107, skills/classify-issue/SKILL.md:68, skills/status/references/tracker-filter.md:36/38, skills/create-issues/SKILL.md:199/201, skills/create-issues/SKILL.md:55/214-222 | script plan-issue-classify.sh; tests | dropped | not ported, 4.3: classify, paths | — |
| 138 | After the merge rewrite the evaluation's screenshot URLs to the merge commit. | skills/fullsend/references/auto-merge-gate.md:40-41 | script fullsend-merge-green.sh calls rewrite-eval-screenshot-urls.sh | dropped | not ported, 4.3: the screenshot URL-rewrite script (57, 72) | — |
| 139 | In a rebase fix a test that fails then passes once is a flake: report it and do not re-run. | skills/fullsend/references/auto-merge-gate.md:54 | text only | dropped | superseded by 6.7: the whole suite runs in CI only (213) and the check loop is bounded (115) | — |
| 140 | Every dispatch description carries #N and starts with its stage token, for cost attribution. | skills/fullsend/references/dispatch-routing.md:5 | test on skill shapes; parser hooks/capture_agent_cost.py | dropped | not ported, 4.3: the cost hooks (74); the PN-DISPATCH line is the key (217) | — |
| 141 | Stage agents load their stage by Reading a SKILL.md path that the prompt gives in absolute form. | skills/fullsend/references/dispatch-routing.md:14, agents/stage-reader.md:7, agents/stage-executor.md:7 | tests on dispatch shapes; the agents' tools lines | dropped | superseded by 6.1: stage agents are plugin agent files with the Skill tool (155, 162-163) | — |
| 142 | A planner ends only by posting the plan through post-plan.sh; a plan returned in chat is a failure. | skills/fullsend/references/dispatch-routing.md:30, skills/plan-issue/SKILL.md:28, skills/plan-issue/SKILL.md:28/108/164/168/170 | script post-plan.sh; tests | dropped | not ported, 4.3: plan | — |
| 143 | Each planner and plan evaluator uses its own per-issue scratch dir, never the session scratchpad. | skills/fullsend/references/dispatch-routing.md:30/32, skills/evaluate-issue-plan/SKILL.md:154, skills/plan-issue/SKILL.md:187 | text only (wording pinned by test) | dropped | not ported, 4.3: plan, plan-eval; pipeline-next scratch is per issue (299) | — |
| 144 | A plan evaluator ends only by posting its verdict; Revise leaves the label untouched. | skills/fullsend/references/dispatch-routing.md:32 | text only | dropped | not ported, 4.3: plan-eval | — |
| 145 | The pre-PR review switch comes from the resolver; a skip is logged; only the reviewer is dispatched. | skills/fullsend/references/dispatch-routing.md:70/97, skills/execute-issue-plan/SKILL.md:83, skills/execute-issue-plan/SKILL.md:106, agents/stage-executor.md:7 | script resolve-execute-dispatch.sh; wording pinned by tests | dropped | the pre-PR review does not exist (229) | — |
| 146 | Re-run the Boot fence in every Bash call so the plugin root and the config resolve. | skills/fullsend/references/dispatch-routing.md:70, skills/execute-issue-plan/SKILL.md:10, skills/evaluate-issue-pr/SKILL.md:10, skills/evaluate-issue-plan/SKILL.md:10, skills/plan-issue/SKILL.md:10 | test lints each skill's Boot block; text at run time | dropped | superseded by 6.1: placeholder in skill text, scripts find siblings themselves (163); the run skill has one call (135) | — |
| 147 | PATH C leaves each get their own worktree; a reassembly conflict means the targets overlap. | skills/fullsend/references/dispatch-routing.md:89, skills/execute-issue-plan/references/path-c-per-leaf-worktrees.md:7/8, skills/execute-issue-plan/references/path-c-per-leaf-worktrees.md:9 | script path-c-split-worktree.sh; test | dropped | not ported, 4.3: paths (PATH C fan-out) | — |
| 148 | Under fan-out the orchestrator runs the closing review, never a leaf. | skills/fullsend/references/dispatch-routing.md:89, skills/plan-issue/SKILL.md:124 | text only (wording pinned by tests) | dropped | not ported, 4.3: paths; no pre-PR review (229) | — |
| 149 | Under PATH C fan-out the orchestrator writes no implementation files, and leaf targets are real subdirectories. | skills/fullsend/references/dispatch-routing.md:89, docs/operational-notes.md:147-150, skills/execute-issue-plan/SKILL.md:79, skills/execute-issue-plan/references/path-c-per-leaf-worktrees.md:5, skills/execute-issue-plan/references/path-c-per-leaf-worktrees.md:5, skills/plan-issue/SKILL.md:150/151 | text only | dropped | not ported, 4.3: paths | — |
| 150 | The campaign leg loop is written once; the campaign skill only defers to it. | skills/campaign/SKILL.md:41/43/50, docs/operational-notes.md:178-183 | test test-campaign-skill-entry-points.sh | dropped | the campaign skill does not exist: `--campaign` is a flag of run (135) | — |
| 151 | Worker wedge recovery: triage by commits, kill only the spin loop, retry an early hang once. | docs/operational-notes.md:42-43/47-51, docs/operational-notes.md:53-60, docs/operational-notes.md:62-67 | text only | dropped | operator advice about headless worker sessions; no launcher ships (133) | — |
| 152 | When hand-driving scripts, source pipeline.config and export PIPELINE_REPO and the plugin root. | docs/operational-notes.md:104-121 | text only for hand-driving; tests on skill fences | dropped | operator advice about this repository | — |
| 153 | Run each campaign in a fresh trunk session; long sessions serve stale skill bodies. | docs/operational-notes.md:122-123 | dev/hooks/session-guard.py (dogfood); fresh is text only | dropped | dogfood-only: the development guard | — |
| 154 | The pre-PR reviewer is dispatched as general-purpose with the fixed description code review #N. | docs/operational-notes.md:127, skills/execute-issue-plan/references/pre-pr-review-loop.md:15 | text only; tests pin the literal | dropped | the pre-PR review does not exist (229) | — |
| 155 | A label-set change edits labels.psv, the contract document and four tests together. | docs/operational-notes.md:152-171 | three tests fail when out of step | dropped | dogfood-only; the plugin keeps its own label file (64, 332) | — |
| 156 | Run /compact at every wave boundary of a multi-wave campaign. | docs/operational-notes.md:191-195 | text only | dropped | superseded by 5.4: state lives in labels, comments and scratch files, and one script picks the next step (143) | — |
| 157 | Strip the carriage return at every jq -r capture; suspect CR on Windows-only failures. | docs/operational-notes.md:227-238 | per-script tests only; no tree-wide lint | dropped | contributor advice about this repository's scripts; nothing checks it tree-wide today | — |
| 158 | Run the evolve loop through evolve-loop.sh, one fresh headless session per cycle. | docs/operational-notes.md:271-275 | script evolve-loop.sh; test | dropped | dogfood-only: the evolve loop | — |
| 159 | Permission bridge: watch the queue, answer only through the script, deny malformed entries, never rely on it under auto mode. | docs/operational-notes.md:280-286, docs/operational-notes.md:288-290, docs/operational-notes.md:298-306, docs/operational-notes.md:314-318 | hook permission-bridge.py; script permission-bridge.sh; the rest text only | dropped | operator advice for the dogfood launchers; no launcher ships (133) | — |
| 160 | Launchers never pass --dangerously-skip-permissions; an unwatched launch sets the bypass setting. | docs/operational-notes.md:292-296, docs/operational-notes.md:323-326 | scripts calibration-run.sh, evolve-loop.sh; tests | dropped | no launcher ships (133); those two are dogfood-only | — |
| 161 | Tests that grep skill prose pin tokens and headings, never sentences. | docs/operational-notes.md:334-341 | test test-prose-pins-are-anchors.sh | dropped | dogfood-only: a rule for this repository's tests; that lint already scans tests/test-next-*.sh | — |
| 162 | After a dogfood pull that changes the hook set, restart the other live sessions. | docs/operational-notes.md:358-363 | text only | dropped | dogfood-only | — |
| 163 | Shell style: no local out=$(cmd); guard an empty here-string. | docs/operational-notes.md:392, docs/operational-notes.md:395-399 | text only | dropped | contributor advice about this repository's scripts; nothing checks it today | — |
| 164 | A Revise evaluation's recommendations are binding plan amendments, scored again at PR evaluation. | skills/execute-issue-plan/SKILL.md:55, skills/evaluate-issue-pr/SKILL.md:58 | scripts *-fetch-plan.sh print the block; applying it is text only | dropped | not ported, 4.3: plan-eval | — |
| 165 | For issue #5 only, check that feature/schema-cleanup is merged. | skills/execute-issue-plan/SKILL.md:61 | text only | dropped | advice about one issue of this repository; ordering is `blocked by` (209) | — |
| 166 | Turn discipline: batch independent edits and reads, run GREEN and the commit in one call, both probes in one call. | skills/execute-issue-plan/SKILL.md:75, skills/evaluate-issue-pr/SKILL.md:50, agents/tdd-implementer.md:36/41 | text only (tokens pinned by test) | dropped | superseded by section 2: tuning for cost is a non-goal (22); agent text stays short (32) | — |
| 167 | A test that commits in a temp git repository sets a git identity. | skills/execute-issue-plan/SKILL.md:85 | test test-guard-temp-repo-git-identity.sh | dropped | dogfood-only: a rule for this repository's tests; that lint already scans tests/test-next-*.sh | — |
| 168 | In this repository run run-test-suite.sh --changed-only, chunked only on overrun. | skills/execute-issue-plan/SKILL.md:99 | script run-test-suite.sh; choosing the mode is text only | dropped | dogfood-only; no local suite run (213) | — |
| 169 | Browser checks drive the app, commit no screenshots and are gated on the diff's paths. | skills/execute-issue-plan/SKILL.md:100, skills/evaluate-issue-pr/SKILL.md:104 | text only (wording pinned by test) | dropped | not ported, 4.3: browser-check steps; browser evidence is CI and the verify report (235) | — |
| 170 | A tool-less leaf never substitutes a self-review; it refuses with a CAPABILITY-REFUSED line. | skills/execute-issue-plan/SKILL.md:108, agents/tdd-implementer.md:57/59 | script check-capability-refusal.sh, called by the gate | dropped | the PATH C leaf (`tdd-implementer`) does not exist; agents inherit every tool (155, 162) | — |
| 171 | A change that exceeds PATH D's envelope escalates to a PATH B run. | skills/execute-issue-plan/SKILL.md:81, skills/execute-issue-plan/references/collapsed-inline-d.md:15, skills/plan-issue/references/classification.md:26 | text only (wording pinned by test) | dropped | not ported, 4.3: paths (24) | — |
| 172 | tdd-implementer is a hard leaf: no Agent tool and no skills. | skills/execute-issue-plan/references/path-c-per-leaf-worktrees.md:5, agents/tdd-implementer.md:11/52/53 | the agent's tools line; test | dropped | `tdd-implementer` and PATH C do not exist (4.3: paths) | — |
| 173 | Verify each review finding against the code before acting on it. | skills/execute-issue-plan/references/pre-pr-review-loop.md:16 | text only | dropped | the pre-PR review does not exist (229) | — |
| 174 | Prefix direct hook probes with PIPELINE_LOGS_ENABLED=false. | skills/evaluate-issue-pr/SKILL.md:42, skills/evaluate-issue-plan/SKILL.md:46 | text only; _deny_log.py honours the switch | dropped | dogfood-only: probing this repository's hooks | — |
| 175 | Evaluator fixtures live under .claude/scratch and are removed by literal path, never a variable. | skills/evaluate-issue-pr/SKILL.md:44, skills/evaluate-issue-plan/SKILL.md:48, skills/evolve/SKILL.md:123 | text only | dropped | dogfood-only: fixture probes of this repository's guards; pr-eval follows the verify protocol (239) | — |
| 176 | The evaluator's local checks helper runs once per evaluation, in the foreground. | skills/evaluate-issue-pr/SKILL.md:71 | script evaluate-issue-pr-checks.sh; the rest text only | dropped | superseded by 6.7 and 4.4: no local suite run (213); agents never wait for CI (78) | — |
| 177 | Keep posted artifacts terse: cite by number, never paste the plan, the issue or the diff. | skills/evaluate-issue-pr/SKILL.md:116, skills/evaluate-issue-plan/SKILL.md:119, skills/plan-issue/SKILL.md:112, skills/plan-issue/references/classification.md:105 | text only (sentinel pinned by test) | dropped | superseded by section 2: tuning for cost is a non-goal (22); three of the four artifacts are not ported (4.3) | — |
| 178 | A rebase-fix re-evaluation covers only the interdiff unless a path falls outside the conflict files. | skills/evaluate-issue-pr/references/rebase-reeval.md:3/11/17 | script evaluate-issue-pr-interdiff.sh; following it is text only | dropped | superseded by 5.3: pr-eval runs again in full (125) | — |
| 179 | Plan-eval executes only existing artifacts on unmodified HEAD and probes write scripts only through fixtures or dry runs. | skills/evaluate-issue-plan/SKILL.md:54, skills/evaluate-issue-plan/SKILL.md:54 | text only (tokens pinned by test) | dropped | not ported, 4.3: plan-eval | — |
| 180 | No anchored README.md links; file-level links only. | skills/evaluate-issue-plan/SKILL.md:83, skills/plan-issue/SKILL.md:79 | test test-readme-current.sh | dropped | dogfood-only: this repository's README test (456) | — |
| 181 | Run the exact-match guard sweep per planned file and declare every test the change breaks. | skills/evaluate-issue-plan/SKILL.md:84/95/96, skills/plan-issue/SKILL.md:81/87 | script exact-match-guard-sweep.sh; the verdict is text only | dropped | not ported, 4.3: plan, plan-eval | — |
| 182 | An observation that contradicts a plan prediction is blocking. | skills/evaluate-issue-plan/SKILL.md:99 | text only | dropped | not ported, 4.3: plan-eval | — |
| 183 | Plans that edit this repository's skills name word budgets, grep removed phrases in tests and mirror the evaluator block. | skills/evaluate-issue-plan/SKILL.md:103, skills/evaluate-issue-plan/SKILL.md:104, skills/plan-issue/SKILL.md:89 | tests (word ceilings, byte-identical block) | dropped | dogfood-only; and 4.3: plan | — |
| 184 | The plan evaluator stays read-only and never reads prior agents' logs. | skills/evaluate-issue-plan/SKILL.md:152 | text only | dropped | not ported, 4.3: plan-eval | — |
| 185 | A fresh trusted Classification is consumed, not re-posted; freshness comes only from trusted comments. | skills/plan-issue/SKILL.md:54, skills/plan-issue/references/classification.md:51, skills/classify-issue/SKILL.md:50 | script plan-issue-classify.sh freshness; test | dropped | not ported, 4.3: classify | — |
| 186 | The root-cause diagnosis gate runs only with needs-debug or --debug-first, and is suggested only for undiagnosed defects. | skills/plan-issue/SKILL.md:91, skills/create-issues/SKILL.md:235-258 | script plan-issue-context.sh; wording pinned by tests | dropped | not ported, 4.3: the debug-first gate; bugs go through repro (178) | — |
| 187 | The plan lives in its GitHub comment, drafted with the Write tool, one comment per issue. | skills/plan-issue/SKILL.md:135, skills/plan-issue/SKILL.md:159, skills/plan-issue/SKILL.md:186 | text only | dropped | not ported, 4.3: plan | — |
| 188 | No plan task may require a tool its executor lacks. | skills/plan-issue/SKILL.md:137 | test pins the text; check-capability-refusal.sh at the gate | dropped | not ported, 4.3: plan, paths; agents inherit every tool (162) | — |
| 189 | The planner is read-only on source and edits labels only through the sanctioned helpers. | skills/plan-issue/SKILL.md:183/184 | scripts plan-issue-classify.sh label-apply, post-plan.sh; the rest text | dropped | not ported, 4.3: plan | — |
| 190 | Path classification heuristics: when to down-route to D, hold on B, and lean B when unsure. | skills/plan-issue/references/classification.md:30/32/36, skills/plan-issue/references/classification.md:34/45, skills/plan-issue/references/classification.md:77, skills/plan-issue/references/classification.md:83/84/85, skills/plan-issue/references/classification.md:140/143 | text only (wording pinned by tests); _high-uncertainty-match.sh for scripts | dropped | not ported, 4.3: classify, paths; no classifier (24) | — |
| 191 | The classifier edits only the three path labels, remove-first, and never code. | skills/plan-issue/references/classification.md:118/147, skills/classify-issue/SKILL.md:67 | script plan-issue-classify.sh label-apply | dropped | not ported, 4.3: classify | — |
| 192 | Verify the Classification comment posted; retry once. | skills/plan-issue/references/classification.md:133 | script plan-issue-classify.sh verify-post; the retry is text | dropped | not ported, 4.3: classify | — |
| 193 | Hotfix lane: in-session, no pipeline labels or stages, no default auto-merge, cwd restored, checks settled first. | skills/hotfix/SKILL.md:35, skills/hotfix/SKILL.md:36/76/123/148, skills/hotfix/SKILL.md:37, skills/hotfix/SKILL.md:38/48/125, skills/hotfix/SKILL.md:78, skills/hotfix/SKILL.md:86, skills/hotfix/SKILL.md:131/133/134 | text only (wording pinned by test); the gate's NO_VERDICT mode | dropped | the hotfix lane does not exist; no separate road for small work (24) | — |
| 194 | A task too large for one dispatch is reported, and the orchestrator splits it. | agents/tdd-implementer.md:84 | text only | dropped | the PATH C leaf dispatch does not exist; issues are bigger by decision (177) and a failure parks (117) | — |
| 195 | Status table: primary output, layout only in the renderer with goldens, tracker map from surviving trackers. | skills/status/SKILL.md:46, skills/status/SKILL.md:129/193, skills/status/SKILL.md:195, skills/status/references/status-table.md:12-18, skills/status/references/status-table.md:38-43, skills/status/references/status-table.md:5 | script render-status-table.sh; tests | dropped | the current status table does not exist in pipeline-next: status is `next-status.sh` (428) | — |
| 196 | Status does not classify ready issues. | skills/status/SKILL.md:131/224 | test (prose guard) | dropped | not ported, 4.3: classify | — |
| 197 | analyze-issues: delegated from status, boot block passed to subagents, no mutations. | skills/status/SKILL.md:50, skills/analyze-issues/SKILL.md:10-13, skills/analyze-issues/SKILL.md:28/41/99/126 | tests (prose guards) | dropped | no analyze-issues skill among the seven shipped (338) | — |
| 198 | Status --label is a union filter through filter-issues-by-label.sh, never gh issue list arguments. | skills/status/SKILL.md:66/68, skills/status/references/status-table.md:20-25 | script filter-issues-by-label.sh; tests | dropped | the current status skill's label filter does not exist in pipeline-next (428) | — |
| 199 | Status housekeeping: quiet pull, fail-soft helpers, dry-run log pruning, relay-only gate, advisory PR ledger. | skills/status/SKILL.md:137/162-164, skills/status/references/housekeeping.md:80/106/114/116/118, skills/status/references/housekeeping.md:114, skills/status/references/housekeeping.md:118, skills/status/references/housekeeping.md:110 | the skill's Step 0 fence; scripts prune-logs.sh and others; tests | dropped | the status housekeeping pass does not exist in pipeline-next; logging is not ported (74) and the gate acts only in a run (128-129) | — |
| 200 | Do not rephrase the sentinel-delimited tracker-filter block without rewriting its test. | skills/status/references/tracker-filter.md:7 | test test-tracker-filter.sh | dropped | dogfood-only: this repository's skill text | — |
| 201 | create-issues: auto-accept a single standalone issue, never print full bodies, add a tracker by default. | skills/create-issues/SKILL.md:101-116, skills/create-issues/SKILL.md:112/118/139, skills/create-issues/SKILL.md:131/133 | tests (prose guards) | dropped | superseded by 6.3: the owner reviews every case (176, 182); trackers are buckets (179) | — |
| 202 | Doctor: stdin timeout guards on consumer hooks, append-only config fix, no CLAUDE.md edit, template paths kept. | skills/doctor/SKILL.md:59/150-154, skills/doctor/SKILL.md:129-134, skills/doctor/SKILL.md:144, skills/doctor/SKILL.md:145-146 | script doctor.sh; test | dropped | not ported, 4.3: `doctor.sh` (74); the plugin puts no hook into the project (167) | — |
| 203 | Evolve loop: Step 0 gates, Mode line, cycle caps, prompt guard, diminishing-returns stop, pause and resume. | skills/evolve/SKILL.md:10/13/31, skills/evolve/SKILL.md:29, skills/evolve/SKILL.md:45/49, skills/evolve/SKILL.md:74/84, skills/evolve/SKILL.md:79-81/92, skills/evolve/SKILL.md:82, skills/evolve/SKILL.md:83/92, skills/evolve/SKILL.md:87-88, skills/evolve/SKILL.md:110, skills/evolve/SKILL.md:120/124/126, skills/evolve/SKILL.md:120, skills/evolve/SKILL.md:121, skills/evolve/SKILL.md:121, skills/evolve/SKILL.md:122, skills/evolve/SKILL.md:122, skills/evolve/SKILL.md:123, skills/evolve/SKILL.md:122/123, skills/evolve/SKILL.md:126, skills/evolve/SKILL.md:139, skills/evolve/SKILL.md:38/143, skills/evolve/SKILL.md:155, skills/evolve/SKILL.md:157, skills/evolve/SKILL.md:161 | the skill's fences; scripts evolve-*.sh; tests; much is text only | dropped | dogfood-only: the evolve loop is not among the seven skills shipped (338) | — |
| 204 | Tokenomics: relay tables verbatim, never add --post, pass config inline, lead with coverage caveats. | skills/tokenomics/SKILL.md:23, skills/tokenomics/SKILL.md:31/76, skills/tokenomics/SKILL.md:41, skills/tokenomics/SKILL.md:49/56-60/67, skills/tokenomics/SKILL.md:93/99, skills/tokenomics/SKILL.md:97/101-102, skills/tokenomics/SKILL.md:108, skills/tokenomics/SKILL.md:112/130 | scripts tokenomics-export.sh, capture-agent-costs.sh; test; much is text only | dropped | dogfood-only; the cost hooks are not ported (74) | — |
| 205 | Visualize: self-contained HTML, no raw diff, --out wins, open failures are silent, no publishing. | skills/visualize/SKILL.md:36/79/86/104, skills/visualize/SKILL.md:31/96, skills/visualize/SKILL.md:48, skills/visualize/SKILL.md:114/125/127, skills/visualize/SKILL.md:129-135 | text only | dropped | no visualize skill among the seven shipped (338) | — |
| 206 | The deprecated run alias only forwards to status. | skills/run/SKILL.md:35 | tests | dropped | the alias does not exist; `run` is a new skill (133) | — |
| 207 | Project-wide guards run before the PR and a failure stops it. | skills/fullsend/references/dispatch-routing.md:70, skills/execute-issue-plan/SKILL.md:102/112 | scripts check-cross-cutting-guards.sh, execute-issue-plan-pre-pr.sh; preflight guards arm | the project's own check command or CI | spec 68 (the replacement exits 0), 78 | — |
| 208 | The PR head's settled CI is the oracle for failures outside the diff; nobody re-proves them locally. | skills/evaluate-issue-pr/SKILL.md:50 | text only | the project's own check command or CI | spec 213 (the whole suite runs in CI only), 235 | — |
| 209 | Typecheck and tests are never skipped. | skills/evaluate-issue-pr/SKILL.md:144 | text only | the project's own check command or CI | spec 213, 313 (`PIPELINE_TYPECHECK_CMD` is not read), 320 | — |
| 210 | Never use --no-verify on commit, --force on push or --no-edit on rebase. | agents/tdd-implementer.md:49/50/51 | text only | the project's own check command or CI | spec 78, 213; the force-push ban is not kept: the rebase fix pushes a rebased branch (125) | — |
| 211 | Commit messages follow Conventional Commits where the project's release tooling parses them. | skills/status/SKILL.md:105 | text only; the title check only warns | the project's own check command or CI | spec 78 | — |

### 6.4 The brief check

Three checkers read the briefs as merged at `e372c26`, the spec and `staging` at `3180582`: who owns which file and what needs what; every `DONE` line; the spec's [Checked] facts and its copy list.

**What holds**

- 78 pairs of briefs compared from their own `OWNS` lines: the 28 pairs the start table lets run together share no path.
- 91 `DONE` lines read: the 13 `DONE:` lines and the 78 lines under them. Every count in them matches the spec: 9, 6, 5, 6, 8, 8, 10 and 3 cases, 22 outcome rows, 29 settings, 6,000 words.
- 21 of the spec's 22 [Checked] statements hold; one holds in part (row B32).
- All 45 paths of the spec's copy list and its replaced list exist. Ten changed since the spec's baseline `862e9a5`, each by the same rewrite of `| grep -q` lines; no output line or default moved.
- Every command in the `author`, `trunk`, `lab` and `plan` briefs resolves in the repository.

**What was open.** Stage 2 did not fix the rows below: it changes a brief only where a spike needs the fallback the spec states (rule 2.10). The amendment of 6.5 fixed them, and this table stays as the record of what was found, with the fix proposed then. Each row is a checker's report. Checked against the repository in stage 2: B1, B2, B3, B6, B15, B22, B26, B28, B29 and B32.

| # | Brief | What is wrong | Proposed fix |
|---|---|---|---|
| B1 | 5.3, 5.6, 5.8 | An entry in `tests/no-consumer-claude-writes.allow` must name a file that exists (`tests/test-hooks-removal-invariant.sh`, "allow-list entries do not exist"). The spec has WP1 add the entry for `next-pr-eval-context.sh`, which WP6 ships. The copied `setup-worktree.sh` matches the lint and has no entry. `next-lock.sh` (WP4) must name `.claude/skills/` and has none either. | Each package adds the entry for the file it ships: WP1 for the copy of `setup-worktree.sh`, WP4 for `next-lock.sh`, WP6 for `next-pr-eval-context.sh`. The allow file joins the `OWNS` of WP4 and WP6 as a named gate file. |
| B2 | 5.3; 5.7, 5.9 | `tests/test-next-build.sh` on WP1's branch (`1ec305f`, line 96) passes only with exactly five hook commands in `hooks.json`. WP5 and WP7 add entries and may not edit that test. | WP1's case names the five copied hooks. Rule 2.3 gains: a test asserts neither the exact content of a handed-over file nor the absence of a later package's file. |
| B3 | 5.3, 5.8 | Both copied merge scripts source the gate file. WP1's placeholder exits 2, which ends them at that line, so V9 cannot run those two scripts in WP1. | V9 for `fullsend-merge-loop.sh` and `fullsend-merge-green.sh` runs in WP6; WP1 records them as not run. |
| B4 | 5.3, 5.9 | The gate looks for a credentials file before it reads any reading: with `--fixture` and no credentials it prints `decision=skip reason=no-credentials`. The three usage-gate cases pass no arguments. | Name the stub in those `DONE` lines: a credentials file under a scratch `HOME`, and a `curl` stub on `PATH` that returns the reading. |
| B5 | 5.3 | Copied scripts stop without five settings of the current plugin: `PIPELINE_WORKTREE_PREFIX`, `PIPELINE_INSTALL_CMD`, `PIPELINE_SEED_CMD`, `PIPELINE_BASE_BRANCH`, `PIPELINE_REPO`. Nothing says `next-init.sh` writes them or `next-doctor.sh` checks them. | List them in WP1's brief, with `PIPELINE_TEST_CMD`, as written by init and checked by doctor. |
| B6 | 2.3, 5.3 | The briefs put the test helpers under `tests/lib/`. The repository's helper folder is `tests/_lib/`, which has `git-sandbox.sh` and is in the scope of the pipefail lint. The helpers are in no WP1 slice, and no file or function is named for the packages that must use them. | `tests/_lib/`, in WP1's first slice; rule 2.3 names the files and functions. |
| B7 | 5.3 | The closure test's exemption list needs 26 names (one call, one name constant, 24 mentions in comments). No copied file sources `_resolve-plugin-root.sh`. The copied `permission-bridge.py` has no launcher that sets its queue folder. | Give WP1 the list as a start; say whether the bridge hook is registered. |
| B8 | 5.6; 5.7, 5.8 | The spec gives `next-lock.sh` only `record` and `verify`. `next-check.sh` and `next-eval-fix-check.sh` need the list of locked files, and only `next-lock.sh` may read the manifest. | A mode `next-lock.sh files <issue>` in WP4's brief, with one case, fixed in section 2 as 2.6 fixes the dispatch record. |
| B9 | 5.7, 5.8 | WP5's agent guard calls WP6's `next-eval-fix-check.sh`. The spec fixes its argument and its `EVALFIX=` tokens, not the working directory, the exit code or where the dispatch head is kept. No WP5 case covers that branch, and WP6 may not edit hooks. | One rule in section 2 fixes the call; WP5 gains a case that runs the branch against a stub. |
| B10 | 5.4, 5.7 | The dispatch record is tested on each side alone: nothing runs WP2's summary over a line WP5's hook wrote. | One WP5 case: the hook's line, with `match` false, is the line `next-run-summary.sh` lists. |
| B11 | 5.5 | The `repro` dispatch takes its model and effort from WP2's resolver; WP3 is built beside WP2 and its brief does not say so. | Say whether the skill calls the resolver; if it does, WP3 opens its pull request after WP2's has merged. |
| B12 | 5.9; 5.3, 5.5 to 5.8 | Case WP7-10 scans every hand-written file of the plugin for `manual-merge` and for label changes outside the two scripts. Those files belong to earlier packages, which have no such check, and WP7 may not edit them. | Each earlier package's `DONE` gains the scan over its own files; rule 2.3 states the label rule. |
| B13 | 5.9 | `grep -c -E 'PASS: WP7-1[a-z]'` counts lines: one case printed 22 times passes. | `grep -o -E 'PASS: WP7-1[a-z]' \| sort -u \| wc -l` prints `22`. |
| B14 | 5.10 | The `awk` line prints 15 for fifteen identical rows, and has no way out if a headless session cannot reach `long` or `compacted`. | Count distinct cells; the report names a cell it could not reach. |
| B15 | 5.1 | `--jq '[.labels[].name] \| index("next")'` prints an empty line, not `null`. The brief has been carried out; the other seven lines print what it says. | `--jq 'any(.labels[].name; . == "next")'` prints `false`. |
| B16 | 5.6 to 5.9 | The only `DONE` line on an agent or skill file is its word count, which an empty file passes. | One named test for each: the frontmatter `name`, and that the text names the artifact the agent must return. |
| B17 | 5.7, 5.9 | The cases feed events to the hook scripts directly. No line shows that `hooks.json` registers the four new hooks. | A `jq` line over `hooks.json` in each of the two briefs. |
| B18 | 5.11 | Nothing checks the pointer edits in the three root documents under `docs/`. The root lint `tests/test-plan-issue-namespace.sh` flags `/pipeline-next:<skill>` in the root README. | One `grep -l` line; one line in `CONTEXT` on the README. |
| B19 | 5.10 | WP8 runs spike V3, and its `DONE` has no line for `## Departures from the spec` and `## Spikes`. | Add the line; name 2.9 in `CONTEXT`. |
| B20 | all build briefs, 5.10, 5.12 | The first `DONE` line, "pull request open ...; CI green", is a state in words. | `gh pr view <PR> --json state,baseRefName,title` and `gh pr checks <PR>`. |
| B21 | 5.2, 5.13 | "merged by the pipeline's own gate, or parked with the reason" is no command, and the current plugin has no park label. | Say what to read: the `merged` label, or the hold line the report quotes. |
| B22 | 5.13 | Brief 5.1 has been carried out: the three issues are #1785 (label `next`), #1786 and #1787. The lookup and the placeholders are no longer needed. | Write the slate as `1762 1769 1785 1786 1787`. |
| B23 | 2.2 | #1763 says the full local suite cannot finish inside 600 s on this host. The suite's leak guard also fails a run when another session adds a worktree while it runs. | Rule 2.2 states the two ways out. |
| B24 | the plan, section 5 | The host's `pipeline.config` exports only what sits between its `set -a` and `set +a`: a mute line added at the end is not exported. | Say the line goes above the closing `set +a`. |
| B25 | 5.8 | The copied merge loop calls `fullsend-block-merge.sh` for every blocking token before `next-step.sh` reads the `LOOP:` line. A replacement that parks would park `block-lock-recheck`, which the spec sends to a re-check. | The replacement prints its line and changes nothing; `next-step.sh` parks by the table of the spec's 5.3. |
| B26 | 5.9 | When the rebase fixes are used up the loop routes `block-mergeable` (`fullsend-merge-loop.sh`, `repeat=max`). No token says "rebase conflict". | `next-step.sh` reads the pull request's `.conflicts` file to tell the two apart. |
| B27 | 2.7, 5.9 | `arm-usage-resume-cron.sh` needs `--resume-at` and prints a block of lines, not one `cron=<args>` value for the `PAUSE` line. | The `PAUSE` output is the one line, then the emitter's block as printed, with the gate's path made absolute. |
| B28 | 5.9 | The copied `plan-campaign.sh` puts an issue without a path label in class B and caps a leg at `PIPELINE_CAMPAIGN_MAX_BC`, default 2. Every pipeline-next leg is then two issues. | State the leg size: accept 2, or `next-waves.sh` sets the cap when it calls the script. |
| B29 | 5.9 | `plan-waves.sh` takes a file list from a plan comment first and from the body otherwise. Nothing feeds it the acceptance commit's test files. | Say how `next-waves.sh` adds them to the overlap test. |
| B30 | 5.9 | The requeue of a parked issue cannot use two copies as they are: `cleanup-worktree.sh` closes an open issue and adds `merged`; `transition-issue.sh` refuses without `--to`. | `next-intake.sh` removes the worktree and branch with git, and relabels with `--to ready --from block-failed`. |
| B31 | 5.3, 5.9 | The copied `enforce-comment-trust.py` binds the owner's session as well as the stage agents, and its deny text names a script path that exists only in this repository. | `next-issue-brief.sh` gives agents the absolute path of the plugin's filter script; the README says whom the hook binds. |
| B32 | 5.7 | The spec's [Checked] line on the test-timeout hook holds in part: the hook exempts `run_in_background`, and matches only the suite runner, `tests/test*.sh` and `PIPELINE_TEST_CMD`. | The brief says whether `next-agent-guard.py` denies a backgrounded test run by a stage agent. |
| B33 | 2.3 | A lint added since the spec's baseline, `tests/test-no-pipefail-filter-pipe-grep-q.sh`, covers every new test file and the build script. | One line in section 2. |
| B34 | 5.9, 5.11 | Three unchanged copies print text about the current plugin or this repository: `/pipeline:execute-issue-plan <N>`, `(issue #546)`, "before this issue is auto-planned". | Accept them as known, or `next-intake.sh` calls the opener check with its own context. |
| B35 | 2.4 | Two copied scripts read `PIPELINE_NEXT_BRANCH` and `PIPELINE_NEXT_LABEL`, which are settings of the current plugin and not among the 29. | Say that the names check leaves them out. |
| B36 | 5.9 | The spec gives V9 to WP7 too; brief 5.9 lists V5, V6 and V11. | Add V9. |
| B37 | 5.7, 5.8, 5.9 | Four issues of the first campaign name six files of the copy list: `enforce-test-timeout.py`, `check-conventional-title.sh`, `fullsend-merge-loop.sh`, `fullsend-block-merge.sh`, `pr-eval-preflight.sh`, `_fullsend-resolve-pr.sh`. Rows B25, B26 and B32 rest on three of them as they are today. | Read those six again after the first campaign. |

Also found, and settled elsewhere: rule 2.12 did not say to read the earlier package's departures again when `staging` is taken in. PR 1789 adds it.

### 6.5 The amendment of 2026-12-22

The owner's word, through the lead, on the question "Should the planner write that amendment?": "Yes, write it". This change fixes the 37 rows of 6.4, puts the eight proposed mechanisms of 6.3 into briefs, and puts the alias rule of spike V4 into brief 5.4.

- **Status.** In force from this pull request's merge. The pull request is a draft, which `dev/scripts/merge-pr.sh` refuses: the lead marks it ready and merges it once the owner has answered the seven decisions below. Seven times yes: it merges as it is. A "no": back to this session first, which takes that part out.
- It is an amendment by pull request (rule 2.10), so it may change any brief. WP1's brief was sent, and the `author` brief was carried out: what the builder changes is listed below.
- The first campaign's seven issues are open and the lease is free, so brief 5.2 is taken as not started. If a `trunk` session already has it, only its first `DONE` line and one clause of its second differ.

**Where each row of 6.4 went**

| Row | Changed | How |
|---|---|---|
| B1 | 2.3; 5.3, 5.6, 5.8; section 4 | An allow-file entry arrives with its file. WP1 drops the entry and the placeholder for WP6's file. WP4 and WP6 own the allow file for one entry each. |
| B2 | 2.3; 5.3 | A rule on handed-over files. WP1's case names the five copied hooks and runs only those. |
| B3 | 5.3, 5.8 | V9 for the two merge scripts is WP6's, with a `DONE` line. |
| B4 | 2.7; 5.3, 5.9 | The stand-ins are named: a credentials file, and `--fixture` or a `curl` stub. |
| B5 | 5.3 | The five settings a copy stops without are listed; init already writes them, and doctor's config check covers them. `PIPELINE_TEST_CMD` is left out: no copy stops without it. |
| B6 | 2.3; 5.3; section 4 | `tests/_lib/`, with the helper files and their functions named. |
| B7 | nothing | Settled in WP1's pull request: its list has 27 names with reasons; the bridge hook is registered and does nothing without its setting. |
| B8 | 2.13; 5.6 | `next-lock.sh files <issue>`, with a case. |
| B9 | 2.13; 5.7, 5.8, 5.9 | The call, its working directory and the dispatch head are fixed; one case in WP5, one in WP6, one in WP7. |
| B10 | 5.9 | One case joins the hook's line and the summary. It is WP7's, the first package that has both merged. |
| B11 | 2.12; 5.4, 5.5; section 3 | The `repro` skill calls the resolver; WP3 opens after WP2; WP2 keeps the two names. |
| B12 | 2.3; 5.3, 5.7, 5.9 | The scan is one generic case of WP1, which every later package runs. It excepts two files by name: intake, and the agent guard, which spells the label flags to deny them. |
| B13 | 5.9 | The line counts distinct rows. |
| B14 | 5.10 | The line counts distinct cells; a cell not reached is named in the report. |
| B15 | 5.1 | The line prints `false`; tried on #1722. |
| B16 | 2.3; 5.3 to 5.8 | Frontmatter by one generic case; one named case for each agent on what it returns. |
| B17 | 5.7, 5.9 | A `jq` line each. |
| B18 | 5.11 | A `grep -l` line, and the namespace test. |
| B19 | 5.10 | The headings line. |
| B20 | 5.3 to 5.12 | Two commands, both tried on pull request 1788. |
| B21 | 5.2, 5.13 | The `merged` label is read; a held issue is shown by the campaign's own line. |
| B22 | 5.13 | The slate is written out. |
| B23 | 2.2 | Chunks, and the leak guard. |
| B24 | the plan, section 5 | One sentence on where the line goes. |
| B25 | 2.13; 5.8, 5.9 | The block script changes nothing; `next-step.sh` parks. Decision 1 below. |
| B26 | 5.9 | Told apart by the loop's own log line. |
| B27 | 2.7; 5.9 | The `PAUSE` line names a file. Decision 2 below. |
| B28 | 5.9, 5.11 | Legs of 2 are kept, pinned by a case and documented. Decision 3 below. |
| B29 | 5.9 | `next-waves.sh` compares acceptance files itself. |
| B30 | 5.9 | git and `transition-issue.sh`, not the cleanup script. |
| B31 | 5.9, 5.11 | The brief carries the full command; `security.md` says whom the hook binds. |
| B32 | 5.7 | Nothing is added; the brief says so. |
| B33 | 2.3 | The lint and what it scans. |
| B34 | 5.11 | Accepted as known wording, listed in `operations.md`. |
| B35 | 2.4 | The example declares the two shared names. |
| B36 | 5.9 | V9 added. |
| B37 | 2.1 | Step 4. |

**The eight mechanisms of 6.3, and V4**

| Row | Brief | How |
|---|---|---|
| 37 | 5.3 | a case in `tests/test-next-words.sh` |
| 38 | 5.3 | a case in `tests/test-next-build.sh` |
| 39 | 5.3 | a case in `tests/test-next-build.sh` |
| 40 | 5.3 | WP1's branch already has the case; a `DONE` line names it |
| 70 | 5.7 | the agent guard denies a merge, an issue close and a label change; one case |
| 71 | 5.7 | the acceptance command runs once per locked file; two cases. Decision 4 below. |
| 121 | 5.9 | permission requests are denied while a run is running, after a spike. Decision 5 below. |
| 122 | 5.9 | a case on the `run` skill's text |
| V4 | 5.4 | `MODEL=` is always an alias; one case |

**What WP1 changes now.** WP1's pull request (1788) was open at `1ec305f` when this was written. The builder checked rows B1 to B7 against that branch and changed no code. Once this amendment has merged, the lead sends the build session this list (rule 2.10):

1. Move `tests/lib/next-assert.sh`, `next-gh.sh` and `next-repo.sh` to `tests/_lib/` and change the lines that source them. `OWNS` now says `tests/_lib/next-*.sh`.
2. Remove the placeholder `plugins/next/scripts/next-pr-eval-context.sh` and its entry in the allow file, and take its line out of the pull request's departures. The entries for `setup-worktree.sh`, `next-doctor.sh` and `next-init.sh` stay.
3. In `tests/test-next-build.sh`: check the five copied hooks by name and run only those five, in place of the count of five commands. Add three cases: every registered hook names a file the plugin ships; no `manual-merge` and no label edit in a hand-written file, `scripts/next-intake.sh` and `hooks/next-agent-guard.py` excepted by name; no pipe into `grep -q` under pipefail.
4. In `tests/test-next-words.sh`, add two cases: every skill and agent has a name and a description; no positional reference in a skill.
5. Doctor's `config` check fails when one of the five settings of brief 5.3 is not set, with one case. Today it looks at the repository and the base branch only. Init is not changed: it writes the five already, and its case on the defaults stays as it is, `PIPELINE_TEST_CMD` unset included. The new doctor case also passes a config that init wrote with no test command.
6. Nothing to build for B3 (the pull request's text is corrected), B4 (the test already has a credentials file and `--fixture`), B7, B35 and row 40 (the case exists).
7. Then run the `DONE` lines of brief 5.3 as it now reads, push, and report the new head.

One slice is enough. The second report of brief 5.3, after the first campaign, is unchanged.

**Decisions that are the owner's.** Each is written into the briefs as recommended. None of them changes what WP1 builds, but for decision 6, which is why WP1 drops one allow-file entry.

1. **Parking is done in one place, `next-step.sh` (B25).** The spec has WP6's block script park. The copied merge loop calls that script before the run reads the result, also for a token the spec does not park. Recommended: yes.
2. **The `PAUSE` line names a file that holds the cron block (B27).** The spec puts the arguments on the line; the emitter prints some 25 lines. Recommended: yes.
3. **A campaign leg holds 2 issues by default (B28).** The copied planner caps it with the current plugin's `PIPELINE_CAMPAIGN_MAX_BC`. Recommended: keep 2; a project can raise that setting.
4. **The acceptance command runs once per locked file (row 71),** unless the setting contains `{files}`. The spec's default is one call with the whole list. Recommended: yes; it is slower for a runner with a long start, and never reads green on files it did not run.
5. **A permission request is answered with deny while a run is running (row 121),** unless the permission bridge is set up. WP7 first shows that a deny ends the prompt. Recommended: yes; a run that waits on a prompt nobody sees does not finish.
6. **WP4 and WP6 each add one line to the consumer-write allow file, a gate file (B1).** Recommended: yes; the other way is an entry in WP1 for a file that does not exist yet, held up by a placeholder.
7. **WP3 opens its pull request only after WP2's has merged (B11).** Recommended: yes; WP2 is two scripts.

### 6.6 The amendment for three inventory gaps (2026-12-22)

The merger of the inventory noted four gaps inside rows that have a mechanism (6.3). Row 27 was settled in 6.5. The lead asked for the other three, with the owner's word for the night: "if you think you can make a reasonable default choice, then you do it and keep it moving".

- **Status.** In force from this pull request's merge. It is a draft until it is reviewed.
- **No brief that was sent changes.** WP1 to WP6 build what they were given. All three rows go into WP7, which is not sent yet, and two lines into WP9.

| Row | The gap | Brief | How | Not covered |
|---|---|---|---|---|
| 118 | The dispatch line carries a role; the hooks key on the agent type. A dispatch sent to another type runs without the guard and without the check on stop. | 5.9 | `next-step.sh` prints the agent type with each dispatch, the `run` skill copies it, and `next-run-guard.py` denies an Agent call whose dispatch line does not fit its type. One case pins that every type printed is an agent the plugin ships. | An Agent call with no dispatch line. `next-verify-executor.sh` stays the backstop for work that was never checked. |
| 55 | A stage agent's file writes outside its worktree are not denied, and nothing looks at the main checkout after a dispatch. | 5.9 | `next-step.sh` compares the main checkout's state before and after the time agents are out, and lists a difference in the summary with the issues. The state is every changed or untracked file git lists, and the git-ignored `pipeline.config`, which the check reads. | A write to a git-ignored path other than `pipeline.config`: the run's own state folder `.claude/scratch/pipeline-next/` (the counters, the run state, `eval_dispatch_head`), or any other file the project ignores. A second write to a path that was already changed. A write outside the repository. |
| 20 | The four new hooks are not said to write denial records. | 5.9 | Each calls the copied `_deny_log.py` before it denies or blocks a stop; one case. | A denial by the harness's own permission mode, which leaves no record in the current plugin either. |

WP9 (5.11) documents the `LEAK:` line and the denial log.

**Defaults taken here, none held for the owner**

1. **All three in WP7.** Rows 55 and 20 touch what WP5 ships. WP5 is being built, and a change to its brief would reach the builder before this amendment is reviewed. WP7 starts only after WP5 has merged, so it adds the denial call to WP5's two hooks: one hand-over more in section 4.
2. **A leak is listed, not repaired, and does not stop the run.** The current plugin warns and stashes the leaked paths. A run nobody watches should not stash: a path the owner changed looks the same as a leak. A changed `pipeline.config` is listed the same way; the lock check, pr-eval and CI still stand between such a change and a merge.
3. **No deny on file writes outside the worktree.** The rule the current plugin learned is detection, per dispatch. A deny on the Write and Edit tools would not cover the Bash tool, which writes anywhere.
4. **The agent type travels on the `DISPATCH` line** (`agent=<type>`), a small departure from the line format the spec proposes in 5.4. The other way is a table of roles in the skill's text, which costs words of its budget and can be guessed wrong.
5. **A blocked stop counts as a denial.** The current plugin's Stop hook records one the same way.
6. **The run's state folder is not in the comparison.** It is git-ignored, so git does not list it. A checksum of it would not help: the stop hook appends the dispatch record there while agents are out (2.6). So a stage agent's write to that folder is neither denied nor seen. Row 55 stays open for that folder, and nothing in the briefs closes it.

## 7. Verified

- The brief blocks of section 5: each run through `dev/hooks/session-guard.py --dry-run` as a start by the lead at its role's row. All are allowed; each `build` and `plan` block is refused without `OWNS:`.
- No path is in the `OWNS` of two briefs that section 4 lists as running together: checked by a script over the blocks (path and glob-prefix comparison).
- Read at `5b3bf96`: the lite precedent (`scripts/build-lite-plugin.sh`, its ledger and `--check`, the `guard` job's freshness step); `release-please-config.json` and the marketplace file, which today hold two plugins; `scripts/usage-gate.sh`, which takes its settings from the environment, has no `source` line and takes a canned reading with `--fixture`; `scripts/arm-usage-resume-cron.sh`, whose printed prompt calls the gate at line 95 and which is the only file on the spec's copy list that names the gate; `scripts/_resolve-config.sh`; the title pattern in `scripts/check-conventional-title.sh`; the guard's start check (`GOAL`, `DONE`, and `OWNS` for `build` and `plan`).
- #1722's body has eight Scope items, item 6 being the default flip; #1763's body does not contain "180s"; no open issue has the `next` label.
- `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`.

**Stage 2**

- The amended briefs 5.5 and 5.8: each run through the guard's start check, dry run, and allowed.
- The inventory: its sources sum to the readers' 433 rows; every source path and line exists (a script over the 211 rows); 12 rows read against their source line.
- The rows of 6.4 named there as checked.
- Brief 5.1 has been carried out: #1785 carries the `next` label, and #1786 and #1787 are open.

**The amendment of 6.5**

- Every brief block, run through the guard's start check, dry run: allowed.
- The two commands that open each `DONE`: tried on pull request 1788 (`OPEN staging feat(next): WP1 packaging, init and doctor`, and `0`).
- The two `jq` lines with `any(...)`: tried on #1722 (`false`) and on the closed #1768 (`CLOSED true`).
- Read in the repository at `a63fb2a`: the merge loop calls the block script for every routed token and never for `block-ci`; it routes `block-mergeable` when the rebase fixes are used up and writes a `REBASE: pr=#<P> repeat=` line to its log; `transition-issue.sh` takes any label; `plan-campaign.sh` takes its cap from `PIPELINE_CAMPAIGN_MAX_BC` (2); `plan-waves.sh` reads a plan comment, else the body; `usage-gate.sh` checks credentials before `--fixture`; `run-test-suite.sh` has `--chunk k/n` and the leak guard's switch; the pipefail lint's four globs; the cron emitter's two required flags and its 24 lines; the host's `pipeline.config` exports only between `set -a` and `set +a`.
- Read on WP1's branch at `1ec305f`: the three helper files and their functions; the four entries in the allow file and the placeholder that holds up the fourth; the count of five hook commands; init's case on an existing config; doctor's config check names the repository and the base branch only; no hand-written file there contains `manual-merge` or a label edit.
- The first campaign's seven issues and the second campaign's five are open; `LEASE=free`.

**The amendment of 6.6**

- The 11 brief blocks that are not `trunk`, run through the guard's start check, dry run: allowed. The two `trunk` blocks are refused with G6, because a campaign held the lease when this was run; neither block changed.
- Read in the repository at `c4be77b`: `hooks/_deny_log.py` offers `log_denial(hook, tool_name, reason, command_text, session_id)`, writes only when `PIPELINE_LOGS_ENABLED` is true and swallows its own errors; five hooks call it, each through an import that falls back to a no-op; the Stop hook `enforce-ci-wait.py` calls it with the tool name `Stop`.
- The spec does not list `verify-execute-completion.sh`, which holds the current plugin's check for a leak, among the copies (no line of the spec names it).
- This repository's own guard, `dev/hooks/session-guard.py`, reads `subagent_type` and the prompt from a PreToolUse input whose tool is `Agent`, and denies on them.
- The new `jq` line of brief 5.9: tried on a sample hooks file with three PreToolUse entries, one of them without a matcher; it prints `1`.
- WP1's branch ships `plugins/next/hooks/_deny_log.py`.

## 8. Not verified

- Nothing in the briefs was built or run. File names not in the spec (test files, the helpers, the experiment's report and results file, the placeholders) are this document's choices.
- The case counts in the `DONE` lines follow the spec's lists as counted here: WP1 9, WP2 6, WP3 5, WP4 6, WP5 8, WP6 8, WP7 10, WP9 3, and 22 rows in the table of section 5.3.
- Whether a root test, lint or registry needs an entry for each new `tests/test-next-*.sh` file: the brief check found one lint (row B33 of 6.4) and the allow file (row B1); it did not run them.
- The spec's copy list after the first campaign. At `3180582`, 48 files under `scripts hooks skills agents` had changed since its baseline, ten of them on the copy or replaced list, each by one mechanical rewrite (6.4). Four campaign issues name six listed files (row B37).
- That a full local run of `scripts/run-test-suite.sh` ends inside the Bash tool's 600-second limit on this host. #1763 is about exactly that.
- The second campaign's push of `staging` to `next`: that the guard lets the lease holder make it, and that no branch rule on GitHub refuses it.
- That issue C reproduces; brief 5.1 checks before it creates the issue.
- That `${CLAUDE_PLUGIN_ROOT}` is absent from the Bash environment of a cron firing. It is the spec's [Docs] statement; the absolute path of 2.7 is harmless if the variable is there.
- That headless sessions can reach the experiment's "long" and "compacted" conditions (WP8), and which hooks of plugins installed for the user load in them.
- The rows of 6.4 that neither stage 2 nor this amendment read in the repository: B10 was taken as reported.
- None of the new named cases exists yet; whether each can be written as its line says shows when its package is built.
- That a deny from a PermissionRequest hook ends the prompt (row 121): WP7 shows it first.
- That a hook registered by a plugin sees the `Agent` call as this repository's project hook does (row 118): WP7 shows it first.
- The leak comparison of row 55 does not see: a write to a git-ignored path other than `pipeline.config`, the run's own state folder `.claude/scratch/pipeline-next/` included; a second write to a path that was already changed; a write outside the repository. Tried in a scratch repository that ignores the four paths WP1's init ignores and `.env`: a rewritten file and a new file under `.claude/scratch/pipeline-next/` and a new `.env` leave the record unchanged; a new file in a folder that was already untracked shows only with `--untracked-files=all`; a new file under a tracked folder and a changed `pipeline.config` show.
- Every spike result outside headless Claude Code 2.1.353: the desktop app and an interactive terminal were not tried.
- The inventory's mapping of a rule to a mechanism, beyond the 12 rows read; and the rows of 6.4 not named there as checked.
- The author brief's issue texts were not put to the owner one by one; the owner decided the split and where each follow-up belongs.
