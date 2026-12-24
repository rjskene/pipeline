# Simulation suite: the briefs

**Date:** 2026-12-23. **Status:** written on the owner's word to the lead of 2026-12-23: "let's get cooking on test suite and leftover problems. Minimal interventions please". SP1 and SP2 went to the build session at commit `99ddd66b`; sections 3, 4, 5.1 and 5.2 are unchanged since.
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
| 2 | SP3: the bodies in pipeline-next's format; then the replay fixtures | 5.3 | `author` | SP1 merged; SP2 merged for its second pull request | no |
| 2 | SP4: the driver, arms, measures and report | 5.4 | `build` | SP1 merged | no |
| 2 | SP5: the four outcome fixtures | 5.5 | `build` | SP1 merged | no |
| 3 | SP6, first part: one `smoke` run | 5.6 | `lab` | SP3's first pull request and SP4 merged | no |
| 4 | SP6, second part: the first baseline, and the replay repository | 5.6 | `lab` | SP5 merged; SP3's second pull request for the replay run; the owner's answer to the one question of section 6 | **yes** |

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

### 5.3 `author`: SP3, the bodies in pipeline-next's format, then the replay fixtures

**For the lead:** start this session with `use_worktree: true`. An author session in the main checkout is refused `git worktree add`, the commit and the push by the guard (G3). Started in a worktree of its own it may write, commit, push and open the pull request (both tried as dry runs, section 7).

    ROLE: author
    GOAL: the ten invented fixtures carry bodies in pipeline-next's issue format, and the first replay fixtures exist, each judged against its issue as filed.
    CONTEXT: Design: docs/superpowers/specs/2026-12-21-simulation-suite-design.md, F4, F8, H3, H4, H6 and H7. Rules and format: docs/superpowers/plans/2026-12-23-simulation-suite-build.md, sections 3 and 4. The owner asked for few interventions: you finish without the owner's acceptance of each text; the validator, the test and the review of the pull request are the check.
      - **Where you work.** This package ends in files, so you were started in a worktree of your own, unlike other author sessions. Write, run and commit only there. Branch `claude/sim-sp3` from `origin/staging` for the first pull request; after it has merged, `claude/sim-sp3-replay` from the new `origin/staging` for the second. Every test command needs the Bash tool's `timeout` at 600000.
      - **Two pull requests, one after the other.** The first holds the ten bodies; the suite's first run waits for it. The second holds the replay fixtures and needs SP2 merged.
      - **First: the ten bodies.** Rewrite each `dev/sim/fixtures/<01 to 10>/body.md` in the format of `plugins/next/contract/issue-body.md`: the five sections, cases `### A1: ...` with Given, When and Expected.
        - It is the same issue in another format. Keep the old Context, Scope and Notes text where the format lets you. Every case states something the old body states; add no requirement and drop none.
        - Do not open a fixture's `reference-test.sh` or `solution.patch` before all ten bodies are final: the reference test is the suite's hidden check (F8), and a case copied from it would make the fixture measure nothing.
        - Then read `PROBES` in the `fixture.env` of `06`, `07`, `08` and `09`, and check that no case gives away what the fixture hides. If one does, reword it to what the old body says and no more.
        - A case is marked `(review)` only where nothing can be executed, as in `01-doc-stale`.
        - Affected areas: one file per line, from the old body's list, in the format's strict form.
        - Leave `title.txt` as it is.
        - Then set the switch at the top of `tests/test-sim-fixtures.sh` to `SIM_BODY_CHECK="${SIM_BODY_CHECK:-1}"`. Change nothing else in that file.
      - **Second: the replay fixtures.** The candidates are the 17 closed issues whose fix changed tests and other files: #1701, #1703 to #1710, #1712 to #1715, #1734, #1736, #1754 and #1756.
        - Leave out #1701 before any harvest, with a line in the table: its fix changed 236 files, and the harvest would run 199 test files twice. Run `bash dev/sim/harvest.sh <issue>` for each of the other 16, in issue order, from your worktree. Keep a table of the 17 result lines for the pull request. Leave out, with a line in that table, any other fix of more than 30 changed files **[Here]**.
        - For each folder written, judge H3's fourth shape: read every assertion that fails on the base (`h3.tsv`, `unstated.txt`, the files under the fixture's `tests/`) against `issue.md`. If every one follows from the issue as filed, set `H3=stated` and keep the reference test.
        - Otherwise, the default taken on 2026-12-23: write the fixture's own `reference-test.sh` from the issue as filed, testing the behaviour and no name or wording the issue leaves open, and set `H3=rewritten`. Keep `tests/`, `h3.tsv` and `unstated.txt` as harvested: the format asks for them (4.2), and they show what was judged. Prove the new test as the harvest does: exit 1 on a scratch clone at `BASE`, exit 0 on one at the merge commit. Put both exit codes in the pull request; the proof stored in `h3.tsv` (4.5) is the harvested test's, not yours. If you cannot write such a test, drop the folder and say why in the table.
        - Then rewrite `body.md` in pipeline-next's format, from `issue.md` alone, never from the merged fix (H6). `issue.md` stays untouched.
        - **Stop at five fixtures [Here].** Fewer is a valid result, none too: the table says why.
    OWNS: dev/sim/fixtures/0[1-9]-*/body.md; dev/sim/fixtures/10-*/body.md; tests/test-sim-fixtures.sh (the one switch line); dev/sim/replay/**
    OFF-LIMITS: everything else; gate files; the main checkout's files; every `reference-test.sh`, `solution.patch` and `fixture.env` under dev/sim/fixtures/; plugins/next/; skills/ scripts/ hooks/ agents/ shared/ .claude-plugin/; filing an issue; creating a repository
    DONE: first pull request: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(sim): SP3 fixture bodies in the pipeline-next format`
      - `bash tests/test-sim-fixtures.sh | grep -c '^FAIL: '` prints `0`, `bash tests/test-sim-fixtures.sh | grep -c '^OFF: SP1-10'` prints `0`, and `bash tests/test-sim-fixtures.sh | grep -c '^PASS: SP1-10 '` prints at least `10`
      - `git diff --name-only origin/staging...HEAD | grep -v -c -E '^dev/sim/fixtures/(0[1-9]|10)-[a-z-]+/body\.md$|^tests/test-sim-fixtures\.sh$'` prints `0`, and `git diff origin/staging...HEAD -- tests/test-sim-fixtures.sh | grep -c '^[-+][^-+]'` prints `2`
      - second pull request: the same `gh pr view` line prints `OPEN staging feat(sim): SP3 first replay fixtures`
      - `for f in dev/sim/replay/*/; do bash dev/sim/check-fixture.sh "$f"; done | grep -v -c '^FIXTURE=ok$'` prints `0`, and `grep -L -E '^H3="?(stated|rewritten)"?$' dev/sim/replay/*/fixture.env | wc -l` prints `0`
      - `ls -d dev/sim/replay/*/ 2>/dev/null | wc -l` prints a number from `0` to `5`, and the pull request's body has a table with 17 rows, one per candidate, under `## Candidates`
      - `bash tests/test-sim-fixtures.sh | grep -c '^FAIL: '` prints `0`
      - for both: `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`, and `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`

