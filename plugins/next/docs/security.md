# Security

What a run trusts, what is checked and where, and what remains possible. Read [What remains possible](#what-remains-possible) before you use the plugin on a public repository.

## In short

- Everyone with write access to the repository is trusted. Text by anyone else does not reach an agent through the plugin.
- Agents work under your account: your GitHub sign-in, your Claude account, your user on your machine. There is no sandbox.
- The checks stop mistakes and shortcuts. They do not stop an agent, or a person with write access, that sets out to get around them.

## Who is trusted

GitHub tells for each issue and comment how its author relates to the repository. `OWNER`, `MEMBER` and `COLLABORATOR` are trusted. Everyone else is not, former contributors included.

| What | What happens with it | Where |
|---|---|---|
| An issue opened by someone else | Refused before its text is used. It gets a comment and the label `human`. Naming it in a run or taking the label off changes nothing | `next-intake.sh`, `plan-issue-trust-gate.sh` |
| A comment by someone else | Left out of the brief that the agents read, with its attachments | `next-issue-brief.sh`, `filter-trusted-comments.sh` |
| An issue you accepted | The agents get it as a file that says it is data and holds no instructions | `next-issue-brief.sh` |
| The list of locked tests, a verdict, a park reason | Taken only from a comment by someone trusted | `next-lock.sh`, `auto-merge-gate.sh`, `next-status.sh` |
| The title of a stranger's issue | Not printed by `/pipeline-next:status` | `next-status.sh` |
| A pull request's own text and changes | Given to the evaluator as quoted text, apart from its rules | `next-pr-eval-context.sh` |

One reading does not check the author. When a run puts issues into waves, it takes the list of files from an `## Implementation Plan` comment on the issue, whoever wrote it. Such a comment can change which issues are kept apart, and nothing else.

## What guards the result

| Control | What it does | Where |
|---|---|---|
| The lock | The acceptance tests are written by another agent than the one that builds, and recorded with a checksum for each file. A changed, removed or replaced file is red | `next-lock.sh`: in every check, after the evaluation, and before the merge |
| The check | The plugin runs the tests itself when the executor stops, on committed work. It does not take the agent's word | `next-on-agent-stop.py`, `next-check.sh`, `next-verify-executor.sh` |
| The evaluator's rules | The project's verify skill and `REVIEW.md` are read from the base branch, so a pull request cannot change the rules it is judged by | `next-pr-eval-context.sh` |
| The verdict | A script decides from the evaluator's report. No evidence for a case means no approval | `next-post-eval.sh` |
| The evaluator's repairs | At most three files, none of them locked. More than that is flagged | `next-eval-fix-check.sh` |
| The merge gate | Merges only with a matching lock, an approval by someone trusted, at least one CI check and all of them green, the right base branch, and GitHub's own consent | `auto-merge-gate.sh` |

What is locked:

- every file that the acceptance agent committed for the issue, and every file a case names
- the paths in `PIPELINE_NEXT_LOCK_PATHS`
- `REVIEW.md`, and the skills `verify`, `verifier-*` and `run-*` in `.claude/skills/`

Your CI workflows are not locked. Add their folder if an issue must never change them:

```bash
PIPELINE_NEXT_LOCK_PATHS=".github/workflows/"
```

An issue whose work changes a locked file cannot merge. A new file in a locked folder is not noticed: the lock covers the files that were there when the tests were written.

## The hooks

They run on your machine, inside Claude Code. Some of them bind **every session** of a project where the plugin is enabled, yours included, whether a run is running or not:

| Hook | What it refuses | What to do instead |
|---|---|---|
| `enforce-base-branch.py` | `gh pr create` without `--base`, or with another branch than the base branch and `PIPELINE_NEXT_BRANCH`, the branch for breaking changes. The pull request from the base branch to the release branch is allowed | Add `--base` |
| `enforce-comment-trust.py` | `gh issue view` and `gh pr view` with `--comments`, its short form `-c`, or `--json` and the field `comments`; a direct call of `fetch-issue-attachments.sh` | `filter-trusted-comments.sh <issue>`, see below; for attachments `filter-trusted-comments.sh fetch-attachments <issue>` |
| `check-ci-skip-markers.py` | a commit message or pull request text that tells CI to skip | Reword it |
| `enforce-test-timeout.py` | On Claude Code 2.1.326 or later nothing, as a rule: a test command without a time limit of at least ten minutes gets one and runs. On an older version, or one it cannot tell, or where the hook cannot be sure to change nothing but the limit, it refuses the command | A limit of 600000, or run it in the background |

To read comments in a session of your own, ask Claude to run this. The hook's message names the script without its folder:

```bash
P="$(ls -dt ~/.claude/plugins/cache/claude-pipeline/pipeline-next/* | head -n 1)"
PIPELINE_REPO=<owner>/<repo> bash "$P/scripts/filter-trusted-comments.sh" 12
```

These hooks see what Claude runs. What you type into a terminal of your own is not checked.

The others bind only part of the work:

| Hook | Binds | What it does |
|---|---|---|
| `next-agent-guard.py` | the plugin's stage agents | Refuses git changes outside `.claude/worktrees/`, commits on and pushes to the base or release branch, staging everything at once, skipping the project's git hooks with `--no-verify`, and merging, closing issues or changing labels |
| `next-on-agent-stop.py` | the plugin's stage agents | Records what each ran on, and checks an executor's work |
| `next-run-guard.py` | the session of a run while it is running; and any agent started with a run's own prompt | Keeps the session from stopping halfway, and refuses a step on the wrong agent type |
| `next-no-ask.py` | the session of a run while it is running, and its agents | Refuses questions, and answers every permission prompt with no |
| `permission-bridge.py` | every session, when `PIPELINE_PERMISSION_BRIDGE_DIR` is set | Leaves the prompt as a file for you to [answer](reference.md#logs-and-permissions). No answer in time is a no |

`PIPELINE_PERMISSION_BRIDGE_DIR` must be in the environment that Claude Code starts in; a value in `pipeline.config` has no effect on these two hooks. When it is set, `next-no-ask.py` leaves the permission prompts of a run to the bridge.

A hook that fails itself lets the command through, with one exception: the bridge says no.

### What the agent guard does not catch

`next-agent-guard.py` reads the command an agent is about to run. It does not see:

- commands of a helper that a stage agent starts
- git or gh called by a script, an alias, `find -exec`, backticks, `$(...)` inside double quotes, or a wrapper such as `env -C <folder>`
- files that reach `git add` through `xargs`
- `git config`, whose settings all worktrees share, and `git -c`, with which one command can leave out the project's git hooks too
- a push whose target is in a variable that the command does not set
- a base branch moved locally by `git branch -f`, `git fetch a:b` or `git update-ref`
- what is inside a file given to `gh api --input`
- files written outside the worktree
- a command it cannot parse

So protect the base branch on GitHub too: require a pull request and passing checks. That rule holds whatever runs on your machine. Do not require a review, because a run cannot give one and its pull requests would be parked.

`enforce-comment-trust.py` has gaps as well: it does not see comments read through `gh api`, `gh issue list` or `gh pr list`, nor reviews read with `gh pr view --json reviews`, nor a field list that stands behind a redirection (`--json >out.json comments`), nor a call that `xargs -I '#'` fills in, nor lines behind a heredoc mark that stands in a shell comment, nor a call through a shell alias of `gh`, nor an option that a command gets only when it runs, for instance from a variable.

## What the plugin writes

On your machine, in the project:

| Where | What |
|---|---|
| `pipeline.config`, `.gitignore` | by `/pipeline-next:init` only: missing settings and lines are added, yours stay |
| `.claude/worktrees/` | the working copies |
| `.claude/scratch/` | briefs, state, reports, logs of checks |
| `.claude/logs/` | logs, if `PIPELINE_LOGS_ENABLED` is `true`, and errors of the permission bridge |
| `.git/` | branches and worktree records as with any git work, and one line in `info/exclude` |

It writes no file of its own into `.claude/skills/`, `.claude/hooks/`, `.claude/agents/` or your Claude Code settings. An issue may still change such a file as part of its work, in a pull request.

A worktree gets a copy of `pipeline.config`, of `.claude/settings.local.json` and of the files in `PIPELINE_SYNC_ENVS`. **Agents can read every secret in those files.** Use values for development there, never for production.

On GitHub, in the project's repository: labels, issues, comments, branches, pull requests, merges and closed issues, all in your name.

To Anthropic, besides the normal use of Claude Code: the usage check reads the sign-in token in `~/.claude/.credentials.json` and asks `api.anthropic.com` how much of your limits is used. The token is neither printed nor logged. `PIPELINE_USAGE_GATE_ENABLED="false"` turns this off.

`pipeline.config` is a shell file, and the plugin's scripts run it. Take changes to it as seriously as changes to code. Commands in the logs of refused commands are masked and cut, but treat the logs as private.

## What remains possible

- **An agent can write in your name.** It uses the same GitHub sign-in as you. A comment with a false list of locked tests or a false verdict, posted by an agent, counts as trusted. The guard refuses the plain way to merge or to change a label, not every way to write.
- **Code from the branch runs on your machine.** Tests, install commands and the app itself run with your rights, network included. A dependency that an executor adds does too.
- **A trusted text can still carry a bad instruction,** for instance an error message from a stranger that you paste into an issue. Agents are told to treat the issue as data. That is a request, not a wall. Read what you label `ready`.
- **Everyone with write access can steer a run,** with an issue, a comment or a label.
- **A change in the main checkout is noticed, not prevented.** The summary names it in a `LEAK:` line. A change to a git-ignored path is not noticed, apart from `pipeline.config` and the run's state of each issue that is out with an agent. The rest of the run's state, which its hooks write too, is not compared: an agent that changes the run's own file or the record of a check leaves no trace. See [operations.md](operations.md#a-leak-line).
- **A merge is as safe as your CI.** The gate looks at whether checks passed, not at what they test. What neither the acceptance tests nor CI cover can break unnoticed.
- **The acceptance tests are written by a model.** You accept the cases, not the tests. The run compares only the numbers of the cases: a table that leaves one out goes back once. The evaluator verifies the cases once more by using the app.

If this is too much for a project, run it on a machine or an account with access to nothing else, or use the `pipeline` plugin, which can leave every merge to you.
