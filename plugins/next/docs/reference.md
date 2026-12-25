# Reference

## Settings

Settings live in `pipeline.config` in the project's main checkout, as shell assignments between `set -a` and `set +a`. The file is ignored by git: it belongs to one machine. `/pipeline-next:init` writes it. To change a setting, edit the file; the next script call reads it. A `PIPELINE_*` variable in the environment wins over the file, so do not export one in your shell profile. Nothing warns you about one; `env | grep ^PIPELINE_` shows them.

### Project

| Setting | Default | Meaning |
|---|---|---|
| `PIPELINE_REPO` | set by init | `owner/repo` on GitHub |
| `PIPELINE_BASE_BRANCH` | `staging`, set by init | the branch that pull requests go into |
| `PIPELINE_RELEASE_BRANCH` | `main` | the release branch; stage agents may not commit to it either |
| `PIPELINE_INSTALL_CMD` | empty | installs dependencies in a new worktree, in at most eight minutes |
| `PIPELINE_SEED_CMD` | empty | prepares a database in a new worktree |
| `PIPELINE_SYNC_ENVS`, `PIPELINE_SYNC_VENVS` | empty | files to copy, and virtual environments to link, into a new worktree; separated by spaces |
| `PIPELINE_WORKTREE_PREFIX` | `wt` | worktrees are `.claude/worktrees/<prefix>-<issue>-<name>` |
| `PIPELINE_TEST_CMD` | empty | the test command |

### Checks and the lock

| Setting | Default | Meaning |
|---|---|---|
| `PIPELINE_NEXT_ACCEPTANCE_CMD` | empty: `PIPELINE_TEST_CMD` | runs only the issue's acceptance tests, once for each file, with the file after it. `{files}` in the command marks another place for the file, and a check then runs it once with all files there. Before the change is built, the run still tries each file alone |
| `PIPELINE_NEXT_CHECK_CMD` | empty | a fast local check, such as a linter, that runs after the acceptance tests pass. Never put the whole suite here |
| `PIPELINE_NEXT_CHECK_RETRY_MAX` | `3` | how many checks one executor gets |
| `PIPELINE_NEXT_CHECK_TIMEOUT_SECS` | `600` | the time limit of one check, in seconds. When the run checks a branch again itself, it takes at most 480 |
| `PIPELINE_NEXT_LOCK_PATHS` | empty | more files or folders to lock, separated by spaces: your check script, the test runner's configuration |
| `PIPELINE_NEXT_LOCK_RECHECK_MAX` | `2` | how often the acceptance agent may check an issue's tests again after the base branch changed them |

These commands are read from the main checkout, never from a worktree, so an agent cannot change what it is checked with. `REVIEW.md` and the project's `verify`, `verifier-*` and `run-*` skills are always locked.

### Browser

| Setting | Default | Meaning |
|---|---|---|
| `PIPELINE_NEXT_BROWSER_SURFACE` | `false` | `true` when the project has a user interface in a browser |
| `PIPELINE_NEXT_BROWSER_TEST_CMD` | empty | runs the browser suite. Required with a browser surface: without it the doctor fails |
| `PIPELINE_NEXT_BROWSER_CI_CHECK` | empty | the name of the CI check that runs the browser suite. When set, a merge needs that check to succeed |

### Models

Each role has a model and an effort. A model is `haiku`, `sonnet`, `opus` or `fable`, or a full model id. An effort is `low`, `medium`, `high` or `xhigh`.

An agent gets only the family of a full id, because the tool that starts agents takes no full id. Which version of the family that is, your version of Claude Code decides: `opus` is Opus 5.5 on 2.1.353 and Opus 5.6 from 2.1.354. To fix a version, set `ANTHROPIC_DEFAULT_OPUS_MODEL` to its full id in the environment you start the session from; the other families have a variable of the same form. That holds for the session and for its agents.

| Role | Does | Settings | Default |
|---|---|---|---|
| Author | writes and groups issues with you | `PIPELINE_NEXT_AUTHOR_MODEL`, `PIPELINE_NEXT_AUTHOR_EFFORT` | fable, high |
| Repro | reproduces a bug | `PIPELINE_NEXT_REPRO_MODEL`, `PIPELINE_NEXT_REPRO_EFFORT` | opus, high |
| Orchestrator | the session you start the run in | `PIPELINE_NEXT_ORCHESTRATOR_MODEL`, `PIPELINE_NEXT_ORCHESTRATOR_EFFORT` | opus, medium |
| Acceptance | writes the acceptance tests | `PIPELINE_NEXT_ACCEPTANCE_MODEL`, `PIPELINE_NEXT_ACCEPTANCE_EFFORT` | fable, high |
| Executor | builds the change | `PIPELINE_NEXT_EXECUTOR_MODEL`, `PIPELINE_NEXT_EXECUTOR_EFFORT` | opus, high |
| Fresh executor | takes over when the first one does not get there | `PIPELINE_NEXT_EXECUTOR_RETRY_MODEL`, `PIPELINE_NEXT_EXECUTOR_RETRY_EFFORT` | fable, high |
| Evaluator | reviews and verifies the pull request | `PIPELINE_NEXT_PR_EVAL_MODEL`, `PIPELINE_NEXT_PR_EVAL_EFFORT` | fable, high |
| Search | read-only searches inside a stage | `PIPELINE_NEXT_SEARCH_MODEL`, `PIPELINE_NEXT_SEARCH_EFFORT` | haiku, low |

