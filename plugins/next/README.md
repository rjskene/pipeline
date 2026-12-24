# pipeline-next

A Claude Code plugin that takes GitHub issues from accepted to merged without anyone at the keyboard.

You decide what counts as done before a run starts: every issue carries acceptance cases that you have read and accepted. The run turns those cases into tests, locks them, and has one agent build the change until they pass. CI and one independent evaluator then check the pull request. If everything is green it merges; if not, the issue is parked with a reason and the rest of the run carries on.

## When to choose it

It suits a project that:

- is on GitHub, with **CI that runs on pull requests**. Without it a run refuses to start.
- has a test command that can run single files.
- is worked on by someone who can say, issue by issue, what an outsider should see when it is done.

It asks nothing during a run and merges by itself. If you want to approve each plan or press the merge button, use the `pipeline` plugin from the same marketplace instead. Enable only one of the two in a project.

## What you need

- Claude Code (the doctor warns when yours is too old), `git` 2.38 or newer, `gh` 2.73 or newer signed in with write access, `jq` and `python3`.
- A repository on GitHub with CI on pull requests to the base branch.

## Install

In Claude Code, in your project:

```
/plugin marketplace add rjskene/pipeline
/plugin install pipeline-next@claude-pipeline
```

If the `pipeline` plugin is enabled for this project, disable it in `/plugin` first. See [docs/migrating.md](docs/migrating.md).

## First run

1. `/pipeline-next:init`. Answer its questions. It writes `pipeline.config`, creates the base branch and the labels if they are missing, and runs the doctor.
2. Run the built-in `/verify` once in the main checkout and commit the skill it records. The evaluator uses it to start your app.
3. `/pipeline-next:doctor` until no check says `fail`.
4. `/pipeline-next:create-issues`. Describe a small change, read the cases it proposes, accept them. The issue gets the label `ready`.
5. `/pipeline-next:run`. Leave the session open. It ends with a summary of what merged and what was parked, and why.

## Commands

| Command | What it does | You are needed |
|---|---|---|
| `/pipeline-next:init` | Sets the project up. Safe to run again: it changes no setting you have | yes |
| `/pipeline-next:doctor` | Checks the setup and names what to fix. Changes nothing | no |
| `/pipeline-next:create-issues [topic]` | Turns a discussion into issues with acceptance cases. Changes nothing in the project | yes |
| `/pipeline-next:repro <issue or description>` | Reproduces a bug in the running app and turns it into a case | yes |
| `/pipeline-next:consolidate [issues...]` | Groups issues labelled `needs-consolidation` into one | yes |
| `/pipeline-next:run [issues...] [--campaign] [--resume]` | Takes issues from `ready` to merged | no |
| `/pipeline-next:status` | Shows the models in use, the runs, and the open issues by stage. Changes nothing | no |

Without numbers, `run` takes every open issue labelled `ready`. With numbers it takes those, also a parked one, which starts over. `--campaign` cuts a long list into smaller legs. `--resume` takes over issues that an earlier run left in progress.

## More

- [docs/lifecycle.md](docs/lifecycle.md): what happens to an issue, stage by stage, and every label
- [docs/reference.md](docs/reference.md): every setting, the issue format, models, hooks
- [docs/operations.md](docs/operations.md): running it, reading the summary, getting an issue out of a park
- [docs/security.md](docs/security.md): what is trusted, what is guarded, and what is not
- [docs/migrating.md](docs/migrating.md): coming from the `pipeline` plugin
