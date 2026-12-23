# Auto-merge gate — the orchestrator's post-evaluation merge procedure

Read this from `skills/fullsend/SKILL.md` Step 7, on any gate token.

**Owner: the ORCHESTRATOR.** The evaluator posts its `## Evaluation` verdict and stops. `scripts/auto-merge-gate.sh` (`auto_merge_should_fire`) emits ONE TOKEN and performs no action; every `gh` write lives in the `scripts/fullsend-*.sh` helpers below.

**Greenlight matrix — all 4 must hold** (otherwise the PR is left unmerged with a `block-*` or `no-verdict` reason):
1. Latest `## Evaluation` or `## PR Evaluation` comment carries `**Verdict:** Approved` (set `Approved|Flagged`; other ⇒ `block-verdict`, none ⇒ `no-verdict`).
2. Every `statusCheckRollup` entry has `conclusion == SUCCESS` (an empty rollup passes for repos with no CI).
3. `mergeable == MERGEABLE`.
4. `mergeStateStatus == CLEAN` (not BLOCKED/BEHIND/DIRTY/UNSTABLE).

Base-branch enforcement is layered: the gate's `baseRefName` assertion (`block-base-mismatch`), a TOCTOU re-read before `gh pr merge`, the quoted `--base` in `execute-issue-plan` Step 9b, and the `enforce-base-branch.py` hook; the eval-time gate is load-bearing.

**`block-*` arms.**

**block-capability-refused** — the caller threaded `PIPELINE_CAPABILITY_REFUSAL_SOURCES` and `scripts/check-capability-refusal.sh` resolves `CAPABILITY_REFUSAL=block`. Unset knob is a no-op.

**block-cage-tests-diff** — the PR modifies, removes or renames any `tests/test-cage-invariant-*.sh` (added cage tests never fire; an unreadable file list blocks with a WARN). A **hard block**: only an operator may weaken the cage.

**block-base-mismatch** — `baseRefName` must equal `PIPELINE_BASE_BRANCH`, or `${PIPELINE_NEXT_BRANCH:-next}` and nothing else when the issue carries `${PIPELINE_NEXT_LABEL:-next}` or legacy `next-major-release`; an empty base fails closed.

**block-labels-unread** — three failed reads of the issue's labels: neither `manual-merge` nor a next label can be ruled out.

Order of evaluation: env (`MANUAL_MERGE=1`) → `block-labels-unread` → label (`manual-merge`) → `block-cage-tests-diff` → verdict → `block-capability-refused` → `block-base-mismatch` → CI rollup → mergeable → mergeStateStatus. Tokens: `green`, `no-verdict`, else one `block-*` per arm.

1. **Flag parsing.** `--manual-merge` may appear anywhere in argv; `MANUAL_MERGE=1` (from the inline PR-eval prompt) is equivalent. Either ⇒ skip the gate, Approved-but-not-merged.

2. **Run the merge loop** — `scripts/fullsend-merge-loop.sh <N>...` (one call per wave, SKILL.md Step 7). Each issue's PR is DERIVED (every `wt-<N>-*` round worktree → branch → `gh pr list --head`), never recalled; the round whose branch has an OPEN PR wins, and more than one open PR is refused (candidates on stderr, empty PR ⇒ `block-no-pr`). It sources the helper, then `check-capability-refusal.sh --resolve-sources` resolves the MAIN checkout's log dir and threads `PIPELINE_CAPABILITY_REFUSAL_SOURCES` before each `auto_merge_should_fire` call: `resolved` exports the knob; `no-log-dir` / `unresolvable-root` leave it unexported (fail-open, stderr NOTE).
   Two phases over `ORDER:` (fewest-overlap-first). Phase A, no waits: a PR sharing no file runs `fullsend-merge-rebase.sh` onto base; overlapping PRs, when both target the base branch, stack onto the previous member's tip (`--onto`, stderr `STACK:`). Phase B, in `ORDER:`: a bounded `gh pr checks --watch` after a push (`PIPELINE_MERGE_LOOP_CI_WAIT_SECS`; stacked CI runs overlap, so one wait covers the chain), then the gate. A stacked member that does not merge un-stacks its successors (`--onto <base> --from <pred>`, stderr `UNSTACK:`) and defers them. Prints exactly one token: `green`, `block-flag`, `block-labels-unread`, `block-label`, `block-cage-tests-diff`, `block-verdict`, `no-verdict`, `block-capability-refused`, `block-base-mismatch`, `block-ci`, `block-mergeable`, or `block-mergestate`. A stderr `NOTE: capability-refusal arm skipped (REASON=async-dispatch …)` is expected for background dispatches. A pending `block-ci` gets one wait, a failed one a single `gh run rerun --failed` (`PIPELINE_MERGE_LOOP_CI_RERUN`). One line per issue, then the trailer:
   ```text
   LOOP: issue=#<N> pr=#<P> outcome=merged sha=<sha>
   LOOP: issue=#<N> pr=#<P> outcome=already-merged
   LOOP: issue=#<N> pr=#<P> outcome=needs-fix files=<csv> head=<sha> attempt=<k>
   LOOP: issue=#<N> pr=#<P> outcome=<block-*|no-verdict>
   LOOP: issue=#<N> pr=#<P> outcome=deferred
   LOOP: log=<path>   (stderr log; informational, precedes the trailer)
   LOOP: done | LOOP: pending issues=<csv>
   ```

