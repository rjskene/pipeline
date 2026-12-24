# What happens to an issue

```
issue accepted -> intake -> waves -> acceptance tests -> build -> check -> evaluate -> merge
     (you)                              locked                  CI and evaluator
```

You take part before a run, not during one. Everything the run decides, a script decides from facts it can check: commits, pull requests, check results and comments. No script takes an agent's word that it has finished.

## Stages

| Stage | Who | What it leaves behind |
|---|---|---|
| Authoring | you, with `/pipeline-next:create-issues` | an issue with acceptance cases, labelled `ready` |
| Intake | script | the list of issues the run takes; every other one with its reason |
| Waves | script | which issues run at the same time and in what order |
| Acceptance | acceptance agent, then a script | a commit with one test for each case; an `## Acceptance tests` comment that holds the lock |
| Build | executor agent, with the check after each try | a pushed branch and a pull request |
| Completion check | script | the label `pr-open` |
| Preflight | script | one `PREFLIGHT=` line: base branch, CI, body, lock |
| Evaluation | pr-eval agent, then a script | a `## PR Evaluation` comment: Approved or Flagged |
| Merge | script | a merged pull request, a closed issue |

### Authoring

An issue has five sections: Context, Scope, Acceptance, Affected areas and Notes. Acceptance holds numbered cases, each with Given, When and Expected. A case marked `(review)` has nothing to execute, such as a change to documentation; a reviewer confirms it instead. The full format is in [reference.md](reference.md#the-issue-format).

`ready` is your signature. It says that you have read the cases and that a change which meets them may merge.

### Intake

The run first checks who opened each issue. An opener without write access gets one refusal comment and the label `human`, and nothing they wrote is read. The run also leaves out, and lists with the reason:

- an issue with a label that holds it (see [Labels](#labels)) or one for the next major version
- a closed issue, or one that is already merged
- a body that does not follow the format, or that has no case

None of these changes a label.

### Waves

Issues that name the same file under Affected areas go into different waves, and an issue with `Blocked by #<number>` in its notes waits for that one. Priority labels decide who goes first. An issue whose blocker is open and not in the run is skipped.

After the acceptance stage the run compares the test files as well. If two issues of a wave write the same one, the one with the lower priority moves to the next wave and its tests are written again there.

### Acceptance

The acceptance agent sees the issue and the code, and writes a test for every case before anything is built. A script then runs those tests:

| Mode | Meaning |
|---|---|
| `fail-first` | The test fails now, for the reason the case gives. The change has to make it pass |
| `regression` | The behavior is there already. The test passes now and has to keep passing |
| `review` | Nothing to execute |
| `blocked` | The case cannot be made to fail for its reason. The issue is parked, because the case or the code is not what the issue says |

A case that expects something to be refused gets a test that tries it. A sentence that tells a person or a model not to do it is no refusal, neither for the test nor for the evaluation. If a sentence is all you want, write the case about the text and mark it `(review)`.

The commit is then **locked**: a comment on the issue records the content of every test file, and of the project's guard files. From here on no agent may change them. If every case passes already, no executor runs, and the pull request holds only the tests.

If the base branch changes a locked file while the issue is being built, the acceptance agent looks at the tests again and the lock is renewed.

### Build

One executor agent works in the issue's own worktree. When it stops, a hook runs the check: the lock, the issue's acceptance tests, and your fast local check if you have set one. A failure goes back to the same agent, a limited number of times. After that one fresh executor, on a stronger model, gets the failure report and continues on the same branch.

The whole test suite is CI's job. The check never runs it.

### Evaluation

The pr-eval agent did not write the change. It starts the app, tries each case, tries to break the change at least once, and reviews the code against the issue. It may repair small things itself, in at most three files and never in a locked one. A script then reads its report, checks it against the cases of the issue and of the lock, and posts the verdict. Problems that the agent confirmed on the base, and that the change neither made nor was asked to repair, are counted on the verdict as open points and do not stop the merge; a problem in what the change does is still remaining.

`Flagged` sends the evaluation to the fresh executor if that one has not been used yet. Otherwise the issue is parked.

### Merge

When every issue of the wave is approved or parked, the approved ones merge one after another. A pull request merges only if the lock holds, the verdict is Approved and comes from someone with write access, at least one CI check ran, and the last run of every check succeeded. A check that was skipped has not succeeded: make sure that the checks of a pull request all run. If the project has a browser surface and names its CI check, that check has to have succeeded too.

A branch that is behind is rebased first. A conflict goes to an executor, and the pull request is evaluated again.

## When something fails

Each failure has a fixed answer and a limit, so a run always ends.

| What happens | What the run does |
|---|---|
| An agent stops without a result | starts it once more on the fallback model, then parks |
| The check stays red | same executor, up to `PIPELINE_NEXT_CHECK_RETRY_MAX` tries; one fresh executor; then parks |
| CI is red on the pull request | an executor fixes it, at most `PIPELINE_CI_FIX_RETRY_BUDGET` times; then parks |
| An agent changed a locked file | parks |
| The base changed a locked file | the acceptance agent checks again, at most `PIPELINE_NEXT_LOCK_RECHECK_MAX` times; then parks |
| A conflict with the base | an executor resolves it, at most `PIPELINE_REBASE_FIX_MAX` times; then parks |
| The five-hour usage limit is near | pauses, and continues by itself |
| The weekly usage limit is near | ends with a summary and the command to continue |

**Parked** means: the label `block-failed`, one `## Parked` comment with the reason, and the pull request left open for you to read. Issues that depend on a parked one are skipped and stay `ready`. All others carry on. [operations.md](operations.md) lists the reasons and what to do about each.

## Labels

`/pipeline-next:init` creates these. The run changes labels only through its own scripts.

| Label | Meaning |
|---|---|
| `ready` | You accepted the cases. The next run may take the issue |
| `in-progress` | A run is working on it |
| `pr-open` | It has a finished pull request that waits for evaluation or merge |
| `merged` | Its pull request is merged |
| `block-failed` | Parked. Read the `## Parked` comment |
| `needs-repro` | A bug without a reproduction. Stays out of runs |
| `needs-consolidation` | Waits to be grouped with other issues. Stays out of runs |
| `excluded` | Stays out of runs |
| `later` | Deferred. Stays out of runs |
| `human` | Needs a person. Stays out of runs |
| `brainstorm` | A discussion, not a task. Stays out of runs |
| `priority/P0`, `priority/P1`, `priority/P2`, `priority/P3` | Highest to lowest. An issue without one counts as `priority/P3` |

An issue moves `ready` → `in-progress` → `pr-open` → `merged`, or to `block-failed` from any of the first three. You can rename `excluded`, `later`, `human` and `brainstorm`, see [reference.md](reference.md#labels).

An issue labelled `next` or `next-major-release` belongs to the branch for breaking changes. A run leaves it out.
