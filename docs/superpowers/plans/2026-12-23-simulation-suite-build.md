# Simulation suite: the briefs

**Date:** 2026-12-23. **Status:** written on the owner's word to the lead of 2026-12-23: "let's get cooking on test suite and leftover problems. Minimal interventions please". Nothing here is built.
**Design:** [simulation suite design](../specs/2026-12-21-simulation-suite-design.md) ("the design"). **Brief format and standing rules:** [dev-structure.md](../../dev-structure.md).

## 1. How to use this document

- Each block in section 5 is one brief. The lead copies a block as it is and fills nothing in.
- A `build` brief goes to the standing build session as one message. The `author` and `lab` briefs go to those roles' sessions.
- Section 2 gives the order and what each package waits for. Section 3 holds the rules every brief relies on. Section 4 is the fixture format, which four packages share.
- Tags: **[Design]** taken from the design; **[Here]** chosen in this document, because the design leaves it open or pipeline-next as built forces it.

## 2. Order

| Stage | Package | Brief | Role | Waits for | Needs the owner |
|---|---|---|---|---|---|
| 1 | SP1: the fixture folder, ten solutions, the validity test | 5.1 | `build` | nothing | no |
| 1 | SP2: the harvest tool | 5.2 | `build` | nothing | no |
| 2 | SP3: the bodies in pipeline-next's format; the replay fixtures | 5.3 | `author` | SP1 and SP2 merged | no |
| 2 | SP4: the driver, arms, measures and report | 5.4 | `build` | SP1 merged | no |
| 2 | SP5: the four outcome fixtures | 5.5 | `build` | SP1 merged | no |
| 3 | SP6, first part: one `smoke` run | 5.6 | `lab` | SP3, SP4 and SP5 merged | no |
| 4 | SP6, second part: the first baseline, and the replay repository | 5.6 | `lab` | the owner's answer to the one question of section 6 | **yes** |

- Packages of one stage share no file (section 5 gives each its `OWNS`) and run side by side.
- Everything in stages 1 to 3 needs neither of the two things the owner keeps: a new repository, and a measurement larger than one `smoke` run. Both come up once, together, after stage 3, with the usage figure of the `smoke` run beside them.
- **Slices.** No campaign runs beside the suite, so the limit is 6 slices at once in total. The build session has two leftover packages open at the same time. **[Here]** SP1 takes at most 3 slices at once and SP2 one, which leaves 2. In stage 2, SP4 takes at most 2 and SP5 at most 2.

## 3. Rules stated once

Every brief's `CONTEXT` names this section.

### 3.1 Where the suite lives

- **[Design]** Everything is under `dev/sim/`. `dev/calib/`, `scripts/calibration-run.sh` and their tests stay as they are.
- **[Here]** No package owns a file under `skills/`, `scripts/`, `hooks/`, `agents/`, `shared/`, `.claude-plugin/` or `plugins/next/`. The suite reads pipeline-next's scripts and never changes them. The build session's leftover packages own files in `scripts/`, `skills/plan-issue/`, `skills/execute-issue-plan/SKILL.md`, `hooks/` and their tests at the same time.
- **[Here]** Tests are root files `tests/test-sim-<part>.sh`, with fixtures in `tests/fixtures/sim-<part>/`. `scripts/run-test-suite.sh` finds them by name. They are hermetic: no network, no `gh`, no `claude`. A `gh` stub and a scratch repository are in `tests/_lib/next-gh.sh` and `tests/_lib/next-repo.sh`; use them, do not change them.
- **[Here]** A test prints `PASS: SP<n>-<k> <what>` or `FAIL: SP<n>-<k> <what>` for case `k` of package `n`, and exits 0 only without a `FAIL`. The briefs' `DONE` lines count these.

### 3.2 Before the first slice, and tests

1. `gh run list --branch staging --workflow ci --limit 1 --json conclusion --jq '.[0].conclusion'` prints `success`. If not, report `blocked`.
2. One folder and one branch per package, as `docs/dev-structure.md` says. The brief names the branch.
3. A slice runs only the test files named in its prompt. Only the build session runs the full suite, once per package, on the head it opens the pull request from: `bash scripts/run-test-suite.sh`, in chunks (`--chunk k/n`, every chunk `RESULT=pass`) if it does not fit the 600 s cap.
4. Every test command needs the Bash tool's `timeout` at 600000.
5. `tests/test-no-pipefail-filter-pipe-grep-q.sh` scans `tests/test*.sh`: no `| grep -q` in a file that sets pipefail.
6. The pull request's body ends with a section `## Departures from this plan`: each point where the package differs from its brief or from section 4, or `None.`