The plugin cannot set the model of a session that you opened. The author and orchestrator rows are what it expects: set them yourself with `/model`. A run that can read a different model or effort in its own session says so in one line and goes on.

| Setting | Default | Meaning |
|---|---|---|
| `PIPELINE_NEXT_KEYWORD_FALLBACK` | `true` | an issue about security goes to the fallback model, for each role whose default is fable: that model can decline such work |
| `PIPELINE_NEXT_KEYWORD_FALLBACK_MODEL` | `opus` | the fallback model; also used when an agent stopped without a result |
| `PIPELINE_NEXT_KEYWORD_FALLBACK_EFFORT` | `xhigh` | its effort |
| `PIPELINE_NEXT_GATE_FLOOR` | `true` | the evaluator should not run on a lower model than the executors. A default is raised to theirs; a setting of yours is left alone and flagged |

What you set for a role wins over every rule here. `/pipeline-next:status` prints the table that results, with `*` on what you set and a flag where your setting breaks the floor.

### Waves and legs

| Setting | Default | Meaning |
|---|---|---|
| `PIPELINE_OPTIMISTIC_EXECUTE` | `false` | `true` lets issues that name the same file run in one wave; conflicts are then settled at the merge |
| `PIPELINE_CAMPAIGN_MAX_BC` | `2` | with `--campaign`, the most issues in one leg |
| `PIPELINE_CAMPAIGN_MAX_AD` | `5` | the same for issues with one of the `pipeline` plugin's labels `docs-only` or `quick-fix`. This plugin does not use them, so all its issues count for the setting above |

### CI and merging

| Setting | Default | Meaning |
|---|---|---|
| `PIPELINE_CI_FIX_RETRY_BUDGET` | `2` | how many times an executor may repair red CI on one issue |
| `PIPELINE_CI_FIX_LOG_LINES` | `200` | how much of a failed job's log that executor gets |
| `PIPELINE_REBASE_FIX_MAX` | `3` | how many times an executor may resolve a conflict on one pull request |
| `PIPELINE_CI_REGISTER_WAIT_SECS`, `PIPELINE_CI_REGISTER_POLL_SECS` | `90`, `5` | how long to wait for the first check of a new commit to appear, and how often to look |
| `PIPELINE_MERGEABILITY_POLL_MAX`, `PIPELINE_MERGEABILITY_POLL_SECS` | `12`, `5` | how often, and how far apart, to ask again while GitHub has no answer yet |
| `PIPELINE_MERGE_RETRY_MAX` | `3` | how often to try a merge again that GitHub refused because the branch was out of date |
| `PIPELINE_MERGE_LOOP_CI_WAIT_SECS` | `300` | the longest single wait for CI on a pull request, in seconds. A run uses at most three quarters of the time that its merge call has, which is 300 |
| `PIPELINE_MERGE_LOOP_CI_RERUN` | `1` | how often to start failed CI jobs again before calling them red |
| `PIPELINE_MERGE_LOOP_DEFER_MAX` | `3` | how often to come back to a pull request whose state does not settle |
| `PIPELINE_MERGE_LOOP_WALL_SECS` | `540`, of which a run uses at most 400 | the longest one merge call may take, in seconds. Only a value below 400 changes anything; it also shortens the wait for CI |
| `PIPELINE_HELPER_PARALLEL` | `4` | how many GitHub reads run at the same time |

### Usage limits

| Setting | Default | Meaning |
|---|---|---|
| `PIPELINE_USAGE_GATE_ENABLED` | `true` | watch the account's usage limits before each wave |
| `PIPELINE_USAGE_GATE_THRESHOLD_PCT` | `85` | the percentage at which a run pauses (five-hour limit) or ends (weekly limit) |
| `PIPELINE_USAGE_GATE_FIVE_HOUR_ENABLED` | `true` | `false` ignores the five-hour limit |
| `PIPELINE_USAGE_GATE_SEVEN_DAY_ENABLED` | `true` | `false` ignores the weekly limit |

### Logs and permissions

| Setting | Default | Meaning |
|---|---|---|
| `PIPELINE_LOGS_ENABLED` | `false` | `true` writes logs under `.claude/logs/`, a hook's denials among them |
| `PIPELINE_PERMISSION_BRIDGE_DIR` | empty | a folder in which permission prompts of an unattended session wait for your answer: next to the prompt's `<id>.json`, write a file `<id>.answer` with `allow` or `deny` on its first line. Set it in the environment that Claude Code starts in: a value in `pipeline.config` has no effect |
| `PIPELINE_PERMISSION_BRIDGE_TIMEOUT` | `840` | how many seconds such a prompt waits before it is denied; 840 is also the most |

