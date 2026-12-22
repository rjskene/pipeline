# Simulation suite: design

**Date:** 2026-12-22. **Status:** revised after two reviews and two checks by fresh subagents; the owner decided its three questions on 2026-12-22 (see "Decisions for the owner"). WP1, WP2, WP4, WP5 and WP6 of pipeline-next merged on 2026-12-22 and are read here; WP3 and WP7 are open. Every part that depends on those two is marked **[Waits]** and listed in the last table. Nothing here is built.
**Sources:** [structure plan](../plans/2026-12-21-dev-structure-plan.md), section 11; [acceleration plan](../plans/2026-12-21-dev-acceleration-plan.md), decision 9; [pipeline-next design](2026-12-20-pipeline-next-design.md) ("the next spec"); brief 5.12 of the [briefs document](../plans/2026-12-21-pipeline-next-build.md).

**Tags.** [Exists]: read in the repository or on GitHub, or run on it, on 2026-12-22. [Default]: a choice made here, to correct if wrong. [Decided]: the owner's decision of 2026-12-22. [Proposed]: goes further than what the owner was asked, and waits for their word. [Waits]: depends on a pipeline-next package.

**In one paragraph.** The suite is a fixed set of issues run against a sandbox, so that the harness is the only thing that changes between two runs. It extends the calibration slate that exists: the same idea, pointed at pipeline-next, with fixtures that expect a park as well as a merge, with real past issues beside the invented ones, and with repeated runs so that a difference is not read from one sample.

## Goals

The owner decided on 2026-12-22 what the suite answers first: G1. The order of the others is proposed, not decided.

