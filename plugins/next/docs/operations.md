# Operations

How to start, watch, stop and resume a run, and what to do when it leaves something behind. What happens to an issue on the way is in [lifecycle.md](lifecycle.md); every setting is in [reference.md](reference.md).

Commands that start with `/` go into Claude Code. The others go into a terminal, in the project's main checkout. Those that call one of the plugin's scripts need its folder first:

```bash
P="$(ls -dt ~/.claude/plugins/cache/claude-pipeline/pipeline-next/* | head -n 1)"
```

## Before you start a run

- `/pipeline-next:doctor` has no `fail`. A run itself repeats only the CI check: the others stop nothing.
- Allow the tools your project needs in Claude Code's permission settings. While a run is running nobody is asked: a permission prompt is denied, and so is a question.
- Leave your own changes in the main checkout alone until the run ends. An edit there shows up in the summary as a [leak](#a-leak-line).

## Start

```
/pipeline-next:run
/pipeline-next:run 12 15
/pipeline-next:run --campaign
```

The first lines show the models in use. A line `MISMATCH orchestrator` says that your session runs on another model or effort than the settings name; the run goes on. Then comes one line for each issue that was looked at:

```
INTAKE: issue=#12 state=new reason=none
INTAKE: issue=#15 state=held reason=label-later
SLATE=12
```

`new`, `requeued` (it was parked and starts over) and `resumed` are taken. `held` and `refused` are not:

| Reason | What to do |
|---|---|
| `opener-untrusted` | Someone without write access opened it. Write the issue again yourself, for instance with `/pipeline-next:create-issues`. Removing the label `human` is not enough: the opener is checked every time |
| `label-...` | The issue has a label that keeps it out. Remove it when you want the issue in. One of these labels belongs to the `pipeline` plugin, which holds back a merge with it; its name is in [next-intake.sh](../scripts/next-intake.sh) |
| `body-...` | The issue does not follow [the format](reference.md#the-issue-format). The message above the line names each problem |
| `parked` | Name the issue to start it over, see [Getting an issue out of a park](#getting-an-issue-out-of-a-park) |
| `requeue-locked`, `requeue-branch`, `requeue-open-pr` | A parked issue could not start over and nothing was changed. Its worktree is locked; or it is not clear that the branch belongs to the issue; or another open pull request closes the issue, which you merge or close first |
| `requeue-...`, any other | Starting over stopped half way. Name the issue again: it goes on from there |
| `closed`, `merged`, `not-found`, `pull-request` | There is nothing to build |
| `gh-error` | GitHub could not be read. Try again |

An issue can also be left out later:

| Reason | What it means |
|---|---|
| `blocked-by-#<n>` | It waits for an issue that is open and not in this run, or that is itself left out |
| `blocker-not-found-#<n>` | The issue it waits for does not exist |
| `dependency-cycle` | Issues wait for each other |
| `depends-on-#<n>` | The issue it depends on was parked during the run, or names a file that the parked one names. It is `ready` again |
| `in-other-run` | Another run that has not ended has this issue |
| `leftover-branch` | A branch from earlier work on this issue holds commits that are not in the base branch. Nothing was changed. Merge or delete the branch, and its worktree |

`REFUSED reason=no-ci` means that no check was found on recent pull requests, or that GitHub could not be read. The message says which. Nothing was created or labelled.

## Watch

```
/pipeline-next:status
```

works in any session and changes nothing. It lists the runs that are not done, and the open issues by stage. A run has one of these states:

| State | Meaning |
|---|---|
| `running` | At work, or its session is gone. The session tells you which |
| `paused` | Waits for the five-hour usage limit; goes on by itself |
| `halted` | Ended at the weekly usage limit. The line has the command to go on with |
| `stalled` | The session tried to stop six times without going on. The run let it |
| `done` | Finished. The summary is written |

You may write in the run's session. It answers and goes on.

## Stop

There is no stop command. Press Esc to interrupt, then close the session.

Until you close it, the run counts as running. The session is sent back to work whenever it wants to stop, and prompts in it are still denied.

To keep one pull request from merging while the rest goes on, put the label of the `pipeline` plugin that holds back a merge on its issue. The merge step reads it, and parks the issue as `gate-label`. The other labels that keep an issue out of runs are read only at the start.

## Resume

```
/pipeline-next:run --resume
```

- In the same session it continues the run where it was. Numbers and `--campaign` are then ignored.
- In a new session it takes over the runs that did not end, with their order, and prints `TAKEOVER:`. Issues that became `ready` since then are not added; the next run takes them.
- An issue you name beside `--resume` that those runs do not have is left out, and a `NOTE:` line says so. Start it with a run of its own.
- A `halted` run has ended, so there is nothing to take over. Its summary and `/pipeline-next:status` print the command to go on with: `/pipeline-next:run` with the issues that are left.
- If there is no run to take over, it starts a new one with every issue that is `in-progress`, `pr-open` or `ready`. To leave the `ready` ones for later, name the issues: `/pipeline-next:run 12 15 --resume`.

Stages are read from GitHub and the worktrees, so no finished stage is done again. First make sure that the old session is closed: two sessions would work on the same issues.

## Usage limits

Before each wave the run asks how much of your account's usage limits is gone.

| Answer | What the run does |
|---|---|
| `proceed` | Goes on |
| `pause-5h` | Waits for its agents, sets up a cron and stops. The cron looks twice an hour and continues the run when there is room. It lives in the session, so **leave the session open**. If you closed it, resume by hand |
| `halt-7d` | Waits for its agents and ends with a summary. After the weekly reset, give the command that the summary prints |
| `skip` | The limits could not be read. The run goes on |

To ask yourself:

```bash
bash "$P/scripts/usage-gate.sh"
```

```
usage-gate: decision=proceed five_hour=41% seven_day=22% threshold=85 resume_at=--
```

Call this script and not `_usage-gate-core.sh` beside it. That one does not load the project's settings, so your threshold would not count. The threshold and the switches are in [reference.md](reference.md#usage-limits).

## Read the summary

A run ends by printing `.claude/scratch/pipeline-next/summary-<session>.md`:

- what merged. `(open points: 2)` behind a pull request says that its evaluation names two problems that are on the base branch and that the change was not asked to repair. Read them in the evaluation comment, and open an issue for each that you want repaired
- what was parked, with the reason and a link
- what was held, refused or skipped, with the reason. A skipped issue waited for a parked one, or names a file that the parked one names. It is still `ready`
- what is still open
- `LEAK:` lines, if any
- which agents did not run on the model they were given: `MISMATCH` when it was another one, `UNKNOWN` when it could not be read. The work itself is not affected
- the command to resume, if the run did not get to the end

### A LEAK line

```
LEAK: issues=12,15 paths=src/config.py
```

While the agents of issues 12 and 15 were at work, `src/config.py` changed in the main checkout. Agents work in their own worktrees, so none of them should have done that. An edit of your own looks the same.

The line also names `.claude/scratch/pipeline-next/issue-<number>.json`, the run's state of an issue that is out with an agent. Only the run's script writes it, and it decides by it, so read what the run did with that issue afterwards with care.

Nothing was repaired and the run went on. Look at the change, then keep it or undo it:

```bash
git status
git diff -- src/config.py
```

If `pipeline.config` is named, check it first: the test commands are read from it.

The comparison does not see:

- a change to a git-ignored path other than `pipeline.config`. The run's own state in `.claude/scratch/pipeline-next/` is one of these
- a second change to a file that was changed already
- a change outside the repository

## Getting an issue out of a park

A parked issue has the label `block-failed`, and a `## Parked` comment with the reason, what was tried and the end of the last failure. Its pull request stays open and its worktree stays where it was. No run takes the issue again until you name it. You have three ways out.

**Start over.** Fix the cause first: correct the issue, the project or the setting. Then:

```
/pipeline-next:run 12
```

This closes the issue's pull request, deletes its branch and its worktree, and begins again with the acceptance tests. **Work on that branch is lost,** committed or not. Push what you want to keep to a branch of another name first.

**Finish it by hand.** Repair the pull request in its worktree, merge it on GitHub, and clean up:

```bash
bash "$P/scripts/cleanup-worktree.sh" 12
```

This closes the issue if it is still open, labels it `merged`, and removes the worktree and the branch.

**Drop it.** Close the pull request, then run the same cleanup. When no other pull request closes the issue, the cleanup closes it as "not planned", without the label `merged`. With `--keep-issue` behind the number it leaves the issue open instead.

The label `block-failed` stays in the last two cases. It does no harm on a closed issue.

### Reasons

| Reason | What it means | What to do |
|---|---|---|
| `acceptance-blocked` | A case cannot be made to fail for the reason it gives. The case or the code is not what the issue says | Correct the case, or close the issue if the work is done |
| `acceptance-failed` | Two agents in a row left no usable tests, or a step after them kept failing | Read the comment. Often the case is vague, or the acceptance command does not run a single file. `its case table leaves out A2` means that both agents skipped that case. A git hook of the project that runs the tests before each commit refuses tests that must fail first, and an agent may not skip it: let the hook run less. `not done after 480 seconds` means that `PIPELINE_INSTALL_CMD` took too long. `Body is too long` means that the issue locks more files than fit in a comment, about 500: split it, or shorten `PIPELINE_NEXT_LOCK_PATHS` |
| `check-red` | Both executors ended with a red check | Read [the check's log](#read-a-failed-check). If a case asks for something impossible, correct it. If the issue is too big, split it |
| `executor-incomplete` | No finished pull request: something is not committed or not pushed, its title is not a conventional commit title, or git or GitHub kept failing | The comment names what is missing |
| `ci-red` | CI is still red after the repairs allowed | Read the failed job. If it fails on the base branch too, repair that first |
| `no-ci` | No check ran on the pull request | See why the workflow does not start: its branches, its path filters, or a conflict |
| `eval-flagged` | The evaluator found something that was not repaired | Read the last `## PR Evaluation` comment on the pull request |
| `eval-missing` | Two evaluators in a row left no usable report, or it could not be posted. `pr-ambiguous` in the comment means that someone's fork has a pull request with the same branch name | Read the comment. Check that the project's `verify` skill still starts the app. Close the fork's pull request |
| `lock-mismatch` | The branch changed a locked file | Look at what changed. If the test was wrong, correct the case in the issue |
| `lock-recheck-exhausted` | The base branch keeps changing a locked file | Wait until the other work on that file has merged |
| `rebase-conflict` | A conflict with the base branch was not resolved | Start over. The work is then built on the new base |
| `gate-...` | The merge was stopped by one of the checks below | See below |

| Reason | What it means | What to do |
|---|---|---|
| `gate-ci-pending` | For four hours a CI check was pending, or the state of the merge did not settle | See whether the job hangs or has no runner |
| `gate-ci`, `gate-browser-ci` | A check is neither green nor red nor running. Most often it was skipped. Or GitHub did not let the run read the pull request, or did not show its last push; the comment then says so | Make the check run on every pull request, or start it again and merge by hand. If GitHub was the cause, merge by hand |
| `gate-lock-error` | The lock could not be checked: the `## Acceptance tests` comment is missing or damaged, the worktree is gone, the branch on GitHub is not at the worktree's commit, or the pull request is from a fork with the same branch name | If someone pushed to the branch, look at that commit first. Close the fork's pull request |
| `gate-supersede` | After an approval the pull request had to be repaired, and the approval could not be withdrawn. No agent went on, so that nothing new merges under the old approval | The comment has GitHub's message. Start over |
| `gate-verdict-untrusted` | The last evaluation comment is by someone without write access | Delete that comment |
| `gate-label` | The issue has the label that holds back a merge | Remove it, or merge by hand |
| `gate-labels-unread` | The issue's labels could not be read in three tries. One of them can hold back the merge | If GitHub answers again and the issue has no label that should hold it, merge by hand |
| `gate-base-mismatch`, `gate-base` | The pull request goes into another branch than `PIPELINE_BASE_BRANCH` | Do not merge it as it is |
| `gate-mergeable`, `gate-mergestate` | GitHub does not call the pull request ready to merge, most often because a branch rule asks for something a run cannot give, such as a review | Change the rule, or merge by hand |
| `gate-merge-failed` | GitHub refused the merge | The comment has GitHub's message |
| `gate-cage-tests-diff` | The list of changed files could not be read, or the pull request changes an existing `tests/test-cage-invariant-*.sh` | Merge by hand if the change is right |
| `gate-guards` | The branch contains files that do not belong in a commit | The comment names them |

Any other `gate-` reason is a step that failed. The merge step's own log is in `.claude/scratch/merge-loop/`.

## Read a failed check

The check of an executor's work prints one line:

```
CHECK=red issue=#12 head=<commit> log=/path/to/project/.claude/scratch/pipeline-next/check-12-<commit>.log
```

The last part of the log says why:

```bash
tail -n 40 "$(ls -t .claude/scratch/pipeline-next/check-12-*.log | head -n 1)"
```

| Last heading | What it means |
|---|---|
| `green` | Everything passed for that commit |
| `red: lock-mismatch` | A locked file differs from the locked version |
| `red: acceptance-red` | An acceptance test of the issue fails. Its output is above |
| `red: check-red` | `PIPELINE_NEXT_CHECK_CMD` fails |
| `red: timeout` | The check took longer than `PIPELINE_NEXT_CHECK_TIMEOUT_SECS`, or than 480 seconds when the run itself checked |
| `red: uncommitted` | The tests passed, but some files are not committed |
| `red: head-moved` | A commit was made while the check ran |
| `error: lock-recheck` | The base branch changed a locked file. The acceptance agent looks again |
| `error: no-command` | Neither `PIPELINE_NEXT_ACCEPTANCE_CMD` nor `PIPELINE_TEST_CMD` is set |
| `error: ...`, any other | The configuration, git or the lock could not be read. No executor can repair it |

`red` goes back to the executor. `error` does not.

To run the check yourself, while no run is at work on the issue:

```bash
bash "$P/scripts/next-check.sh" 12 .claude/worktrees/wt-12-<name>
```

It leaves a new log and a new receipt.

## Where things are

All of it is in the main checkout, under `.claude/`, and git ignores it. `<session>` is the session's id, which `/pipeline-next:status` shows.

| Path | What it holds |
|---|---|
| `worktrees/<prefix>-<issue>-<name>/` | the issue's working copy |
| `scratch/issue-<issue>/brief.md` | what the agents read in place of the issue, with its attachments beside it. The same folder in the worktree also holds the evaluator's report and the failure reports that executors get |
| `scratch/pipeline-next/run-<session>.json` | the state of a run |
| `scratch/pipeline-next/summary-<session>.md` | its summary |
| `scratch/pipeline-next/issue-<issue>.json` | how many retries the issue has used |
| `scratch/pipeline-next/check-<issue>.json`, `check-<issue>-<commit>.log` | the last check of the issue, and the log of each |
| `scratch/pipeline-next/pr-eval-context-<issue>.md` | what the evaluator was given |
| `scratch/pipeline-next/dispatches.jsonl` | every agent of every run, with the model it asked for and got |
| `scratch/pipeline-next/green-loops.jsonl` | for each executor whose check ended green, how many checks that took |
| `scratch/merge-loop/` | the logs of the merge step |
| `logs/hook-denials.jsonl` | every command a hook refused |

What matters to other people is on GitHub: the labels, the `## Acceptance tests` and `## Parked` comments on the issue, and the `## PR Evaluation` comment on the pull request.

You can delete `scratch/` and `logs/` when no run is running, paused or halted. Deleting them under an unfinished run loses its retry counts and its summary.

## Refused commands

When a hook refuses a command, the agent gets the reason and goes on. Set `PIPELINE_LOGS_ENABLED="true"` in `pipeline.config` to keep a record. It is off by default, and a refusal from before you turned it on is not there.

```bash
tail -n 20 .claude/logs/hook-denials.jsonl | jq -r '[.ts, .hook, .tool, .reason] | join("  ")'
```

A red check that sends an executor back to work, and a run that is told not to stop, are in this file too. A refusal by Claude Code's own permission rules is not, unless it was a prompt that a hook answered. Which hook refuses what is in [security.md](security.md#the-hooks).

## What no guard catches

The hooks stop mistakes. They read the command an agent types and no more, so none of them sees:

- what a script or a test does once it runs
- what a helper does that an agent started
- a file that an agent writes outside its worktree. The `LEAK:` line shows some of these, afterwards
- a regression that neither the acceptance tests nor your CI test for

After a run it is worth a minute to look at `git status` in the main checkout and at the merged pull requests. The full list is in [security.md](security.md#what-the-agent-guard-does-not-catch).

## Messages that name something else

Three scripts are shared with the `pipeline` plugin without a change, and their text speaks of it:

| Text | Where | What to make of it |
|---|---|---|
| `(issue #546)` | at the end of the comment on an issue whose opener is not trusted | A number in the plugin's own repository. GitHub links it to number 546 of yours, which has nothing to do with it |
| `A trusted operator must re-file or vouch before this issue is auto-planned.` | in the same comment | There is no way to vouch, and nothing is planned. Write the issue again yourself |
| `/pipeline:execute-issue-plan <N>` | the last line when a worktree is made | A command of the `pipeline` plugin. Ignore it |
