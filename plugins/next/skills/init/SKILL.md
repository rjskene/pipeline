---
name: init
description: "Set this project up for pipeline-next. Asks the owner a few questions, then records the settings, base branch, ignore entries and labels. Usage: /pipeline-next:init"
allowed-tools: Bash, Read, AskUserQuestion
---

# Pipeline Next Init

Work in the project's main checkout, with the owner present.

1. Read the project's CI workflows and package files, and any `pipeline.config`, so that you can suggest answers. A setting already in the file keeps its value; do not ask about it.

2. Ask the owner. Leave out the flag for "none" or the default.

   | Question | Flag |
   |---|---|
   | Base branch for pull requests (default `staging`) | `--base` |
   | Command that installs dependencies in a new worktree | `--install-cmd` |
   | Test command | `--test-cmd` |
   | Is there a browser surface? | `--browser-surface true` or `false` |
   | If so: the browser suite's command | `--browser-test-cmd` |
   | If so: the CI check that runs that suite | `--browser-ci-check` |
   | Acceptance command | `--acceptance-cmd` |
   | Guard files to lock, separated by spaces: the check script, test runner configuration | `--lock-paths` |

   The acceptance command defaults to the test command. It runs once for each file, with the file after it; `{files}` marks another place, and a check then puts all files there in one run. Have the owner confirm that the command runs only the files given, not the whole suite.

   If there is a browser surface but no suite, pass `--browser-surface true` alone. Doctor then fails until there is one: suggest an ordinary issue that adds it, after which the owner runs init again with the command.

3. Run the script with the answers, each value in single quotes:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/next-init.sh" --base '<branch>' ...
   ```

   Relay its `NEXT:` lines, with any `kept` value and any `fail`. To change a kept value, the owner edits `pipeline.config`.

4. Run the audit and relay its `CHECK:` lines:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/next-doctor.sh"
   ```

5. End by telling the owner to run the built-in `/verify` once in the main checkout and to commit the skill it records, `.claude/skills/verify/SKILL.md`. Do not run it yourself.
