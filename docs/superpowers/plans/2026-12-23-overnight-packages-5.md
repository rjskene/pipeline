# What the replay run changes

**Date:** 2026-12-23. **Status:** written for the lead, after the first replay run (#1865: five replayed issues of this repository, one session each). Two packages, both for the builder: 15 changes the evaluator's text and its report, 16 puts two figures on the suite's result line. The acceptance text does not change; section 6 says why, and where one case is too little. Section 9 has three things that only the owner can decide. None of them holds a package up. Amended after the review of `8ac3644b`: the `OPEN=` line is narrowed to problems on the base, and sections 3, 6, 8 and 9 say that today's text already sends a problem in the change to `REMAINING=`. Amended after the review of `7c8e6d2c`: 1707's point is an effect of the change that the issue asks for, not a problem of the base, so such points are four and not three.

## 1. How to use this document

- The lead sends one brief of section 4 at a time, as it stands, with the commit of this file.
- Section 2 says what may start when and beside what. Section 3 holds the rules every brief names.
- Tags: **[Checked]** read on `staging` at `72031e3d`; **[Tried]** run or counted for this document on 2026-12-23, in a scratch clone or from the run's transcripts, never in a checkout; **[Read]** read from `rjskene/pipeline-replay` without changing anything there; **[Lab]** from the lab's report, as the lead passed it on, not checked here; **[Here]** a choice of this document.
- Packages keep counting from the [fourth round](2026-12-23-overnight-packages-4.md): brief 4.15 is package 15.

## 2. Order

| Order | Package | Brief | Role | May start | May run beside |
|---|---|---|---|---|---|
| 15 | The evaluator tells a sentence from a behavior, and names what it leaves open | 4.15 | `build` | now | 4.16, 4.9 |
| 16 | A result line counts CI fixes and open points | 4.16 | `build` | now | 4.15, 4.9 |

- **No order between the two.** They share no file. The `open` figure of 16 reads a line that 15 adds to the verdict; until 15 is in the harness of a run, it prints `-`.
- **Beside the parked pull requests.** No file of 15 or 16 is in #1845, #1852, #1860 or #1828 [Checked: their file lists on 2026-12-23]. Package 15 leaves out two files of #1845 that it could use; the brief says what it loses.
- **No run.** Neither package needs one, and neither shows its effect without one; section 7 says what the next run will show.

## 3. Rules that every brief names

Section 3 of the [first round](2026-12-23-overnight-packages.md), of the [second](2026-12-23-overnight-packages-2.md), of the [third](2026-12-23-overnight-packages-3.md) and of the [fourth](2026-12-23-overnight-packages-4.md) hold unchanged. Added for this round:

- **A change to pipeline-next's evaluation makes no verdict easier to get.** A line that the verdict script reads in addition may add a reason to flag or a figure to show, never take a reason away. For package 15 that means:
  - A confirmed problem in what the change does goes to `REMAINING=` and flags. That is today's text ("Everything else goes in the report as remaining"; "everything still wrong: an unfixed bug"), it names no exception, and package 15 writes none.
  - `OPEN=` holds one kind only: a problem on the base that the change neither made nor was asked to repair. Today's text does not name that kind. The run has one that its evaluator left out of `REMAINING=` for that reason: 1703's last note, a template line in a design document, "on the base, outside the issue's named files" [Tried: its report]. The bullet writes that reading down. Whoever reads "everything still wrong" as taking in the base as well sees one reason taken away here; it is said openly, and it is the only one.

## 4. The briefs

### 4.15 `build`: the evaluator tells a sentence from a behavior, and names what it leaves open

Good for: a change that meets a case with a sentence alone is no longer approved as if it had been seen to work, and what an evaluator confirms and leaves is counted on the verdict.

    ROLE: build
    GOAL: the pr-eval agent's text says that words in a file are not a behavior and that a text for a reader is not observed by reading it, its report names each confirmed problem of the base that the change was not asked to repair on a line of its own, and the verdict comment counts those lines without changing the verdict.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-5.md, section 3. Branch `claude/next-eval-open-points` from `origin/staging`. At most 2 slices at once: the text is items 1 and 2 with item 5; the script is items 3 and 4.
      - What is known. Replayed issue 1703 asked that a `path-hint=D` is either accepted by the parser or refused by the two filing templates. On the base, skills/create-issues/SKILL.md already said "`D` is NEVER a hint" and the campaign template showed `path-hint=A|B|C`, and four issues had been filed with D all the same. The session added one more paragraph to a template and a comment to the parser. The acceptance test looked for the refusal as words in the two templates. The evaluator wrote "It has two parts, and only one of them is executable" and "It was read, not exercised", and returned `VERIFY=PASS`, every case `yes` and `REMAINING=none` [Tried: its report in the transcript]. The reference test failed on the merge: it wants a step that is run and refuses a body with the D hint, and does not count a sentence.
      - All five reports of that run name something the evaluator saw and left: 12 points together, under headings of their own such as "Notes that do not stop the merge" and "Not fixed, and not counted as remaining" [Tried: counted by the bullets of the five reports; some are wording only]. Two of them were reproduced bugs that the issue's own text asked for (both in 1705), one a call that the changed guard now lets through (1708), and one a title that the title check now refuses (1707). Nothing outside the report's prose shows them.
      - Those four are in what the change does. By today's text they belong in `REMAINING=`; the evaluators left them out because the issue asks for that behavior. This package writes no such exception into the text, and no sharper sentence against it either: both would decide when a merge stops, and that is the owner's (section 9 of the plan). The new line is for the other kind, a problem that was on the base before and that the change leaves alone.
      - 1. plugins/next/agents/pr-eval.md, four changes and no other. Section 2, step 2, after "Tests, type checks and reading code are not observation.": "Nor is reading a text that tells a person or a model what to do: nobody has followed it yet." Section 3, first bullet, after "not something weaker.": "Words found in a file show only that the words are there: when the case expects that something happens or is refused, `Verified` is `yes` only if a test, or you, made it happen." Section 6, the example: a line `OPEN=none` right under `REMAINING=none`. Section 6, a bullet after the one on `REMAINING=`: "`OPEN=none`, or one line `OPEN=<problem>` for each problem you confirmed that is on the base and that the change neither made nor was asked to repair. Write each so that it can be filed as an issue. None stops the merge. A problem in what the change does is never `OPEN=`: it stays in `REMAINING=`." Several points are several lines, each starting `OPEN=`; a bare `OPEN=` with a list under it is `report-invalid` (item 3), which is why the bullet shows the form. The last sentence repeats today's rule for the new line and adds none. With these the file has 1006 words [Tried].
      - 2. tests/fixtures/next-wp6/cases-context.sh: the check "the pr-eval agent's text is at most 900 words" becomes 1010, in its text and its number. The check "the pr-eval agent names what it returns" also wants a line `OPEN=none` in the report's part. One new check, with `-` as its id and its text starting with `ON15`: the file holds "Words found in a file show only that the words are there" and "nobody has followed it yet". That check shows that the sentences are in the file, not that an evaluator follows them.
      - 3. plugins/next/scripts/next-post-eval.sh: a fourth part of the report is read, `OPEN=`, at the start of a line and outside a code fence like the others. It may be missing. `OPEN=none`, also with a full stop, counts nothing; every other `OPEN=` line counts one; an empty one is `report-invalid`. When the report has at least one `OPEN=` line, the comment gets a line `**Open points:** <count>` with an empty line after it, between the `**Reason:**` line, if there is one, and the marker. Nothing else changes: not the verdict, not the reasons, not the marker, and not the line the script prints, because plugins/next/scripts/next-step.sh takes everything after ` reason=` as the reason. The header comment names the part. The reading and the comment's line work as written [Tried, in a scratch clone].
      - 4. tests/fixtures/next-wp6/cases-post.sh, six cases, each with `-` as its id and its text starting with `ON15`, so that the line it prints starts `PASS: ON15`: an empty `OPEN=` line posts nothing; `OPEN=none` is Approved with `**Open points:** 0` on the comment; two lines are still Approved with `2`; a line in a code fence is prose and gives no count; one beside something remaining is Flagged `eval-remaining` with `1`; a report without the line gives no `**Open points:**` line. The first is a `broken` case; the others end in `answered`, which also asks the shipped core of the merge gate. With rough versions of these six and of the new check of item 2, tests/test-next-eval.sh passes 147 checks, 140 of them today's, and tests/test-next-gate.sh its 96 [Tried].
      - 5. plugins/next/docs/lifecycle.md, the first paragraph under "### Evaluation": one sentence more. Problems that the agent confirmed on the base, and that the change neither made nor was asked to repair, are counted on the verdict as open points and do not stop the merge; a problem in what the change does is still remaining.
      - Not here: plugins/next/agents/acceptance.md, which stays as it is (section 6 of the plan); plugins/next/scripts/next-step.sh and plugins/next/docs/operations.md, which are in #1845, so the run's own closing lines and the operator's table do not name open points yet; filing an open point as an issue, and any exception or sharper sentence for a problem that the issue's own text asks for, which are the owner's; plugins/next/agents/executor.md; dev/sim/.
    OWNS: plugins/next/agents/pr-eval.md; plugins/next/scripts/next-post-eval.sh; plugins/next/docs/lifecycle.md; tests/fixtures/next-wp6/cases-context.sh; tests/fixtures/next-wp6/cases-post.sh
    OFF-LIMITS: everything else; gate files; plugins/next/scripts/next-step.sh; plugins/next/docs/operations.md; plugins/next/hooks/; plugins/next/agents/acceptance.md; plugins/next/scripts/_auto-merge-gate-core.sh; dev/sim/; any run against rjskene/pipeline-calib or rjskene/pipeline-replay
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging fix(next): the evaluator tells a sentence from a behavior and names what it leaves open`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `gh pr view <PR> --json files --jq '[.files[].path] | sort | join(" ")'` prints `plugins/next/agents/pr-eval.md plugins/next/docs/lifecycle.md plugins/next/scripts/next-post-eval.sh tests/fixtures/next-wp6/cases-context.sh tests/fixtures/next-wp6/cases-post.sh`
      - `wc -w < plugins/next/agents/pr-eval.md` prints at most `1010`, and `git diff --numstat origin/staging -- plugins/next/agents/pr-eval.md | cut -f1,2 | tr '\t' ' '` prints `4 2`
      - `grep -c -e '^OPEN=none$' -e 'nobody has followed it yet' -e 'Words found in a file show only that the words are there' -e 'A problem in what the change does is never' plugins/next/agents/pr-eval.md` prints `4`
      - `o=$(mktemp); bash tests/test-next-eval.sh > "$o" 2>&1; echo "$? $(grep -c 'PASS: ON15' "$o") $(grep -c ', 0 failed$' "$o")"` prints `0`, a number of at least `7`, and `1`
      - `bash tests/test-next-gate.sh` and `bash tests/test-next-agent-tools.sh` exit 0, each in a call of its own
      - `git diff origin/staging -- plugins/next/scripts/next-post-eval.sh | grep -c '^[-+].*EVAL='` prints `0`
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.16 `build`: a result line counts CI fixes and open points

Good for: a red CI on a pull request and an approval with something left open show as figures in every later run, where today both have to be dug out of the logs.

    ROLE: build
    GOAL: each `SIM fixture=` line of the simulation suite has a field `ci_fixes`, the number of executors sent to repair a red CI for that issue, and a field `open`, the number of open points on the pull request's last verdict.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-5.md, section 3. Branch `claude/sim-ci-fixes-open` from `origin/staging`. One slice.
      - What is known. In the replay run the first CI of two pull requests was red, and an executor repaired each (1706, 1707). Their lines say `red_tries=-`, because that field counts the local check loop only. `green_tries=1,1` and `dispatches=2` on the executor's role line show that a second executor ran, not what for [Tried: the result files]. The same run's five reports name up to 12 points that were seen and left, and no line shows one. Package 15 makes the verdict comment carry `**Open points:** <count>`.
      - 1. dev/sim/lib/grade.sh, in `grade`: `ci_fixes` is the number of records of this session in `$WORK/records` whose `issue` is the fixture's and whose `task` is `ci-fix`; `0` when there is none. `open` is read from the same comment the `verdict` field comes from, the last one by an owner, member or collaborator that starts with `## PR Evaluation` and holds `**Verdict:** Approved` or `Flagged`: the number on a line `**Open points:** <number>` that stands before the comment's marker (`<!-- pipeline-next:`), and `-` when there is no such line or no such comment. The report under the marker is prose and is not read: the verdict script turns every `<!--` in it into text. On the line, `ci_fixes=` goes right after `green_tries=` and `open=` right after `verdict=`. Both expressions work as written against made-up records and comments, and with the two fields tests/test-sim-run.sh passes as it is, since it reads fields by name [Tried, in a scratch clone].
      - 2. dev/sim/README.md, the table of the line's fields: a row for each. `ci_fixes`: executors sent with the task `ci-fix`, because CI was red on the pull request or at the merge, or the check stayed red after such a fix; `red_tries` does not count those. `open`: problems the evaluator confirmed and left, as the verdict counts them; `-` for a verdict from before that count, or none.
      - 3. tests/test-sim-run.sh, four cases, each text starting with `ON16`: a fixture with one `ci-fix` record of its session has `ci_fixes=1`, and one without has `0`; a record of another session or issue is not counted; `open` is the number of the last verdict's line, also when an earlier verdict or the report under the marker holds another number; `open=-` without the line. The stub of the pull request's comments is the one the `verdict` cases use, and a scene's `records=` adds the `ci-fix` record.
      - Not here: `--compare`, which gets no middle value for either field; dev/sim/lib/compare.sh; the note `replayed: agrees with the merged fix`; a change to plugins/next/; the result files under docs/retros/sim/, which stay as they were written.
    OWNS: dev/sim/lib/grade.sh; dev/sim/README.md; tests/test-sim-run.sh
    OFF-LIMITS: everything else; gate files; every other file under dev/sim/; plugins/next/; docs/retros/sim/; ~/.claude/sim/; any run against rjskene/pipeline-calib or rjskene/pipeline-replay
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging chore(sim): a result line counts CI fixes and open points`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `gh pr view <PR> --json files --jq '[.files[].path] | sort | join(" ")'` prints `dev/sim/README.md dev/sim/lib/grade.sh tests/test-sim-run.sh`
      - `grep -o -e ' ci_fixes=' -e ' open=' dev/sim/lib/grade.sh | sort -u | wc -l` prints `2`, and `grep -c -e '^| .ci_fixes. |' -e '^| .open. |' dev/sim/README.md` prints `2`
      - `o=$(mktemp); bash tests/test-sim-run.sh > "$o" 2>&1; echo "$? $(grep -c '^PASS: SP4-[0-9]* ON16' "$o")"` prints `0` and a number of at least `4`
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

## 5. What the run says

Five replayed issues, one session each, harness `3def25d8` for the first two and `b4e17fbb` for the other three [Tried: the five result files on `staging`].

| Fixture | `pass` | Tokens | `weighted` | Wall | pr_eval tokens, answers | Evaluator's fixes | Left open |
|---|---|---|---|---|---|---|---|
| 1706 | yes | 4.52M | 1.09M | 1982 s | 2.78M, 33 | 1 | 2 |
| 1707 | yes | 2.41M | 0.71M | 652 s | 0.73M, 16 | 0 | 1 |
| 1703 | no | 2.40M | 0.76M | 814 s | 0.72M, 14 | 0 | 4 |
| 1708 | yes | 4.17M | 1.06M | 1628 s | 2.31M, 31 | 1, for two regressions | 3 |
| 1705 | yes | 3.52M | 1.15M | 1200 s | 1.24M, 17 | 0 | 2 |
| All | 4 of 5 | 17.03M | 4.78M | 6276 s | 7.78M, 111 | 2 | 12 |

- **Every verdict was `VERIFY=PASS`, `REMAINING=none`, Approved** [Tried: the five reports]. "Left open" is what each report names as seen and not fixed, counted here by the bullets under the report's own heading. It is an upper figure: 1703's four hold two on wording, and 1707's one is called "not a defect of this change".
- **1703 is the one wrong merge,** and its evaluator had the two facts that decide it in its own report: one part of the change was not executable, and that part was read, not exercised. It had no line that told it what follows from that. The parser still drops a `path-hint=D` without a word after the merge; the report says so under "Notes that do not stop the merge".
- **The evaluator is 46% of the tokens** (7.78M of 17.03M) and 40% of `weighted`; executor 3.22M, orchestrator 2.55M, acceptance 2.32M, the code review it starts 1.16M. Its first answer has 22,900 tokens of context in every session, and its last between 61,600 and 115,600 [Tried]. The two dearest evaluations, 1706 and 1708, are the two that found and repaired something.
- **A red CI was seen twice,** both times the token's rights that package 14 has since put into the bases; each cost one executor, which shows as `green_tries=1,1`. No check loop ended red.
- **CI in the replay repository:** a file failed in the parallel pass in 9 of 23 logs, and the retry caught all but the one of the unpatched base. A pull request's CI started 3 to 6 seconds after it was opened, so pipeline-next's 90 seconds are enough there [Lab].
- **The dispatch record was right about 1706** [Tried]. The session said it had started the acceptance agent without `effort=high`, and its `Agent` call indeed has no effort. But every answer of that agent carries effort `high` in its transcript, while the session's own carry `medium` and the code review's `low`. The record compares what was asked with what the agent ran on, and that was the same. So `mismatch=0` holds, and no package follows. What nothing checks is that the call names the effort; the hook that could is in #1845.

## 6. What changes in the two texts, and what does not

**The evaluation text gets two sentences on what counts as seen** (brief 4.15, item 1; the other two changes there are the `OPEN=` line). Both rest on one case, 1703. They are taken all the same, because they add no rule: the text already says that a test must check "the expected result in the issue, not something weaker" and that "reading code" is "not observation". 1703's change was of a kind those lines do not name, a text for a model to follow, and the evaluator saw that and had nothing to apply.

**The acceptance text does not change.** One case is too little here, for three reasons:

- The acceptance agent wrote its test before the change existed, for an issue that left two ways open, and the test took either. It became a match of words only when the executor chose the way that a text alone carries. The evaluator is the first to see that choice.
- The only honest mark the acceptance agent has for "this side cannot be tested as behavior" is `blocked`, and that parks the issue before anyone has tried to build a check. The original fix did build one.
- This repository's own product is largely text for models. A rule against tests that read words would hit many sound issues here, and no run is allowed that could show how many.

**Three sentences that the run suggests and this round does not take:**

- **"Make the reported failure happen on the base, then show that the change stops it."** It aims at 1703's kind too. One case, and it adds answers to the dearest role.
- **An exception for a problem that the issue's own text asks for.** Four points of the run are of that kind, two in 1705, one in 1708 and one in 1707, and their evaluators left them out of `REMAINING=` with that reason. 1707's is the mildest: a title passed through as it is now fails `scripts/check-conventional-title.sh`, which on the base it passed; the report calls it an observation, "not a defect of this change", because "the as-is output is what the issue asks for". Today's text has no such exception: a confirmed problem in what the change does is remaining. Writing the exception down would make a verdict easier to get (section 3).
- **A sharper sentence the other way,** "also when the issue asks for it". It would flag 1705 and 1708 for certain, and 1707 if its observation counts as a problem. At most three of five issues, and it decides when a merge stops: section 9.

**What package 15 does about approvals that knew of something open:** nothing to the verdict. For the four points in the change, today's text stands as it is, and whether an evaluator follows it there is not changed by this package. The points on the base get a line each in the report and a count on the verdict, so that they are seen without reading five reports. In this run that count would have been at most 8 of the 12: the four named are in the change, and of the rest some are wording only.

## 7. How the suite will show it

- **Without a run, nothing shows that an evaluator follows the two sentences.** The new check of 4.15 finds the sentences in the file. That is the kind of test 1703's own acceptance test was, and the brief says so.
- **The one direct test is 1703 again,** alone, on a harness with package 15: about 2.4M tokens and 14 minutes by this run's figures. The owner allowed the replayed issues once, so it is the owner's (section 9). `pass` would show it: the reference test looks for no name of the original fix, it runs the filing step it finds in a skill's shell block and wants it to refuse the D body, and it says itself that a sentence alone is not counted. A refusal built in another shape than a step in a skill file would still fail it, so the verdict and the row of case A1 are read as well.
- **From the next run on,** whichever it is, package 16 prints `open` and `ci_fixes` for every fixture. This run's figures, counted by hand, are the comparison: at most 12 points left on five approvals, at most 8 of them open points as package 15 words them, none of them shown; 2 CI fixes, shown as `red_tries=-` and `green_tries=1,1`.
- **A fixture of 1703's kind for the `core` tier** would show it in every baseline. It is the author's work, and 1703's reference test shows how such a test can judge a refusal without naming it. It waits for #1860, which changes how the invented fixtures' reference tests judge.

## 8. Defaults chosen

| Choice | Default taken | Why |
|---|---|---|
| Where the lesson of 1703 goes | the evaluator's text, not the acceptance text | the evaluator sees which way the change went; section 6 |
| A confirmed problem on the base, which the change neither made nor was asked to repair | a line `OPEN=` and a count on the verdict; the merge goes on | the owner's word on the development reviews: an approved change with follow-up work |
| A confirmed problem in what the change does, also one the issue's own text asks for | `REMAINING=`, as today's text says; no new sentence either way | section 3; an exception is section 9 |
| `OPEN=` in a report | may be missing | a report without it must not cost a second evaluation |
| The word limit of the evaluator's text | 900 to 1010 | the text has 895 words today and 1006 with the four changes; about 150 tokens an answer |
| The line the verdict script prints | unchanged | next-step.sh, in #1845, reads the reason to the end of the line |
| The dispatch record | no package | it was right; section 5 |
| The evaluator's tokens | no package | they scale with what it finds; its tool list still needs the setting the first round named |

## 9. For the owner

Three things that only the owner can decide. No package waits for any of them.

- **1703 once more.** One session on a harness with package 15, about 2.4M tokens and 14 minutes, is the only way to see whether the new sentences change that verdict. Default: no run; it waits for the next run the owner allows.
- **Whether a problem that the issue's own text asks for may merge.** Today's text answers it already: a confirmed problem in what the change does goes to `REMAINING=`, and the verdict is Flagged. In this run four such points were left out of it all the same, a guard that got weaker (1708), two reproduced bugs (1705) and a title that the title check now refuses (1707), each because the issue asks for that behavior, and the three changes merged. Default: the text stays as it is, with no exception and no sharper sentence; package 15's open points are problems of the base only and stop nothing. The owner's choice is between writing the exception (such a change merges, with the point shown) and the sharper sentence (it is flagged for certain, which costs one more executor and then parks). Question 7.2 of the first round, "only a finding with a named consequence blocks a merge", does not pull against today's text here: each of the four points has a named consequence, though 1707's is one advisory line in the merge loop that stops nothing. It pulls against what the three evaluators did.
- **Whether pipeline-next files its open points as issues.** They are written so that they can be. Default: no; an agent's text would become an issue under the operator's name, which then counts as trusted.

## 10. Left out, one line each

- **The run's closing lines and the operator's table naming open points:** next-step.sh and operations.md are in #1845. Without them the count is on the pull request and, with package 16, on the suite's line.
- **A guard that refuses a dispatch without an effort:** plugins/next/hooks/next-agent-guard.py is in #1845, and this run shows no wrong effort.
- **The suite's note `replayed: agrees with the merged fix`,** which is printed once in every run that has a replayed session, also in 1703's: it explains the field `pass`, it is not a result. A clearer wording with the next change to that line.
- **`red_tries` counting a red CI:** a new field instead (4.16), so that the old one keeps its meaning across the baseline.
- **What stands from the earlier rounds:** brief 4.9 waits for #1845 and #1852; the reference tests wait for #1860; a second baseline is question 7.1.

## 11. Verified

- **The figures of section 5** [Tried]: the five result files under docs/retros/sim/ on `staging`, `2026-12-23T{1602,1642,1703,1722,1756}Z-full-defaults.txt`; the sums by role agree with the lab's.
- **The five reports and the count of open points** [Tried]: read from the transcripts of the five sessions, where each evaluator writes its report. 1703's and 1705's were read whole, the others in the parts that name what was left.
- **1703's base, the original fix and the session's change** [Checked, Read]: the base's two templates and the fixture's `solution.patch`; the diff of the merged pull request in `rjskene/pipeline-replay`, read only.
- **Brief 4.15** [Tried, in a scratch clone of `staging`]: the four changes to the agent's text, 1006 words; the script's reading and the comment's line, without the header comment; six rough cases and the check of the text. tests/test-next-eval.sh: 147 passed, 0 failed, in 53 seconds, with the word limit at 1010. tests/test-next-gate.sh: 96 passed. tests/test-next-agent-tools.sh and tests/test-next-words.sh: exit 0. Of the `DONE` lines, those on the agent's text, the script's diff and the three tests print what the brief says there; lifecycle.md was not changed in the clone.
- **Brief 4.16** [Tried, in the same clone]: the two expressions against made-up records and comments: one CI fix counted of two; the last trusted verdict's number taken, not an earlier one, a stranger's or one under the marker; `-` without the line or without a comment. tests/test-sim-run.sh with the two fields: exit 0, 158 lines `PASS`, in 98 seconds.
- **The effort of 1706's acceptance agent** [Tried]: the `Agent` calls of the session and the effort on each agent's answers, from the transcripts.
- **A fresh subagent** read both briefs against the tree, the scratch clone and the five reports, without running a test: no file forced outside an `OWNS`, no `DONE` line that prints something else, nine wrong statements and twelve doubts. All are taken into this version or stand in section 12. The weightiest: 1703's reference test does not go by the fix's name, so `pass` would show a sound refusal; and the new bullet must not let a problem leave `REMAINING=`.
- **The review of `8ac3644b`** built both briefs roughly and found one fault: the `OPEN=` bullet took a problem that the issue's own text asks for out of `REMAINING=`, against section 3, while its last sentence put it back. The bullet is narrowed to problems on the base, and says how several are written. With it: 1006 words, numstat `4 2`, the `grep -c` of four prints `4`, tests/test-next-eval.sh 147 passed, tests/test-next-words.sh and tests/test-next-agent-tools.sh exit 0 [Tried, in the scratch clone].
- **The review of `7c8e6d2c`** found that sections 3 and 12 named 1707's point as one of the base. Its report says the opposite in the same paragraph, and the title check says so too: `scripts/check-conventional-title.sh` exits 1 for the title as it is and 0 with the base's double prefix [Tried]. The example is now 1703's last note, and the counts follow: four points in the change, at most 8 of the 12 on the base. In the briefs only the two context sentences of 4.15 that count these points changed; its items and `DONE` lines, built as #1867, did not.
- **No `OWNS` path** of 4.15 or 4.16 is in an open pull request, in the `OWNS` of 4.9, in the other brief or a gate file, and each exists. The session guard's dry run accepts both briefs and refuses each without `DONE:` and without `OWNS:`.

## 12. Not verified

- **That an evaluator follows the two sentences.** No agent ran for this document.
- **That the two sentences would have changed 1703's verdict,** and that the rule left out in section 6 would have.
- **The count of open points:** an upper figure, by bullets; which of them are on the base, and which an evaluator would write as `OPEN=` lines, is its judgement. Only 1703's last note was checked to be of the base; 1707's was checked not to be.
- **Whether an evaluator with today's text, or with package 15, puts a point like 1705's or 1708's into `REMAINING=`.** Those of 1705, 1707 and 1708 did not.
- **The four cases of 4.16, its README rows, and the expression with the marker inside tests/test-sim-run.sh:** worded in the brief; the expression was tried by hand only. `scripts/check-cross-cutting-guards.sh` was run on this branch, not with either change. The cases of 4.15 ran as rough versions, not as the brief words them.
- **Why 1706's acceptance agent ran on effort `high` without the parameter.** The transcripts show that it did, not what chose it.
- **The reports of 1706, 1707 and 1708 beyond the parts on what was left open.**
- **Everything tagged [Lab].**
