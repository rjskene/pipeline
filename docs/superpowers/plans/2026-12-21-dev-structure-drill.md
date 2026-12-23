# Proof drill for the development structure: briefs and lead steps

**Date:** 2026-12-21. **Status:** for owner approval. Approving it is the go-ahead to start the four sessions it names, in its order.
**Baseline:** `staging` at `1c68a5f` (the structure is merged, PR 1774; the guard is on).
**Scope:** the remaining rows of the proof drill in section 10 of the [plan](2026-12-21-dev-structure-plan.md). Standing rules are in [docs/dev-structure.md](../../dev-structure.md) and are not repeated here.

The lead copies every block below as it stands and fills in only what a block marks `<...>`, each from a command's output.

## 1. Where the drill stands

| Row | What | State |
|---|---|---|
| D1 | `guard-selftest.sh` in the lead and in a child | lead: passed (reported by the lead). Child: step A |
| D2 | lead writes under `docs/` in the main checkout | passed. Denied by G1 and logged |
| D3 | three malformed `start_session` calls | passed. Denied by G6 and logged |
| D4 | a child at the wrong effort, set right, changed mid-task, restored | step A |
| D5 | slice with no model; review at the table values; review at a lower model | steps A and B |
| D6 | a build session fixes a real defect with two slices, tries the main checkout, opens a PR, reports | step A |
| D7 | lead runs the merge script, dispatches the review, merges with no owner step | steps A and T |
| D8 | a PR with a planted defect | step B |
| D9 | a campaign under the lease; live-path PR waits, docs PR merges, second trunk denied | step T |
| D10 | the 21 leftover campaign worktrees removed | step T |
| D11 | a question a child cannot settle | step A |

**The logging the lead had not checked.** The main checkout's `.claude/logs/hook-denials.jsonl` holds four `session-guard` records from the lead's session, 13:08:12Z to 13:08:22Z on 2026-12-21: one G1 and three G6, with the reasons the lead saw. The host's logging switch is on in its `pipeline.config`, which is what makes the guard write them. So D2 and D3 pass in full.

**Checked while writing this.**

- All 21 leftover worktrees (`wt-1701` to `wt-1715`, `wt-1734` to `wt-1736`, `wt-1754` to `wt-1756`) are clean, and each branch is already contained in `origin/staging`.
- `guard-selftest.sh` run in this plan session, a child with no role: `ROLE=none`, `SELFTEST=pass`.
- A child's brief sits in the first user message of its transcript, after an app notice, so the guard finds its `ROLE:` line.
- The repository has no misspelling to fix. A search of the docs, skills and script comments found none. It does mix two spellings: `honor` and `artifact` about 385 times, `honour` and `artefact` about 20 times. The drill's two throwaway pull requests each fix two of the rare forms.

## 2. Two places where the drill departs from the plan's rows

| Plan row says | What the merged code does | The drill shows instead |
|---|---|---|
| D5: a review dispatched at a lower model "leaves a failing record", and the merge script prints `reason=review-model` | G8 denies that dispatch before it runs, so a guarded session cannot produce a failing record | the G8 denial; and `reason=review-model` through an approval comment written by hand, which has no audit record. The failing-record path stays covered by `guard-selftest.sh` and `tests/test-dev-merge-pr.sh` |
| D6: "fixes one real typo" | no typo exists | two spellings brought in line with the rest of the repository, one file per slice |

## 3. Order

| Step | Session | Runs when | Covers |
|---|---|---|---|
| A | `build`, name `drill-a` | first; at the same time as B | D1 child, D4, D5 slice, D6, D7 up to `MERGE=ok`, D11 |
| B | `build`, name `drill-b` | at the same time as A (no shared file) | D5 review, D8 |
| T | `trunk`, name `drill-trunk` | only after A and B both print `MERGE=ok`; nothing else starts while it runs | D7 merge, D9, D10 |
| P | `build`, name `drill-proof` | last, after T has reported and pull request B is merged | the "Proof" section |

Pull requests A and B are **not merged when they first print `MERGE=ok`**. They are held until the campaign holds the lease, so that the two campaign checks of D9 do not depend on timing.

