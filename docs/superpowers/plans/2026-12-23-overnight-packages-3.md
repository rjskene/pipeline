# Third round of overnight packages

**Date:** 2026-12-23. **Status:** written for the lead, for the time after the reviews of package 8 and of what else is open. Two packages, 10 and 11, not three: section 6 says why nothing else on record is worth a package before the baseline is in. No new question for the owner; the two of the [first round](2026-12-23-overnight-packages.md) stay as they are.

## 1. How to use this document

- The lead sends one brief of section 4 at a time to the builder, as it stands, with the commit of this file.
- Section 2 says what may start when and beside what. Section 3 holds the rules every brief names.
- Tags: **[Checked]** read on `staging` at `edc4cb45`, and no file this document cites differs at `b53654dc`, after #1851 and #1853; **[Tried]** run for this document on 2026-12-23, in a scratch copy of `edc4cb45` or in a scratch folder, never in a checkout; **[Docs]** from documentation or release notes, not tried here; **[Here]** a choice of this document.
- Packages keep counting from the [second round](2026-12-23-overnight-packages-2.md): brief 4.10 is package 10.

## 2. Order

| Order | Package | Brief | Role | May start | May run beside |
|---|---|---|---|---|---|
| 10 | Both doctors warn about an old `gh` | 4.10 | `build` | now | 4.4, 4.8, 4.9, 4.11 |
| 11 | The plan evaluation's opener gate reads three times | 4.11 | `build` | now | 4.4, 4.8, 4.9, 4.10 |

- **10 first:** since #1850 a merge needs a `gh` that neither doctor asks for. It is the one gap this night's own work opened.
- **11 second:** the sibling of package 8, named there as next in line. It is half the size of 10 and shares no file with it.
- **Beside the open pull requests.** No file of 10 or 11 is in #1845 (4.4) or #1852 (4.8), the two that are open, nor in the `OWNS` of 4.9 [Checked: their file lists on 2026-12-23]. #1851 (package 6) and #1853 (the fixture fix) merged while this was written; neither touched a file of 10 or 11.
- **How many at once.** The first round's rule holds: while the baseline runs, the lead has at most two build packages out at once, each with 2 slices.

## 3. Rules that every brief names

Section 3 of the [first round](2026-12-23-overnight-packages.md) and section 3 of the [second round](2026-12-23-overnight-packages-2.md) hold unchanged: the baseline is not disturbed, tests run one call at a time with the Bash tool's `timeout` at 600000, CI is green on `staging` before the first slice, each pull request has `## Departures from this plan`, the live plugin keeps every exit code, token and output line a caller reads unless the brief names the change, and nothing on the owner's list is done without the owner. Added for this round:

- **Text that names the merge command.** The session guard refuses a Bash line that holds the words of the merge command also when they are only text for a file, in a heredoc for example [Tried]. Such text is written with the Edit or Write tool.

## 4. The briefs

### 4.10 `build`: both doctors warn about an old `gh`