3. **On `green`:** the loop calls `fullsend-merge-green.sh <N>`, which re-gates with `auto_merge_should_fire` immediately before `gh pr merge`, so a moved head never merges on a stale token. Its order is load-bearing:
   - **TOCTOU re-check** — re-read `baseRefName` right before the merge; a mismatch emits `block-base-mismatch`, no merge.
   - Merge synchronously (NOT `--auto`) with `--merge --delete-branch`; a failure emits `block-merge-failed`; a "Head branch is out of date" refusal re-gates and retries up to `PIPELINE_MERGE_RETRY_MAX` (default 3) times first, and the token carries `detail="<first stderr line>"`.
   - Capture the merge SHA, then rewrite the eval comment's branch-pinned screenshot URLs to it (fail-soft; `PIPELINE_SCREENSHOT_REWRITE_ENABLED=false` skips).
   - Post the `Auto-merged: eval Approved + CI SUCCESS + MERGEABLE/CLEAN at <ts>` footer (Step 8 greps this prefix), then the green `MERGE:` line.
   - `finalize-issue-labels.sh "$ISSUE" --repo "$PIPELINE_REPO"` adds `merged` and strips the lifecycle set (WARN on failure).
   - Close the issue; `already closed` (auto-closed via `closingIssuesReferences`) is benign.
   - **Refs-only PR:** before the two steps above, read whether the PR closes `#N` (`closingIssuesReferences`, or a `Closes`/`Fixes`/`Resolves #N` keyword in the body). When it does not, run `finalize-issue-labels.sh "$ISSUE" --repo "$PIPELINE_REPO" --refs-only` instead (lifecycle labels only, no `merged`), comment `Merged via #<P> (Refs — issue left open)`, and do not close. An empty read keeps the close path.

4. **On any `block-*` reason** except `block-ci` (handed back) and `block-mergestate`/`block-mergeable` (settled, then deferred up to `PIPELINE_MERGE_LOOP_DEFER_MAX` re-entries before routing), the loop calls `fullsend-block-merge.sh <N>:<reason>`: one `Auto-merge skipped: <reason>. Run \`gh pr merge\` manually.` comment, then `--add-label "manual-merge"` (fail-open). Before the gate the loop runs `fullsend-clear-block-label.sh <N>`: it removes a `block-verdict` label the loop applied (issue marker comment) once a newer evaluation is Approved; an operator's label stays. No other label flip, no close: Approved-but-not-merged. One blocked PR never stops its siblings.
   - `no-verdict` routes here too: comment names the heading, no label; post the verdict, re-run.
   - `block-base-mismatch` adds a `retarget-pr.sh <PR> <base>` (or `gh pr edit <PR> --base <base>`) suggestion; `block-labels-unread` names the failed read and what to do.
   - **`block-capability-refused` remediation:** re-dispatch the refused task to the PR-opening role (the inline execute `Agent` on PATH A/B, the orchestrator on PATH C fan-out) per `execute-issue-plan` Step 8's owner rule, then re-run the evaluation.

### Re-entry

`LOOP: done` ends the wave. Otherwise clear each pending outcome, then re-call the loop with the `pending` issues:
- `needs-fix` (the rebase hit `conflict FILES=<csv>`; the helper aborted, branch untouched) ⇒ every such issue gets, in parallel, ONE `Agent(subagent_type='pipeline:stage-executor', model=$MODEL, effort=$EFFORT, description='rebase-fix #<N>')`, both from its `DISPATCH` line; its prompt starts `cd <worktree-abs-path>` and states "No stage SKILL.md — this prompt is the whole procedure."; then: run `git rebase origin/<base>` yourself, resolve every conflict, starting with `files=`, per the approved plan's intent, run the full suite once in the foreground (a test outside `files=` that fails, then passes on ONE re-run, is a flake: never re-run it again, append `FLAKY=<test>`; a failure that repeats ⇒ report `FAILED <test>`, no push), push `--force-with-lease`, report `REBASE-FIX issue=#<N> files=<csv>` first on its line. Then re-dispatch pr-eval per rebased PR (Step 7 invocation, evaluator independence) after one `fullsend-preflight.sh <N>` call, its prompt carrying `REEVAL=rebase-fix OLD_HEAD=<head from the LOOP line> FILES=<files from the LOOP line>` plus the fresh `PREFLIGHT` line; first evaluations carry no `REEVAL=`. When the `LOOP:` line carries `reason=dirty`, the prompt instead states the worktree has uncommitted changes to `files=`: commit them if they belong to the issue, otherwise `git checkout -- <file>`, then rebase and push.
- Every `needs-fix` gets a rebase-fix (`attempt=` is informational). A repeat with no landed fix (`repeat=same-head`, including a rebase-fix that pushed nothing) or the attempt past `PIPELINE_REBASE_FIX_MAX` arrives already routed `block-mergeable`.
- `block-ci` ⇒ Step 6b's CI wait/repair first. `deferred` ⇒ re-call as-is.

Headless: the script decides; no operator prompt. Step 8's fallback and hand-driving use `fullsend-gate.sh <N>...` (`GATE: issue=#<N> pr=#<P> reason=<token>`), then `fullsend-merge-green.sh` / `fullsend-block-merge.sh`.

Release-please PRs are out of scope — they flow through `PIPELINE_RELEASE_PR_AUTO_MERGE` in `skills/fullsend/SKILL.md` Step 7b.