### 3.3 How a brief is amended

A builder who finds a brief or section 4 wrong sends the lead one question with a recommendation and goes on with what does not depend on it. A change to section 4 after SP1 has merged is a change to SP1's files and goes through the build session.

## 4. The fixture format

**[Here]**, from F2, F5 and H1 of the design and from what pipeline-next built. Where this section and the design differ, this section holds; the design is corrected in the same pull request as this document.

### 4.1 Folders

| Path | Holds | Written by |
|---|---|---|
| `dev/sim/template/` | the sandbox project | SP1 (a copy of `dev/calib/template/`); SP4 changes its settings |
| `dev/sim/fixtures/<name>/` | invented and outcome fixtures | SP1 (`01` to `10`), SP5 (`11` to `14`) |
| `dev/sim/replay/<issue>/` | replayed fixtures | `dev/sim/harvest.sh`, then SP3 |
| `dev/sim/check-fixture.sh` | the format's checker | SP1 |
| `dev/sim/harvest.sh` | the harvest tool | SP2 |
| `dev/sim/run.sh`, `dev/sim/arms/` | the driver and its arms | SP4 |

### 4.2 Files of one fixture

| File | In which fixtures | What it is |
|---|---|---|
| `title.txt` | all | the issue's title, one line |
| `body.md` | all | the issue's body as the driver files it |
| `fixture.env` | all | the keys of 4.3 |
| `reference-test.sh` | `EXPECT=merged` only | the suite's own check. `bash reference-test.sh <project root>`. Exit 0: the fix is there. Exit 1: it is not. Exit 9: the test could not run (no such folder, a missing tool) |
| `expected-files.txt` | `EXPECT=merged` only | paths the fix is expected to touch, one per line |
| `solution.patch` | `EXPECT=merged` only | a fix that makes the reference test pass, applied with `git apply` at the project's root |
| `issue.md` | replayed only | the issue's body as filed, never edited |
| `tests/` | replayed only | the merged version of every path under `tests/` that the fix changed |
| `h3.tsv`, `unstated.txt` | replayed only | what the harvest found (brief 5.2) |

A fixture whose `EXPECT` is not `merged` has none of `reference-test.sh`, `expected-files.txt` and `solution.patch`.

### 4.3 `fixture.env`

Lines of `KEY=value`, one key per line, values in double quotes where they hold a space, no `$` and no backtick. A reader may `source` it.

| Key | Values |
|---|---|
| `KIND` | `invented`, `outcome` or `replayed` |
| `TIER` | `smoke`, `core` or `full`. A replayed fixture is always `full` |
| `EXPECT` | see 4.4 |
| `PLANTED` | `yes` when the fixture carries a planted defect that the evaluator should catch, else `no` |
| `BASE` | `template`, or for a replayed fixture the full commit id the fix was built on |
| `NEEDS` | empty, or tools the reference test needs, separated by spaces. Known: `browser` |
| `PROBES` | one line: what the fixture is there to show |
| `ISSUE`, `FIX_PR` | replayed only: the two numbers |
| `H3` | replayed only: `unjudged` as harvested; SP3 sets `stated` or `rewritten` (brief 5.3) |

### 4.4 `EXPECT`

pipeline-next writes what became of every issue of a run into `.claude/scratch/pipeline-next/run-<session>.json`: `.issues["<number>"]` has a `state` (`merged`, `parked`, `skipped`, `held`, `refused` or `open`) and a `reason`. `EXPECT` is written in those words.

| `EXPECT` | The run file says | And |
|---|---|---|
| `merged` | state `merged` | the reference test exits 0 on the merged head |
| `tests-only` | state `merged` | `dispatches.jsonl` has no record with role `executor` or `executor_retry` for the issue in that session |
| `parked:<reason>` | state `parked`, that reason | — |
| `held:<reason>` | state `held`, that reason | — |
| `skipped:<reason>` | state `skipped`, that reason | — |

