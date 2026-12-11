## Pipeline conventions

This repo follows the pipeline consumer-repo contract (set up by `/pipeline-lite:init`).

- **Work goes through issues.** Every change starts as a GitHub issue; specs and design notes are turned into issues, not kept as standalone docs.
- **Branch model.** Feature PRs target the base branch (`PIPELINE_BASE_BRANCH` in `pipeline.config`, default `staging`); `main` is the release branch. One `feature/<slug>` branch per issue (also `fix/`, `chore/`, `docs/`, `refactor/`, `test/`), merged back to the base via PR with a merge commit.
- **Worktrees.** Work on an issue happens in a git worktree at `.claude/worktrees/<prefix>-<N>-<slug>` (`<prefix>` = `PIPELINE_WORKTREE_PREFIX`, default `wt`; `<N>` = issue number), never in the main checkout.
- **Conventional Commits.** Commit messages, PR titles and issue titles use `<type>(<scope>): <subject>` (e.g. `feat(api): …`, `fix(ui): …`).
- **Labels.** Issues carry the canonical pipeline labels (`plan-pending` → `plan-reviewed` → `plan-approved` → `in-progress` → `pr-open` → `merged`, plus `tracker`, `docs-only`, `multi-task`, `quick-fix`).