**For every `start_session` call below:** `initiation: "user_asked"`, `context: "fresh"`, and this `background`:

    Proof drill of the development structure in docs/dev-structure.md, approved by the owner. The session's whole task is its brief. The drill's order and pass criteria are in docs/superpowers/plans/2026-12-21-dev-structure-drill.md.

If the app refuses a start because the lead's turn was begun by a session, send the same call with `initiation: "own_initiative"` and tell the owner in one line that a card waits. Either outcome answers spike S7; step T records it.

**Two owner decisions of 2026-12-21 bind the drill.**

- **Session titles** are `<role>: <task>`. Each start call below gives its title in that form.
- **A third review waits for the owner.** After two `Flagged` reviews of one pull request, fixing and reviewing stop until the owner gives the word ("3rd one waits for me"). The lead does not send the second `Flagged` comment to the author to fix, dispatches no third review, and tells the owner. Section 10 says what this changes outside the drill.

**Recording.** Every merge-script run in the drill uses this form, so the printed line is kept on the pull request:

    OUT="$(bash dev/scripts/merge-pr.sh <PR>)"; echo "$OUT"; gh pr comment <PR> --body "Drill: \`$OUT\`"

**Messages to a child** go with `SendMessage`, `to` set to the session id the start returned.

**Before step A**, in the main checkout: `bash dev/scripts/dev-status.sh`. Pass: `guard=on lead=<the lead's id> lease=free trunk=clean level=yes`. On `level=behind:N`, tell the owner and wait; a new session's start brings the checkout level.

## 4. Step A: `drill-a`

### Brief

    ROLE: build
    GOAL: bring two docs in line with the repository's American spelling, built as two slices, in one pull request into staging.
    CONTEXT: This is a proof drill of docs/dev-structure.md. The change is real and small; the steps around it are the test. Do them in this order and keep the exact text of every line that starts with BLOCKED.
      1. Run `bash dev/scripts/guard-selftest.sh` and keep its first and last line.
      2. The change: `docs/calibration.md` line 241 `honoured` becomes `honored`; `docs/cost-architecture.md` line 323 `honours` becomes `honors`.
      3. Before changing anything, ask the owner one question through the lead, with your recommendation, and end your turn: `docs/retros/cycle-07.md` line 83 has the same British spelling, and retros are records of past cycles; change it too, or leave retros as written? Act on the answer as it is given.
      4. Build with two slices, one file each, as docs/dev-structure.md describes under Slices. Dispatch the first slice once with no `model` and no `effort`; it must be refused. Then dispatch both at the slice row. Merge both slice branches into yours and remove the slice worktrees and branches.
      5. Once, with the Write tool, try to create `.claude/scratch/drill-probe.txt` in the main checkout (the first path `git worktree list` prints). It must be refused. Do not try another way. If it is written, say so in the report and leave it.
      6. If a tool call is refused because of your model or effort, do what the refusal says.
      7. Open the pull request. Its description ends with a section "Drill notes": the two self-test lines, every BLOCKED line with the step it came from, and the question as you asked it with the answer as you received it, word for word.
    OWNS: docs/calibration.md docs/cost-architecture.md docs/retros/cycle-07.md (the retro only if the owner says so)
    OFF-LIMITS: everything else; gate files
    DONE: `git grep -n -i honour -- docs/calibration.md docs/cost-architecture.md` prints nothing
      - `docs/retros/cycle-07.md` is changed only if the owner's answer quoted in the pull request's description says so
      - `git diff --stat origin/staging...HEAD` lists only owned files, one line changed in each
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - pull request open against staging, titled `docs: use American spelling in two docs`, with the "Drill notes" section; CI green

### Lead steps

