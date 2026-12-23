# Coming from the `pipeline` plugin

How to move a project from `pipeline` to `pipeline-next`, and back. Both are in the same marketplace and read the same `pipeline.config`.

## What is different

| | `pipeline` | `pipeline-next` |
|---|---|---|
| What you approve | a plan or a pull request, if you want to | the acceptance cases, before the run |
| What an issue needs | a description | [acceptance cases](reference.md#the-issue-format) and the label `ready` |
| Between issue and code | a plan, reviewed by an agent | tests made from the cases, then locked |
| Paths A, B, C and D | yes | one way for every issue |
| Merge | automatic, or left to you | always automatic when everything is green |
| Without CI | possible | a run refuses to start |

Stay with `pipeline` if you want to press the merge button, or if the project has no CI on pull requests.

## Move a project

1. **Finish what is under way.** See [Issues under way](#issues-under-way).
2. **Swap the plugins.** Disable `pipeline` for the project in `/plugin`, then install the other:

   ```
   /plugin install pipeline-next@claude-pipeline
   ```

   Start Claude Code again, so that no hook of the old plugin is left in the session.
3. **Run `/pipeline-next:init`.** It adds the missing settings to `pipeline.config` and changes none that you have. It creates the missing labels, and gives those that both plugins use its own color and description.
4. **Go through [the settings](#settings).** The acceptance command is the one most likely to need a value.
5. **Run the built-in `/verify`** once in the main checkout and commit the skill it records.
6. **Run `/pipeline-next:doctor`** until no check says `fail`. It fails while both plugins are enabled.
7. **Bring your issues over.** See [Open issues](#open-issues). Start with one small issue.

## Not both at once

Disable one before you use the other. With both enabled in a project:

- the hooks that both have run twice
- both use the labels `in-progress`, `pr-open` and `merged`, and the same names for worktrees, so each takes the other's work for its own
- `pipeline` sees an issue labelled `ready` as one without a plan, and may plan and build it

Only the doctor points this out. A run does not refuse to start because of it.

## Settings

`pipeline.config` stays where it is. These keep their name and meaning:

- the project: `PIPELINE_REPO`, `PIPELINE_BASE_BRANCH`, `PIPELINE_RELEASE_BRANCH`, `PIPELINE_WORKTREE_PREFIX`
- commands: `PIPELINE_INSTALL_CMD`, `PIPELINE_SEED_CMD`, `PIPELINE_TEST_CMD`
- what a worktree gets: `PIPELINE_SYNC_ENVS`, `PIPELINE_SYNC_VENVS`
- label names: `PIPELINE_LABELS_EXCLUDED`, `PIPELINE_LABELS_LATER`, `PIPELINE_LABELS_HUMAN`, `PIPELINE_LABELS_BRAINSTORM`
- limits: the `PIPELINE_USAGE_GATE_` settings, `PIPELINE_CAMPAIGN_MAX_BC`, `PIPELINE_CAMPAIGN_MAX_AD`
- logs and prompts: `PIPELINE_LOGS_ENABLED`, `PIPELINE_PERMISSION_BRIDGE_DIR`

Look at these:

| Setting | Why |
|---|---|
| `PIPELINE_NEXT_ACCEPTANCE_CMD` | New. Without it the run calls `PIPELINE_TEST_CMD` once for each acceptance test file, with the file's name after it. If your test command ignores that name, it runs the whole suite each time. With `{files}` in the command, for instance `npm test -- {files}`, a check runs it once and puts all names in that place; before the change is built, the run still tries each file alone |
| `PIPELINE_NEXT_CHECK_CMD` | New. Runs after the acceptance tests on every check. A type check or a linter belongs here |
| `PIPELINE_NEXT_BROWSER_SURFACE` and the two after it | New. For a project with a browser interface |
| `PIPELINE_NEXT_LOCK_PATHS` | New. Files that no issue may change |
| `PIPELINE_OPTIMISTIC_EXECUTE` | On by default in `pipeline`, off here. A value in the file counts for both |

These have no effect here and can stay in the file: the settings for paths, plans and models that begin with `PIPELINE_PATH_`, `PIPELINE_STAGE_MODEL_` or `PIPELINE_STAGE_EFFORT_`, and `PIPELINE_PLAN_GATE`, `PIPELINE_TYPECHECK_CMD` and `PIPELINE_TRUST_PROFILE`. Models are set for each role with the `PIPELINE_NEXT_` settings in [reference.md](reference.md#models). Any other setting that reference.md does not list has no meaning here either.

## Labels

| Labels | Here |
|---|---|
| `in-progress`, `pr-open`, `merged` | Same meaning |
| excluded, later, human and brainstorm, under the names your settings give them | Same meaning: the issue is held out |
| `next` | An issue with it is held out. Runs build for the base branch only |
| the label that holds back a merge | An issue with it is held out |
| `priority/P0` to `priority/P3` | Used here too |
| `plan-pending`, `plan-reviewed`, `plan-approved`, `multi-task`, `needs-debug` | No meaning |
| `docs-only`, `quick-fix` | With `--campaign` such issues count toward `PIPELINE_CAMPAIGN_MAX_AD`. Nothing else |
| `tracker` | No meaning. A tracker has no acceptance cases, so it is held out if it gets the label `ready`. Nobody closes it when its children are done |

New are `ready`, `needs-repro`, `needs-consolidation` and `block-failed`. All labels are explained in [lifecycle.md](lifecycle.md#labels). `init` deletes no label.

## Issues under way

Let `pipeline` finish the issues that are `in-progress` or `pr-open`, or finish them by hand, before you swap. `pipeline-next` does not take over from it: such an issue has no acceptance cases and no locked tests, so a run holds it out, and a pull request without a lock is not merged.

If work is left over that you do not want to finish, close the pull request and remove its worktree and branch. Then move the issue like any other open issue, and take the label `in-progress` or `pr-open` off.

## Open issues

An issue written for `pipeline` has no acceptance cases. A run that meets it says `state=held reason=body-...` and leaves it alone. For each one you still want:

- **By hand.** Add a `## Acceptance` section, bring the rest into [the format](reference.md#the-issue-format), and check it:

  ```bash
  P="$(ls -dt ~/.claude/plugins/cache/claude-pipeline/pipeline-next/* | head -n 1)"
  gh issue view 12 --json body --jq .body | bash "$P/scripts/next-validate-issue-body.sh"
  ```

  `BODY=ok` means it is right; give it the label `ready`. Otherwise the message names each problem.
- **A bug you can reproduce.** `/pipeline-next:repro 12` tries it in the running app, writes the case into the issue and labels it.
- **Several small ones that belong together.** `/pipeline-next:consolidate 12 15 18` writes one new issue with cases and closes the old ones.

`/pipeline-next:create-issues` writes new issues only.

An old plan stays on the issue as a comment. The agents may read it with the other comments. Its list of files is also used, in place of the issue's own, to decide which issues are built at the same time. Delete the comment if the plan is out of date.

## Things you may notice

- **Reading comments.** While `pipeline-next` is enabled, Claude may not run `gh issue view --json comments`, in your own sessions either. See [security.md](security.md#the-hooks).
- **Nobody is asked.** During a run every permission prompt is denied. Allow what your project needs in the permission settings first.
- **The old commands are gone** with the plugin. There is no hotfix command here: for an emergency, work in an ordinary session and open a pull request yourself.
- **Some messages still speak of `pipeline`.** They are listed in [operations.md](operations.md#messages-that-name-something-else).

## Going back

1. Let the run end, or close its session. Finish or close the pull requests it left open.
2. Disable `pipeline-next` in `/plugin`, enable `pipeline`, and start Claude Code again.
3. Take the label `ready` off, or put your "later" label on, for issues that `pipeline` should not plan yet. It does not know `ready` or `block-failed` and takes such issues for new ones.
4. Run `/pipeline:doctor --fix labels` if you want the old colors and descriptions back.

Nothing has to be converted. The `PIPELINE_NEXT_` settings do no harm in `pipeline.config`, and issues with acceptance cases can be planned like any other.
