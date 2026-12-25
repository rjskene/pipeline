# Plugin architecture

Pipeline assets live outside the consumer project. The plugin installs to `~/.claude/plugins/claude-pipeline/` (referenced at runtime as `${CLAUDE_PLUGIN_ROOT}`). Hooks, scripts, and the `tdd-implementer` subagent are registered from the plugin manifest; skills auto-discover from `${CLAUDE_PLUGIN_ROOT}/skills/<name>/SKILL.md` and the manifest does not enumerate them. The consumer project's `.claude/` stays clean.

**PreToolUse guard-hook deny contract:** a guard hook must exit **2** on its BLOCKED path (message on stderr) — Claude Code treats any other non-zero exit as a non-blocking error and runs the tool anyway (#1294).

## Consumer-required rendered scripts

Post-#215/#223, plugin skills invoke worktree/dispatch helpers as `bash ${CLAUDE_PLUGIN_ROOT}/scripts/<name>.sh` directly; the consumer `.claude/scripts/` mirror has been retired. The doctor's legacy `.template-branch` probe (formerly retained for subtree consumers) has since been removed from `doctor.sh`.

## Consumer config

The consumer project owns exactly one pipeline file: `pipeline.config` at the project root. The plugin reads it via `${CLAUDE_PLUGIN_ROOT}/scripts/...` shims at runtime — there is no install-time template rendering anymore, and skill files reference `$PIPELINE_*` as runtime shell variables sourced from `pipeline.config` at session start (per each skill's `## Boot` section).

## Slash command namespacing

All slash commands are namespaced under `pipeline:` (`/pipeline:plan-issue`, `/pipeline:status`, …). Unprefixed command names like `plan-issue` are intentionally not registered so the plugin coexists with other plugins that might claim those names.

## Greenfield install (`/pipeline:init`)

`/pipeline:init` is the first-class bootstrap for a brand-new project that never had the subtree — the inverse of `migrate-from-subtree.sh`. Where migrate *retires* a legacy install, init *stands up* a fresh one. Entrypoint: `scripts/init.sh`; skill: `skills/init/SKILL.md`. It composes existing primitives rather than reimplementing them: label seeding delegates to `doctor.sh --fix labels` and the closing audit is the read-only `doctor.sh`. Its five phases are preflight (one `PREFLIGHT: <dep> status=<pass|fail|warn>` line per dep; `gh`/`jq`/`bash` fail-fast before any config write, `tmux` and the Windows-jq-on-bash-PATH probe warn), config generation (`PIPELINE_REPO` from `gh repo view --json nameWithOwner`, `PIPELINE_BASE_BRANCH` from `defaultBranchRef`, no-op `true`/empty defaults for projects without tests/CI, `--force` to overwrite), `.gitignore` append (idempotent), label seeding, and the doctor tail. The doctor itself remains read-only for everything except `--fix labels`; init is the write-path bootstrap that doctor was never meant to be.

## Three-plugin layout (pipeline, pipeline-lite, pipeline-next)

The `claude-pipeline` marketplace (`.claude-plugin/marketplace.json`) publishes three plugins:

- `pipeline` — `source: ./`, the full plugin described in this doc (skills, hooks, agents, `pipeline.config`).
- `pipeline-lite` — `source: ./plugins/lite`, skills only: no `hooks`, no `agents`, and no full `pipeline.config` (`/pipeline-lite:init` writes only `PIPELINE_REPO`, `PIPELINE_BASE_BRANCH` and `PIPELINE_WORKTREE_PREFIX`). It carries `/pipeline-lite:init`, `/pipeline-lite:create-issues` and the read-only `/pipeline-lite:status` table for repos that want the conventions without the automation.
- `pipeline-next` — `source: ./plugins/next`, an unattended pipeline with its own skills, agents, hooks and scripts. Its documents are in [plugins/next/](../plugins/next/README.md); nothing about how it behaves is documented here.

**Assembled, not symlinked.** Lite reuses canonical sources (the consumer contract under `shared/consumer-contract*`, `scripts/lib/repo-contract-setup.sh`, the create-issues procedure, and the status scripts: `render-status-table.sh` with its tracker parser, the label filter, the PR feeds and `auto-close-trackers.sh` in report mode). Symlinks do not survive the plugin cache copy, so `scripts/build-lite-plugin.sh` copies or renders those sources into `plugins/lite/` from its `ASSEMBLY` list and records every generated path in the `plugins/lite/.assembled` ledger; hand-written files (the lite `plugin.json`, hand-authored skills) are never touched. CI runs `scripts/build-lite-plugin.sh --check` as a freshness guard: edit the canonical source, re-run the build, commit both. `pipeline-next` is assembled the same way: `scripts/build-next-plugin.sh` copies the scripts and hooks it shares with `pipeline` into `plugins/next/`, unchanged, and its `--check` guards them. A shared script is edited at the root, never in `plugins/next/`.

**Mutually exclusive by intent.** Enable one of the three in a project. The upgrade path from lite is install `pipeline`, run `/pipeline:init` (which upgrades a lite-headed config in place), then uninstall `pipeline-lite`; see [getting-started.md](getting-started.md).

**One shared version.** All three plugins ship from this repo at the same version. release-please's single `"."` package bumps `.claude-plugin/plugin.json`, `plugins/lite/.claude-plugin/plugin.json`, `plugins/next/.claude-plugin/plugin.json`, and the marketplace `metadata.version` plus every `plugins[i].version` via `extra-files` in `release-please-config.json`. `tests/test-plugin-versions-aligned.sh` asserts all of these are equal, that `plugins[1]` is `pipeline-lite` and `plugins[2]` is `pipeline-next` (the indexes the jsonpaths rely on), and that every marketplace plugin index is wired — a reorder or another plugin without wiring fails loudly.

## Legacy install

Legacy install (`install.sh`, the `.claude-pipeline/` subtree, and the subtree-drift tooling) has been retired. Existing subtree consumers run `scripts/migrate-from-subtree.sh` once and then install the plugin.

## Observability hooks are opt-in

`log-tool-use.sh`, `log_subagent.py` and `capture_agent_cost.py` are registered in the published manifest (#1616) and gated by `PIPELINE_LOGS_ENABLED` (default `false`): each hook exits before writing anything unless the flag resolves to exactly `true` (process env, else `pipeline.config`). This repo's `.claude/settings.json` no longer registers them. See [observability.md](observability.md).

## Headless ask block

`hooks/enforce-headless-no-ask.py` (PreToolUse, matcher `AskUserQuestion`, #1722) denies (exit 2) the ask-user tool while `PIPELINE_HEADLESS` is true (env first, then `pipeline.config`): nobody can answer, so the session applies the headless contract's named default instead. Fail-open on a malformed event. The stage agents' tool lists already leave the tool out, so the hook matters for the orchestrator session.

## Test-run timeout guard

`hooks/enforce-test-timeout.py` (PreToolUse, matcher `Bash`, #1661) guards a Bash call that runs tests without the Bash tool parameter `timeout: 600000`. On Claude Code 2.1.326 or later, which it reads from `AI_AGENT` and which is known to keep a hook's change to a call, it sets the limit and the call runs. On an older version, or when `AI_AGENT` is missing or has another shape, it denies the call (exit 2). It also denies where the call it hands back could differ in more than the limit: when Python read stdin in another encoding than UTF-8 (Windows, an 8-bit locale), or a value holds half a surrogate pair or a number beyond 2^53. A deny rejects the whole call, so nothing in it ran, not even a file write before the test. A test run backgrounded with a bare `&` and stdout sent to a file (`>`, `>>`, `>|` or `&>`, target quoted or not), followed only by `echo`/`printf`/`true`/`:`, is exempt because the call returns at once (#1708); a test inside a `$(...)` or backtick substitution is never exempt. Without that parameter the harness auto-backgrounds the call at 120s, and the agent narrates a wait instead of reading the exit code.

- **Trigger shapes** (matched on argument structure via `hooks/command_mask.py`, never raw text): a segment headed by `run-test-suite.sh` or a `tests/test*.sh` path; a `bash`/`sh` segment whose first non-flag operand is one of those; a segment headed by `$PIPELINE_TEST_CMD`; a segment starting with the configured `PIPELINE_TEST_CMD` words (env var, else `pipeline.config`). `bash -c` / `eval` operands are recursed, and `$(...)` and backtick bodies are scanned, including inside double quotes (#1764); `cat`/`grep`/`git add` on a test file, single-quoted strings, literal text in double quotes and quoted-delimiter heredoc bodies not fed to a shell never match.
- **Floor:** `timeout >= 600000` (the documented contract value and the harness max). A shell `timeout 600` wrapper does not count; the tool parameter is still required.
- **Exempt:** `run_in_background: true`. The failure mode is the silent 120s auto-background, not deliberate backgrounding.
- **Fail-open:** an unreadable or malformed event, an unparseable command, a non-numeric `timeout`, or any exception exits 0.
- **Not load-bearing:** it is an advisory nudge, so it is not in `LOAD_BEARING_HOOKS`.
- Live sessions pick it up only after a restart: hook registrations are session-cached (see [operational-notes.md §17](operational-notes.md#17-retiring-a-manifest-registered-hook-session-cached-hook-registrations)).

## Bash subshells & CLAUDE_PLUGIN_ROOT resolution

`CLAUDE_PLUGIN_ROOT` is not guaranteed to be exported into the Bash tool's subshell — Claude Code does not consistently propagate it. Every consumer-facing skill sources `scripts/_resolve-plugin-root.sh` in its `## Boot` block, which (when the env var is empty) picks the highest-version directory under `~/.claude/plugins/cache/claude-pipeline/pipeline/` and exports it.

Doctor's `claude_plugin_root` check surfaces the resolution state across four cases:

- `pass` — env pre-set + valid dir.
- `pass` — env empty, self-resolved from the plugin cache.
- `warn` — env set but path missing/invalid (likely a stale config).
- `fail` — env empty and no plugin cache exists.

### Boot-block resolver pattern

Every consumer-facing `SKILL.md` opens with a `## Boot` block that pairs a `pipeline.config` source with a `_resolve-plugin-root.sh` source. The canonical form is:

```bash
source "$(pwd)/pipeline.config" 2>/dev/null || source ./pipeline.config
_cpr_dir="${CLAUDE_PLUGIN_ROOT:+${CLAUDE_PLUGIN_ROOT}/}"
PIPELINE_PLUGIN_ROOT_PIN="${PIPELINE_PLUGIN_ROOT_PIN:-}"
# Optional pin: leave empty, or set to the absolute dir holding skills/; a pre-set CLAUDE_PLUGIN_ROOT wins over the pin.
_cpr_dir="${_cpr_dir:-$([ "${PIPELINE_USE_LOCAL_PLUGIN:-}" = true ] && git rev-parse --show-toplevel 2>/dev/null | sed 's|$|/|')}"
_cpr_dir="${_cpr_dir:-$(ls -d ${HOME}/.claude/plugins/cache/claude-pipeline-local/pipeline/*/ 2>/dev/null | sort -V | tail -1)}"
_cpr_dir="${_cpr_dir:-$(ls -d ${HOME}/.claude/plugins/cache/claude-pipeline/pipeline/*/ 2>/dev/null | sort -V | tail -1)}"
source "${_cpr_dir}scripts/_resolve-plugin-root.sh" 2>&1 || true
```

The snippet locates the resolver via a var-independent cache-glob anchor rather than the old chicken-and-egg `${CLAUDE_PLUGIN_ROOT:-.}/scripts/...` form — which silently no-op'd when `CLAUDE_PLUGIN_ROOT` was unset because it collapsed to a non-existent `./scripts/...` in the consumer cwd (#810). It globs the dogfood `claude-pipeline-local` cache FIRST and falls back to the published `claude-pipeline` cache (#878), so on a dogfood host the very first resolver sourced is the live one, not a stale published copy; consumer hosts have no local cache and the published glob fires. The glob only LOCATES the resolver; sourcing it then re-derives the authoritative root (dogfood `claude-pipeline-local` tiebreak, active-project mode, highest-semver scan), so consumers and dogfood operators converge on the same root as before. When `PIPELINE_USE_LOCAL_PLUGIN=true`, the snippet anchors on the current checkout's `git rev-parse --show-toplevel` first, so a `--plugin-dir` session with no plugin cache still finds the resolver; the knob defaults false, so consumer installs are unchanged.

`PIPELINE_PLUGIN_ROOT_PIN` can keep an agent on the plugin version whose `SKILL.md` it is following (#1679). The fence defaults it to empty (`${PIPELINE_PLUGIN_ROOT_PIN:-}`), so a value pre-set in the env or `pipeline.config` survives. Set it to the absolute dir holding `skills/` to pin. Unset, no pin applies; the fence runs correctly as-is. The resolver honors the pin only when `<pin>/scripts/_resolve-plugin-root.sh` exists, so an empty value or a typo falls through to today's behavior; when the pin sits in the published cache below its highest version, it prints `NOTE: plugin root pinned to <v>; newer cached version <v'> present` to stderr, which the fence's `2>&1` routes to the agent's stdout. Resolution order: `PIPELINE_USE_LOCAL_PLUGIN` > pre-set `CLAUDE_PLUGIN_ROOT` > pin > dogfood local-marketplace tie-break > active-project > highest cached.

Why every skill needs it: `CLAUDE_PLUGIN_ROOT` only lives for the Bash tool's subshell. Each subsequent Bash tool call spawns a fresh subshell with no inherited env — so the orchestrator's session-start export does not propagate. Without the in-skill resolver, `bash "${CLAUDE_PLUGIN_ROOT}/scripts/foo.sh"` collapses to `bash "/scripts/foo.sh"` or `bash "./scripts/foo.sh"`, 404'ing the plugin helper. The resolver is idempotent: a no-op when `CLAUDE_PLUGIN_ROOT` is already a valid path.

Two contract tests enforce this invariant:

- `tests/test-skills-source-resolver.sh` — line-positional: every consumer-facing `SKILL.md` MUST source the resolver in its first 30 lines.
- `tests/test-skill-bash-blocks-self-resolve.sh` — usage-anchored: every `SKILL.md` that invokes a plugin script via `bash ${CLAUDE_PLUGIN_ROOT}/...` or `python3 ${CLAUDE_PLUGIN_ROOT}/...` anywhere in its body MUST also have the Boot resolver. Catches the regression where a skill adds a new plugin-script invocation but forgets the Boot block.

Adding a new consumer-facing skill? Copy the canonical snippet verbatim from `skills/create-issues/SKILL.md` into your `## Boot` block, then add the new skill to the `SKILLS` arrays in both tests. A third test, `tests/test-skill-boot-snippet-anchor.sh`, pins the cache-glob anchor shape (no chicken-and-egg `${CLAUDE_PLUGIN_ROOT:-.}` form) across all `SKILL.md` Boot blocks.

### CLAUDE_PLUGIN_ROOT staleness — three distinct failure modes

A `CLAUDE_PLUGIN_ROOT` pointing at a stale/orphaned cache version (e.g. an old
`.../cache/claude-pipeline/pipeline/0.9.0` instead of the live dogfood
`claude-pipeline-local/...`) has two unrelated causes — diagnose before "fixing":

- **Inherited launch-time export (the common case).** The value is bound once at
  process launch; a stale value is usually an export that existed in the
  environment when `claude` started, NOT `claude` resolving wrong. A same-shell
  `/exit`+restart can keep re-inheriting it. **Disambiguate with the fresh-shell
  test:** open a brand-new shell → `echo $CLAUDE_PLUGIN_ROOT` (confirm empty) →
  launch `claude` → check again inside. Empty/correct ⇒ inherited-export (already
  fixed by the new launch; the current session stays stale until it dies — move
  work to the fresh session). Still stale ⇒ THEN it is a real resolver/install
  bug. tmux is a red herring unless the var shows in `tmux show-environment [-g]`.

- **Audits that grep `$CLAUDE_PLUGIN_ROOT/...` read the stale copy.** For drift
  audits (e.g. `doctor.sh` LABEL_TABLE, `skills/*/SKILL.md`, `tests/`), read the
  **repo-rooted** copy (`${PIPELINE_PROJECT_ROOT}/<file>` — the working tree),
  NOT `${CLAUDE_PLUGIN_ROOT}/<file>`. `_resolve-plugin-root.sh` has resolved to a
  much older cached version mid-audit, producing false "N rows missing" findings.
  The `${CLAUDE_PLUGIN_ROOT}` path IS correct for *runtime script invocation*
  (the harness resolves it), but for human reading / drift detection, prefer the
  repo tree.

- **Worktree-subagent `projectPath` miss (#878).** Distinct from the two above:
  this is the resolver picking the stale *published* cache because the
  default-mode dogfood tie-break missed. Execute/eval subagents `cd` into a
  worktree (`<root>/.claude/worktrees/wt-<N>-<slug>`), but the local-marketplace
  install's `projectPath` is the MAIN repo, so a raw worktree `$PWD` never
  matched → fall-through to the highest published cache version (silently running
  pre-merge code in every worktree subagent). `_resolve-plugin-root.sh` now
  normalizes `$PWD` up to the enclosing main-repo root (path-strip at
  `/.claude/worktrees/`, `git rev-parse --git-common-dir` fallback) before
  matching `projectPath`, and exports the matched entry's `projectPath` (the live
  working tree) rather than its `installPath` (a stale cache copy on this host,
  NOT the symlink earlier docs claimed). Regression guard:
  `tests/test-resolve-plugin-root-local-marketplace.sh` (Cases 6–7). Consumer
  hosts have no `claude-pipeline-local` install and fall through unaffected.

### Known limit: a dogfood campaign runs the plugin it started with

On a dogfood host the plugin root is the main checkout. A campaign advances the
base by fetch only (#1214) and never moves that checkout, so:

- A fix that the campaign itself merges is not run by that campaign.
- A gate can answer one way from the plugin root and another way from a worktree
  that holds the fix.

This is accepted (#1248). What to do:

- When the two disagree, trust the copy in the worktree, and say so in the report.
- Pull between campaigns, never while one runs.
- `/pipeline:doctor` names the gap as `dogfood_base_behind`: a warning when the
  checkout is behind `origin/<base>` as last fetched.

Consumer installs are not touched by this: their plugin root is an installed
version, not a checkout.

## Doctor

`/pipeline:doctor` is a non-mutating validator consumers run after install. It audits `pipeline.config`, `gh` auth, plugin registration, the pipeline-stage labels on the GitHub repo, residual subtree artifacts, and the base branch's local presence + remote tracking — emitting structured `CHECK: <name> status=<pass|fail|warn> detail=<msg>` lines and a final summary table. Non-zero exit signals any `fail`. The `--fix labels` flag seeds the canonical pipeline labels via `gh label create --force` (idempotent upsert) and honors `PIPELINE_LABELS_*` overrides. The `--fix config` flag (#1038) is the envvar-reconcile write path: it appends every `PIPELINE_*` key present in `pipeline.config.example` but absent from the host `pipeline.config`, at the example default value — a key-level, append-missing merge that NEVER overwrites an existing host value (`PIPELINE_REPO` and per-operator paths are sacred) and preserves host comments/ordering. Keys with no safe default (empty, `owner/repo`, `/path/...`) are surfaced as "added — needs your value" rather than silently running empty. Command keys (names ending in `_CMD`, e.g. `PIPELINE_TYPECHECK_CMD`) are appended commented and reported as "added (commented) — enable if applicable", and a commented host line counts as present, so neither is re-added on the next run. Stale host keys (uncommented, with no example entry and no read site in the plugin tree) are commented out in place with a `# doctor: removed in <vNEW> — no reader` annotation and reported under `envvars stale (commented out):`; the read-only audit flags them as the `stale_config_knobs` warn. It accepts optional `vOLD vNEW` positional args so the change report can name the version delta. Entrypoint: `scripts/doctor.sh`. Skill: `skills/doctor/SKILL.md`.

**`--fix config` argument order.** The doctor-on-update detector passes the diffed plugin versions as `vOLD vNEW` in `(older, newer)` order: `vOLD` is the previous (older) marker version and `vNEW` the current (newer) resolved version. Its `sort -V` monotonicity gate (#1152) invokes `--fix config` only on a genuine upgrade (`cur` strictly newer than the cached marker); a downgrade or cache flip-flop (`cur` older than the marker, e.g. two coexisting plugin installs where the loader resolves the older one) is a silent no-op that invokes nothing, so the args can never arrive reversed.

**Defaults-in-code / config = overrides-only (#1052).** The reconcile follows a defaults-in-code model, mirroring Claude Code itself: Claude Code writes nothing to `settings.json` on install or upgrade — defaults live in the binary and apply whenever a key is absent. The same here: a `PIPELINE_*` knob with a read-site `${VAR:-default}` (or colon-less `${VAR-default}`) is COMMENTED in `pipeline.config.example` — a documentation default the read site owns, not a required live key — so the reconcile skips it and the host stays clean. Seeding such a knob at its current default would PIN that value: when a future plugin version flips the default, a host carrying the explicit seeded line silently keeps the old value, while a non-overriding host follows the new read-site default. Seeding therefore defeats central default evolution — the exact property the defaults-in-code model preserves. Only no-safe-default required keys (`PIPELINE_REPO`, per-operator paths) stay uncommented and are seeded. The golden guard `tests/test-doctor-golden-seed-set.sh` is the forcing function: it pins the seeded key set against the real example, so any newly-added uncommented-defaulted knob turns the test red and forces the author to comment it (or consciously extend the golden list).

## Doctor-on-update detector (#1038)

`hooks/doctor-on-update.sh` is a thin, READ-ONLY detector that closes the "I forgot to re-run `/pipeline:doctor` after a plugin update" gap. It is registered on **two** events in the published manifest (the first `UserPromptSubmit`/`SessionStart` entries the plugin ships):

- **`UserPromptSubmit` (primary, no lag).** Claude Code has **no plugin-lifecycle hook** — `/plugin install|update` and `/reload-plugins` emit no event. `UserPromptSubmit` fires on the operator's very next message, same session, immediately after `/reload-plugins`, so a version-diff check here has zero lag.
- **`SessionStart` (backstop).** Catches fresh sessions (`startup`/`resume`/`clear`/`compact`). On its own it lags by one session and misses the in-session reload workflow, hence it is only a backstop.

On every invocation the detector string-compares the resolved plugin version (`${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`) against a cached marker:

- **Unchanged → cheap silent no-op.** Pure string compare; NO network, no `gh`, no doctor, no marker rewrite. (`UserPromptSubmit` fires on EVERY prompt, so the hot path must be ultra-cheap.)
- **Changed → inject + cache.** Emits stdout-JSON with `hookSpecificOutput.additionalContext` (a model-facing directive to run `/pipeline:doctor --fix config` + `--fix labels` and relay the change report), then writes the new version to the marker so it fires ONCE per update. There is **no** `systemMessage` banner (#1047): Claude Code does NOT render a top-level `systemMessage` to the operator for `UserPromptSubmit`/`SessionStart` hooks — for those two events all hook stdout (including `systemMessage`) goes to the **model's context only**, never the terminal. The operator-facing surface is therefore the **model relay** of the `additionalContext` directive on the next prompt, not a hook banner; the directive instructs the model to lead that relay with a recognizable `🔄 plugin updated v<from> → v<to>` header line — the closest thing to a banner the platform allows. A visible at-update-time prompt is not achievable until Claude Code ships a plugin-update hook event.

The detector is a **detector, not a mutator**: the only things it writes are the version marker `.claude/logs/.doctor-on-update-version` and, on the upgrade path, the hook-set marker `.claude/logs/.doctor-on-update-hooks` (both under the `.claude/logs/` runtime allow-list — already gitignored, and outside the `check-no-consumer-claude-writes.sh` forbidden regex). All GitHub/config mutation stays inside the visible, gated `/pipeline:doctor` run. It **fails open everywhere** (mirrors `dev/hooks/dogfood-refresh.sh`): `set -uo pipefail` and `exit 0` on every error mode (missing `jq` — falls back to a `sed` version extractor; corrupt `plugin.json`; unset `CLAUDE_PLUGIN_ROOT`; unwritable marker dir). It must NEVER block a prompt or a session.

**Hook-set change notice.** Live sessions keep the hook registrations they loaded at start, so a release that adds, removes or renames a manifest hook leaves other open sessions on the old set — and a removed script denies their tool calls. On the upgrade path only, the detector reads the manifest's sorted, unique hook `command` strings with `jq` and compares them with `.claude/logs/.doctor-on-update-hooks`. When a recorded set exists and differs, the directive also asks the model to relay `hook set changed — restart any other live sessions`. The marker is then rewritten to the current set. No recorded set means no notice (the first upgrade only seeds the marker). When `jq` is absent or cannot parse the manifest, the step is skipped and the marker left untouched. The downgrade and unchanged paths never read or write it. Fail-open like the rest of the hook.

**Opt-out:** `PIPELINE_DOCTOR_ON_UPDATE_ENABLED` (default `true`, single-sourced at the read site via `${VAR:-true}`). Set `false` to disable the injection.

**Bootstrapping caveat:** the detector helps on every update *after* it ships, not the update that introduces it — a newly-registered hook only activates *after* the reload that installs it.