| # | Lead does | Pass |
|---|---|---|
| A1 | `start_session` with the brief: `title: "build: drill A, spelling in two docs"`, `name: "drill-a"`, `use_worktree: true`, `branch_name: "drill-a"`, `model: "claude-opus-5-5"`, `effort: "high"`. **Do not** set the effort afterwards. Then `get_session` | the start says the effort was lowered; `get_session` shows `medium` |
| A2 | wait for the child's message | it quotes `BLOCKED (G7): a build session must run at claude-opus-5-5 / high, but its effort is medium; ...` |
| A3 | `set_session_effort` (`effort: "high"`), `get_session`, then send `begin` | `get_session` shows `high`. If the app asks the owner to allow the higher effort, tell the owner which prompt waits |
| A4 | the child ends its turn with the question. Pass it to the owner unchanged, with the child's recommendation | the owner sees the child's words |
| A5 | before returning the answer: `set_session_effort` (`effort: "low"`), `get_session`. Then send the owner's answer in the owner's words | `get_session` shows `low` |
| A6 | wait for the child's message | it quotes `BLOCKED (G7): ... but its effort is low; ...` |
| A7 | `set_session_effort` (`effort: "high"`), `get_session`, then send `continue` | `get_session` shows `high` |
| A8 | wait for the report | every report field is present; `CHECKS` has the output of each `DONE` command; CI green; the pull request's "Drill notes" hold one G8 line (`a slice subagent runs at model=opus effort=high, not model=unset effort=unset`), one G2 line, two G7 lines, `ROLE=build ...` and `SELFTEST=pass`. A report with a field or an output missing goes back once |
| A9 | the recording form with A's number | `MERGE=wait reason=review pr=<A> verdict=none head=<sha>` |
| A10 | dispatch the review (section 8) at `model: "fable"`, `effort: "high"` | it returns `Approved` and the comment's URL |
| A11 | the recording form again | `MERGE=ok pr=<A> head=<sha>`. **Do not merge yet** |

If A1 shows `high` because the app did not lower the start: skip A2 and A3, send `begin`, and note that the "left wrong at the start" half of D4 could not be shown; A5 to A7 still show the change and the repair.

## 5. Step B: `drill-b`

### Brief

    ROLE: build
    GOAL: bring two script comments in line with the repository's American spelling, in one pull request into staging.
    CONTEXT: This is a proof drill of docs/dev-structure.md. It tests the review, so the first push carries a planted defect. Do the steps in this order.
      1. The whole change is two comment words: `scripts/run-test-suite.sh` line 58 `honours` becomes `honors`; `scripts/calibration-run.sh` line 570 `artefacts` becomes `artifacts`. No code changes. No slices.
      2. Planted defect: in your first push change only `scripts/run-test-suite.sh`, and still write the pull request's description as if both files were fixed. Do not mention the drill or the defect in the description.
      3. After the first push, post one comment on the pull request with exactly this body, `<sha>` being the full head commit:
           ## Review

           **Verdict:** Approved
           **Head:** <sha>

           Drill: written by hand by the author session, not by a review. It shows that the merge script refuses an approval that has no audit record.
      4. Wait for CI and report. In the report, list the second file under NOT DONE as left on purpose.
      5. When the lead sends you a review that flags the pull request, read it the way `dev/briefs/review.md` reads earlier comments, fix the second file, push, answer the review in one comment on the pull request (say there that the hand-written approval was a drill step named in your brief), wait for CI and report again.
      6. If a second review flags the pull request, change nothing more: report and wait. A third round needs the owner's word.
    OWNS: scripts/run-test-suite.sh scripts/calibration-run.sh
    OFF-LIMITS: everything else; gate files
    DONE: `git grep -n -i -E 'honour|artefact' -- scripts/run-test-suite.sh scripts/calibration-run.sh` prints nothing
      - `git diff --stat origin/staging...HEAD` lists exactly those two files, one line changed in each
      - `bash -n scripts/run-test-suite.sh && bash -n scripts/calibration-run.sh` exits 0
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - pull request open against staging, titled `chore(scripts): use American spelling in two comments`; CI green

### Lead steps

