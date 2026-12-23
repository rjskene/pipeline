# Getting started on a greenfield project

This guide stands up claude-pipeline in a brand-new repository that never had the retired subtree installer. It is the greenfield counterpart to [migrating from a subtree install](migration-from-subtree.md): that guide retires a legacy `.claude-pipeline/` subtree install, this one bootstraps a fresh project from scratch.

This guide assumes the plugin is already installed (`/plugin install pipeline@claude-pipeline`). If it is not, install it first — see the README ["Install + first run"](../README.md#install--first-run) section.

## Bootstrap with `/pipeline:init`

From the root of your project, inside Claude Code:

```
/pipeline:init
```

`/pipeline:init` is the inverse of `migrate-from-subtree.sh` — migrate retires a legacy install, init creates a fresh one. It runs five phases:

1. **Preflight** — checks system dependencies (`gh`, `jq`, `bash` ≥4), printing the platform-appropriate install command if a hard dep is missing. It fails fast before writing any config.
2. **Config** — detects your repo and default branch (via `gh`), asks a small set of questions (base branch, test/typecheck/install commands, has-tests?, has-CI?), and writes `pipeline.config` with sane defaults for everything else. Projects without a test suite or CI get no-op defaults. It refuses to clobber an existing config without `--force` — except a `/pipeline-lite:init`-headed config, which is upgraded in place.
3. **Gitignore** — appends `pipeline.config` to `.gitignore` (it is host-specific; idempotent).
4. **Labels** — seeds the canonical GitHub labels.
5. **Doctor** — ends with a read-only `doctor` audit so init lands in a known state.

The labels, gitignore entries and minimal config keys init sets up are the [consumer-repo contract](consumer-contract.md).

After init reports `bootstrap complete`, run `/pipeline:status` (formerly `/pipeline:run`, retained as a deprecated alias) to start the workflow.

The execute and evaluate browser check needs a Playwright MCP server in your project's root `.mcp.json`; copying the pipeline repo's [`.mcp.json`](../.mcp.json) is enough, and its `--output-dir` puts the browser-check snapshots, console logs and screenshots in the gitignored `.claude/scratch/playwright/`.

### Staying current after a plugin update

After you `/plugin update` and `/reload-plugins`, the read-only doctor-on-update detector (`hooks/doctor-on-update.sh`) fires on your next prompt and directs the model to run the doctor reconcile for you — `/pipeline:doctor --fix config` (append any new `PIPELINE_*` knobs from `pipeline.config.example` into your host `pipeline.config`, never overwriting your values) plus `/pipeline:doctor --fix labels` (seed any new GitHub labels). It also names any new keys that still "need your value". Opt out with `PIPELINE_DOCTOR_ON_UPDATE_ENABLED="false"`. You can always run those two commands by hand. See [plugin-architecture.md](plugin-architecture.md) for the detector contract.

## Lite install

`pipeline-lite` is a second plugin in the same marketplace for repos that want the pipeline's conventions — base branch, labels, issue-body contract — without the automation: no hooks, no agents, and no full `pipeline.config` (only a minimal three-key one). Pick it when a human (or a plain Claude Code session) will do the work and you only want issues authored to the same contract the full pipeline consumes.

Install it from the same marketplace:

```
/plugin install pipeline-lite@claude-pipeline
```

It ships three skills:

- `/pipeline-lite:init` — sets up the repo contract: base branch, `.gitignore` entries, the canonical labels, a `CLAUDE.md` conventions block, and a minimal `pipeline.config` (`PIPELINE_REPO`, `PIPELINE_BASE_BRANCH`, `PIPELINE_WORKTREE_PREFIX`) under a `/pipeline-lite:init` header. `--check` reports drift instead.
- `/pipeline-lite:create-issues` — authors GitHub issues (and trackers) to the [consumer-repo contract](consumer-contract.md), so they are ready for the full pipeline later.
- `/pipeline-lite:status` — read-only status table: trackers with their open children, orphan issues, open PRs and trackers ready to close. `--table` renders the table only; `--label <l>` (repeatable, OR) scopes it. It never closes, pulls or writes.

**Upgrading to the full pipeline.** The two plugins are mutually exclusive by intent; install one or the other, never both long-term. To upgrade:

```
/plugin install pipeline@claude-pipeline
/pipeline:init
/plugin uninstall pipeline-lite@claude-pipeline
```

`/pipeline:init` upgrades a `/pipeline-lite:init`-headed config in place instead of refusing to clobber it.

## Next install

`pipeline-next` is a third plugin in the same marketplace. It runs issues to merge unattended, from acceptance cases that you accept beforehand, and needs CI on pull requests. Use it instead of `pipeline`, not beside it: enable one of the two in a project. Install, first run and every command are in its own documents, starting at [plugins/next/README.md](../plugins/next/README.md); coming from `pipeline`, read [plugins/next/docs/migrating.md](../plugins/next/docs/migrating.md).

## Manual `pipeline.config` fallback

If you prefer to write `pipeline.config` by hand instead of running `/pipeline:init`, follow the manual-configuration steps in the README ["Install + first run"](../README.md#install--first-run) section, which lists the config keys and points to `pipeline.config.example` for the full set of options.
