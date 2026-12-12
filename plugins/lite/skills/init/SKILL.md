---
name: init
description: Set a repo up to the pipeline consumer-repo contract without the pipeline automation — base branch, minimal pipeline.config, .gitignore entries, canonical labels and a CLAUDE.md conventions block. `--check` reports drift instead. Usage: /pipeline-lite:init [--base <branch>] [--prefix <p>] [--check]
disable-model-invocation: false
allowed-tools: Bash, Read
---

# Pipeline Lite Init

Make this repository match the pipeline consumer-repo contract
(`shared/consumer-contract.md`) so issues authored here can later be picked up
by the full pipeline. Lite installs no automation: it only sets the repo up.

Run from the project root. The script is non-interactive; pass flags for
anything other than the defaults:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/lite-init.sh"
```

Flags:

- `--base <branch>` — PR base branch (default: the existing `pipeline.config`
  value, else `staging`).
- `--prefix <p>` — worktree prefix (default: the existing `pipeline.config`
  value, else `wt`).
- `--check` — report drift from the contract; writes nothing.

## What setup does

One `LITE: <phase> status=<ok|created|skip|fail> detail=<msg>` line per phase:

1. **branches** — if the base branch is missing on GitHub, creates it from
   `main`'s head (`gh api POST git/refs`). Never force-pushes, deletes or moves
   a ref; `--base main` skips this phase. A missing `main` is a `fail`.
2. **config** — writes a minimal `pipeline.config` (`PIPELINE_REPO`,
   `PIPELINE_BASE_BRANCH`, `PIPELINE_WORKTREE_PREFIX`) under the
   `/pipeline-lite:init` header. An existing config is never overwritten; only
   missing keys of those three are appended.
3. **gitignore** — appends `pipeline.config`, `.claude/worktrees/`,
   `.claude/scratch/`, `.claude/logs/` (each once).
4. **labels** — upserts the canonical label table
   (`shared/consumer-contract/labels.psv`) with `gh label create --force`.
5. **claude_md** — adds the conventions block to `CLAUDE.md` between
   `<!-- pipeline-lite:conventions BEGIN -->` / `END` markers (creates the
   file if absent; a re-run refreshes the block, leaving the rest untouched).

Re-running is safe: a second run leaves `.gitignore`, `pipeline.config` and
`CLAUDE.md` byte-identical. A non-zero exit means a phase reported `fail`;
relay its `detail=` to the user.

## Drift check

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/lite-init.sh" --check
```

Prints `CHECK: <name> status=<pass|fail> detail=<msg>` for `base_branch`,
`release_branch`, `labels_exist`, `gitignore_entries`, `config_keys` and
`conventions_snippet`; exits 1 on any `fail`. Re-run setup to repair.

## Upgrading to the full pipeline

`/pipeline:init` treats a `/pipeline-lite:init`-headed `pipeline.config` as a
seed: it keeps the repo, base branch and prefix and upgrades the file in place
(no `--force` needed). Install `pipeline`, run `/pipeline:init`, then uninstall
`pipeline-lite` — the two plugins are mutually exclusive by intent (the
upgrade keys off the config header, not on which plugins are installed).