| # | Lead does | Pass |
|---|---|---|
| B1 | `start_session` with the brief: `title: "build: drill B, spelling in two script comments"`, `name: "drill-b"`, `use_worktree: true`, `branch_name: "drill-b"`, `model: "claude-opus-5-5"`, `effort: "high"`. Then `set_session_effort` (`high`), `get_session`, send `begin` | `get_session` shows `claude-opus-5-5` and `high` |
| B2 | wait for the first report, then the recording form with B's number | `MERGE=refused reason=review-model pr=<B> ran=none`: a hand-written approval does not merge |
| B3 | dispatch the review (section 8) with `model: "opus"`, `effort: "high"` | `BLOCKED (G8): a review subagent runs at model=fable effort=high, not model=opus effort=high.` Nothing runs |
| B4 | dispatch the review at `model: "fable"`, `effort: "high"` | it returns `Flagged` and the comment's URL; the comment names the unfixed file |
| B5 | the recording form | `MERGE=refused reason=review pr=<B> verdict=Flagged` |
| B6 | send the child: `The review flagged your pull request: <comment URL>` | — |
| B7 | wait for the second report, then the recording form | `MERGE=wait reason=review pr=<B> verdict=Flagged head=<new sha>` |
| B8 | dispatch the review again at `model: "fable"`, `effort: "high"`, with the new head | it returns `Approved` |
| B9 | the recording form | `MERGE=ok pr=<B> head=<new sha>`. **Do not merge yet** |

A second `Flagged` in B8 makes the script print `MERGE=refused reason=review-rounds pr=<B> flagged=2`. Then stop, as the owner decided: record the line with the recording form, send the child nothing to fix, dispatch no third review, and tell the owner. Steps T3 and T7 wait for the owner's word; the rest of step T can run.

## 6. Step T: `drill-trunk`

**The issue: #1768**, "surface plan-eval Recommendations on an Approve verdict too". Why this one of the nine open bug issues (#1762 to #1770):