Good for: an operator whose `gh` is too old for the merge, for reading CI or for finding an issue's pull request hears it from the doctor, not from a blocked merge.

    ROLE: build
    GOAL: each of the two doctors warns when the installed `gh` is older than 2.73.0, the oldest version that has every option and field the scripts use, and neither fails for it.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-3.md, section 3. Branch `claude/doctors-gh-floor` from `origin/staging`. At most 2 slices at once: items 1 to 3 are the root's doctor, items 4 to 6 pipeline-next's, and the two share no file.
      - Why. Four things the scripts use came into `gh` late [Tried: gh's release notes, read through its releases on 2026-12-23]: the option with which the merge names its commit, since #1850, in 2.13.0; `gh pr checks --json` in 2.50.0; the field `closingIssuesReferences` of `gh pr view` in 2.72.0; the field `closedByPullRequestsReferences` of `gh issue view` in 2.73.0. scripts/doctor.sh fails below 2.0 and passes everything else. plugins/next/scripts/next-doctor.sh does not look at the version of `gh`. With an older `gh` each call is refused when a run reaches it: nothing merges, the state of CI is not read, an issue's pull request is not found.
      - 1. scripts/doctor.sh, the check `gh_installed`. Unchanged: no `gh`, and a version below 2.0, fail with today's lines and exit 1; an output with no version in it passes. New: major 2 with a minor below 73 prints `CHECK: gh_installed status=warn detail=gh version <v> is older than 2.73.0: <what is lost below 2.13.0, below 2.50.0 and below 2.73.0>; upgrade via your package manager`, the summary row says `warn`, and the exit code is what a pass gives. 2.73.0 and later, and major 3 and later, pass with today's detail. The short summary that the doctor prints when `jq` is missing has `gh_installed pass` as fixed text (line 582): it prints the status just recorded.
      - 2. skills/doctor/SKILL.md: the row of `gh_installed` names the warning and 2.73.0. No other line.
      - 3. tests/test-doctor-base-branch-enforcement.sh: new cases `ON10-1`, `ON10-2`, … beside case (f), each with a `gh` shim of its own as case (f) has. 2.72.9 and 2.40.0 warn with `older than 2.73.0`, and the doctor's exit code is the one the same project gives with 2.91.0; 2.73.0, 2.91.0 and 3.0.0 pass; a shim that prints no version passes. Case (f) stays as it is. One case more in tests/test-doctor-jq-check.sh, which has the path without `jq`: with a shim for 2.72.9 the short summary's row says `warn`, and exit 1 as today. The shared shim of that test prints 2.40.0, so every other case now runs with the warning: all of them pass with it [Tried], and it may stay.
      - 4. plugins/next/scripts/next-doctor.sh: a new check `gh_version`, after `git_version` in `CHECKS`, built as `check_git_version` is, with `MIN_GH="2.73"` and the script's own `older`. It calls `gh --version` and nothing else. No version in the output: `warn`, "gh --version could not be read; 2.73 or later is needed". Older: `warn`, with what is lost. Otherwise `ok`, `gh <major>.<minor>`. It never fails.
      - 5. tests/fixtures/next-wp1/cases-doctor.sh [Tried]. With item 4 alone, `tests/test-next-setup.sh` fails in 7 cases: the healthy project's nine lines, "every gh call is a read", the three configs that end the shell, WP1-3b's two warnings, and the pull request list that cannot be read. All pass with: a helper that gives the stub a rule for `--version` and is called in `doc_project` and in `doc_prs` (which forgets the rules); 9 becomes 10 in the three `doc_count ok` and the three `wc -l` comparisons; 8 becomes 9 in the case of the malformed settings file; `--version` joins the pattern of "every gh call is a read". New cases `ON10-…` as the group of `git_version` has them: 2.72.9, 2.13.0 and 1.14.0 warn; 2.73.0, 2.91.0 and 3.0.0 are ok; an output with no version, and a `gh` that fails and prints nothing on stdout, warn with "could not be read". As with git, the check reads the output and not the exit code.
      - 6. plugins/next/skills/doctor/SKILL.md: the line of `claude_version` and `git_version` also names `gh_version`, and the `description` in the front matter says "Claude Code, git and gh versions". plugins/next/README.md: the line of what a project needs says `gh` 2.73 or newer. `tests/test-next-words.sh` and `tests/test-next-docs.sh` pass with both [Tried].
      - Not here: a failure for any version from 2.0 on, which would turn a pass into a fail for a project whose pipeline runs today, the owner's choice; scripts/init.sh, whose last step runs the doctor; plugins/next/docs/operations.md and plugins/next/docs/security.md, which are package 4.4's while #1845 is open; the checks of Claude Code and of git.
    OWNS: scripts/doctor.sh; skills/doctor/SKILL.md; tests/test-doctor-base-branch-enforcement.sh; tests/test-doctor-jq-check.sh; plugins/next/scripts/next-doctor.sh; plugins/next/skills/doctor/SKILL.md; plugins/next/README.md; tests/fixtures/next-wp1/cases-doctor.sh
    OFF-LIMITS: everything else; gate files; every other file under scripts/, skills/, hooks/ and plugins/next/; tests/test-next-setup.sh; dev/sim/; ~/.claude/sim/; any run against rjskene/pipeline-calib or the replay repository
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(doctor): both doctors warn about an old gh`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `R=$PWD; d=$(mktemp -d); printf '#!/bin/bash\necho "gh version 2.72.9 (2026-01-01)"\n' > "$d/gh"; chmod +x "$d/gh"; (cd "$d" && PATH="$d:$PATH" bash "$R/scripts/doctor.sh" 2>/dev/null) | grep -c '^CHECK: gh_installed status=warn detail=gh version 2.72.9 is older than 2.73.0'` prints `1`
      - the same with `2.73.0` in the shim and `grep -c '^CHECK: gh_installed status=pass detail=gh CLI on PATH (version 2.73.0)$'` prints `1`
      - `d=$(mktemp -d); printf '#!/bin/bash\necho "gh version 2.72.9 (2026-01-01)"\n' > "$d/gh"; chmod +x "$d/gh"; PATH="$d:$PATH" bash plugins/next/scripts/next-doctor.sh --only gh_version; echo $?` prints a line that starts with `CHECK: gh_version status=warn detail=gh 2.72 is older than 2.73` and then `0`; with `2.73.0` in the shim it prints `CHECK: gh_version status=ok detail=gh 2.73` and `0`
      - `bash tests/test-doctor-base-branch-enforcement.sh | grep -c 'PASS: ON10-'` prints at least `6`, and the script exits 0
      - `bash tests/test-next-setup.sh | grep -c 'PASS: ON10-'` prints at least `8`, and the script exits 0
      - `bash tests/test-doctor-jq-check.sh | grep -c 'PASS: ON10-'` prints at least `1`, and the script exits 0
      - `bash tests/test-doctor-script.sh`, `bash tests/test-init-script.sh`, `bash tests/test-next-words.sh`, `bash tests/test-next-docs.sh` and `bash tests/test-no-pipefail-filter-pipe-grep-q.sh` exit 0, each in a call of its own
      - `bash scripts/build-next-plugin.sh --check > /dev/null; echo $?` prints `0`
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.11 `build`: the plan evaluation's opener gate reads three times

Good for: one failed answer from GitHub no longer puts an "Untrusted opener" comment on the owner's own issue.

    ROLE: build
    GOAL: the opener gate of the plan evaluation posts nothing on an issue whose opener GitHub did not name: it reads up to three times, then stops the evaluation with a `REFUSED:` line, exit 0 and no comment.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-3.md, section 3. Branch `claude/eval-opener-three-tries` from `origin/staging`. One slice.
      - Why. scripts/evaluate-issue-plan-opener-gate.sh reads the opener's association once. A read that fails or prints nothing counts as a stranger: the script posts "Untrusted opener (authorAssociation=, no write access)" on the issue and stops [Checked]. Package 8 (#1852) closes the same hole in scripts/plan-issue-trust-gate.sh; this script is its sibling, with another contract, and is not copied into pipeline-next.
      - 1. The read: up to three tries, two seconds apart with `sleep 2` as #1852 has it. A try counts when the call exits 0 and prints something.
      - 2. Still unread: one line on stderr that says so; on stdout `REFUSED: opener unread (assoc=unread) for #<N>; nothing posted.`; exit 0; no `gh issue comment`. The line starts with `REFUSED:` because skills/evaluate-issue-plan/SKILL.md stops on that word, so the skill's text needs no change.
      - 3. Unchanged: an opener with write access prints `OPENER=trusted assoc=<A>` after one read; an opener GitHub names as a stranger gets the one comment and `REFUSED: untrusted opener (assoc=<A>) for #<N>; surfaced for human triage.` after one read; both exit 0; `--help`; exit 2 without `<N>`. The usage text gains the third outcome.
      - 4. tests/test-evaluate-issue-plan-helpers.sh: its stub answers the `api` call with `$STUB_ASSOC` every time. The new cases need a stub that prints nothing, one that fails, and one that answers on the third call; `$GH_LOG` holds every call and can count them. Cases `ON11-1`, `ON11-2`, …: nothing three times gives the line of item 2, exit 0, three `api` calls and no `issue comment`; three failures give the same; an answer on the third call gives `OPENER=trusted assoc=OWNER`, three `api` calls and no comment; G2 and G3 pass as they are, with one `api` call each. Each unread case takes four seconds.
      - What was tried [Tried]: with items 1 and 2 in a scratch copy, `tests/test-evaluate-issue-plan-helpers.sh`, `tests/test-evaluate-issue-plan-comment-trust.sh` (which reads the script for its `gh api` call), `tests/test-evaluate-issue-plan-mass-budget.sh`, the 16 other tests that name the script or its skill, `tests/test-plan-issue-namespace.sh` (which searches `scripts/` for the skill's name) and the 4 tests that scan every script pass unchanged.
      - Not here: skills/evaluate-issue-plan/SKILL.md; scripts/plan-issue-trust-gate.sh and its tests (#1852); scripts/refuse-untrusted-opener.sh; docs/evaluate-issue-plan-design-notes.md.
    OWNS: scripts/evaluate-issue-plan-opener-gate.sh; tests/test-evaluate-issue-plan-helpers.sh
    OFF-LIMITS: everything else; gate files; every other file under scripts/, skills/, hooks/ and plugins/next/; dev/sim/; ~/.claude/sim/; any run against rjskene/pipeline-calib or the replay repository
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging fix(trust): the plan evaluation posts nothing on an opener it could not read`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `d=$(mktemp -d); printf '#!/bin/bash\necho "$*" >> "$GH_LOG"\nexit 0\n' > "$d/gh"; chmod +x "$d/gh"; PATH="$d:$PATH" GH_LOG="$d/log" PIPELINE_REPO=o/r PIPELINE_BASE_BRANCH=staging bash scripts/evaluate-issue-plan-opener-gate.sh 42 2>/dev/null; echo "$? $(grep -c '^api' "$d/log") $(grep -c '^issue comment' "$d/log")"` prints `REFUSED: opener unread (assoc=unread) for #42; nothing posted.` and then `0 3 0`
      - `bash tests/test-evaluate-issue-plan-helpers.sh | grep -c 'PASS: ON11-'` prints at least `3`, and the script exits 0
      - `bash tests/test-evaluate-issue-plan-comment-trust.sh`, `bash tests/test-evaluate-issue-plan-mass-budget.sh`, `bash tests/test-plan-issue-namespace.sh` and `bash tests/test-no-pipefail-filter-pipe-grep-q.sh` exit 0, each in a call of its own
      - `git diff --stat origin/staging...HEAD -- skills plugins | wc -l` prints `0`
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

## 5. Defaults taken

| Default | Why | Where |
|---|---|---|
| Two packages, not three | Nothing else on record is both useful before the baseline and free of the owner, the sandbox and the open pull requests; section 6 has each one | section 2 |
| An old `gh` is a warning, never a new failure | A failure would turn a pass into a fail for a project whose pipeline runs today, with fallbacks; that is a break for a consumer and the owner's choice. The owner's `gh` is 2.91.0 and passes either way | 4.10 |
| One threshold, 2.73.0, with a message that names the three steps below it | The newest thing the scripts use sets the floor; an operator reads from the message what the own version loses | 4.10 |
| Both doctors in one package | The same fact, the same sentence, no shared file; one review instead of two | 4.10 |
| pipeline-next's check is `gh_version`, a warning like `git_version` | Its doctor's own rule: a fail means a run cannot work, a warn that it works worse; and its other version checks warn | 4.10 |
| The unread opener keeps `REFUSED:` and exit 0 | The skill stops on that word; an evaluation that goes on without knowing the opener would be the weaker gate | 4.11 |
| Two seconds between tries, no new setting | As #1852; a setting for it would be read by nobody | 4.11 |

## 6. Looked at and left out

**Next in line from the first two rounds.**

- **`plan-waves.sh` reads a plan comment without looking at its author:** of the 22 tests that name the script, one has a comment with an author's association in its fixtures [Checked]. A check of the author needs new fixtures in the others, for a fault that changes only which issues are kept apart.
- **`_fullsend-resolve-pr.sh` takes a fork's pull request with the same branch name:** a stall only; since #1850 the wrong one cannot merge.
- **`cleanup-worktree.sh` and a pull request closed unmerged:** a choice about the lifecycle, the owner's.
- **`skills/plan-issue/SKILL.md`, step 0a:** one clause that goes stale when #1852 merges. The skill's words are budgeted; it goes with the next change to that skill.
- **A failure in the doctors below some version of `gh`:** the owner's choice, see section 5.
- **A tool list for pr-eval and repro; the capability-refusal arm; a deny on a model or effort mismatch; a lock manifest over 500 files:** each needs a new setting or a decision, as the first round said.
- **Brief 4.9:** waits for #1845, which waits for the owner.

**"Not built" and "Follow-up" notes of the 58 pull requests merged since the day of 0.27.0.**

- **Four faults in the routing of the `next` label** (#1819: the merge loop stacks a pull request for `next` on `origin/staging`; the evaluator's skill names the wrong branch for a rebase; `recover-pr` always takes the base branch. #1821: an issue labeled `next` can still merge into `staging`): no open issue carries the label [Checked], `next` was 176 commits behind `staging` when the first round counted, and starting that line is the owner's. They belong in one package when the owner starts it.
- **`next-post-eval.sh` should skip HTML comments when it looks for the cases** (#1806): the validator's second reading covers it today, and the validator is in #1845.
- **A missing file of cases must fail in the tests of WP3, WP6 and WP7** (#1808): already there. `next_has` guards the load in `tests/test-next-authoring.sh`, `tests/test-next-gate.sh` and `tests/test-next-eval.sh`, and `tests/test-next-run.sh` has its own check [Checked].
- **`dev/calib/template/` has the old lock, and its `docs/architecture.md` describes it** (#1831, #1838): the sandbox's template. Not while the baseline runs; with the lab's report.
- **The other notes** are in pull requests whose follow-ups are merged (#1809, #1823) or are packages 6, 7 and 8.

**Open issues.**

- **#1664:** pipeline work with a quick-fix hint, for the first campaign after the baseline.
- **#1256, #1267, #1248** (label `human`): the owner's, as in the first round. The owner decided #1267 and #1248 on 2026-12-25 ([twelfth plan](2026-12-25-packages-12.md), section 2). **#1615, #1271, #1129:** excluded, paused or later by their labels.

**From the baseline.**

- **The number of answers:** after all three `core` runs and the lab's report, as the second round said.
- **A release pull request without CI; a test case for the session guard:** a release and a gate file. The owner decided the first on 2026-12-25 ([twelfth plan](2026-12-25-packages-12.md), brief 4.3).

## 7. For the owner

Nothing new. The two questions of the first round stand.

## 8. Verified

- **The four versions** are from the release notes of `gh` itself, read through its releases on 2026-12-23: `--match-head-commit` in v2.13.0 (2022-06-22), JSON output for `gh pr checks` in v2.50.0 (2024-05-29), `closingIssuesReferences` in v2.72.0 (2025-04-30), `closedByPullRequestsReferences` in v2.73.0 (2025-05-19) [Tried].
- **Where the scripts use them** [Checked]: `scripts/fullsend-merge-green.sh` (the merge), `scripts/fullsend-merge-loop.sh:136` and `plugins/next/scripts/await-pr-checks.sh:45` (`gh pr checks --json`), `scripts/_pr-closes-issue.sh` and `plugins/next/scripts/next-intake.sh:162` (`closingIssuesReferences`), `scripts/check-ci-fix-loop.sh:60`, `scripts/verify-execute-completion.sh:437` and `plugins/next/scripts/pr-eval-preflight.sh:168` (`closedByPullRequestsReferences`).
- **Brief 4.10, the root's doctor** [Tried]: items 1 and 2 were written in a scratch copy. A shim for 2.91.0, 2.73.0 and 3.0.0 passes, 2.72.1 and 2.40.0 warn, 1.14.0 fails as today, no version passes. The 31 tests that name `doctor.sh`, without the calibration, pipeline-next and pipeline-lite ones, and the 4 that scan every script pass unchanged, one after another; so do the 13 that name the doctor's skill and `tests/test-skill-hot-path-mass.sh`, with item 2. With the short summary's row changed as item 1 says, `tests/test-doctor-jq-check.sh` and `tests/test-doctor-base-branch-enforcement.sh` pass.
- **Brief 4.10, pipeline-next's doctor** [Tried]: items 4 to 6 in a second scratch copy. `tests/test-next-setup.sh` fails in 7 cases with item 4 alone and passes, 93 of 93, with the changes of item 5. `tests/test-next-words.sh`, `tests/test-next-docs.sh`, `tests/test-next-build.sh` and `tests/test-next-guards.sh` pass.
- **Brief 4.11** [Tried]: items 1 and 2 in the first scratch copy. A stub that prints nothing, and one that fails, give the `REFUSED:` line of item 2, exit 0, three `api` calls and no comment in four seconds; one that answers on the third call gives `OPENER=trusted assoc=OWNER`; a named stranger gets the comment after one read.
- **The `DONE` commands** of both briefs that need no pull request were run against the scratch copies and print what the briefs say [Tried].
- **Callers of the doctor** [Checked]: the doctor skill, the last step of `/pipeline:init`, and `scripts/calibration-run.sh` for the label seed. None reads the status of `gh_installed`.
- **A fresh subagent** read both briefs against the tree without running a test: no pin outside an `OWNS`, no `DONE` line that fails, two wrong statements and six doubts. Taken in: the short summary's fixed `pass`, the skill's `description`, the wording of the failing `gh --version`, two more tests in the `DONE` lists. Not taken: a `gh` version in the root's `README.md`, which names none today.
- **The briefs** pass the session guard's dry run for `build` and are refused without `DONE:` or `OWNS:`. No path is in the `OWNS` of both, in the `OWNS` of 4.9 or in the files of #1845 and #1852; no `OWNS` path is a gate file; every `OWNS` path exists.

## 9. Not verified

- An old `gh` itself: no version below 2.91.0 was run. That each call is refused below its version rests on the release notes.
- The version of `gh` on the CI runner. A runner below 2.73.0 would show the new warning in tests that start the root's doctor with the real `gh`; the tests of section 8 pass with 2.91.0, and none was seen to count warnings.
- The new cases `ON10-…` and `ON11-…`: described, not written.
- The corrections after the subagent's check were run where they are code, and not read a second time.
- The root doctor's cases start `claude plugin list`, as cases (a) to (e) of that test do today; no token is spent, and the time was not measured.
