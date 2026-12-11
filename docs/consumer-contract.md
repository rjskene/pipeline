# Consumer-repo contract

What the pipeline expects of — and writes into — a consumer repository. This is
the human-readable contract; the machine-readable sources it describes live
under `shared/consumer-contract/` and are guarded single-source by
`tests/test-consumer-contract.sh`:

| File | What it is | Read by |
|------|------------|---------|
| `shared/consumer-contract/labels.psv` | canonical label table | `scripts/doctor.sh` (`LABEL_TABLE` loader; `--fix labels` seeding) |
| `shared/consumer-contract/issue-body.md` | standalone issue body template | byte-equal to the `/pipeline:create-issues` heredoc |
| `shared/consumer-contract/tracker-body.md` | tracker issue body template | byte-equal to the `/pipeline:create-issues` tracker heredoc |

Change the machine-readable file first; the guard test fails until every
consumer of it agrees.

## Branch model

- **Base branch** — `staging` by default (`PIPELINE_BASE_BRANCH`). All feature
  PRs target it; the orchestrator session runs on it.
- **Release branch** — `main`. release-please tracks it and cuts releases from it.
- **Feature branches** — `feature/<slug>` (also `fix/`, `chore/`, `docs/`,
  `refactor/`, `test/`, `perf/`, `ci/`, `build/`, `revert/`), one per issue,
  created by `/pipeline:execute-issue-plan` and merged back to the base via PR.
- **Next-integration branch** — `next` (`PIPELINE_NEXT_BRANCH`). An issue
  carrying the `next` label (`PIPELINE_NEXT_LABEL`) routes its PR onto it
  instead of the base branch.
- **Merge mode** — feature PRs and `staging → main` both merge with a merge
  commit, not squash, so per-PR history is preserved on the trunk.

## Worktree naming

Execution happens in git worktrees under `.claude/worktrees/`, one per issue:

```
.claude/worktrees/${PIPELINE_WORKTREE_PREFIX}-<issue>-<slug>
```

`PIPELINE_WORKTREE_PREFIX` defaults to `wt` (e.g. `.claude/worktrees/wt-1627-consumer-contract-shared-source`).

## Commit convention

Commits, PR titles and issue titles follow **Conventional Commits**
(`<type>(<scope>): <subject>`, e.g. `fix(doctor): …`, `feat(init): …`). Tracker
issues use `epic(<scope>): <feature> — tracker for #A, #B`; children share the
tracker's `<scope>`. Never write a bracketed CI-skip marker literally into a
commit message, PR title or body.

## Labels

Source: `shared/consumer-contract/labels.psv` (rows
`<key>|<default-name>|<color>|<description>`). `/pipeline:init` and
`/pipeline:doctor --fix labels` seed them; `/pipeline:doctor` audits them.

| Label | Role |
|-------|------|
| `plan-pending` | plan posted, awaiting review |
| `plan-reviewed` | plan evaluated |
| `plan-approved` | approved, ready for execution |
| `in-progress` | currently being implemented |
| `pr-open` | PR open, awaiting review |
| `merged` | PR merged, ready for cleanup |
| `tracker` | coordination issue rolling up children (excluded from the action queue) |
| `docs-only` | PATH A — documentation-only change |
| `multi-task` | PATH C — decomposed multi-task issue |
| `quick-fix` | PATH D — inline TDD quick fix |
| `needs-debug` | gates root-cause diagnosis before planning |
| `manual-merge` | suppress auto-merge; merge by hand |
| `excluded` | excluded from the pipeline (`PIPELINE_LABELS_EXCLUDED`) |
| `later` | deferred (`PIPELINE_LABELS_LATER`) |
| `human` | needs a human in the loop (`PIPELINE_LABELS_HUMAN`) |
| `brainstorm` | non-actionable discussion (`PIPELINE_LABELS_BRAINSTORM`) |
| `next` | routes work onto `PIPELINE_NEXT_BRANCH` |

Lifecycle flow: `(none) → plan-pending → plan-reviewed → plan-approved → in-progress → pr-open → merged`.

**Count: 17 rows, not always 17 names.** The canonical table has 17 rows, but
doctor counts resolved label *names*: a `|`-separated override such as
`PIPELINE_LABELS_EXCLUDED="excluded|evolve"` splits into two names, so that
configuration seeds and reports 18.

## Issue and tracker templates

- **Standalone issue** — `shared/consumer-contract/issue-body.md`:
  `## Context` / `## Scope` / `## Affected areas` / `## Notes`.
- **Tracker issue** — `shared/consumer-contract/tracker-body.md`:
  `## Context` / `## Rollout sequence` (checkbox list of children, ship order) /
  `## Out of scope` / `## Notes`. Filed with the `tracker` label; auto-closed by
  `/pipeline:status` housekeeping once every `## Rollout sequence` child is closed.

`/pipeline:create-issues` carries both templates inline (the model reads the
skill body); `tests/test-consumer-contract.sh` asserts they stay byte-equal to
the shared files.

## Body markers and dependency syntax

- `<!-- pipeline:path=D -->` — **authoritative** route to PATH D (quick-fix).
- `<!-- pipeline:path-hint=A|B|C -->` — **advisory** prior for `classify-issue`;
  `D` is never a hint.
- `needs-debug` label — gates root-cause diagnosis before planning.
- `blocked by #N` / `depends on #N` — wave ordering: the dependent issue runs in
  a later wave than `#N`.
- `## Rollout sequence` checklist + `tracker` label — tracker roll-up shape.

## Gitignore entries

- `pipeline.config` — host-specific; `/pipeline:init` phase 3 appends it.
- `.claude/worktrees/`, `.claude/scratch/`, `.claude/logs/` — the pipeline's
  runtime allow-list (worktree checkouts, ephemeral evidence, opt-in logs);
  recommended. `scripts/init.sh` currently appends only `pipeline.config`.

The pipeline writes nothing else under the consumer's `.claude/`.

## Minimal config keys

`pipeline.config` (repo root, gitignored) needs at minimum:

| Key | Meaning | Default |
|-----|---------|---------|
| `PIPELINE_REPO` | GitHub `owner/repo` | detected by `/pipeline:init` |
| `PIPELINE_BASE_BRANCH` | PR target branch | `staging` |
| `PIPELINE_WORKTREE_PREFIX` | worktree directory prefix | `wt` |

Every other knob has a read-site default; see `pipeline.config.example`.
