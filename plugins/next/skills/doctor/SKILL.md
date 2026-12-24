---
name: doctor
description: "Read-only check of a project's pipeline-next setup: config, settings the hooks read otherwise, browser tests, plugin conflict, CI, verify skill, REVIEW.md, Claude Code, git and gh versions, and overriding variables. Fixes nothing. Usage: /pipeline-next:doctor"
disable-model-invocation: false
allowed-tools: Bash, Read
---

# Pipeline Next Doctor

Run from the project:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/next-doctor.sh"
```

Relay each `CHECK:` line. Exit 1 means a check failed and a run cannot work here; warnings do not block. For each fail or warn, tell the owner the fix. Change nothing yourself.

- `config`: run `/pipeline-next:init`, set the named keys, or take out what ends the shell.
- `hook_config`: write each named setting as `KEY="value"` on one line of its own, once, without `export` and without a variable in the value. Only branches are shown with their values. A `\r` in a value is a Windows line end: save the file with Unix ones.
- `browser`: set `PIPELINE_NEXT_BROWSER_TEST_CMD` in `pipeline.config`.
- `plugins`: disable `pipeline` or `pipeline-next` for this project with `/plugin`; repair a settings file it names.
- `ci`: add CI that runs on pull requests to the base branch. If it could not be read, check `gh auth status` and the repository name.
- `verify_skill`: run the built-in `/verify` in the main checkout and commit the skill it records.
- `review_md`: add a `REVIEW.md` with the project's review rules.
- `claude_version`, `git_version`, `gh_version`: update Claude Code, git, or `gh`.
- `env_overrides`: unset the named variables, in the shell or in a settings file's `env`, then restart Claude Code.