### Labels

| Setting | Default |
|---|---|
| `PIPELINE_LABELS_EXCLUDED` | `excluded` |
| `PIPELINE_LABELS_LATER` | `later` |
| `PIPELINE_LABELS_HUMAN` | `human` |
| `PIPELINE_LABELS_BRAINSTORM` | `brainstorm` |
| `PIPELINE_NEXT_LABEL` | `next`: an issue for the branch for breaking changes. Runs leave it out |
| `PIPELINE_NEXT_BRANCH` | `next`: that branch |

The four `PIPELINE_LABELS_` settings take one or more names separated by `|`. Put no blank beside a bar: it would count as part of the name. Run `/pipeline-next:init` again after a change to one of them: it creates the labels. An issue that the run refuses because a stranger opened it gets the first name in `PIPELINE_LABELS_HUMAN`. `PIPELINE_NEXT_LABEL` and `PIPELINE_NEXT_BRANCH` take one name each: the merge gate compares the whole value with a label's or a branch's name, so a list never matches. `init` does not create that label; create it yourself. What each label means is in [lifecycle.md](lifecycle.md#labels).

## The issue format

`/pipeline-next:create-issues` writes it and both it and the run check it. By hand, start from [the template](../contract/issue-body.md):

```markdown
## Context
The export drops the header row, so spreadsheets show the first customer as a title.

## Scope
- The CSV export of the customer list

## Acceptance

### A1: The header is there
- **Given:** a customer list with two customers
- **When:** the list is exported as CSV
- **Expected:** the first line is `name,email`, followed by two lines of data

### A2 (review): The help page mentions the header
- **Given:** the help page about exports
- **When:** its section on CSV is read
- **Expected:** it says that the first line holds the column names

## Affected areas
- src/export/csv.py
- docs/export.md

## Notes
- Blocked by #41
```

- All five sections are there, once each. Write "None." where there is nothing to say.
- Cases count A1, A2, A3 without a gap, each with Given, When and Expected. Each has its own `### A1: ...` heading in Acceptance, at the start of the line; the run looks nowhere else. Leave cases out of HTML comments: the run would count them, so such a body is refused.
- `(review)` only where nothing can be executed.
- Affected areas has one file per line, with its full path from the project's root, and no heading, link, line number or sentence. A short note may follow after a space. A line from which the run would not read every file name is refused; the template says what to watch for. Issues that name the same path are kept apart, so name no file that will not change. If the issue has a comment `## Implementation Plan` from the `pipeline` plugin, the files listed there are used instead.
- `Blocked by #<number>` in the notes makes the run build that issue first.

## The run

| Part | What it does |
|---|---|
| `/pipeline-next:run` | takes every open issue labelled `ready` |
| `/pipeline-next:run 12 15` | takes these; `#12 #15` works too, and a word that is neither a number nor a flag starts nothing. They need not have the label `ready`, but whatever else keeps an issue out still does. A parked one starts over: its pull request is closed and its branch deleted |
| `--campaign` | cuts the list into legs of at most `PIPELINE_CAMPAIGN_MAX_BC` issues, 2 by default, and finishes one before the next |
| `--resume` | continues a run that is paused or stalled, or whose session is gone, and takes over issues that are `in-progress` or `pr-open` |

## Agents

| Agent | Started by | May change | Tools |
|---|---|---|---|
| `acceptance` | the run | test files, before the lock | Bash, Read, Edit, Write, Grep, Glob |
| `executor` | the run | everything in its worktree but locked files | the same, and Agent for its searches |
| `pr-eval` | the run | at most three files that are not locked | all of the session's |
| `repro` | `/pipeline-next:repro` | nothing in the project | all of the session's |

An agent reads the description of every tool it has with each of its answers. So the two that need few have a list, without the Skill tool and without MCP tools. `pr-eval` and `repro` have none: they use the running app, perhaps through an MCP server of your project, and a list can name such a server only by its own name, which the plugin does not know.

## Hooks

The plugin registers these. Which of them bind your own session is in [security.md](security.md).

| Hook | When | What it does |
|---|---|---|
| `enforce-base-branch.py` | a Bash command | a pull request goes to the base branch or to `PIPELINE_NEXT_BRANCH` |
| `enforce-comment-trust.py` | a Bash command | issue comments are read only through the filter that drops strangers' comments |
| `check-ci-skip-markers.py` | a Bash command | stops a commit message that would make CI skip |
| `enforce-test-timeout.py` | a Bash command | a test run gets a long enough time limit |
| `next-agent-guard.py` | a Bash command | keeps a stage agent in its worktree, and off the base branch, labels and merges |
| `next-run-guard.py` | an agent is started; the session stops | the right agent type for each step; a run does not stop halfway |
| `next-no-ask.py` | a question or a permission prompt | nobody is asked while a run is running |
| `permission-bridge.py` | a permission prompt | hands it to you through `PIPELINE_PERMISSION_BRIDGE_DIR`, when that is set |
| `next-on-agent-stop.py` | an agent stops | records what it ran on; runs the check for an executor |
