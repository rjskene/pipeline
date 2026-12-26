# Claude Pipeline

## What This Is

Claude Pipeline is a **CI workflow for automating code updates** through GitHub issues. It manages the full lifecycle: issue creation, planning, plan review, execution, and PR evaluation.

Full process maps (lifecycle, label flow, dispatch model, paths A/B/C/D, wave plan) in docs/process-maps.md.

Label flow: `(none) → plan-pending → plan-reviewed → plan-approved → in-progress → pr-open → merged` (classify runs inline in `plan-issue`; `/pipeline:classify-issue` is standalone)

## Emergency lane

- **Hotfix** (`/pipeline:hotfix`) is the in-session emergency lane: bypasses lifecycle gates (no pipeline labels, no eval gates, no auto-merge). Distinct from PATH D — the user observes the test/fix loop live and merges manually. See `skills/hotfix/SKILL.md`.

## Branches

Consumer-repo contract (branch model, worktree naming, labels, issue templates, markers, minimal config): [docs/consumer-contract.md](docs/consumer-contract.md).

- **`staging`** (or whatever `PIPELINE_BASE_BRANCH` is set to in `pipeline.config`) — the base branch for all pipeline work. PRs target this branch. The run orchestrator (a `trunk` session holding the lease) runs here.
- **`main`** — the release branch. release-please tracks `main` and cuts releases from it.
- **`feature/*`** — feature branches created by `/pipeline:execute-issue-plan` in worktrees, one per issue. Merged back to the base branch via PR.
- **`next`** — the next-integration branch for breaking-change / next-major work. An issue carrying the `next` label (`PIPELINE_NEXT_LABEL`, default `next`; legacy alias `next-major-release` also honored) has its feature PR base routed onto `PIPELINE_NEXT_BRANCH` (default `next`) instead of `PIPELINE_BASE_BRANCH` (#1131); the auto-merge greenlight base check is next-branch-aware. See [docs/release-cadence.md](docs/release-cadence.md).
- **Dispatch model:** PATH A/B/D execute as an inline `Agent` in the orchestrator session. PATH C executes as **one inline execute `Agent` by default**, exactly like PATH B (#1486). The per-leaf fan-out sits behind `PIPELINE_PATH_C_FANOUT=true`: the orchestrator dispatches one orchestrator-owned `tdd-implementer` `Agent` per `target=<dir>` leaf, each in its OWN per-leaf worktree (`scripts/path-c-split-worktree.sh`), reassembled onto the feature branch by cherry-pick (#749/#891/#896). (Per #748 + the Path-2 cost decision — see [docs/cost-architecture.md](docs/cost-architecture.md).)
- **Campaign mode:** `/pipeline:fullsend --campaign` — or the equivalent standalone `/pipeline:campaign` (same machinery, neither deprecated) — partitions the approved slate into ordered per-path legs capped by `PIPELINE_CAMPAIGN_MAX_BC` (default 2, expensive B/C) / `PIPELINE_CAMPAIGN_MAX_AD` (default 5, cheap A/D), each leg run as a wave. The canonical leg-loop machinery lives once in `skills/fullsend/SKILL.md` `## Campaign mode`; `skills/campaign/SKILL.md` is a thin entry that defers to it. See [docs/process-maps.md](docs/process-maps.md).

Base-branch enforcement is defense-in-depth across three layers (eval-time gate, skill-level `--base`, PreToolUse hook). For the full release procedure and back-sync workflow, see [docs/release-cadence.md](docs/release-cadence.md).

Per #459, feature PR merges and `staging → main` merges both use merge-commits (not squash), so per-PR conventional-commit history is preserved on the trunk — release-please enumerates one entry per merged feature PR — between releases, that means each PR's merge-commit subject becomes a CHANGELOG line (the **per-PR granularity contract**); within a single PR the sub-commits are reachable on the full DAG but are not enumerated, because release-please walks --first-parent from the release tip. See [docs/release-cadence.md#granularity-scope-decision-492](docs/release-cadence.md#granularity-scope-decision-492). Trade-off: staging history is noisier (WIP/fixup commits land verbatim from feature branches); accepted because the pipeline's `tdd-implementer` produces clean conventional commits by construction.

## Install paths

- **Greenfield:** `/pipeline:init` bootstraps a fresh (non-subtree) project — five phases: preflight deps → config gen → `.gitignore` → label seed → doctor tail. Inverse of `migrate-from-subtree.sh`. See [docs/getting-started.md](docs/getting-started.md).
- **Legacy subtree:** existing `.claude-pipeline/` consumers run `scripts/migrate-from-subtree.sh` once, then install the plugin. See [docs/migration-from-subtree.md](docs/migration-from-subtree.md).
- **Dogfood:** local `file://` marketplace against the working tree (below).

## Dogfood install

Pipeline operators iterate against the repo working tree on `staging` instead of a cache copy of the published plugin. The local-marketplace install (`pipeline@claude-pipeline-local`) sets `${CLAUDE_PLUGIN_ROOT}` to the repo working tree directly, so `git pull` on staging = live skill updates. See [docs/dogfood-setup.md](docs/dogfood-setup.md) for the one-shot bootstrap, the SessionStart + manual auto-refresh layers, and the `dogfood-mode.sh` / `consumer-mode.sh` swap pair.

Consumers continue to install `pipeline@claude-pipeline` from the GitHub marketplace as before — the dogfood install is mutually exclusive with it and is dogfood-only by convention (the `SessionStart` hook lives in `.claude/settings.json`, not the published `.claude-plugin/plugin.json`).

## Namespace discipline

The pipeline writes **nothing** to the consumer project's `.claude/{skills,hooks,scripts,agents}/` or `.claude/settings.json`. All plugin assets live under the plugin install directory, `~/.claude/plugins/cache/<marketplace>/pipeline/<version>/` (read at runtime via `${CLAUDE_PLUGIN_ROOT}`).

**Runtime allow-list (consumer-owned, pipeline may read/write):**
- `.claude/logs/` — observability artifacts (tool-use, subagents, runs). Plugin writes here are opt-in via `PIPELINE_LOGS_ENABLED` (default `false`) — including the manifest-registered hook streams (`tool-use.log`, `subagents.log`) and forward cost capture (`agent-costs.jsonl`); the allow-list permission is unchanged, but the plugin's default behavior is now no-write.
- `.claude/worktrees/` — pipeline-managed worktree checkouts.
- `.claude/scratch/` — ephemeral evidence ingested from issue/comment attachments by `scripts/filter-trusted-comments.sh fetch-attachments <N>` (the hook-sanctioned wrapper around `fetch-issue-attachments.sh`; a direct call is denied by `enforce-comment-trust.py`) (slate-gated by `/pipeline:fullsend` step 1a or `/pipeline:plan-issue` step 3b; never run from worktrees), and Playwright MCP browser-check output (`.claude/scratch/playwright/`, set by `.mcp.json` `--output-dir`). Gitignored by default; auto-pruning is a follow-up.

Everything else under consumer `.claude/` is consumer-owned. CI enforces this via `scripts/check-no-consumer-claude-writes.sh` — adding any new source reference to `.claude/{skills,hooks,scripts,agents}/` or `.claude/settings.json` requires an explicit entry in `tests/no-consumer-claude-writes.allow` with a justification comment. Allow-list entries are the audit trail for legacy code waiting to be retired.

For plugin layout, `CLAUDE_PLUGIN_ROOT` resolution, and doctor states, see [docs/plugin-architecture.md](docs/plugin-architecture.md).

## Tracker lifecycle

Tracker issues (label: `tracker`) are coordination artifacts that roll up child issues under a `## Rollout sequence` checklist. The orchestrator excludes them from the action queue and never proposes them for plan/execute. `/pipeline:status` (formerly `/pipeline:run`, retained as a deprecated alias) housekeeping auto-closes any open issue labelled `tracker` whose `## Rollout sequence` children are all in state `CLOSED`, posting the comment `Auto-closed: all children merged.` and leaving the issue history preserved. This depends on the `tracker` label introduced by #31 — without that label the housekeeping pass has nothing to scan. The canonical shape is the `## Rollout sequence` checklist, but per #491 auto-close has a soft fallback: when that section is absent (or empty), it scans the body for `#NNN` mentions (suppressing fenced/inline code) and treats those as children — surfaced as `STATUS: all-closed-fallback` so the operator can audit which parser path closed the tracker. The fallback is scoped to `auto-close-trackers.sh` only; the shared `parse-tracker-children.sh` default mode is unchanged, so `render-status-table.sh` / `analyze-issues.sh` orphan classification does not broaden. Entrypoint: `scripts/auto-close-trackers.sh`. Contract / test substrate: `tests/test-auto-close-trackers.sh` and `tests/test-parse-tracker-children.sh`.

## PATH D callout

- When working in a worktree on a PATH D (`quick-fix`) issue, the issue-body marker takes precedence over the heuristic detection.
- PATH D runs the `tdd-implementer` discipline inline (no further subagent dispatch) and goes through `evaluate-issue-pr` like any other path.
- Authoritative spec lives in `skills/classify-issue/SKILL.md`, `skills/plan-issue/references/classification.md`, and `skills/execute-issue-plan/SKILL.md`.

## Agent topology (dogfood-only)

Work on this repo is split across a lead session and briefed subsessions; roles, rules, brief and report formats: [docs/dev-structure.md](docs/dev-structure.md). The main checkout is the live plugin: never edit it by hand, work in a worktree. Pipeline stage agents ignore this section.

## Design Principles

1. **Two lanes, one source of work each.** Issues are the unit of *pipeline* work: specs, brainstorm notes and design docs for it are transient — they get converted to issues and deleted. Session-built work is driven by an approved spec or plan under `docs/superpowers/`, without issues.
2. **Human gates matter.** Plan review and PR review are independent agents with their own context; a Revise that cannot be bound as amendments, a `block-*` verdict, or a permission denial holds for the operator instead of being routed around, and `--manual-merge` keeps the merge itself manual. The pipeline automates the work between human decisions, not the decisions themselves. In the session lane the human gate is the approval of the plan; merge is automatic after CI and an independent review.
3. **Procedures are inline.** Pipeline skills carry their own procedures — no external skill plugin is required at any stage.
4. **Isolation by default.** Execution happens in git worktrees. The main workspace stays clean.

## Observability (dogfood-only)

The tool-use, subagent logging and agent-cost-capture hooks ship in the published `pipeline@claude-pipeline` plugin manifest, opt-in via `PIPELINE_LOGS_ENABLED` (default `false`); this repo's `.claude/settings.json` does not register them. See [docs/observability.md](docs/observability.md) for the log streams and `PIPELINE_LOGS_ENABLED` gating.

Agent token cost + latency are captured to the gated `agent-costs.jsonl` log and surfaced by `/pipeline:tokenomics` (dogfood-only, #721) — per-bucket/stage/structure cost with B→D breakeven. See [docs/observability.md](docs/observability.md#agent-cost-capture--pipelinetokenomics) and the cost analysis in [docs/cost-architecture.md](docs/cost-architecture.md).

`.claude/logs/` retention is a dry-run-by-default pass, `scripts/prune-logs.sh`, wired into `/pipeline:status` housekeeping — see [docs/observability.md](docs/observability.md#log-retention-scriptsprune-logssh) for the `PIPELINE_LOGS_RETENTION_DAYS` knob, the keep-list, and the operator `--apply` form.

Operator playbook — boundary-hook gotchas, executor wedge recovery, hand-driving scripts, campaign/wave caps, and other durable operational lessons: [docs/operational-notes.md](docs/operational-notes.md).

## Configuration conventions

`pipeline.config` at the repo root is **gitignored** (`/pipeline.config` at line 8 of `.gitignore`) and **host-specific** — it contains per-operator paths (e.g., `PIPELINE_REPO` and local paths) that must not be tracked. Two consequences for contributors:

1. **Bugs that surface only in the live `pipeline.config` cannot ship in a PR.** There is no tracked file for the patch to land on. The fix-shape is (a) update `pipeline.config.example` if the same drift applies there, and/or (b) add a regression-guard test that scans both `pipeline.config.example` (always present) and the gitignored `pipeline.config` (dogfood-host-only) — see `tests/test-pipeline-config-parallel-runner.sh` as the reference shape.
2. **The live `pipeline.config` is changed on the operator's host by the operator or by the session that leads the work (the orchestrator, the lead), never by a dispatched agent or a subsession.** An agent that needs a change reports `CONFIG-NEED: <KEY>=<value> | <why>` to the session that started it; that session decides, makes the edit itself, to that key only, and names it as `CONFIG-EDIT: <KEY> | <why>`. When filing such a bug, call this out in the issue body so the operator applies the local edit alongside the regression-guard PR.

The bug-report template at `.github/ISSUE_TEMPLATE/bug_report.md` prefills this guidance.
