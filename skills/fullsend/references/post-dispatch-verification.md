# Step 6a — post-dispatch completion verification

Immediately AFTER the inline foreground `Agent` batch returns (every dispatched PATH A/B/D issue, and PATH C under PATH_C_FANOUT=off, in this wave) and BEFORE Step 6b, verify each issue reached its terminal state — branch pushed **AND** PR open **AND** issue at `pr-open`. The orchestrator **MUST NOT trust the agent's narrated self-report**. Per issue:

   ```bash
   PIPELINE_REPO="$PIPELINE_REPO" bash "${CLAUDE_PLUGIN_ROOT}/scripts/verify-execute-completion.sh" <N>
   ```

   Parse the `ACTION=` line (the token carries the verdict; exit is always 0; fail-closed — an unconfirmed state never reads `complete`).

   | ACTION | Behavior |
   |--------|----------|
   | `complete` | issue verified pushed + PR-open + labelled; proceed to 6b. |
   | `recover-push` | committed-but-unpushed: **orchestrator-owned** — the orchestrator runs `git push -u origin <branch>` itself, then re-runs the helper. |
   | `recover-pr` | branch pushed, no PR: orchestrator runs `gh pr create --base <base>`, then re-run the helper. `<base>` is the branch named in the worktree's `.claude/base-branch` (the next branch for an issue routed there), written out: the base-branch hook expands no variable but `$PIPELINE_BASE_BRANCH`, the fallback when the file is missing. |
   | `recover-label` | PR open, issue still `in-progress`: orchestrator applies `pr-open` / removes `in-progress`, then re-run the helper. |
   | `recover-redispatch` | no committed work / no resolvable branch: re-dispatch a **FRESH** execute `Agent` for `<N>` (never resume the stranded agent; at most once per issue per wave). |

   **No-re-ask rule (mandatory).** On ANY `recover-*` token the recovery is **orchestrator-owned**. It MUST NOT resume, re-prompt, or `SendMessage` the dropped-out agent.

   **Bounded escalation ladder.** Act on the token, then re-run the helper ONCE. A different token ⇒ act on it (push → pr → label). If the same token repeats, escalate to `recover-redispatch` with a FRESH `Agent`, at most once per issue per wave. Still `recover-*` after that ⇒ STOP work on this issue, leave labels as-is, record `ACTION=recover-exhausted ISSUE=<N>`, and CONTINUE the wave — a scoped halt for that issue only.

   **Post-dispatch model verify (WARN-level).** For each dispatched PATH A/B/C/D execute — and each `plan` / `plan-eval` / `pr-eval` stage dispatch of Steps 1b / 2 / 7, using that stage resolver's `MODEL=` — run right after the dispatch returns:

   ```bash
   VED_EXPECT_MODEL="$MODEL" VED_OBSERVED_MODEL="<model-dispatched>" PIPELINE_REPO="$PIPELINE_REPO" bash "${CLAUDE_PLUGIN_ROOT}/scripts/verify-execute-completion.sh" --verify-dispatch <N> <A|B|C|D>
   ```

   It may first print the advisory `COST=miss ISSUE=<N> REASON=unattributed-row` (silent unless `PIPELINE_LOGS_ENABLED=true`), then one `DISPATCH=` token: `match` / `mismatch REASON=model:<got>!=<want>` / `warn REASON=model-unrecoverable`. Surface a mismatch in the run log; it never halts the wave.

   **Base-ref drift guard (post-batch, mandatory).** Snapshot `BASE0=$(git -C "$MAIN_REPO" rev-parse "$PIPELINE_BASE_BRANCH")` BEFORE the batch; after it returns:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/check-base-ref-drift.sh" "$PIPELINE_BASE_BRANCH" "$BASE0" <wave-feature-branches...>
   ```

   - `BASE=ok` → continue.
   - `BASE=recovered` → every stray commit was on a feature branch and the guard reset the base; report and continue.
   - `BASE=drift-unsafe ORPHANS=<shas>` → **scoped HALT** — do NOT proceed to Step 6b; report the orphan shas for manual recovery.
   - `BASE=error REASON=<...>` → advisory; do NOT halt (fail-open).

   **Clean-main guard (post-batch, advisory).** Then:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/verify-execute-completion.sh" --clean-main "$MAIN_REPO"
   ```

   - `CLEAN=ok` → continue.
   - `CLEAN=untracked-only` → only untracked (typically operator-owned) paths; WARN with `git -C "$MAIN_REPO" status --short` and continue. **Do NOT stash here** — never add the untracked flag to a stash; it sweeps the operator's files.
   - `CLEAN=dirty` → staged or modified tracked files: a subagent's `git add` leaked into the main index. WARN with `git -C "$MAIN_REPO" status --short`, then recover with a plain `git -C "$MAIN_REPO" stash push` (no untracked flag; the verdict is index/tracked-only) BEFORE the inter-wave / inter-leg base advance; continue.

