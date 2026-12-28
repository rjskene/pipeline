# Release cadence (this repo only)

This repo uses a **two-branch model** with [release-please](https://github.com/googleapis/release-please): `staging` is the dev trunk where feature PRs land; `main` is the release branch that release-please tracks.

## How a release happens

A release runs in a `trunk` session holding a `release` lease ([dev-structure.md](dev-structure.md)).

1. Feature PRs merge to `staging` using Conventional Commits (`feat:`, `fix:`, `chore:`, etc.). CI runs on every push to `staging` and on PRs. CI does not run on a push to `main`: the promotion PR carries the checks, and the commit of the Release PR is checked, before either merges. A push to `main` that comes from no pull request runs no CI, and nothing on GitHub forbids such a push until the rulesets of [dev-structure.md](dev-structure.md) are applied.
2. When ready to release, open the promotion PR `staging` → `main` (`main` is `PIPELINE_RELEASE_BRANCH`; `enforce-base-branch.py` admits exactly this `--base <release> --head <base>` shape, #1379): `gh pr create --repo <owner/repo> --base main --head staging --title "chore: promote staging to main" --body "…"` — and merge-commit it (`gh pr merge --merge`) — fast-forward is acceptable when branches are linear, but merge-commits are the canonical path because they preserve per-PR conventional-commit history for release-please. The `enforce-base-branch.py` hook admits this one shape only when `--base` equals `PIPELINE_RELEASE_BRANCH` (default `main`) AND `--head` equals the configured `PIPELINE_BASE_BRANCH` (#1356); any other head, or an omitted `--head`, is still denied.
3. On every push to `main`, the `release-please` workflow (`.github/workflows/release-please.yml`) opens — or updates — a Release PR titled `chore(main): release X.Y.Z`. The Release PR bumps `version` in `.claude-plugin/plugin.json`, `plugins/lite/.claude-plugin/plugin.json` and `plugins/next/.claude-plugin/plugin.json`, and `metadata.version` and every `plugins[i].version` in `.claude-plugin/marketplace.json` (synced via `extra-files` in `release-please-config.json`; alignment guarded by `tests/test-plugin-versions-aligned.sh`), and appends to `CHANGELOG.md`. The job token opens the Release PR, so GitHub holds the `pull_request` run of CI for it until a person approves it, and a held run shows no check. The same workflow then starts CI on the release branch itself, once per commit. Those checks are on the commit and not on the Release PR: GitHub shows the checks of a dispatched run on no pull request.
4. Wait for the checks of the Release PR's commit, then merge-commit the PR with that commit named (`gh pr merge <n> --merge --match-head-commit <sha>`). `gh pr checks <n>` prints `no checks reported` for it, also when both checks have passed, so read the run of the commit. Read the commit only when the `release-please` run of the latest push to `main` has ended well: `gh api repos/<owner>/<repo>/commits/main --jq .sha` prints the commit of that push, `<head-of-main>`, and `gh run list --workflow release-please.yml --commit <head-of-main> --json status,conclusion --jq '.[0] | "\(.status) \(.conclusion)"'` prints `completed success` then. Until then the Release PR may still be at the commit it had before that push. After `completed failure` it is still there too: look at that run and re-run it before you read on. `gh pr view <n> --json headRefOid --jq .headRefOid` prints the commit, `<sha>` from here on; `gh run list --workflow ci.yml --event workflow_dispatch --commit <sha> --json databaseId --jq '.[0].databaseId'` names its run, and `gh run watch <run-id> --exit-status` waits for it and exits non-zero when it failed. `gh api repos/<owner>/<repo>/commits/<sha>/check-runs --jq '.check_runs[] | "\(.name) \(.conclusion)"'` then prints `guard success` and `tests success`. The merge names the commit because release-please moves the release branch when another push reaches `main`: GitHub then refuses the merge instead of merging a commit whose run you did not watch. Leave the held run alone: **Approve workflows to run** in the merge box would run CI a second time on the same commit; the held run ends as failed when the PR merges, and that says nothing about the release. If the commit has no such run after the `release-please` run on `main` has ended, look at that run first: when its last step failed, re-run it. When it ended well, approve the held run, or close and reopen the PR under your own login: either starts a `pull_request` run, and the checks of that run do show on the PR: wait for them with `gh pr checks <n> --watch`, and merge as above. release-please then creates the `vX.Y.Z` git tag and a corresponding GitHub Release automatically. With `PIPELINE_RELEASE_PR_AUTO_MERGE=true` (off by default) a campaign merges a Release PR whose own checks are all green (fullsend Step 7b reads the PR, not the commit). A Release PR that the job token opened shows none, so in this repository that setting merges nothing.

   **When the run is red,** do not merge. `gh run view <run-id> --log-failed` prints the log of the failed steps.
   - **A fault of the runner, or a test that fails for no reason in the files:** `gh run rerun <run-id> --failed` runs the failed jobs again on the same commit, and `gh run watch <run-id> --exit-status` waits for them. Do this once: a run that is red twice has a real cause. Nothing else checks that commit again, because the release workflow starts no run for a commit that has one.
   - **A real cause:** the fix lands on `staging` by a pull request, like any other change, and a second promotion PR (step 2) takes it to `main`, merged with a `fix:` subject so that release-please adds an entry and moves the Release PR to a new commit. The workflow starts CI on that commit, and this step starts again from its first sentence. The Release PR stays open all the while: do not close it, and push nothing to its branch, which release-please writes anew on a push to `main`. A Release PR that is still at the red commit after the second promotion is not merged. Then read the log of the `release-please` run of that push, which says whether it read the subject and added an entry, and report what it says to the lead.
   - **Who fixes it:** not the release session. It keeps its lease, reports the failed case to the lead, and goes on with step 2 when the fix is on `staging` ([dev-structure.md](dev-structure.md)).
5. Back-sync to staging happens automatically — the back-sync-release workflow (`.github/workflows/back-sync-release.yml`) merges the release commit onto staging (`--ff-only` when possible; `-X theirs` strategy-option when staging has overlapping work, so main wins on collisions — release-please's version-manifest bumps on main are strictly newer than staging for the files they touch) on every push to `main` matching `chore(main): release …`. On a true delete/modify conflict that `-X theirs` cannot resolve, it opens a draft PR `release-back-sync/<sha>` against staging for human resolution instead of failing the workflow. The push to `staging` uses the `BACK_SYNC_DEPLOY_KEY` deploy key once it is set (`dev/scripts/setup-back-sync-key.sh`); a rejected push fails the job.
6. **Reload the plugin** so subsequent dogfood sessions pick up the new code:
   ```
   /plugin uninstall pipeline@claude-pipeline
   /plugin install   pipeline@claude-pipeline
   ```
   (If installed via a local marketplace pointing at the working tree, no reload is needed — every edit is already live.)

**Wind-back lines.** Before promoting a breaking retool, cut `release/vX.Y` from the current `main` (`git branch release/v0.23 main && git push origin release/v0.23`) so a consumer who prefers the previous behavior has a stable ref to wind back to. These branches are never deleted by the promotion and never receive back-sync; `release/v0.23` is the line that precedes the 0.24 retool (#1457); `release/v0.24` precedes the 0.25 strong-model mass cut (#1494).

The previous five-step manual ritual (release branch, manual version bumps, hand-written tag, hand-written GitHub Release) is gone — release-please owns version bumps, tags, and the GitHub Release. Back-sync is now fully automated via the back-sync-release workflow; the merge to staging happens without human intervention on the clean path, and only true delete/modify conflicts open a draft fallback PR. The merge strategy is asymmetric between directions: `staging → main` uses `-X ours` (staging is strictly newer in that direction); `main → staging` uses `-X theirs` (main is strictly newer on every file the release commit touched). #205 fixed the regression where #200 had naively used `-X ours` for both directions.

### Version-bump policy

Pre-1.0, release-please uses two conservatism flags in `release-please-config.json`:

- `bump-minor-pre-major: true` — `feat!:` / `BREAKING CHANGE:` commits resolve to a minor bump (NOT major). Locks "no 1.0 cut until explicit graduation."
- `bump-patch-for-minor-pre-major: true` — `feat:` commits resolve to a patch bump (NOT minor). Locks "feat → patch only."

| Commit type | Bump |
|-------------|------|
| `fix:` | patch |
| `feat:` | patch |
| `feat!:` / `BREAKING CHANGE:` | minor |

### Promotion merge recipe

release-please types the `staging → main` promotion from the MERGE COMMIT's own
subject and footers (never from the body, never from the promoted range — see
"Release gotchas" below). Pick the merge command from the version you want:

| You want | Merge the promotion PR with |
|----------|-----------------------------|
| patch (`0.25.1 → 0.25.2`), any content | `gh pr merge N --merge --subject "feat: <summary> (#N)"` or `"fix(...): <summary> (#N)"` |
| minor (`0.25.x → 0.26.0`), breaking content | `gh pr merge N --merge --subject "feat!: <summary> (#N)"` |
| minor (`0.25.x → 0.26.0`), NON-breaking content | `gh pr merge N --merge --subject "feat: <summary> (#N)" --body "$(printf '<summary>\n\nRelease-As: 0.26.0')"` |
| exact version, any reason | same as above with the footer value set to that version |

Hard rules, each learned by a mis-cut:

- Never accept the default `Merge pull request #N from …` subject — it is unparseable
  and the whole commit (footer included) is dropped (0.25.1 first attempt, #1507).
- The subject type must be CHANGELOG-visible (`feat`, `fix`, `perf`, `revert`); a
  `chore:`/`docs:` subject produces empty notes and release-please skips.
- A plain `feat:` promotion is a PATCH bump pre-1.0 (`bump-patch-for-minor-pre-major`),
  so a minor needs either `feat!:` or the footer — #1525 shipped a ten-PR `feat:` as
  0.25.2 when 0.26.0 was intended.
- Check the release PR's title (`chore(main): release X.Y.Z`) BEFORE merging it; once the
  tag exists, re-cutting means deleting the tag and GitHub Release by hand.

Graduating to 1.0 (future, not now): set both flags to `false` and push to `main`. The first cut after the flip honors default semver (`feat!:` → 1.0.0). Single-PR change; no hand-cutting. Tag history is preserved — existing `-rc` tags stay as-is.

### Breaking changes

- Container-isolation opt-ins and the pre-spawn eval-classifier hook were removed in #514 (see that PR for the full list of retired `pipeline.config` knobs).

### Next-branch base routing (#1131)

Breaking-change / next-integration work does not target `staging` directly — it
routes onto a dedicated `next` integration branch so a breaking change can bake
against other next-work before it reaches the release trunk.

- **Label-driven routing.** An issue carrying the `next` label
  (`PIPELINE_NEXT_LABEL`, default `next`; the legacy alias `next-major-release`
  is also honored) has its feature PR base rewritten to `PIPELINE_NEXT_BRANCH`
  (default `next`, read-site `${VAR:-next}`) instead of `PIPELINE_BASE_BRANCH`.
  Both knobs are commented-defaulted in `pipeline.config.example` (lines 14–15)
  — nothing to seed; the read-site default owns them.
- **Next-aware auto-merge greenlight (#1151).** The `auto-merge-gate.sh` base
  check follows the label both ways: the PR of an issue with the `next` label (or
  the legacy alias) greenlights only against `next`, any other PR only against the
  base branch. `pr-eval-preflight.sh` checks the same before the evaluation.
  Labels that cannot be read in three tries block every PR, also an ordinary one:
  the preflight then holds its evaluation back, and the gate its merge
  (`block-labels-unread`), because the `manual-merge` label could be there too.
- **PR creation.** `execute-issue-plan` asks `pr_base_for_issue` in
  `auto-merge-gate.sh` for the base. The `enforce-base-branch.py` hook accepts
  `PIPELINE_NEXT_BRANCH` as well as the base branch, from any checkout. It does
  not read the issue's labels; the gate above checks the routing. A next branch
  named like `PIPELINE_RELEASE_BRANCH` is not accepted.
- **Doctor 100-char cap trim (#1149).** `doctor --fix labels` trims the `next`
  label's description to stay under GitHub's 100-character label-description cap
  when it seeds the canonical label set.
- **Doctor-on-update monotonicity gate (#1152/#1154).** Doctor's on-update config
  reconciliation guards against version downgrades / flip-flops with a `sort -V`
  monotonicity gate — a reconcile pass never rewrites a host to an older version
  than it already runs.

## Release gotchas

**A breaking promotion does not bump minor on its own.** release-please types a commit
from its own subject and footers. The promotion merge commit's default subject is
`Merge pull request #N from <owner>/staging`, so anything `feat!`-shaped in its body is
ignored, and the `feat!` commits inside the promoted range did not register either —
the 0.24.0 cut enumerated 162 entries and still found no breaking marker (on its own it
would have cut 0.23.27). Force the bump explicitly on every breaking promotion: merge with
`gh pr merge --merge --subject "feat!: <summary>"` so the merge commit itself carries the
marker. A release-please `Release-As` footer (value `X.Y.Z`) in the merge body forces an
exact version — but ONLY when the merge subject parses as a conventional commit; the
default `Merge pull request #N from …` subject fails the parser (`unexpected token ' '`)
and the whole commit, footer included, is dropped. Always pair the footer with
`--subject "<type>: …"`, and that type must be a CHANGELOG-visible one (`feat`, `fix`,
`perf`, `revert`): release-please skips with `No user facing commits found` whenever the
generated notes are empty, so a range holding only hidden types (`docs:`, `chore:`, the
unparseable default merge subject) cuts nothing even with the footer. A docs-only
promotion therefore merges as `--subject "fix(docs): <summary>"` — that alone bumps
patch; the footer is only needed to pin a specific version (the 0.25.1 cut hit exactly
this: default subject + footer → skipped).

**Retiring a manifest-registered hook — leave a fail-open stub for one release.**
Live sessions keep the hook registrations they loaded at start, so deleting a
registered script outright denies the matcher's tool calls in every session that
still holds the old manifest (see
[operational-notes.md §17](operational-notes.md#17-retiring-a-manifest-registered-hook-session-cached-hook-registrations)).
Retire in two steps: in the retiring release, remove the manifest entry and
replace the script with a stub that drains stdin and `exit 0`, with a comment
naming the retiring PR; delete the stub in the next release. While the stub
ships, a removal-invariant test that asserts the file is gone must instead assert
"unregistered + exits 0".

**GitHub Actions PR permission (first-run install).** release-please (and any
Action that opens PRs) fails with `GitHub Actions is not permitted to create or
approve pull requests` *after* it has already pushed the release branch — only
the final PR-create API call is blocked. Repos default to
`default_workflow_permissions=read`; an org policy can lock the repo-level
setting until the org flips its own. On a new org-owned repo, flip both
proactively before the first run, don't wait for the failure:

- Org: `https://github.com/organizations/<ORG>/settings/actions` → Workflow
  permissions → Read+write + allow PR creation (needs `admin:org`; UI is the only
  path without it).
- Repo: `gh api -X PUT repos/<ORG>/<REPO>/actions/permissions/workflow -F default_workflow_permissions=write -F can_approve_pull_request_reviews=true`

After enabling, `gh run rerun <ID>` — release-please skips the already-pushed
branch and just opens the PR.

**Tests that self-destruct on the first release.** release-please mutates
`CHANGELOG.md` and the `extra-files` version locations on every cut, so two test
anti-patterns are time bombs:

- **Grepping the repo as a "no references" guard.** A test that asserts "string X
  must not appear anywhere" will match release-please's own CHANGELOG entry
  containing the commit subject. Such tests MUST exclude `CHANGELOG.md`,
  `.claude/logs/`, and `.git/` from the grep.
- **Hard-coded version literals in equality assertions.** A version-sync test must
  assert the values match *each other* (manifest == `plugin.json` == `marketplace.json`),
  optionally with a semver-shape regex — never compare to a string literal like
  `0.2.0`, which goes red the moment release-please bumps it.

In plan-issue / evaluate-issue-plan, flag any new test that (a) greps the whole
repo without excluding generated paths, or (b) compares a version field to a
literal.

**Defaulted `PIPELINE_*` knobs ship a changed default automatically — no config
migration (#1052).** A knob with a read-site `${VAR:-default}` is COMMENTED in
`pipeline.config.example` and owned by its read-site default (the defaults-in-code
model — see `## Doctor` in `docs/plugin-architecture.md`). Changing such a
default ships via plugin upgrade and applies on the next run to any host that has not
explicitly overridden it — there is nothing to seed and no migration to run. Only
no-safe-default keys (`PIPELINE_REPO`, per-operator paths) are seeded by `--fix config`. The golden guard `tests/test-doctor-golden-seed-set.sh`
pins the seeded set so a newly-added uncommented-defaulted knob can't silently slip in.

## Migration & rollback

This repo flipped from squash to merge-commits on 2026-05-24 via #459. Baseline before-picture: `.claude/logs/issue-459-baseline.md` (gitignored; on the dogfood host).

- **Trigger.** release-please v4 emitted `Considered 1 commit` / `No user facing commits found` against v0.14.0 stable because the `staging → main` squash collapsed the staging branch's conventional commits into one non-conventional release subject on `main`. v0.14.1 and v0.14.2 reproduced the same single-line CHANGELOG (a lone `release:` / `Miscellaneous Chores` entry).
- **Why merge-commits fix it.** Under `gh pr merge --merge`, each feature PR's `feat:`/`fix:` commits remain reachable from `main` via the merge's second parent. release-please walks the commit graph through merge parents (via the GitHub GraphQL API — it does not read local git, so a `--repo-url file://<dir>` dry-run cannot reproduce this and is not a valid local verification; see `tests/test-release-please-changelog-fixture.sh`), so it enumerates one entry per merged feature PR — keyed on the merge-commit subject — in the projected CHANGELOG (see [granularity scope decision](#granularity-scope-decision-492)).
- **Verification.** The first stable release cut after #459 MUST produce a CHANGELOG section enumerating individual `feat:`/`fix:` entries. If that cut still produces a one-line `Miscellaneous Chores` / single `release:` entry, the hypothesis is invalid: apply the rollback below and reopen #459.
- **Rollback path.**
  1. Re-enable the merge methods at the repo level: `gh api -X PATCH repos/rjskene/pipeline -f allow_squash_merge=true -f allow_rebase_merge=true`.
  2. Revert the source-flip commits (Tasks 2, 3, 4, 4b of #459) with `git revert <sha>...`.
  3. Inverse-or-remove the regression guards `tests/test-release-merge-strategy.sh` and `tests/test-back-sync-trigger-pattern.sh`.

### Granularity scope decision (#492)

**Context.** An earlier release cut produced exactly one CHANGELOG entry for PR #484 even though that PR carried five conventional sub-commits. This is the intended behavior of the per-PR granularity contract, not a regression: the merge-commit subject is the source of truth, and PR #484's single merge-commit subject became the single CHANGELOG line.

**Why sub-commits collapse.** release-please's simple-mode projection walks `--first-parent` from the release tip. On that line a merged feature PR appears as ONE commit — its merge-commit subject — while the per-sub-commit conventional subjects live only on the merge's second parent (the full DAG), unreachable to a `--first-parent` walk. So a five-commit PR yields one CHANGELOG entry, keyed on the merge-commit subject. (This is the property characterized hermetically in `tests/test-release-please-changelog-fixture.sh`.)

**Observed at v0.24.0.** That cut enumerated 162 CHANGELOG entries for the promoted range,
sub-commits included (several PRs appear once per sub-commit plus once for the merge
subject), so the `--first-parent` collapse described above did not hold on this repo's
GraphQL-backed walk. The decision below stands as written — per-PR granularity is what the
pipeline is tuned for and nothing depends on sub-commits being hidden — but treat the
CHANGELOG as a superset, not a one-line-per-PR ledger, until #492 is reopened.

**Rejected alternatives** — each pays a real cost for sub-commit granularity the pipeline does not need (PATH B plans already emit single-purpose commits at the merge-commit-subject level; PATH C plans can be split into multiple PRs when sub-commit granularity matters):

- **`manifest mode`** — release-please does not support a per-PR config that explodes a merge commit into its sub-commits; the workaround would re-author commits post-merge and introduce a new failure mode.
- **`custom walker`** keyed on PR number — replaces the release-please projection entirely and forfeits the version-bump atomicity that `extra-files` provides.
- **`richer commit-message walker`** that follows all merge second-parents — not configurable in release-please v4 simple mode; adopting it would mean forking the action.

**Decision:** per-PR granularity is the contract; sub-commit granularity is **out of scope**.

**When the assumption breaks.** If a PATH C plan emits many distinct `feat:` sub-commits within a single PR and each deserves its own CHANGELOG line, the planning-time mitigation is to either split the work into multiple PRs (one CHANGELOG-worthy change per PR) or accept the parent merge-commit subject as the single enumerated entry. Do not reach for the rejected alternatives above without first reopening #492 and swapping the decision text here and the CLAUDE.md line-29 framing.
