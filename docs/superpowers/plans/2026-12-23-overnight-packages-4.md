# What the baseline changes

**Date:** 2026-12-23. **Status:** written for the lead, after the first baseline of the simulation suite (#1857: three `core` runs) and the second `smoke` run (#1858), both merged. Two packages: 12, for the builder, settles the replay bases; 13, for the lab, is the replay run the owner allowed. No further package follows from the figures; section 5 says why, and section 7 names what was left out. The amendment on the number of answers is in the [second round](2026-12-23-overnight-packages-2.md), section 6. **Amended on 2026-12-23,** after the first replayed fixture: package 14 (brief 4.14) corrects the patch of the bases, and 4.13 has a note for its last three fixtures. No new question for the owner; the two of the [first round](2026-12-23-overnight-packages.md) stay as they are, and section 8 has two figures for the first of them.

## 1. How to use this document

- The lead sends one brief of section 4 at a time, as it stands, with the commit of this file: 4.12 to the builder, 4.13 to the lab.
- Section 2 says what may start when and beside what. Section 3 holds the rules every brief names.
- Tags: **[Checked]** read on `staging` at `1d1f3cbd`, and no file this document cites differs at `952e4f7e`, after #1857 and #1858; **[Tried]** run for this document on 2026-12-23, in a scratch copy or a scratch folder, never in a checkout; **[Read]** read from GitHub without changing anything there: CI logs and run lists; **[Lab]** from the lab's report, as the lead passed it on, not checked here; **[Here]** a choice of this document.
- Packages keep counting from the [third round](2026-12-23-overnight-packages-3.md): brief 4.12 is package 12.

## 2. Order

| Order | Package | Brief | Role | May start | May run beside |
|---|---|---|---|---|---|
| 12 | A replay base carries its patch, and a red base starts no session | 4.12 | `build` | now | 4.4, 4.8, 4.9 |
| 13 | The replayed issues, once, on bases shown green | 4.13 | `lab` | when 12 is merged and no other run is going | 4.4, 4.8, 4.9 |
| 14 | The replay bases let CI read a pull request's files | 4.14 | `build` | now; the lab's last three fixtures wait for its merge | 4.4, 4.8, 4.9 |

- **12 before 13:** the one CI run the replay repository has had was red by chance (section 4.12, "What is known"), and a session on such a base repairs tests its issue never named.
- **Beside the open pull requests.** No file of 12 or 13 is in #1845 (4.4), #1852 (4.8) or #1828, nor in the `OWNS` of 4.9 [Checked: their file lists on 2026-12-23]. #1858 merged while this was written; it added result files only.
- **14 between two halves of 13:** fixtures 1706 and 1707 ran on the first patch; 1703, 1708 and 1705 run when 14 is merged. Its files are those of 12, which is merged (#1861), and of no open pull request [Checked on 2026-12-23: #1845, #1852, #1828, #1860].
- **13 is a run.** While it goes, the rule of the first round holds again: nothing else against the two sandbox repositories, and a package's own checks are its few test files, one at a time.

## 3. Rules that every brief names

Section 3 of the [first round](2026-12-23-overnight-packages.md), of the [second](2026-12-23-overnight-packages-2.md) and of the [third](2026-12-23-overnight-packages-3.md) hold unchanged. Added for this round:

- **A patch for a replayed base is no gate file.** `dev/sim/replay/<issue>/base.patch` names `.github/workflows/ci.yml` of a commit that is pushed to the replay repository. This repository's own `.github/` is not touched by it.
- **Nothing is pushed to `rjskene/pipeline-replay` or `rjskene/pipeline-calib` by a build package.** A push is tried against a bare repository in the temp folder. The first real push is the lab's, in 4.13.

## 4. The briefs

### 4.12 `build`: a replay base carries its patch, and a red base starts no session

Good for: a replay session costs tokens only on a base whose own CI is green, and the fault that made the first base red is gone from all five.

    ROLE: build
    GOAL: a replayed fixture can carry a patch that is put on its base when the base is pushed, the driver starts no session on a base whose CI is not green, one fixture can be run alone, and the five fixtures carry the patch that takes the chance failures out of their CI.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-4.md, section 3. Branch `claude/sim-replay-bases` from `origin/staging`. At most 2 slices at once: the push is items 1 and 2 with the cases of item 5 in tests/test-sim-harvest.sh; the driver is items 3 and 4 with the cases of item 5 in tests/test-sim-run.sh; item 6 goes last.
      - What is known. CI on the first replay base, `cf5ada7c52fd`, was red in `rjskene/pipeline-replay` [Read: the log of that run]. Image `ubuntu-26.04`; 6 lines `od: Broken pipe` and 2 of `cat`; four test files failed in the parallel pass, three passed in the serial retry, tests/test-analyze-issues.sh failed again. The line that fails is in tests/_lib/crlf-jq-seam.sh: `... | od -c | grep -qF '\r'` under `pipefail`. The same commit ran in this repository on 2026-12-20 on the same image, had 2 such lines and ended green [Read]. In the last 16 CI runs of this repository before #1701 merged, 13 test files failed in the parallel pass, 10 of them users of that helper, 7 of those tests/test-analyze-issues.sh; all passed in the retry [Read]. So it is chance: here the retry caught it every time, in the replay repository, on its one run, it did not. The helper is most of it but not all. On Ubuntu 24.04 with GNU coreutils 9.4, `od` writes its two lines in one write, the helper's line failed 0 times of 1,200, also on one and on two cores, and tests/test-analyze-issues.sh passed 20 times of 20 on a copy of the base [Tried]. All five replay bases hold the same helper, the same `.github/workflows/ci.yml` and the same scripts/run-test-suite.sh [Checked: the blob ids]; none has #1701.
      - 1. dev/sim/harvest.sh `--push`. A fixture folder without `base.patch`: as today, to the byte. With one: the target's `staging` becomes one commit whose parent is `BASE` and whose tree is the base's with the patch applied. It is made in a scratch repository in the temp folder that borrows the checkout's commits, as the harvest's own clones do, so the checkout gains no object, ref or file. Author and committer `ci <ci@example.invalid>`, both dates the base's commit date, message `chore: fixes that later commits made`: the same commit every time, and nothing in it names a suite. The result line is `PUSH=ok base=<BASE> to=<target> patched=<commit>`. A patch that does not apply: `PUSH=refused reason=bad-patch`, exit 1, nothing pushed. The header comment names the field and the reason. All of this works as written [Tried, in a scratch copy, against a bare repository]; the five commits it gave are in the `DONE` list.
      - 2. dev/sim/replay/1703, 1705, 1706, 1707 and 1708 each get the same `base.patch`, 44 lines, two files. It is the output of `git diff` in a scratch checkout of a base after `git show 41a56182:tests/_lib/crlf-jq-seam.sh > tests/_lib/crlf-jq-seam.sh` and `sed -i 's/runs-on: ubuntu-latest/runs-on: ubuntu-24.04/' .github/workflows/ci.yml`: one line of the helper as #1701 fixed it, and three `runs-on` lines. The first takes out the fault that was seen. The second is there for the rest of what #1701 swept, 236 files: on the older image the tools write as they do on this machine. That second half is a reading of the figures above, not a thing tried on a runner; 4.13 tries it before any session. No fixture's `solution.patch`, `expected-files.txt` or `tests/` names either file [Checked]. With the patch on a copy of the first base, tests/test-analyze-issues.sh, tests/test-doctor-settings-residual-crlf-seam.sh and tests/test-render-status-table.sh pass [Tried].
      - 3. dev/sim/lib/sandbox.sh, `reset_replay`: after the settings are written, a new `base_ci <fixture>` waits for the workflows of the pushed commit. It reads `gh api "repos/$REPO/actions/runs?head_sha=<head of the clone>&per_page=100"` every `SIM_RETRY_WAIT` seconds. No run yet, or one not completed: it reads again. All completed with `success`, `skipped` or `neutral`: `SIM-NOTE base_ci=green fixture=<name> commit=<12 characters> seen_after=<seconds> green_after=<seconds>`, and the run goes on; both times count from the start of the wait, which is right after the push and the clone. Any other conclusion: `SIM-ABORT reason=base-ci-red fixture=<name>`. After `SIM_BASE_CI_WAIT` seconds (new, default 1800, a number, 0 allowed): `SIM-ABORT reason=base-ci-none` when the last read showed no run, `base-ci-pending` when it showed one not completed. A read that fails counts as no run. A commit that was pushed before still has its earlier runs, and the wait takes them as they are: a base that was green stays green without a new run, and one that was red stays red until its run is started again by hand. After an abort no issue is filed and no session starts for that fixture, the next replayed fixture goes on, and the driver exits 1 as for every abort; `--bootstrap --replay` exits 1. The wait on `next-doctor.sh --only ci` stays behind it. The workflow runs are read, not the commit's check runs: whether a job that waits for another already has a check run was not tried [Here].
      - 4. dev/sim/run.sh and dev/sim/lib/fixtures.sh: `--fixture <name>`, which may be given more than once, for `--dry-run`, `--reset` and `--run`. Only the named fixtures of the tier and kind are taken. A name the tier or kind lacks: `sim: no fixture <name> in --tier <t>`, exit 1. A named fixture that names another one needs that one named too: today's message stops the run, exit 1; it names the tier and may name the option as well. With `--bootstrap`: a usage error, as for `--tier`. In the header the option goes into the line of `--reset`: the usage text is printed by line numbers (`sed -n '6,11p'`), so no line is added above line 11. All of this works as written [Tried].
      - 5. Tests. tests/test-sim-run.sh: `rules` gets a rule for the call of item 3 that answers with one completed, successful run; without it every replay case of that test waits out the limit [Tried: the test hung]. With the rule and items 3 and 4, all 137 checks of today pass [Tried]. New cases, each with `ON12` at the start of its text: a green base is noted with the commit; a red one gives the abort line, exit 1, no `issue create` and no session; no run within the limit, and one that does not end within it, each with `SIM_BASE_CI_WAIT=0`; one that is pending and green on a later read; `--bootstrap --replay` on a red base exits 1; `--fixture` takes the named ones alone, refuses a name the tier lacks, keeps today's message for a fixture that names another, and is a usage error with `--bootstrap`. tests/test-sim-harvest.sh, each with `ON12` at the start of its text: a push with a patch (the parent is `BASE`, the changed files are the patch's, the line ends in `patched=<commit>`); the same commit on a second push; a patch that does not apply is refused and the target keeps its commit; the checkout has no new object and no change; a folder without a patch prints today's line. The harvest test makes a small patch of its own for its scratch repository: the real one has the old `| od -c | grep -qF` line in it, and tests/test-no-pipefail-filter-pipe-grep-q.sh reads every tests/test*.sh.
      - 6. dev/sim/README.md: `base.patch` in the table of a fixture's files (replayed, optional); the paragraph on replay says what is pushed and that a base must be green; `SIM_BASE_CI_WAIT` in the table of the environment; the three new reasons at `SIM-ABORT`; `--fixture` in the bullets under "Running the suite".
      - Not here: dev/sim/check-fixture.sh, which accepts a folder with a `base.patch` as it is [Tried: `FIXTURE=ok`]; the other 235 files of #1701 on the bases; bases from after #1701, which would be new fixtures; docs/superpowers/plans/2026-12-23-simulation-suite-build.md, whose lists of files and options are the record of what was built then; a second try of a red base by the driver; `PIPELINE_CI_REGISTER_WAIT_SECS` in dev/sim/lib/replay.config; dev/sim/lib/grade.sh; anything in plugins/next/.
    OWNS: dev/sim/harvest.sh; dev/sim/run.sh; dev/sim/lib/sandbox.sh; dev/sim/lib/fixtures.sh; dev/sim/README.md; dev/sim/replay/*/base.patch; tests/test-sim-harvest.sh; tests/test-sim-run.sh
    OFF-LIMITS: everything else; gate files; every other file under dev/sim/replay/ and dev/sim/fixtures/; dev/sim/lib/grade.sh; dev/sim/check-fixture.sh; plugins/next/; docs/retros/sim/; ~/.claude/sim/; any run or push against rjskene/pipeline-calib or rjskene/pipeline-replay
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging fix(sim): a replay base carries its patch, and a red base starts no session`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `ls dev/sim/replay/*/base.patch | wc -l` prints `5`, and `sha256sum dev/sim/replay/*/base.patch | cut -d' ' -f1 | sort -u | wc -l` prints `1`
      - `grep -c '^+    runs-on: ubuntu-24.04$' dev/sim/replay/1703/base.patch` prints `3`, and `grep -c '^[-+][^-+]' dev/sim/replay/1703/base.patch` prints `8`
      - `d=$(mktemp -d); git init -q --bare "$d/r.git"; for n in 1703 1705 1706 1707 1708; do bash dev/sim/harvest.sh --push dev/sim/replay/$n --to "$d/r.git" 2>/dev/null | sed 's/.* patched=//' | cut -c1-12; git -C "$d/r.git" diff --name-only staging^ staging | paste -sd' '; done` prints, five times, a commit and then `.github/workflows/ci.yml tests/_lib/crlf-jq-seam.sh`; it reads the origin's refs, as `--push` does today, so it needs the network. The trial's commits were `6d1d652638af`, `ddfe71444796`, `c940bb1a5a95`, `bd3c4b609f79` and `bc91f3a298e1`; another id means another patch, name, date or message, and is a departure to explain
      - `bash dev/sim/run.sh --dry-run --tier core --fixture 01-doc-stale | grep -c '^SIM-PLAN '` prints `1`
      - `o=$(mktemp); bash tests/test-sim-harvest.sh > "$o" 2>&1; echo "$? $(grep -c '^PASS: SP2-[0-9]* ON12' "$o")"` prints `0` and a number of at least `5`
      - `o=$(mktemp); bash tests/test-sim-run.sh > "$o" 2>&1; echo "$? $(grep -c '^PASS: SP4-[0-9]* ON12' "$o")"` prints `0` and a number of at least `10`
      - `bash tests/test-sim-fixtures.sh` and `bash tests/test-no-pipefail-filter-pipe-grep-q.sh` exit 0, each in a call of its own
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.13 `lab`: the replayed issues, once, on bases shown green

Good for: the first figures of pipeline-next on real issues of this repository, and the first sight of a check loop with a red try, without paying for a session on a base that is red by chance.

    ROLE: lab
    GOAL: the five replayed fixtures have run once, the smallest first, on bases whose CI was green before each session, and the report says what a replayed issue costs and where it went wrong.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-4.md, section 3. Starts when package 12 is merged and no other run is going. The owner allowed this run with the baseline, and it is unspent [the lead's message of 2026-12-23]; the question that was put, "the `core` tier three times, and the replay fixtures once", is in docs/superpowers/plans/2026-12-23-simulation-suite-build.md, section 6. The harness is `origin/staging` as it stands at the start, in the checkout the baseline used. `SIM_REPLAY_REPO=rjskene/pipeline-replay` for every call. Branch `claude/sim-replay-run` from `origin/staging` for the result files.
      - What is known. Brief 4.12 of the same document has the cause of the red base and the figures. Each of the five bases now gets a patch: the helper's line as #1701 fixed it, and `runs-on: ubuntu-24.04`. The first half is sure. The second has not run on a runner.
      - 1. The bases, without a session and without a token. `bash dev/sim/run.sh --bootstrap --replay` pushes the patched base of the first folder, 1703, and waits for its CI; it must print `SIM-NOTE base_ci=green`. Then start that CI run twice more, one after the other (`gh run rerun <id> --repo rjskene/pipeline-replay`), with one wait each and no loop. For each of the three, from its log: the conclusion, the `Image:` line, and the number of lines with `failed in parallel pass` and with `Broken pipe`. Go on only if all three are green, the image is `ubuntu-24.04`, and no line has `od: Broken pipe`. Otherwise stop here and report the failing lines: no session, and the patch goes back to the planner.
      - 2. The smallest fixture alone: `bash dev/sim/run.sh --run --tier full --fixture 1706` (one script and its test). Stop after it and report, without the other four, if it ends in `SIM-ABORT` for a reason other than `base-ci-…` (for those, item 3 says what to do), or if its `tokens=` is above 12,000,000 [Here: about twice the largest fixture of the baseline].
      - 3. The other four, one call each, in this order, by the number of files each fix touched: 1707, 1703, 1708, 1705. Before each: stop if the tokens of the replayed fixtures so far are above 40,000,000 together [Here: about a quarter more than the middle `core` run], and report which did not run. After a `SIM-ABORT reason=base-ci-red`: the push made the same commit as before, so GitHub starts nothing new; start the red run again once (`gh run rerun <id> --repo rjskene/pipeline-replay`), wait for it once, and make the same call again. After `base-ci-none` or `base-ci-pending`: the same call once more. A second abort is reported, and the next fixture goes on. For 1703 the note's two times say nothing: its commit has the three runs of item 1.
      - 4. The report, and one pull request, `chore(sim): first replay run`, that adds the result files and their logs under docs/retros/sim/ and nothing else. For each fixture: `pass`, `reftest`, `unexpected`, `red_tries`, `green_tries`, `verdict`, tokens, `weighted`, wall, and the `base_ci` note with its two times. For the run: tokens by role as `--usage` prints them; how many CI runs the replay repository had, how many were red, and how many logs have `failed in parallel pass`; whether the checks of a pull request were there within the 90 seconds that pipeline-next waits for them; what this repository's own tracked settings and hooks did in a replay session; the minutes of CI the private repository used. One sentence says that five fixtures run once are a first sight, not a baseline.
      - Not here: a second run of a fixture, apart from the one call after a base abort; a `core` or `smoke` run; a second arm; a change to the driver, a fixture, a patch or the plugin, whatever the run shows: a fault is reported with its lines. A second baseline is the owner's question 7.1 of the first round.
    OWNS: docs/retros/sim/ (the result files and logs of this run)
    OFF-LIMITS: everything else; gate files; dev/sim/; plugins/next/; rjskene/pipeline-calib; in rjskene/pipeline-replay every change but what dev/sim/run.sh makes there and the reruns that items 1 and 3 name (reading its runs and logs is free); the owner's settings; a run that items 1 to 3 do not name
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging chore(sim): first replay run`, or the report says at which item the run stopped and why, and there is no pull request
      - `gh pr view <PR> --json files --jq '[.files[].path | select(startswith("docs/retros/sim/") | not)] | length'` prints `0`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - the report holds the three CI runs of item 1 with their four figures each
      - every result file has, for each of its fixtures, either a `SIM fixture=` line after a `SIM-NOTE base_ci=green fixture=` line, or a `SIM-ABORT` line
      - the report holds the fields of item 4 for every fixture that ran, names every fixture that did not run with the reason, and has the sentence about one run

**Amended on 2026-12-23,** after fixture 1706, to pass on to the lab with the merge of 4.14:

- **1706 and 1707 stand as they are** and are named apart in the report: they ran on the first patch, one try of the check loop and one red try went to the token's rights, and `unexpected` holds `.github/workflows/ci.yml`. If the transcripts show it, the report has the tokens of that one agent for each of the two.
- **The other three** run on the harness that holds 4.14, in the order of item 3: 1703, 1708, 1705. The limits stay, and the 40,000,000 count 1706 and 1707 in. The report names both harness commits.
- **Item 1 is not repeated.** The tests job is unchanged, and the gate reads each new base's own CI. All five commits are new, so the two times of every `base_ci` note count again, also for 1703.
- **Stop and report** if the first CI of 1703's pull request is red in the job `changes` again.

### 4.14 `build`: the replay bases let CI read a pull request's files

Good for: the last three replayed fixtures keep both tries of their check loop for faults of their own.

Why: fixture 1706 passed (merged, `reftest=pass`, 3,720,631 tokens, 1938 s) [Lab], but the first CI of its pull request was red by the setup, and the agent spent one of its two tries on it. A fixture runs once. With the fault, a fixture that has a red CI of its own has one try left and may park, and every check loop shows a red try from the same made cause. The figures of item 2 and of the `DONE` list in 4.12 (44 lines, 8 changed lines, five commits) are those of #1861 and stay as its record.

    ROLE: build
    GOAL: the `base.patch` of the five replayed fixtures also gives the job `changes` the right to read a pull request, so that the first CI of a pull request in the private replay repository is not red by the setup.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-4.md, section 3. Branch `claude/sim-replay-bases-2` from `origin/staging`. One slice. It is wanted soon: the lab's replay run waits for it after fixture 1707.
      - What is known. In `rjskene/pipeline-replay` the first CI of fixture 1706's pull request was red in the job `changes`: `dorny/paths-filter@v3`, "Resource not accessible by integration" [Read: run 51378819835]. The bases' `.github/workflows/ci.yml` has no `permissions:` at all, and a private repository's token cannot list a pull request's files without `pull-requests: read`. On a push the job reads git and passes, so the base's own CI was green. The agent of that run added `permissions:` with `contents: read` and `pull-requests: read` to the job `changes`; the next two runs of the pull request and the push after the merge passed that job [Read: runs 51379855553, 51383380079, 51384664233]. That cost one of the two tries of the check loop, and it would in every fixture.
      - 1. The five files dev/sim/replay/1703, 1705, 1706, 1707 and 1708 `base.patch` get the same new content, 47 lines. It is the output of `git diff` in a scratch checkout of base `cf5ada7c52fd` after today's patch is applied (`git apply`) and these three lines are put into `.github/workflows/ci.yml` right after the `runs-on:` line of the job `changes`, at that line's depth: `permissions:`, then, two spaces deeper, `contents: read` and `pull-requests: read`. No comment and no other line. The other two jobs get no `permissions:`. All of this works as written [Tried, in a scratch clone, with the push of all five fixtures against a bare repository]; the five commits are in the `DONE` list.
      - 2. dev/sim/README.md, the row of `base.patch` in the table of a fixture's files: it says that the patch holds what the base needs for a green CI of its own and of its pull requests. Nothing else there changes.
      - No test changes: tests/test-sim-harvest.sh makes a patch of its own, and nothing under tests/ reads the five files' content [Checked: `grep -rn 'base\.patch' tests/`].
      - Not here: dev/sim/harvest.sh, dev/sim/run.sh and dev/sim/lib/; the settings of the replay repository, which are the owner's; a `permissions:` block for the whole workflow; a push to either sandbox repository.
    OWNS: dev/sim/replay/*/base.patch; dev/sim/README.md
    OFF-LIMITS: everything else; gate files; every other file under dev/sim/; tests/; plugins/next/; docs/retros/sim/; ~/.claude/sim/; any run or push against rjskene/pipeline-calib or rjskene/pipeline-replay
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging fix(sim): the replay bases let CI read a pull request's files`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `gh pr view <PR> --json files --jq '[.files[].path | select(test("^dev/sim/(replay/[0-9]+/base\\.patch|README\\.md)$") | not)] | length'` prints `0`
      - `sha256sum dev/sim/replay/*/base.patch | cut -d' ' -f1 | sort -u | wc -l` prints `1`, `wc -l < dev/sim/replay/1703/base.patch` prints `47`, and `grep -c '^[-+][^-+]' dev/sim/replay/1703/base.patch` prints `11`
      - `grep -c '^+      pull-requests: read$' dev/sim/replay/1703/base.patch` prints `1`, and `grep -c '^+    runs-on: ubuntu-24.04$' dev/sim/replay/1703/base.patch` prints `3`
      - `d=$(mktemp -d); git init -q --bare "$d/r.git"; for n in 1703 1705 1706 1707 1708; do bash dev/sim/harvest.sh --push dev/sim/replay/$n --to "$d/r.git" 2>/dev/null | sed 's/.* patched=//' | cut -c1-12; done` prints `d6b922de7dea`, `94ed667f00c5`, `fa3cbccdabd1`, `cfa399eeb1a7` and `a6aec57f3e11`, one to a line; another id means another patch and is a departure to explain
      - `bash tests/test-sim-harvest.sh` and `bash tests/test-sim-fixtures.sh` exit 0, each in a call of its own
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

## 5. What the figures say

Three `core` runs on harness `ecdd7c46` [Tried: `dev/sim/run.sh --usage` on the three result files, and counted from the transcripts].

| | Run 1 | Run 2 | Run 3 |
|---|---|---|---|
| Passed | 13/14 | 13/14 | 12/14 |
| Tokens | 27.8M | 32.5M | 31.5M |
| `weighted` | 7.18M | 8.39M | 7.84M |
| Answers | 529 | 587 | 565 |
| Fixes the evaluators pushed [Lab] | 1 | 5 | 4 |

| Role | Agents | Answers | `weighted` | Share |
|---|---|---|---|---|
| acceptance | 12 | 126, 128, 133 | 2.41M, 2.75M, 2.61M | 33 to 34% |
| pr_eval | 11 | 164, 205, 189 | 1.95M, 2.68M, 2.40M | 27 to 32% |
| executor | 10 | 102, 107, 96 | 1.12M, 1.16M, 1.05M | 13 to 16% |
| orchestrator | 1 | 84, 90, 92 | 1.10M, 1.14M, 1.16M | 14 to 15% |
| other | 11 | 53, 57, 55 | 0.61M, 0.66M, 0.62M | 8% |

- **By kind,** `weighted` is three near-equal thirds in every run: cache writes 35 to 36%, cache reads 35 to 37%, output 28 to 30%.
- **The runs differ by 17%** between the lowest and the highest, in tokens and in `weighted`, on the same harness and fixtures. An arm that moves a figure by less than that does not show in three runs.
- **The evaluator is where the runs differ.** Run 1 has 1 fix and 164 answers of that role, run 2 has 5 and 205, run 3 has 4 and 189: about ten answers for each fix more. The fixes are bugs outside the issue's cases (a width of 2^63, tags that look like numbers, the browser's Back button): the role doing what its text says.
- **`other` is the code review that each evaluator starts:** 11 agents of the built-in type, 5 answers each, every one of them called by an evaluator with "Review target: `<PR>`" [Tried: the agents' records of run 3]. They start at 19,900 tokens and cannot take a tool list.
- **Most of the output is thinking.** The acceptance agents wrote 201,026, 239,257 and 197,383 output tokens. Their text and tool input in the transcripts are about 200,000 characters a run, a quarter of that in tokens; the rest is not in the transcripts [Tried: runs 1 and 3]. The same holds for the evaluators and the executors. What a role thinks is set by its effort, and that is a matter for an arm, not for a package.
- **Tests were run** 195, 226 and 209 times by the agents: acceptance 81, 87, 94; evaluators 60, 75, 64; executors 52, 60, 47; the reviews that the evaluators start 2, 4, 4 [Tried: one rule for all three runs; the second round counted run 1 with a narrower one and got 187].
- **Two packages already cut into these figures** [Lab: the second `smoke` run, #1858, on `1d1f3cbd`, against the first]. Calls blocked by the timeout hook: 6, then 0; the baseline has 22 in each run. Context at the first answer: acceptance 19,400, then 5,820; executor 19,660, then 7,830; pr_eval 20,350, then 17,780. Tokens 6.13M, then 4.95M; `weighted` 1.68M, then 1.59M. One run against one run, and fixture 06 changed its models between them.
- **No check loop had a red try** in 30 executors [Lab]. The baseline says nothing about retries. The replay run is the first place where CI takes minutes and can fail.

**What follows.** Nothing to build beyond packages 12 and 13:

- **The orchestrator's answers:** no package; the amended section 6 of the second round has the reasons.
- **The evaluators' fixes:** the baseline shows the role working, not a fault. One fix in run 2 was pushed without a test of its own, with the reason in the run's report [Tried: the run's log]; whether the other nine have one was not counted. A rule for that is next in line, not a package on one case.
- **A tool list for pr-eval:** it would take about 10,000 tokens off each of its 164 to 205 answers, 2 to 3% of a run's `weighted`. It still needs the setting the first round named, in which a project names its MCP servers, and the `core` tier's browser fixture has not yet run with the lists of package 2.
- **Effort by role:** an arm, and a run the owner has not allowed.

## 6. Defaults chosen

| Choice | Default taken | Why |
|---|---|---|
| What goes on a replay base | the helper's line from #1701 and the older runner image | the lab's first proposal, and a guess at the cause of the rest; 44 lines, and no file that a fixture has today changes |
| Not the whole of #1701 on the bases | left out | 236 files, 36 of them scripts, two of which a replayed issue is about |
| Not new bases from after #1701 | left out | five new fixtures, each to be harvested and judged; the five there are sound |
| A red base | no session; the fixture is aborted and named | a session on it would spend its tokens on tests the issue never named |
| How long the driver waits for a base's CI | 1800 seconds | the first run in the new repository started 190 seconds after the push and took 6 minutes [Lab, Read] |
| The token's rights in the replay repository | three lines in the patch, on the job `changes` only | the repository's settings are the owner's; the agent's own fix, the same three lines, was green on the runner |
| The replay run | the smallest fixture first, then one call each, with two limits | no replayed issue has run; the owner allowed the run without an estimate |
| The limits | 12M tokens for the first fixture, 40M for all | about twice the baseline's largest fixture; about a quarter more than the middle `core` run |

## 7. Left out, one line each

- **A pass over all reference tests for checks of a file's text** (04, 09, and 01 in the second `smoke` run): the lead gave it to the builder; no brief here.
- **A fixture that makes a check loop go red on purpose:** the replay run comes first; if it shows no red try either, a fixture is the next step, and it is the author's.
- **`dev/sim/check-fixture.sh` refusing a `base.patch` in a fixture that is not replayed:** nothing reads the file there; with the next change to that script.
- **`PIPELINE_CI_REGISTER_WAIT_SECS` for the replay repository:** pipeline-next waits 90 seconds for a pull request's checks. Whether that is enough there is one of the things 4.13 reports.
- **The driver starting a red base's CI again:** the lab does it by hand once (4.13, item 3); a rule in the driver after the first run, if it is needed at all.
- **`ubuntu-latest` in this repository's own workflows:** since #1701 the tests no longer pipe into `grep -q`, and a guard test keeps it so. Nothing to do; `.github/` is a gate file.
- **What stands from the earlier rounds:** brief 4.9 waits for #1845 and #1852, which wait for the owner; the items of section 6 of the third round are unchanged.

## 8. For the owner

Nothing new to decide. For question 7.1 of the first round, a second baseline, two figures that were not there when it was asked:

- **What it costs:** the first baseline took 91.9M tokens, 23.4M `weighted`, and 5 hours 6 minutes of sessions, on a machine that did other work.
- **What it can show:** three runs differ by 17% among themselves. The second `smoke` run suggests that packages 2 and 6 moved tokens by about that much and `weighted` by less.

## 9. Verified

- **The cause of the red base** [Read]: the log of CI run 51344176744 in `rjskene/pipeline-replay` (2026-12-23, commit `cf5ada7c52fd`), read once with `gh run view --log`; nothing was changed or started there. This repository's run 50647263324 on the same commit, and its last 16 `ci` runs before #1701 merged, all on image `ubuntu-26.04`.
- **The helper on this machine** [Tried]: Ubuntu 24.04.3, `od` of GNU coreutils 9.4, `strace` shows one write of 28 bytes; the old and the fixed line 400 times each on four cores, on two and on one, no failure. tests/test-analyze-issues.sh on a copy of `cf5ada7c52fd`: 20 passes of 20 on two cores.
- **Brief 4.12, the push** [Tried]: item 1 was written in a scratch copy of `staging`. For each of the five fixtures, with the patch of item 2 in a copy of its folder, the push to a bare repository gave a commit whose parent is `BASE` and whose diff is the two files; a second push gave the same commit; a file that is no patch was refused with the target unchanged; a folder without a patch printed today's line. The checkout's object count, its refs and its `git status` were the same before and after.
- **Brief 4.12, the driver** [Tried]: items 3 and 4 in the same scratch copy. tests/test-sim-run.sh hangs at its first replay case without a rule for the new call. With the rule, all 137 checks of today pass, and so do trial cases for a green, a red, a missing and an unfinished base, for the bootstrap, and for `--fixture` alone and with `--bootstrap`. Two more trial cases, for a name the tier lacks and for a fixture that names another, failed on a line break in their own wanted text; the driver printed the message meant and exited 1, also when called by hand on the real fixtures. tests/test-sim-harvest.sh and tests/test-sim-fixtures.sh pass on `staging` as it is; they were not run with the change.
- **The figures of section 5** [Tried]: `bash dev/sim/run.sh --usage` on the three result files of #1857, and a count over the three sessions' transcripts.
- **A fresh subagent** read both briefs and the amended paragraph against the tree and the scratch copy, without running a test: no file forced outside an `OWNS`, no `DONE` line that prints something else, seven wrong statements and ten doubts. All are taken into this version or stand as lines of section 10.
- **No `OWNS` path** of 4.12 is in an open pull request, in the `OWNS` of 4.9 or a gate file, and each that is no pattern exists. The session guard's dry run accepts both briefs for their roles and refuses each without `DONE:`, and 4.12 without `OWNS:`.

- **Brief 4.14** [Read, Tried]: the red job and the green ones after the agent's fix, from the runs of `rjskene/pipeline-replay`, read only. The new patch was made in a scratch clone of the first base; the merged dev/sim/harvest.sh pushed it for all five fixtures to a bare repository, twice, with the same five commits, each a change of the two files; dev/sim/check-fixture.sh accepts a folder with it. The session guard's dry run accepts the brief and refuses it without `DONE:` and without `OWNS:`.

## 10. Not verified

- **That the older image takes the rest of the chance failures away.** It rests on what `od` does on this machine and on the tools named in the broken pipes. No CI ran on `ubuntu-24.04` for this document. Item 1 of 4.13 is the test, and it costs no token. **Since tried** [Lab]: the three runs of the first patched base were green on that image, with 0, 3 and 0 test files failing in the parallel pass. The three of the second run (test-plan-issue-classifies-inline.sh, test-resolve-execute-dispatch.sh, test-run-retro.sh) each had a broken pipe of `cat` or `printf`, none of `od`, and all passed in the retry. So the older image does not take the chance failures away; the helper's line does take away the one that failed twice, and the retry caught the rest.
- **That the bases' test suite passes on the `ubuntu-24.04` image at all.** It passes daily on this machine, which is Ubuntu 24.04.3 with `jq` 1.7.
- **Which tool the image `ubuntu-26.04` has behind `od` and `cat`,** and so why they write in pieces there.
- **Whether GitHub lists a workflow run for a pushed commit before its first job starts,** and so whether `seen_after` is the time the lab saw (190 seconds). The gate does not depend on it.
- **The new test cases of 4.12:** tried as rough cases in the scratch copy, not written as the brief words them. Not tried at all: a base that turns green on a later read, a read that fails, and every case of the harvest test.
- **What GitHub does when the same commit is pushed to `staging` again,** and that a run started again shows as one run with its new conclusion. Item 3 of 4.13 rests on both.
- **The minutes of CI a private repository may use** on the owner's account. One CI run of the pipeline's suite took 6 minutes there.
- **The three lines of 4.14 as a patch on a base** in the replay repository: seen there only as the agent's edit, which has a comment more. What that one try cost in tokens was not read.
- **Everything tagged [Lab].**