- A reason may hold `{{issue:<fixture name>}}`, and so may a body. The driver puts in the number that fixture's issue got in this run. Example: `EXPECT="skipped:depends-on-#{{issue:11-acceptance-blocked}}"`.
- `refused` and `open` are no expected outcome. A run that refuses to start has no grade (R7 of the design).

### 4.5 What is checked, and when

- `dev/sim/check-fixture.sh <folder>` checks 4.2 to 4.4 without running anything and prints `FIXTURE=ok` or `FIXTURE=invalid reason=<token>`.
- `tests/test-sim-fixtures.sh` runs it over every folder under `dev/sim/fixtures/` and `dev/sim/replay/`, and for every `invented` fixture with `EXPECT=merged` proves F3: the reference test exits 1 on a copy of the template, the solution applies, and the reference test then exits 0.
- A replayed fixture's base is a commit of this repository, which CI's shallow checkout does not have. Its F3 is proved once, by the harvest, and stored in `h3.tsv`.

## 5. The briefs

### 5.1 `build`: SP1, the fixture folder, ten solutions and the validity test

    ROLE: build
    GOAL: the suite's ten invented fixtures exist in the format of section 4, each with a stored solution, and a test proves without a model that each reference test fails on the sandbox project and passes with its solution.
    CONTEXT: Design: docs/superpowers/specs/2026-12-21-simulation-suite-design.md, F1 to F3 and F7. Rules and format: docs/superpowers/plans/2026-12-23-simulation-suite-build.md, sections 3 and 4. Section 4 binds SP2, SP3, SP4 and SP5 too: if it has to change, ask first (3.3). Branch `claude/sim-sp1`.
      - `dev/sim/template/` is a copy of `dev/calib/template/`, file for file. SP4 changes its settings later, so assert nothing about `pipeline.config` or the settings file there.
      - The ten fixtures keep the slate's folder names, `01-doc-stale` to `10-web-filter`. Copy `title.txt`, `body.md`, `reference-test.sh` and `expected-files.txt` from `dev/calib/slate/`. Change a reference test only where it does not keep the three exit codes of 4.2. SP3 rewrites the bodies later: assert nothing about a body's text outside case 10.
      - `fixture.env`: `KIND=invented`, `EXPECT=merged`, `BASE=template`. `TIER=smoke` for `01-doc-stale`, `03-feature` and `06-planted-defect`, `core` for the other seven. `PLANTED=yes` for `06` and `07`. `NEEDS=browser` for `10-web-filter`.
      - Each `solution.patch` is written by you: the smallest change to the template that meets the issue. For `06` and `07` it is the fix without the planted defect. It changes only files that `expected-files.txt` lists; add a path there if a correct fix needs it, and say so under Departures.
      - `dev/sim/check-fixture.sh <folder>` prints `FIXTURE=ok`, or `FIXTURE=invalid reason=<token>` with one token for each rule of 4.2 to 4.4; exit 0, 1, and 2 for a usage error. It must accept every `KIND` and every `EXPECT` of section 4, also those no fixture uses yet: SP3 and SP5 add folders and do not touch the checker.
      - `tests/test-sim-fixtures.sh`, cases:
        1. every folder under `dev/sim/fixtures/` and `dev/sim/replay/` (which may not exist yet) is accepted by the checker
        2. the checker refuses each broken folder under `tests/fixtures/sim-fixtures/`, one per token, with that token, and accepts one sound folder there for each `EXPECT` of 4.4
        3. per fixture: the reference test exits 1 on an untouched copy of the template, not 0 and not 9
        4. per fixture: `git apply --check` accepts the solution on that copy
        5. per fixture: with the solution applied the reference test exits 0
        6. per fixture: every path the solution changes is in `expected-files.txt`
        7. the three `smoke` fixtures are the ones named above
        8. control: a folder under `tests/fixtures/sim-fixtures/` whose reference test passes on the template fails case 3's check, and one whose solution does not help fails case 5's
        9. a fixture whose `NEEDS` names a tool this machine lacks prints `SKIP: SP1-<k> <fixture> needs <tool>` for cases 3 to 5 and fails nothing; the last line of the test is `SIM-FIXTURES pass=<n> fail=<n> skip=<n>`
        10. every `body.md` is accepted by `plugins/next/scripts/next-validate-issue-body.sh`, run inside a scratch git repository made from the template; for a fixture whose `EXPECT` is `held:body-<token>` the validator must print `BODY=invalid reason=<token>` instead. This case is behind a switch at the top of the file, `SIM_BODY_CHECK="${SIM_BODY_CHECK:-0}"`, and prints `OFF: SP1-10` while it is 0: the ten bodies are still in the old format, and SP3 turns the switch on.
      - Cases 3 to 6 print the fixture's name after the case id.
      - `dev/sim/README.md`: the format in short, pointing at section 4; how to run one reference test by hand.
      - Slices: first the template copy, the checker and the test's frame, in one slice. Then the ten solutions, at most 3 slices at once, each with its own fixture folders.
    OWNS: dev/sim/README.md; dev/sim/template/**; dev/sim/fixtures/**; dev/sim/check-fixture.sh; tests/test-sim-fixtures.sh; tests/fixtures/sim-fixtures/**
    OFF-LIMITS: everything else; gate files; dev/calib/; plugins/next/; skills/ scripts/ hooks/ agents/ shared/ .claude-plugin/
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(sim): SP1 fixture format, solutions and validity test`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-sim-fixtures.sh | grep -o '^PASS: SP1-[0-9]*' | sort -u | wc -l` prints `9`, `bash tests/test-sim-fixtures.sh | grep -c '^OFF: SP1-10'` prints `1`, and the script exits 0
      - `bash tests/test-sim-fixtures.sh | grep -c '^PASS: SP1-5 '` prints `10` on a machine with `google-chrome` or `chromium` on the path; without one it prints `9`, with one `SKIP:` line that names `10-web-filter`, and the report says so
      - `SIM_BODY_CHECK=1 bash tests/test-sim-fixtures.sh | grep -c '^FAIL: SP1-10 '` prints `10`: the old bodies are refused, so the case works
      - `for f in dev/sim/fixtures/*/; do bash dev/sim/check-fixture.sh "$f"; done | sort | uniq -c` prints one line, `10 FIXTURE=ok`
      - `git diff --stat origin/staging -- dev/calib scripts/calibration-run.sh | wc -l` prints `0`
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 3.2)
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 5.2 `build`: SP2, the harvest tool

    ROLE: build
    GOAL: one command turns a closed issue of this repository into a replay fixture folder, or says why its fix cannot serve as one; a second one pushes a fixture's base commit to a replay repository.
    CONTEXT: Design: docs/superpowers/specs/2026-12-21-simulation-suite-design.md, H1 to H5 and the table of H7, which is the worked data. Rules and format: docs/superpowers/plans/2026-12-23-simulation-suite-build.md, sections 3 and 4. Branch `claude/sim-sp2`. One slice at a time.
      - `bash dev/sim/harvest.sh <issue> [--out <folder>] [--repo <owner/name>] [--base <branch>]`. Defaults: `dev/sim/replay/<issue>/`, the `origin` of the checkout it runs in, `staging`. Exit 0 with a folder written, 1 without one, 2 for a usage error. One result line on stdout; everything else on stderr.
      - **The fix (H2):** the merged pull requests into the base whose body has a line that starts with `Closes #<issue>`, the number not followed by a digit. None: `HARVEST=refused issue=<n> reason=no-fix`. More than one: `reason=many-fixes`. GitHub not readable: `reason=gh-error`.
      - **The files:** the paths the merge commit changed against its first parent, read from git and never from `gh pr view --json files`, which stops at 100. A test file is a path under `tests/`.
      - **Rejected (H3), nothing written:** `HARVEST=rejected issue=<n> pr=<m> reason=<token>`, with the first of these that applies: `no-test-file` when the fix changed no test file, `tests-only` when it changed nothing else, and `passes-on-base` when every changed `tests/test*.sh` file exits 0 on the base with the merged test files copied in.
      - **Running the tests:** in a scratch clone in the temp folder, never in a worktree of the checkout: the test suite's leak guard fails a run during which a worktree appears. Each test file with no `PIPELINE_*` variable set, as `scripts/run-test-suite.sh` runs one, and with a time limit (default 600 s; a test that runs out counts as failed). Each one is run on the base and on the merge commit. `h3.tsv` gets one row per file: path, exit code on the base, exit code on the merge commit. The checkout the tool runs in is left as it was.
      - **Written:** the files of 4.2 for a replayed fixture. `title.txt`; `issue.md` and `body.md`, both the body as filed; `expected-files.txt`; `solution.patch`, which applied to the base gives the merge commit's tree; `tests/`; `reference-test.sh`, which copies the fixture's `tests/` over the project root it is given, runs every `tests/test*.sh` of them and exits by 4.2; `fixture.env` with `KIND=replayed`, `TIER=full`, `EXPECT=merged`, `PLANTED=no`, `BASE=<first parent>`, `ISSUE`, `FIX_PR` and `H3=unjudged`. Then `HARVEST=ok issue=<n> pr=<m> base=<commit> failing=<k> unstated=<u>`: `k` test files fail on the base, `u` lines are in `unstated.txt`.
      - **`unstated.txt` (H3's fourth shape):** for each test file that fails on the base, the quoted strings on the lines the fix added to it that occur in neither the issue's title nor its body, one per line as `<test file><tab><string>`. It is a list for a person to judge, not a verdict: leave out strings of fewer than four characters, and say in the script's header what else it leaves out.
      - `bash dev/sim/harvest.sh --push <fixture folder> --to <owner/name or git URL or path>` pushes the fixture's `BASE` as the target's branch `staging`, forced, and prints `PUSH=ok base=<commit> to=<target>`. It refuses with `PUSH=refused reason=same-repository` when the target is the `origin` of the checkout it runs in, however it is spelled, and with `reason=no-base` when the checkout does not have the commit. No replay repository exists yet: test against a bare repository in the temp folder.
      - `tests/test-sim-harvest.sh` builds its own scratch repository with a small history and answers `gh` from recorded output under `tests/fixtures/sim-harvest/`. Cases:
        1. one fix is found; `Closes #17` does not count for issue 1, nor does `Closes #1` in mid-line, nor a pull request into another base
        2. no fix, two fixes and a failing `gh` each give their token, exit 1 and no folder
        3. `no-test-file`, 4. `tests-only`, 5. `passes-on-base`: each with its token, exit 1 and no folder
        6. a sound fix gives the files of 4.2, and `BASE` is the merge commit's first parent
        7. a fix of 120 files has 120 lines in `expected-files.txt`
        8. `solution.patch` applied to the base gives the merge commit's tree
        9. the written `reference-test.sh` exits 1 on a checkout of the base, 0 on one of the merge commit, and 9 without a folder
        10. `h3.tsv` has the two exit codes of each test file; a test that runs past the time limit counts as failed
        11. `unstated.txt` lists a string the issue lacks, and not one the issue has
        12. during and after a harvest `git worktree list` and `git status --porcelain` of the checkout are what they were
        13. `--push`: the target's `staging` is the base afterwards, also when it held another commit
        14. `--push` refuses the checkout's own origin, given as a path and as `owner/name`, and a missing base
      - Once the cases pass, run it for real on three issues, reading GitHub only, with `--out` in the temp folder, and paste the three result lines into the pull request. They are the first three `DONE` lines below.
    OWNS: dev/sim/harvest.sh; tests/test-sim-harvest.sh; tests/fixtures/sim-harvest/**
    OFF-LIMITS: everything else; gate files; dev/calib/; plugins/next/; skills/ scripts/ hooks/ agents/ shared/ .claude-plugin/; creating a repository; any push but the pull request's branch
    DONE: `bash dev/sim/harvest.sh 1702 --out "$(mktemp -d)/f"` prints `HARVEST=rejected issue=1702 pr=1738 reason=tests-only`
      - `bash dev/sim/harvest.sh 1711 --out "$(mktemp -d)/f"` prints `HARVEST=rejected issue=1711 pr=1753 reason=no-test-file`
      - `bash dev/sim/harvest.sh 1706 --out "$(mktemp -d)/f" | grep -c '^HARVEST=ok issue=1706 pr=1740 base=50a3a3452586edb290c199587b1d7e1c0610a0d5 failing=1 '` prints `1`
      - `bash tests/test-sim-harvest.sh | grep -o '^PASS: SP2-[0-9]*' | sort -u | wc -l` prints `14`, and the script exits 0
      - `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(sim): SP2 harvest tool`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 3.2)
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 5.3 to 5.6

SP3 to SP6 follow in the next commit of this pull request. Section 2 gives their order.