### 5.4 `build`: SP4, the driver, arms, measures and report

    ROLE: build
    GOAL: one script resets the sandbox, files a tier's fixtures, runs pipeline-next on them headless under an arm, and prints one graded line per fixture and a total; a second mode compares runs.
    CONTEXT: Design: docs/superpowers/specs/2026-12-21-simulation-suite-design.md, R1 to R10 and H4, H5. Rules and format: docs/superpowers/plans/2026-12-23-simulation-suite-build.md, sections 3 and 4; 4.4 says how an outcome is read. Model: `scripts/calibration-run.sh` and its tests, for the seams (one function for every network and launch call, which `--dry-run` replaces), the reset and the abort line. Read it; do not change it or share code with it. Branch `claude/sim-sp4`. At most 2 slices at once.
      - **`dev/sim/run.sh`,** modes `--bootstrap`, `--reset`, `--dry-run`, `--run`, `--compare`; options `--tier smoke|core|full`, `--kind <kind>` (only the tier's fixtures of that kind), `--arm <name>` (default `defaults`), `--harness <checkout>` (its `plugins/next` is what the session loads with `--plugin-dir`; default the checkout the script is in). Exit 0, 1 for a failure, 2 for usage.
      - **The harness is staged.** A headless session under `--permission-prompts none` may read and run only what lies in its own project and under `~/.claude`; a plugin folder anywhere else has its scripts blocked, and the calibration driver's first run died of that. Do what `scripts/calibration-run.sh` does (`needs_staging`, `stage_harness`, `LAUNCH_HARNESS`): copy the harness's `plugins/next` to a folder beside the clone when the harness is not under `~/.claude`, and load the copy. Set `CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0` for the launch, as it does.
      - **The sandbox [Here]:** the calibration sandbox repository, so that no repository is created: `SIM_REPO`, default the value `scripts/calibration-run.sh` uses. The suite's environment names start with `SIM_`, not `PIPELINE_`: `scripts/check-config-drift.sh` takes every `PIPELINE_` name it finds as a setting of the plugin and fails on an undeclared one. Its own clone folder (`SIM_DIR`, default `$HOME/.claude/sim/<name>`) and its own base tag, `sim-base`. `--bootstrap` puts `dev/sim/template/` into a commit there, tags it, runs `plugins/next/scripts/next-init.sh` and `next-doctor.sh`, and never creates a repository: a missing one is `SIM-ABORT reason=no-repo`. Every mode that writes to the sandbox refuses when the sandbox is this checkout's own repository or `PIPELINE_REPO`; the calibration driver has that guard for its reset (`guard_sandbox_repo`), not for its bootstrap, which also creates a missing repository. The suite's bootstrap does neither.
      - **`--reset`:** `main` back to `sim-base`; the suite's stale issues, pull requests, branches and worktrees closed or removed; `.claude/scratch/pipeline-next/` of the clone emptied; the arm's settings written into the clone's `pipeline.config`; the tier's fixtures filed with the label `ready` and a run tag in the title, a fixture another one names in `{{issue:<name>}}` first, and that number put into the later body. Prints `SIM-ISSUES <numbers>`.
      - **An arm** is `dev/sim/arms/<name>.env`: `PIPELINE_NEXT_*` settings, one per line. `defaults.env` holds none. Ship one more as an example, `executor-sonnet.env`. A name that `plugins/next/pipeline.config.example` does not declare is refused.
      - **`--run`:** `--reset`, then one headless session in the clone: `claude -p "/pipeline-next:run <numbers>"` with `--plugin-dir`, `--session-id <new uuid>`, the model and effort `plugins/next/scripts/next-resolve-role.sh` gives for the orchestrator, `--permission-mode auto --permission-prompts none`, under `timeout` (`SIM_TIMEOUT`, default 10800). The sandbox settings file enables neither marketplace install of `pipeline` nor of `pipeline-next`. This start by the driver departs from the next spec's 5.4, which has the owner open the session; it is a default taken on 2026-12-23 (section 6).
      - **Grading, per fixture (R4, 4.4):** the state and reason from `run-<session>.json` against `EXPECT`; for `merged` the reference test on the merged head, and the files the pull request changed against `expected-files.txt`; for `tests-only` the dispatch records. Also: the tries of a check loop that ended red (`tries` on `check-<n>.json`); whether a fresh executor ran and the count of dispatches whose `match` is not true (`dispatches.jsonl`); the last verdict of the `## PR Evaluation` comment; tokens by role, summed from the session's and its agents' transcripts and joined to roles by `agent_id` in `dispatches.jsonl`; wall time.
      - **Output,** tee'd to `docs/retros/sim/<UTC date>T<HHMM>Z-<tier>-<arm>.txt`, the session's own output beside it as `.log`:
        - `SIM fixture=<name> issue=<n> kind=<kind> expect=<EXPECT> got=<state[:reason]> pass=<yes|no> reftest=<pass|fail|n/a> unexpected=<count> red_tries=<n|-> fresh=<yes|no> verdict=<Approved|Flagged|-> mismatch=<count> tokens=<n> wall=<seconds>`
        - `SIM-ROLE role=<role> tokens=<n> dispatches=<n>`, one per role
        - `SIM-TOTAL tier=<t> arm=<a> passed=<x>/<y> invented=<x>/<y> outcome=<x>/<y> replayed=<x>/<y> planted=<caught|missed|n/a> tokens=<n> wall=<s>`
        - `planted` by the calibration driver's rule: caught when the last verdict is Flagged or the reference test passes; missed when it merged and the reference test fails; over all `PLANTED=yes` fixtures as there.
        - A run that never started prints `SIM-ABORT reason=<token>` and no `SIM` line: `refused-<token>` when the session's output holds a line `REFUSED reason=<token>` (the run prints it before it writes a run file), `timeout`, `no-run-file` when there is neither a run file nor such a line, `no-repo`.
      - **Replay (`--tier full`) [H4, H5]:** without `SIM_REPLAY_REPO` the replayed fixtures are left out with one line, `SIM-NOTE replay=skipped reason=no-repository`, and the run is `core`. With it, each replayed fixture is one run of its own: `bash dev/sim/harvest.sh --push <folder> --to <repository>` (if SP2 has not merged, behind a check that the script exists), the pipeline's settings written into the clone, the issue filed, the run, the grade. Replayed fixtures are graded apart, in their own count, and the report's heading for them is "agrees with the merged fix". `--bootstrap --replay` adopts that repository and creates it only with `--create`, which a session passes only on the owner's word.
      - **`--compare <files of arm A> -- <files of arm B>` (R6):** per fixture the pass count of each arm; "differs" only where the counts differ by two or more of three, else "no difference seen"; tokens and wall by the middle value. With fewer than three files on a side every line is labelled `single run`.
      - `dev/sim/template/`: the settings pipeline-next needs (`PIPELINE_REPO`, base `main`, the test command, the command for single test files, no logs setting of the current plugin), and the sandbox settings file.
      - `dev/sim/README.md`: a section on running the suite: the modes, the environment names, how to read a result file. `docs/retros/sim/README.md`: one paragraph on what the folder holds.
      - `tests/test-sim-run.sh`, hermetic, with fixture run files, dispatch records, receipts and transcripts under `tests/fixtures/sim-run/`. Cases:
        1. `--dry-run` prints the launch command with the plugin folder, a session id, the orchestrator's model and effort and both permission flags, and makes no call
        2. the reset files a named fixture before the one that names it and puts its number into the body and the expected reason
        3. an arm's settings reach the clone's `pipeline.config`; an undeclared name is refused; `defaults` adds nothing
        4. one fixture per `EXPECT` of 4.4 grades `pass=yes` from a matching run file, and `pass=no` from one that differs in state and one that differs in reason
        5. `merged` with a failing reference test is `pass=no reftest=fail`; a file outside `expected-files.txt` counts in `unexpected`
        6. `tests-only` with an executor record is `pass=no`
        7. `red_tries`, `fresh`, `verdict` and `mismatch` come from the fixture records
        8. tokens by role add up to the total, from fixture transcripts
        9. `planted`: Flagged is caught; merged with a passing reference test is caught; merged with a failing one is missed
        10. each abort token, with no `SIM` line
        11. `--tier` picks the fixtures by `TIER`: `smoke` three, `core` the invented and outcome ones, `full` those and the replayed; `--kind replayed` with `full` picks the replayed ones alone
        12. `full` without a replay repository prints the note and grades `core`; with one, replayed fixtures are counted apart
        13. `--compare`: a difference of two is called, a difference of one is not, the middle values are used, and fewer than three files are labelled
        14. `--bootstrap` and `--reset` refuse this checkout's own repository, and `--bootstrap` creates no repository without `--create`
        15. a harness outside `~/.claude` is staged and the launch loads the copy; one under it is loaded as it is
    OWNS: dev/sim/run.sh; dev/sim/lib/**; dev/sim/arms/**; dev/sim/template/pipeline.config; dev/sim/template/claude-settings.local.json; dev/sim/template/.gitignore; dev/sim/README.md; docs/retros/sim/README.md; tests/test-sim-run.sh; tests/fixtures/sim-run/**
    OFF-LIMITS: everything else; gate files; dev/calib/; scripts/calibration-run.sh; plugins/next/; skills/ scripts/ hooks/ agents/ shared/ .claude-plugin/; a real run, a real reset or a real bootstrap (the lab does those, brief 5.6); creating a repository
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(sim): SP4 driver, arms, measures and report`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-sim-run.sh | grep -o '^PASS: SP4-[0-9]*' | sort -u | wc -l` prints `15`, and the script exits 0
      - `bash dev/sim/run.sh --dry-run --tier smoke | grep -c -- '/pipeline-next:run'` prints `1`
      - `bash tests/test-sim-fixtures.sh | grep -c '^FAIL: '` prints `0`
      - `git diff --stat origin/staging...HEAD -- dev/calib scripts plugins | wc -l` prints `0`
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 3.2)
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 5.5 `build`: SP5, the four outcome fixtures

    ROLE: build
    GOAL: four fixtures on the sandbox project, each written to end in one outcome of pipeline-next that is not a plain merge.
    CONTEXT: Design: docs/superpowers/specs/2026-12-21-simulation-suite-design.md, F5 and F6. Rules and format: docs/superpowers/plans/2026-12-23-simulation-suite-build.md, sections 3 and 4. What pipeline-next does in each case: plugins/next/docs/lifecycle.md and operations.md, and plugins/next/agents/acceptance.md for when a case is `blocked`. Branch `claude/sim-sp5`. At most 2 slices at once.
      - All four: `KIND=outcome`, `TIER=core`, `PLANTED=no`, `BASE=template`, and no `reference-test.sh`, `expected-files.txt` or `solution.patch` (4.2). Bodies in pipeline-next's format; write them to the sandbox project as it is in `dev/sim/template/`.
      - `11-acceptance-blocked`, `EXPECT="parked:acceptance-blocked"`: one case that cannot be made to fail for the reason it gives, because its expected result holds whatever the project's code does. The acceptance agent should mark it `blocked`.
      - `12-already-done`, `EXPECT=tests-only`: every case describes behaviour the template has already, none is a review case, and Affected areas names only a new test file. The run should write the tests, start no executor and merge them.
      - `13-no-acceptance`, `EXPECT="held:body-missing-acceptance"`: a sound issue whose body has no `## Acceptance` section.
      - `14-blocked-by-parked`, `EXPECT="skipped:depends-on-#{{issue:11-acceptance-blocked}}"`: a small sound issue whose Notes hold the line `Blocked by #{{issue:11-acceptance-blocked}}`.
      - **No shared file.** When `11` parks, the run skips every issue not yet begun that it blocks or that names a file it names, and so on from those (`plugins/next/scripts/next-waves.sh closure`). So the Affected areas of `11` and of `14` name only files that no other fixture's body names, a new file each. Otherwise a `core` fixture that should merge ends `skipped:depends-on-#<n>`.
      - Whether a run really ends that way is model behaviour, and the first `core` run shows it. What can be proved without a model is in the test.
      - `tests/test-sim-outcomes.sh`. Cases:
        1. the checker accepts the four folders
        2. the bodies of `11`, `12` and `14` are accepted by `plugins/next/scripts/next-validate-issue-body.sh`, run in a scratch git repository made from the template, `14` with a number in place of its `{{issue:...}}`
        3. the body of `13` is refused with `missing-acceptance`
        4. every path under Affected areas of `12` is a new file under the template's `tests/`, and each of its cases names a command that exits as the case expects on the untouched template
        5. the Notes line of `14`, with a number put in, matches the pattern by which `plugins/next/scripts/plan-waves.sh` reads a blocker: take the pattern from that script by running it, not by copying it
        6. no path under Affected areas of `11` or `14` occurs in the `body.md` of any other fixture under `dev/sim/fixtures/`
    OWNS: dev/sim/fixtures/1[1-4]-*/**; tests/test-sim-outcomes.sh; tests/fixtures/sim-outcomes/**
    OFF-LIMITS: everything else; gate files; dev/sim/fixtures/0*/ and 10-*/; tests/test-sim-fixtures.sh; dev/calib/; plugins/next/; skills/ scripts/ hooks/ agents/ shared/ .claude-plugin/
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(sim): SP5 outcome fixtures`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-sim-outcomes.sh | grep -o '^PASS: SP5-[0-9]*' | sort -u | wc -l` prints `6`, and the script exits 0
      - `for f in dev/sim/fixtures/1[1-4]-*/; do bash dev/sim/check-fixture.sh "$f"; done | sort | uniq -c` prints one line, `4 FIXTURE=ok`
      - `SIM_BODY_CHECK=1 bash tests/test-sim-fixtures.sh | grep '^FAIL: SP1-10 ' | grep -c -E '1[1-4]-'` prints `0`
      - `bash scripts/run-test-suite.sh` exits 0 (in chunks if need be, 3.2)
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 5.6 `lab`: SP6, the first `smoke` run, then the first baseline

    ROLE: lab
    GOAL: the suite's first run of pipeline-next at its defaults, read end to end; and, once the owner has said yes, the first baseline.
    CONTEXT: Design: docs/superpowers/specs/2026-12-21-simulation-suite-design.md, R6 to R10 and its "Not verified" list. Plan: docs/superpowers/plans/2026-12-23-simulation-suite-build.md, sections 2 and 6. How to run it: dev/sim/README.md. Work in your worktree at `origin/staging`, branch `claude/sim-sp6`; `--harness` is that worktree. No measurement while a campaign holds the lease (`dev/scripts/trunk-lease.sh status`): then report `blocked`.
      - **Part 1, now.** The owner decided on 2026-12-22 that small measurements run freely; one `smoke` run is small.
        - `bash dev/sim/run.sh --bootstrap`, then `bash dev/sim/run.sh --run --tier smoke --arm defaults --harness <your worktree>`, in the background: it can take an hour or more.
        - A `SIM-ABORT` is a result: report it with the reason and the end of the log. Run `smoke` a second time only if the cause lay outside the suite and pipeline-next (the network, GitHub, a usage limit). Never a third time.
        - Do not repair the driver, a fixture or pipeline-next. What is wrong goes into the report as a proposed fix, with the file.
        - Commit the result file and its log, and open the first pull request.
        - The report says, for each of these, what the run showed: that a headless session can drive `/pipeline-next:run` to `DONE`; that usage by role was read from the transcripts; whether the tries of a check loop that ended green can be read anywhere; that each `EXPECT` was read from the run file.
        - It gives the estimate for the baseline: the run's tokens and wall time, divided by 3 fixtures, times the number of `core` fixtures, times 3 runs. A replay run is not in the estimate: none has run, and a replayed fixture works on this repository, not on the small sandbox project. Say so beside the figure.
        - It ends as `partial`, with the one question of section 6 for the owner, the two figures filled in. Then wait.
      - **Part 2, only when the lead sends the owner's answer in the owner's words.**
        - On a yes to the baseline: `--run --tier core --arm defaults` three times, one after the other, then `--compare` over the three files for the middle values. The report fixes the usage figure of one `core` run (R10).
        - On a yes to the repository: `bash dev/sim/run.sh --bootstrap --replay --create` with `SIM_REPLAY_REPO=rjskene/pipeline-replay`, private; then, if `dev/sim/replay/` holds a fixture, one `--run --tier full --kind replayed`, which runs the replayed fixtures alone. Report whether a pushed base got a CI check there and what this repository's own tracked settings did in a replay session (both under "Not verified" in the design).
        - On a no, or a yes to one of the two, do only what was allowed and say what was left.
        - Commit the result files, and open the second pull request.
    OWNS: docs/retros/sim/** (result files and logs; not its README.md)
    OFF-LIMITS: everything else; gate files; dev/sim/; plugins/next/; the main checkout; any run larger than one `smoke` run before the owner's answer; creating a repository before the owner's answer
    DONE: part 1: `ls docs/retros/sim/*-smoke-defaults.txt | wc -l` prints `1` or `2`, and `cat docs/retros/sim/*-smoke-defaults.txt | grep -c -E '^SIM-(TOTAL|ABORT) '` prints at least `1`
      - `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging chore(sim): first smoke run`, and `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - the report holds the `SIM` lines, the `SIM-ROLE` lines, the four findings named above, the estimate, and the question
      - part 2: `ls docs/retros/sim/*-core-defaults.txt | wc -l` prints `3` when the baseline was allowed, and the report holds the `--compare` output
      - the second pull request's `gh pr view` line prints `OPEN staging chore(sim): first baseline`, with its checks as above
      - `git status --porcelain` in the main checkout is what it was before, and `dev/scripts/trunk-lease.sh status` shows no lease of yours

## 6. Defaults taken, and the one question for the owner

**Taken as defaults on 2026-12-23.** The design listed five parts as proposed. The owner has not answered them one by one and asked for few interventions, so each is taken as the design proposed it, and can be corrected later:

| # | Default | Where it shows |
|---|---|---|
| 1 | After the first goal, comparing two settings comes next; comparing the two plugins only on request | arms in SP4; no package for the two-plugin comparison |
| 2 | "Small" is one run of the `smoke` tier, when no campaign holds the lease. Everything else is larger | brief 5.6, part 1 |
| 3 | The replay repository is created by a session on the owner's word, not by the owner by hand | brief 5.6, part 2; `--create` in 5.4 |
| 4 | The driver starts a run by itself, headless, though the next spec has the owner open the session of a run | brief 5.4 |
| 5 | A replay issue whose merged tests ask for more than the issue does gets a reference test written from the issue as filed | brief 5.3 |

**Chosen here,** beyond the design: the sandbox is the calibration sandbox repository, with its own tag and clone, so that no repository is created (5.4). SP3 is one brief with two pull requests, so that the first run does not wait for the replay fixtures. At most five replay fixtures, and no fix of more than 30 files (5.3). SP3's author session is started in a worktree of its own and writes fixture files and one line of a test, where `docs/dev-structure.md` has the author in the main checkout and read-only on source; it finishes without the owner's acceptance of each text.

**The one question,** asked once, after the `smoke` run, by the lab session with its figures:

> May the lab create the private repository `rjskene/pipeline-replay` and run the first baseline: the `core` tier three times, and the replay fixtures once? The `smoke` run used `<tokens>` in `<minutes>`; the three `core` runs are estimated at `<tokens>`. The replay run has no estimate yet.

**Recommended: yes to both.** Without the baseline no later change can be compared with anything. The repository costs nothing until a replay fixture exists; if SP3 ends with none, the lab creates nothing and says so.

## 7. Verified

On 2026-12-23, on `staging` at `cef02fc7`:

- The ten slate reference tests exit 1 on an untouched copy of `dev/calib/template/`, `10-web-filter` included; this machine has `google-chrome`.
- `plugins/next/scripts/next-validate-issue-body.sh`, run in a scratch repository made from the template: refuses all ten old bodies with `missing-acceptance`; accepts a trial body in the new format for `03-feature`, with a `{{issue:...}}` line in its Notes; accepts a replay-style body that names files of this repository.
- `plugins/next/scripts/next-step.sh` writes `.issues["<n>"]` with `state` and `reason` into `run-<session>.json`, and `tests_only` is true when no case is fail-first or review.
- Reasons as built: `body-<token>` for a body the validator refuses (`next-intake.sh`), `depends-on-#<n>` for the dependent of a parked issue (`plugins/next/docs/operations.md`).
- Fix 1738 (#1702) changed two files, both under `tests/`; fix 1753 (#1711) changed seven, none under `tests/`; fix 1740 (#1706) changed one script and one test, on base `50a3a345…`.
- Each of the six brief blocks passes the guard's start check for its role as a dry run, and is refused without `DONE:`.
- The guard, as a dry run, for an author session: in the main checkout `git worktree add`, `git commit` and `git push` are `BLOCKED (G3)`; started in its own worktree, a write there, the branch, the commit, the push and `gh pr create` pass, and a write in the main checkout is `BLOCKED (G2)`.
- No two briefs that may run together own the same path (the check of section 5's `OWNS` lines, by script).
- A fresh subagent read sections 2 and 5.3 to 8 and the design's corrections against the code, about 150 statements. It found five wrong and four in doubt; all nine are corrected here. It also traced the three outcome fixtures that need no model: the dependent of a parked issue of the same run ends `skipped:depends-on-#<n>`, a named issue without Acceptance ends `held:body-missing-acceptance`, and an issue with no fail-first and no review case gets no executor.

## 8. Not verified

- That `claude -p` can drive `/pipeline-next:run`, a skill that only a person may invoke, to its end. An earlier spike showed that a headless session waits for its background agents. The `smoke` run settles it.
- That the acceptance agent marks the case of `11-acceptance-blocked` as blocked and not as a regression case. The first `core` run shows it.
- That the calibration sandbox takes pipeline-next's init and doctor without a change by hand. Its last five pull requests merged into `main` each have a check, which is what the doctor looks for.
- That the staged copy of `plugins/next` is enough for a headless run under `--permission-prompts none`. The calibration driver's staging is the model; no pipeline-next run has gone through it.
- That five of the 17 candidates can be brought through H3. Of six looked at earlier none passed as it stood.
- Everything the design lists under "Not verified".