## Per-dispatch clean-main attribution (Step 6)

**Per-dispatch clean-main attribution.** A Step 6a boundary `CLEAN=dirty` names no one, so check PER DISPATCH.
- **BEFORE each execute `Agent` dispatch** (single, collapsed-D, each PATH C leaf; role = `collapsed-D` | `single`) capture a baseline in a temp path (the gated logs tree is absent on default hosts ⇒ `CLEAN=error REASON=missing-baseline`):
  ```bash
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/verify-execute-completion.sh" --clean-main-baseline "$MAIN_REPO" "${TMPDIR:-/tmp}/pipeline-clean-main/<N>-<role>.baseline"
  ```
- **IMMEDIATELY AFTER that `Agent` returns** — before any other action on the issue or Step 6a:
  ```bash
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/verify-execute-completion.sh" --clean-main "$MAIN_REPO" --since "${TMPDIR:-/tmp}/pipeline-clean-main/<N>-<role>.baseline" --issue <N>
  ```
- `CLEAN=ok` / `CLEAN=untracked-only` / `CLEAN=pre-existing` → continue (on `untracked-only`, do NOT stash operator paths; `pre-existing` = dirty path set unchanged — the 6a check still sees writes onto it).
- `CLEAN=leak ISSUE=<N> PATHS=<...>` → WARN naming that agent's `ISSUE=`, role and `PATHS=`. Recovery is **orchestrator-owned**: `git -C "$MAIN_REPO" restore --staged -- <paths>` then `git -C "$MAIN_REPO" stash push -- <paths>` (path-scoped, never untracked-sweeping or whole-tree). MUST NOT resume, re-prompt or `SendMessage` the leaking agent. Re-capture the baseline.
- `CLEAN=error REASON=missing-baseline` → advisory; re-capture and continue.
- Step 6a's `--clean-main "$MAIN_REPO"` (no `--since`) stays the backstop.

## Live config (Step 6)

No dispatched agent writes `$MAIN_REPO/pipeline.config`; git ignores the file, so `--clean-main` never sees such a write.
- **Before each execute dispatch:**
  ```bash
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/check-config-untouched.sh" snapshot "$MAIN_REPO" "${TMPDIR:-/tmp}/pipeline-clean-main/<N>-<role>.config"
  ```
- **After the `Agent` returns:**
  ```bash
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/check-config-untouched.sh" check "$MAIN_REPO" "${TMPDIR:-/tmp}/pipeline-clean-main/<N>-<role>.config" --issue <N>
  ```
- `CONFIG=ok` → continue.
- `CONFIG=changed` → WARN with `ISSUE=`, `KIND=` and the printed lines; repeat it in the final report. Never restore the file yourself: the operator may have made the edit.
- `CONFIG=error` → advisory.

**The need.** A `CONFIG-NEED: <KEY>=<value> | <why>` line in an agent's report asks you.
- `PIPELINE_HEADLESS=true`: never edit; repeat the line in the final report.
- Otherwise decide. If yes, make the edit yourself, to that key only, print `CONFIG-EDIT: <KEY> | <why>` and take the snapshot again.