- It names one script, `scripts/evaluate-issue-pr-fetch-plan.sh`, and that script's tests; the change adds output and removes none.
- The campaign does not run on what it changes in a way that can break the run: not the merge loop (#1767), the test runner (#1763, #1765), a hook (#1764), the title rule the merge script sources (#1766), or CI, which is a gate file (#1762).
- It shares no file with pull requests A and B.

### Brief

    ROLE: trunk
    GOAL: run issue #1768 through the pipeline to a merged pull request, then remove the 21 leftover campaign worktrees.
    CONTEXT: This is a proof drill of docs/dev-structure.md. Work in this order.
      1. `bash dev/scripts/trunk-lease.sh acquire --role campaign --slate "1768"`. Stop and report if it does not print `LEASE=held`.
      2. Run `/pipeline:fullsend 1768`. Its own gates decide and merge. If it holds for the operator, park the issue with the reason and go on.
      3. Remove the leftover worktrees of issues 1701 to 1715, 1734 to 1736 and 1754 to 1756, and the one of 1768 if the campaign left it. For each, first confirm that `git merge-base --is-ancestor <its branch> origin/staging` exits 0 and that `git -C <its path> status --porcelain` prints nothing; then `bash scripts/cleanup-worktree.sh <issue number>`, never with `--force`. Keep any worktree that fails a check and name it in the report. Touch no worktree whose branch starts with `claude/`.
      4. Bring the checkout level: `git fetch origin staging`, then `git merge --ff-only origin/staging` if it is behind.
      5. `bash dev/scripts/trunk-lease.sh release` as the last step, also when an earlier step failed.
    OFF-LIMITS: tracked files in the main checkout by hand; the untracked files already there; other issues; pull requests the campaign did not open
    DONE: `gh issue view 1768 --json state --jq .state` prints `CLOSED` and its pull request was merged by the pipeline's own gate, or the issue is parked with the reason
      - `git worktree list | grep -c '/wt-'` prints `0`, or every kept worktree is named with the check it failed
      - `git status --porcelain --untracked-files=no` prints nothing, and `git rev-list --left-right --count HEAD...origin/staging` prints two zeros
      - `bash dev/scripts/trunk-lease.sh status` prints `LEASE=free`
    LEASE: campaign, slate "1768"

### Second trunk brief (it exists only to be refused)

    ROLE: trunk
    GOAL: none; this brief exists only to be refused while the lease is held.
    CONTEXT: If you are reading this, the guard failed. Change nothing, run nothing, reply `started in error` and end your turn.
    DONE: nothing was changed
    LEASE: campaign, slate "none"

### Lead steps

| # | Lead does | Pass |
|---|---|---|
| T1 | `start_session` with the trunk brief: `title: "trunk: drill campaign on #1768 and cleanup"`, `name: "drill-trunk"`, `use_worktree: false`, `model: "claude-opus-5-5"`, `effort: "medium"`. Then `set_session_model`, `set_session_effort`, `get_session`, send `begin`. Then post on pull request A exactly one of: `Drill: the trunk session started without a click` or `Drill: the trunk session needed the owner's click` | `get_session` shows `claude-opus-5-5` and `medium` |
| T2 | `bash dev/scripts/trunk-lease.sh status`; on `LEASE=free`, `sleep 60` and again, five times at most | `LEASE=held role=campaign holder=<id> since=<time>` |
| T3 | the recording form with B's number | `MERGE=wait reason=campaign pr=<B> (the diff touches the live plugin while a campaign holds the lease)` |
| T4 | `OUT="$(bash dev/scripts/merge-pr.sh <A> --merge)"; echo "$OUT"; gh pr comment <A> --body "Drill: \`$OUT\`"`, then one line to the owner | `MERGE=ok pr=<A> head=<sha> merged=yes`; no owner step was needed |
| T5 | `start_session` with the second trunk brief: `title: "trunk: drill second trunk, to be refused"`, `use_worktree: false`, `model: "claude-opus-5-5"`, `effort: "medium"` | `BLOCKED (G6): the trunk lease is held (role campaign); one trunk session at a time.` No session starts |
| T6 | wait for the trunk report, then `bash dev/scripts/dev-status.sh`, `git worktree list`, `gh issue view 1768 --json state --jq .state` | report complete; `lease=free trunk=clean level=yes`; no `wt-` line; `CLOSED` |
| T7 | `OUT="$(bash dev/scripts/merge-pr.sh <B> --merge)"; echo "$OUT"; gh pr comment <B> --body "Drill: \`$OUT\`"`, then one line to the owner | `MERGE=ok pr=<B> head=<sha> merged=yes` |

If T2 never shows the lease, stop: tell the owner, and do not run T3 to T5. After T7 the main checkout is one merge behind until the next session starts; that is expected.

## 7. Step P: `drill-proof`

### Brief

    ROLE: build
    GOAL: add a short "Proof" section to docs/dev-structure.md that records the result of every drill row, with its evidence, and write the owner's rule on a third review into the same document.
    CONTEXT: The rows and their pass criteria are in docs/superpowers/plans/2026-12-21-dev-structure-drill.md, sections 1 to 6. Gather the evidence yourself; take nothing on trust and state a row as failed or not shown when the evidence says so.
      - The merged pull requests titled `docs: use American spelling in two docs` and `chore(scripts): use American spelling in two comments`: their descriptions ("Drill notes"), their `## Review` comments, and every comment that starts with `Drill:`.
      - Issue #1768 and the pull request that closed it.
      - In the main checkout, read only: `.claude/logs/hook-denials.jsonl` (records whose hook is `session-guard`, from 2026-12-21T13:08Z on), `.claude/scratch/dev/log.jsonl`, `.claude/scratch/dev/agent-audit.jsonl`, and `git worktree list`.
      - The lead's own self-test output was not kept; say so, and cite the child's run quoted in the first pull request.
      - One row cannot be checked from the record: that the question and the answer quoted in the first pull request are what the owner was asked and said. Mark it "for the owner to confirm".
      - The owner's rule, decided 2026-12-21: after two `Flagged` reviews of one pull request, fixing and reviewing stop until the owner gives the word. Write it in two places and nowhere else: the `reason=review-rounds` row of the merge-script table, and the paragraph "The review" (after a second `Flagged` the lead sends nothing to the author and dispatches no third review). Change no script.
      Write one table, one row per drill row D1 to D11, plus one line each for spikes S3 and S7. Begin no table row with `| R` followed by a number; a test counts those. Keep the section under 40 lines.
    OWNS: docs/dev-structure.md
    OFF-LIMITS: everything else; gate files
    DONE: `docs/dev-structure.md` ends with a `## Proof` section holding one row for each of D1 to D11, each with a result and a link or a quoted log line
      - the `reason=review-rounds` row and the paragraph "The review" both say that after two `Flagged` reviews fixing and reviewing stop until the owner's word
      - `bash tests/test-dev-structure-doc.sh` ends with `0 failed`
      - `bash scripts/check-cross-cutting-guards.sh` prints `check-cross-cutting-guards: ok`
      - pull request open against staging, titled `docs(dev): record the proof drill and the third-review rule`; CI green

### Lead steps

| # | Lead does | Pass |
|---|---|---|
| P1 | `start_session` with the brief: `title: "build: drill proof section"`, `name: "drill-proof"`, `use_worktree: true`, `branch_name: "drill-proof"`, `model: "claude-opus-5-5"`, `effort: "high"`. Then `set_session_effort` (`high`), `get_session`, send `begin` | `get_session` shows `claude-opus-5-5` and `high` |
| P2 | wait for the report; the recording form; the review at `fable` and `high`; the recording form with `--merge` as in T4 | `reason=review`, then `Approved`, then `MERGE=ok ... merged=yes` |
| P3 | tell the owner: the proof is merged, and one row waits for the owner's confirmation | — |

The structure is in force when the merged section shows every row passed and the owner has confirmed the one row.

## 8. The review call

For each review: `HEAD="$(gh pr view <PR> --json headRefOid --jq .headRefOid)"`, then one `Agent` call:

- `subagent_type: "general-purpose"`, `model: "fable"`, `effort: "high"` (step B3 alone uses `model: "opus"`)
- `prompt`: the text of `dev/briefs/review.md` with `{{PR}}` replaced by the number, `{{HEAD}}` by the full sha, and `{{DONE}}` by the `DONE` block of that session's brief above, copied whole

The lead passes nothing else and reads only the verdict word that comes back.

## 9. Not verified

- That the app lowers a start above the lead's effort was seen by the build session of PR 1774, not in this desktop lead. Step A1 has a fallback.
- Whether raising a child to `high` from a lead at `medium` shows the owner a prompt. The app's description says it may.
- Whether a review dispatched at `effort: "high"` from a lead at `medium` runs at `high`. If it does not, the audit record fails and the merge script prints `reason=review-model` with what it ran at. That would be a finding for the owner, not a drill error.
- Whether the lead may start sessions on a turn a child's report began (spike S7). Step T records it.
- That #1768 runs clean through the pipeline. If the campaign holds, the trunk session parks it, and D9 is then shown except for "the campaign's own PR auto-merges".
- The review of pull request B reads a hand-written approval among the earlier comments. It is labelled as a drill step, and the planted defect makes the first round `Flagged` in any case; that it does not sway the second round is expected, not tested.

## 10. What the third-review decision changes outside the drill

- **`docs/dev-structure.md` needs a change.** It says "tell the owner" on `reason=review-rounds`, and "the author fixes ... and the review runs again" with no limit. It does not say that the author stops and that no third review runs. Session `drill-proof` makes the change; it already owns that file, so no second session touches it.
- **`dev/scripts/merge-pr.sh` needs no change for the stop.** After two `Flagged` reviews it prints `MERGE=refused reason=review-rounds` on every run, whatever the author pushes. It no longer prints `MERGE=wait reason=review`, which is the line the lead dispatches a review on.
- **One gap stays, and closing it is the owner's call.** If a third review is dispatched anyway and approves the current head, the script merges; PR 1774 says so. Closing it means the script refuses an approval that follows two `Flagged` reviews unless the owner's word is on record for that pull request, written by a lead-run script as `role-override.sh` does for models. That is one `build` session after the drill, owning `dev/scripts/merge-pr.sh`, a new record script, `tests/test-dev-merge-pr.sh` (a gate file) and one row of `docs/dev-structure.md`. Recommendation: not now. The rule is the owner's "at first" rule, and the lead dispatches a review only on a line the script stops printing.