- **G1, first [Decided].** Does a change to pipeline-next make it better or worse, measured on a fixed set of work? What is measured is [Default]: outcome, reference test, usage and time.
- **G2 [Default].** Between two settings of one harness (a role's model or effort, a rule on or off): which is better on the same work?
- **G3 [Default].** Between the two plugins on the same issues: what does pipeline-next gain or lose against the current plugin?
- **G4 [Default].** Does a gate catch what it is there to catch? Planted defects, a case that cannot fail. A locked file that was changed has no fixture in the first set.

**Not goals**

- A gate for adopting pipeline-next. The next spec says: "The owner judges it by use on one project. There is no cutover rule and no calibration requirement."
- A CI job. A run spends usage and takes tens of minutes; it is run by a `lab` session on request.
- A replacement for the unit tests. The suite runs the whole pipeline end to end; the tests under `tests/` stay the fast check.

## What exists today

All [Exists].

| What | Where | What it does |
|---|---|---|
| The calibration slate | `dev/calib/slate/`, ten folders | Each has `title.txt`, `body.md`, `reference-test.sh` and `expected-files.txt`. The readme gives each fixture's shape and expected path (A to D). |
| The sandbox project | `dev/calib/template/` | A small shell project (`bin`, `lib`, `tests`, `web`, `docs`) with its own `pipeline.config` and settings file. |
| The sandbox repository | named by `PIPELINE_CALIB_REPO` | Private, not archived. The driver resets it to the tag `calib-base` and files the slate's issues anew for each run. |
| The driver | `scripts/calibration-run.sh` | Modes `--bootstrap`, `--retag`, `--reset`, `--dry-run`, `--run`. It launches `claude -p "/pipeline:fullsend <ids>"` with `--plugin-dir`, then prints one `CALIB` line per issue and a `CALIB-TOTAL` line. A run that never started prints `CALIB-ABORT reason=<...>` and no score. |
| Its arms | flags of the driver | `--profile`, `--model`, `--harness`, `--hooks`, `--executor-model`, `--plan-gate`, `--pre-pr-review`, `--path-c-fanout`, three `--effort-*` flags. One flag per setting of the current plugin. |
| Its measures | the `CALIB` line | Path, cost, wall time, the two verdicts, reference test pass or fail, unexpected files; `planted=caught` or `planted=missed` on the total. |
| Results | `docs/retros/calib/` | 20 result files. One of the last scored ones begins `CALIB-TOTAL cost=$13.35 wall=1361 issues=6 reftest-pass=5/6 planted=caught`. |
| Its tests | seven files, `tests/test-calib*.sh` and `tests/test-calibration*.sh` | Hermetic: every network and launch call goes through one function that `--dry-run` replaces. |
| Usage records | `skills/tokenomics/`, `agent-costs.jsonl` | Per-agent cost and latency, written only when `PIPELINE_LOGS_ENABLED` is true. |
| The evolve loop | `scripts/evolve-*.sh`; spec of 2026-09-05, section 8 | The loop the slate was built for: measure, file an issue, run it, measure again. |
| Replay material | 21 closed issues, #1701 to #1715, #1734 to #1736, #1754 to #1756 | All carry `merged`. GitHub's closing reference is no guide to the fix: 17 have none, and four (#1706, #1707, #1710, #1714) point at 1772, the release pull request (`chore(main): release 0.26.2`, base `main`), whose changelog says "closes #N". A search of merged pull request bodies for the issue number finds one to four per issue. Of those, exactly one per issue has base `staging` and a body line that starts with `Closes #<N>`: checked for all 21. Three of those fixes changed no test file (#1711, #1735, #1755). The largest, #1701's, changed 236 files. |

**What the suite cannot take over as it is**

- The driver is built around the current plugin: its launch command, the path column, the two verdicts and every arm.
- It makes one run per call and has no option to repeat. A fixture that flips by chance reads as a change.
- Every fixture is an invented issue on one small project. None is a real issue with its real fix.
- A fixture has no stored solution. For one of the ten, `01-doc-stale`, a test proves without a model run that its reference test can pass; for the other nine nothing does.
- Every fixture expects a merge. pipeline-next's table of outcomes (the next spec, 5.3) has parks and skips that no fixture reaches.

## Fixtures

- **F1 [Default]. A new folder, `dev/sim/`.** `dev/calib/` and its driver stay as they are for the current plugin, so its 20 results stay comparable. The suite is built beside it and takes over when the current plugin is retired.
- **F2 [Default]. One folder per fixture,** as today, with two files more:

  | File | What it is |
  |---|---|
  | `title.txt`, `body.md` | The issue as filed. |
  | `reference-test.sh` | The suite's own check. It never enters the sandbox; the driver runs it after the run. |
  | `expected-files.txt` | Paths the fix is expected to touch. |
  | `solution.patch` | New. A fix that makes the reference test pass. Only in a fixture whose `EXPECT` is `merged`. |
  | `fixture.env` | New. `TIER=`, `EXPECT=`, `PLANTED=`, `BASE=`; `NEEDS=`, what the machine must have (a headless browser, say); `H3=`, for a replayed fixture, who judged the fourth shape and how; and one line on what the fixture probes. |

- **F3 [Default]. A validity test without a model.** For every invented fixture whose `EXPECT` is `merged`: the reference test fails on the base, and passes with `solution.patch` applied. It runs in CI with the other tests. The first half exists today for the slate: `tests/test-calib-template-slate.sh` runs every reference test against the untouched template and fails if one passes. The second half exists for `01-doc-stale` only, in the same test; it is new for the other nine.
- **F4 [Waits: WP3]. The body follows pipeline-next's issue contract:** `## Context`, `## Scope`, `## Acceptance`, `## Affected areas`, `## Notes`, with numbered cases. The exact wording, and the script that checks it, arrive with WP3. The ten bodies of the slate are converted once and stored; the conversion is not repeated per run.
- **F5 [Default; Waits: WP3 and WP7 for the tokens]. `EXPECT` names the outcome,** not only a merge: `merged`, `tests-only`, `parked:<reason>`, `skipped:<reason>`. The list follows section 5.3 of the next spec and is final only as WP7 builds it. A run that refuses to start (no CI) is not an issue's outcome: R7 gives it no grade, and the suite has no fixture for it. A fixture passes when the run reaches that outcome and, for a merge, the reference test passes on the merged head.
- **F6 [Default]. Three kinds of fixture.**
  - **Invented, on the sandbox project:** the ten of the slate, converted.
  - **Outcome fixtures [Waits: WP7]:** each reaches one outcome of section 5.3 of the next spec that is not a plain merge. First four:

    | Fixture | Outcome in 5.3 | `EXPECT` | Read from |
    |---|---|---|---|
    | A case that cannot be made to fail for its stated reason | park `acceptance-blocked` | `parked:acceptance-blocked` | the label `block-failed` and the token in the `## Parked` comment |
    | Every case already passes | a tests-only pull request, evaluated and merged | `tests-only` | the label `merged`, and no `executor` record for the issue in `dispatches.jsonl` |
    | An issue with no Acceptance section | a body that fails the validator: skipped and listed with the reason, no label change | `skipped:<reason>` | the run summary only |
    | An issue blocked by one that parks | the dependent of a parked issue: skipped and left `ready` | `skipped:<reason>`. The issue it depends on is the first fixture; the driver fills that run's issue number into this fixture's body and into the reason | the run summary only |

    These four carry no `solution.patch`, and F3 does not apply to them. For the last two, labels and comments cannot tell "skipped" from "never looked at": the issue keeps its label and gets no comment. They can be scored only if WP7's run summary lists a skipped issue with its reason; if it does not, they are dropped. The reason token of a body that fails the validator is WP3's. The merged `next-run-summary.sh` is not that summary: it lists dispatches that ran on another model or effort than asked.

    Two issues that name the same file are not an outcome fixture. Both merge, in different waves by default (the next spec, 6.6), and nothing in `EXPECT` or R4 records the wave an issue ran in, so a run that put both in one wave would score as passed. It can come back as a kind of its own once WP7's run summary records the wave; no package here builds it.
  - **Replayed:** real issues of this repository (next section).
- **F7 [Default]. Three tiers.** `smoke`: three invented fixtures (documentation only, a feature, a planted defect). `core`: all invented and outcome fixtures. `full`: core and the replayed ones. A `lab` brief names the tier.
- **F8 [Default]. The reference test stays hidden.** pipeline-next's acceptance agent writes its own tests from the issue's cases. The reference test is the suite's independent check that those cases, turned into tests and then into a fix, give the behaviour the issue meant.

## Historical replay

- **H1 [Default]. A harvest tool** turns one closed issue into a fixture folder:

  | Fixture file | Taken from |
  |---|---|
  | `title.txt`, `body.md` | The issue as filed. |
  | `BASE` in `fixture.env` | The first parent of the pull request's merge commit. |
  | `reference-test.sh` | Runs the test files the pull request added or changed. |
  | `expected-files.txt` | The files the merge commit changed against its first parent, read from git. |
  | `solution.patch` | That same diff. |

  The file list is read from git because `gh pr view --json files` returns at most 100 files, and one fix has 236 [Exists].

- **H2 [Default]. It finds the fix by one rule,** not by GitHub's closing reference: a merged pull request with base `staging` whose body has a line that starts with `Closes #<N>`. It stops and says so when the rule gives none or more than one. For each of the 21 issues the rule gives exactly one [Exists]; a plain search of bodies for the number does not, since the release pull request, the promotion to `main` and other fixes name the issues too.
- **H3 [Default]. It rejects a fix that cannot tell a good run from a bad one.** Four shapes:
  - **No test file changed.** The pull request shipped no test. Three of the 21: #1711, #1735, #1755 [Exists].
  - **Only test files changed.** The base with the merged tests copied in is the merged tree itself, so the tests pass and a run that changes nothing passes the reference test. One of the 21: #1702 [Exists].
  - **Every harvested test file passes on the base,** whatever else the fix changed. This is found only by running them.
  - **The failing tests need what the issue does not give:** a file name, a subcommand, a literal sentence, a behaviour the issue does not ask for. H6 keeps the Acceptance cases to the issue as filed, and F8 hides the reference test, so a correct fix fails such a test in every arm. This is found by reading: the harvest tool lists the literals the failing tests look for that the issue does not contain, a person or an `author` session judges, and the judgement goes into `fixture.env`.

  The first three shapes pass whatever the run did; the fourth fails in every arm. The other 17 of the 21 changed test files and other files [Exists].
- **H4 [Default]. Replay grades are reported apart from the invented ones.** The merged tests can pin a detail the issue never asked for (a file name, a message), so a correct but different fix can fail them. The report says "agrees with the merged fix", not "correct".
- **H5. A second private repository for replay [Decided].** How it is filled is [Default]: one fixture at a time. The harvest tool pushes the fixture's base commit as that repository's `staging` branch, with nothing later in history. The driver files the issue there and runs the pipeline with `staging` as the base.
  - The branch name matters. pipeline-next refuses to start when the base has no check: `plugins/next/scripts/next-doctor.sh` looks at the last pull requests merged into the base and, when there are none, at the base's head commit [Exists].
  - This repository's CI file comes with the base commit, and it runs on a push only for `main`, `staging` and `evolve` [Exists]. A base pushed under any other name gets no check, and the first run on it would be refused.
- **H6 [Waits: WP3]. The Acceptance cases of a replayed issue are written once and stored.** The old bodies have no such section. The rule for whoever writes them: from the issue as filed, never from the merged fix.
- **H7 [Default]. First set: what passes H3.** Six candidates were looked at on 2026-12-22 [Exists], picked for spread in what the fix changed. None passes as it stands.
  - Run: for each, the merged test files on the first parent of the fix's merge commit, in a scratch clone.
  - Read: the issue as filed against what the failing tests look for.

  | Issue | Fix | Files of the fix | Merged test files, run on the base | The failing tests need, and the issue does not give | H3 |
  |---|---|---|---|---|---|
  | #1706 | 1740 | one script, one test | `test-auto-merge-greenlight.sh` exits 1 | one of its three failing assertions: `Approvedx` must give `no-verdict`. The issue asks that only of a value containing a bar | rejected, fourth shape, for that one assertion |
  | #1712 | 1737 | one skill, one test | `test-browser-directive.sh` exits 1 | a literal sentence in the skill, "Gate on the diff's changed paths" | rejected, fourth shape |
  | #1703 | 1741 | one script, one skill, two tests | `test-fullsend-campaign-mode.sh` exits 1; `test-plan-issue-helpers.sh` exits 1 | a subcommand named `hint-lint`; the issue offers two ways and says "Pick one" | rejected, fourth shape |
  | #1709 | 1747 | nine files, mostly scripts, skills and tests | `test-await-pr-checks.sh` exits 1; `test-fullsend-merge-loop.sh` exits 1; `test-pr-eval-preflight-wiring-prose.sh` exits 1 | a script named `await-pr-checks.sh`; the issue says "a helper (or extend an existing CI-wait helper)" | rejected, fourth shape |
  | #1714 | 1749 | 22 files, 18 of them skills | `test-resolve-plugin-root.sh` exits 0; `test-skill-boot-snippet-anchor.sh` exits 1 | a literal line of shell in the skills, which the issue does not contain | rejected, fourth shape |
  | #1702 | 1738 | two files, both tests | `test-fullsend-merge-loop.sh` exits 0; `test-plan-eval-executable-scope.sh` exits 0 | not read | rejected, second shape |

  So no candidate passes as it stands, and the first set is whatever of the 12 issues not looked at passes H3 at harvest. It may be empty; see "Still proposed". #1701 is one of the 12: its fix changed 236 files, 199 of them tests.

## Runs and measures

- **R1 [Default]. A new driver, `dev/sim/run.sh`,** built on the same seams as the calibration driver: reset to a base, file the issues, one function for every network and launch call, a dry run, results written under `docs/retros/sim/`. **[Waits: WP7]** for how a run is started and for what a run leaves behind. The next spec decides that a run is always started from a session the owner opened, and that no launcher ships (5.4). A driver that starts runs by itself departs from that; it is under "Still proposed".
- **R2 [Default]. An arm is a file of settings,** `dev/sim/arms/<name>.env`, written into the sandbox's `pipeline.config` at reset. No flag per setting: the calibration driver grew eleven. The names of the role settings are those WP2 built; SP4 takes them from there.
- **R3 [Default]. One plugin per run.** The next spec forbids both plugins in one project. G3 is two runs with a reset between them.
- **R4 [Default]. Measures per fixture.**

  | Measure | Source |
  |---|---|
  | Outcome against `EXPECT` | for a merge the label `merged`; for the outcome fixtures the column "Read from" of F6 **[Waits: WP7]** |
  | Reference test | the driver, on the merged head |
  | Unexpected files | the files the pull request changed, read from git, against `expected-files.txt` |
  | A check loop that ended red, and after how many tries | `tries` on the issue's last check receipt, added by `next-on-agent-stop.py` after a red check [Exists]. For a loop that ended green the count is not kept: the counter is deleted and the receipt is written anew |
  | Fresh executor used | `role` and `attempt` in the dispatch record, `dispatches.jsonl` [Exists] |
  | pr-eval verdict and reason | the verdict comment that `next-post-eval.sh` posts [Exists] |
  | Requested against actual model and effort | the dispatch record: `requested_model`, `requested_effort`, `actual_model`, `actual_effort`, `match` [Exists] |
  | Usage by role, wall time | agent transcripts, parsed by the driver. `agent-costs.jsonl` is written by the current plugin only, by its hook and by `scripts/capture-agent-costs.sh`; pipeline-next registers no cost hook [Exists] |

- **R5 [Default]. Totals:** fixtures passed of fixtures run, by kind; usage; wall time; planted caught or missed.
- **R6 [Default]. A comparison is three runs per arm.** The report puts each fixture's pass count (0 to 3) for both arms side by side. It calls a difference only where a fixture differs by two or more of three; the rest reads "no difference seen". Usage and time are compared by the middle value of the three. A single run is a smoke signal and is labelled so.
- **R7 [Default]. A run that never started scores nothing,** as today: an abort line with the reason, and no grade.
- **R8 [Exists]. Who runs it:** a `lab` session, in its own worktree, with `--harness` pointing at that worktree. One measurement at a time, and none while a campaign holds the lease (`docs/dev-structure.md`).
- **R9 [Default]. The loop:** lab report → a plan or brief (pipeline-next is session-lane work) or an issue (the current plugin) → the change merges → the same lab brief again, same arm and tier.
- **R10 [Default]. No usage figure is assumed.** No pipeline-next run has been measured. The first baseline gives the figure.

## Work packages

Session-lane work, one pull request each. The owner's yes of 2026-12-22 covers the three decisions below only: no package starts, and no repository is created, before the owner says so.

| Package | What | Role | Waits for |
|---|---|---|---|
| SP1 | The fixture format; `solution.patch` for the ten fixtures; the validity test (F3), of which the half that fails on the base is carried over from the slate's test and the half that passes with the solution exists for one fixture and is new for nine. | `build` | nothing in pipeline-next |
| SP2 | The harvest tool (H1 to H3, and the push of a base in H5) and its tests, against recorded `gh` output. | `build` | nothing in pipeline-next |
| SP3 | The ten bodies converted to the contract, checked by WP3's script; the Acceptance cases of the replayed issues that pass H3; the judgement of H3's fourth shape. | `author`, with the owner where they want to shape the texts | WP3 merged; SP1, SP2 |
| SP4 | The driver, arms, measures and the report format (R1 to R7, and the separate grading of H4), with hermetic tests. The sandbox set up for pipeline-next with its init and doctor. The reset of the replay repository, once it exists. | `build` | WP7 merged; SP1; the owner's word on how a run is started |
| SP5 | The four outcome fixtures. | `build` | WP7 merged; SP1 |
| SP6 | The first baseline: `core`, three runs, pipeline-next's defaults. Its report fixes the usage figure. | `lab` | SP3, SP4, SP5; the owner's OK for this run: `core` three times over is larger under the proposed meaning of small (decision 2) |

- SP1 and SP2 share no file and can run side by side.
- Each package gets a brief in the format of `docs/dev-structure.md` when the owner starts the work; none is written here.

## Decisions for the owner

**Decided on 2026-12-22.** The owner accepted the three proposals with "Accept all three", on this wording:

1. **What the suite answers first:** whether a change to pipeline-next makes it better or worse, measured on a fixed set of work. This is G1.
2. **Usage:** small measurements run freely; larger ones need the owner's OK each time.
3. **Replaying old issues:** in a second private repository.

The yes covers these three decisions only. No repository is created and nothing is built yet.

**Still proposed.** The design says more than those three lines; these parts wait for the owner's word:

- **After G1 [Proposed]:** G2 next; G3 only on request.
- **What counts as small [Proposed]:** one run of the `smoke` tier, when no campaign holds the lease. Everything else is larger: `core`, `full`, and any comparison of three runs per arm.
- **Who creates the replay repository, and when [Proposed]:** the owner, or the build session of SP4 on the owner's word. How it is filled is H5.
- **How a run of the suite is started [Proposed]:** by the driver, headless, as the calibration driver does today. The next spec says a run is always started from a session the owner opened (5.4). Without the owner's word for this departure, the owner opens a session and starts each run in it by hand; the `lab` session does the reset before and the measuring after. A comparison of three runs per arm is then six starts by hand.
- **If no issue passes H3 [Proposed]:** for an issue that falls only to the fourth shape, a reference test written from the issue as filed, or the merged tests without the assertions the issue does not cover (for #1706, one of three). Without it the replay set may be empty: none of the six looked at passes, and the second repository would serve no fixture.

**Defaults taken, to correct if wrong**

| # | Default | The other way |
|---|---|---|
| F1 | A new folder; the calibration slate stays frozen. | Convert the slate in place, and lose comparison with its 20 results. |
| F2, F3 | Every fixture that expects a merge carries a solution, and for an invented one a test proves that the reference test passes with it. | Prove only that the reference test fails on the base, as today. |
| F5, F6 | Fixtures that expect a park or a skip. | Merges only, and the outcome table is never exercised end to end. |
| F7 | Three tiers. | One slate, always run whole. |
| H3, H4 | Replay only where the merged tests fail first and need nothing the issue does not give; graded apart. | Take every closed issue and grade it like an invented one. |
| H7 | The six looked at, then the other 12 as they are harvested. | Only the six. |
| R1 | A new driver beside the old. | One driver for both plugins, with a switch in every step. |
| R2 | Arms as settings files. | A flag per setting. |
| R6 | Three runs per arm for a comparison. | One run, as today. |

## What waits for pipeline-next

| Part | Waits for | Why |
|---|---|---|
| F4, F5, H6, SP3: the body format, the validator's reason tokens and the conversions | WP3 merged | Its contract file and its checking script define the sections and the case numbering. |
| F5, F6, SP5: the tokens and the lines of the run summary; R4: the outcome measure | WP7 merged | The park and skip tokens are final only as built, departures included. |
| R1, SP4: how a run is started; what a run leaves behind | WP7 merged | The `run` skill and the summary are WP7's. |

**No longer waits.** WP1, WP2, WP4, WP5 and WP6 merged on 2026-12-22 [Exists]. Setting up a sandbox (init and doctor), the arms' setting names, and the R4 rows for the red check loop, the verdict and the dispatch record are read from what they built.

**Does not wait:** the goals, the fixture folder and its validity rule, the stored solution, the harvest of an issue, the tiers, the three-run rule, the report's shape, and the split into packages. The replay repository waits for the owner, not for pipeline-next.

## Not verified

- That a body in pipeline-next's contract is still accepted by the current plugin. G3 needs it, and it can be tried only after WP3.
- A source for the tries of a check loop that ended green. Candidates: the hook's messages in the executor's transcript, or the check logs kept per head.
- What this repository's own tracked settings and hooks do in a replay session: the base commit carries `.claude/settings.json`.
- H3 for the 12 issues that changed tests and other files and were not looked at: neither run nor read.
- That a push of a base commit to the replay repository's `staging` gets a check there. It follows from the CI file; no such repository exists.
- That WP7's run summary lists a skipped issue with its reason. WP7 is open and was not read here.
- That usage by role can be read from the agent transcripts of a pipeline-next run. No such run was parsed.
- F3 for `10-web-filter`: its reference test exits 9 when no headless browser is on the path, so without one it fails on the base for the wrong reason and cannot pass with a solution.
- That this repository's CI runs in a private copy without changes (secrets, runners, minutes).
- Any usage figure for a pipeline-next run.
