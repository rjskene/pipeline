---
name: fullsend
description: Run the full pipeline autonomously end-to-end (plan (classify inline) → evaluate → execute → evaluate PR → auto-merge greenlit PRs) without intermediate confirmations. Usage: /pipeline:fullsend [issue_numbers...] [--manual-merge] [--campaign] [--debug-first]
disable-model-invocation: false
allowed-tools: Read, Bash, Glob, Grep, Agent
---

## Boot

At session start, before running any of the steps below, source the project's `pipeline.config` so the `PIPELINE_*` variables are available for the rest of this skill:

```bash
source "$(pwd)/pipeline.config" 2>/dev/null || source ./pipeline.config
_cpr_dir="${CLAUDE_PLUGIN_ROOT:+${CLAUDE_PLUGIN_ROOT}/}"
PIPELINE_PLUGIN_ROOT_PIN="${PIPELINE_PLUGIN_ROOT_PIN:-}"
# Optional pin: leave empty, or set to the absolute dir holding skills/; a pre-set CLAUDE_PLUGIN_ROOT wins over the pin.
_cpr_dir="${_cpr_dir:-$([ "${PIPELINE_USE_LOCAL_PLUGIN:-}" = true ] && git rev-parse --show-toplevel 2>/dev/null | sed 's|$|/|')}"
_cpr_dir="${_cpr_dir:-$(ls -d ${HOME}/.claude/plugins/cache/claude-pipeline-local/pipeline/*/ 2>/dev/null | sort -V | tail -1)}"
_cpr_dir="${_cpr_dir:-$(ls -d ${HOME}/.claude/plugins/cache/claude-pipeline/pipeline/*/ 2>/dev/null | sort -V | tail -1)}"
source "${_cpr_dir}scripts/_resolve-plugin-root.sh" 2>&1 || true
# Orchestrator's own checkout root — the target of every `git -C "$MAIN_REPO" ...`
# in this skill. Mirrors scripts/setup-worktree.sh so skill and script resolve
# identically. Empty PIPELINE_PROJECT_ROOT falls back to the Bash tool's cwd (#1215).
MAIN_REPO="${PIPELINE_PROJECT_ROOT:-$(pwd)}"
```

Each `scripts/fullsend-*.sh` helper takes issue numbers, self-resolves config, and answers `--help`.

Paste the routing table verbatim before any dispatch:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/render-routing-table.sh" || true
```

# Full Send — the autonomous entry point

`/pipeline:fullsend` is the **sole** autonomous entry point: plan (classify inline) → eval-plan → execute → eval-pr → greenlight-merge across a slate. `/pipeline:run` is a deprecated alias for read-only `/pipeline:status`.

```
slate → wave plan → plan (waves) → eval-plan → approve → execute → eval-pr → greenlight → merge
```

Argv: `[issue_numbers...] [--manual-merge] [--campaign] [--debug-first]` — flags are position-independent and compose.
- `--manual-merge` — merge opt-out (`## Greenlight matrix`).
- `--campaign` — wrap the slate in `## Campaign mode`'s leg loop; absent ⇒ one wave-by-wave pass.
- `--debug-first` — every Step 1b plan dispatch runs plan-issue's Step 4a diagnosis gate; absent ⇒ only `needs-debug` issues.

PATH D lifecycle (auto-flip plan-pending → plan-approved, collapsed inline execute, Step 8 skip) is owned by `## Dispatch routing by path tier (reference)` and `/pipeline:execute-issue-plan`.

## Slate constraints

Pre-hygiene belongs to `/pipeline:status`. Slate rules:
- `PIPELINE_LABELS_EXCLUDED` issues are always skipped.
- `PIPELINE_LABELS_LATER` / `PIPELINE_LABELS_HUMAN` / `PIPELINE_LABELS_BRAINSTORM` issues are reported under that stage, never processed.
- Blocked issues (blocked-by dependency unmerged) are skipped and reported "Blocked".
- On any unexpected failure (script error, API failure) stop and report enough detail to diagnose.

## Wave plan

Before any dispatch run `PIPELINE_REPO="$PIPELINE_REPO" bash ${CLAUDE_PLUGIN_ROOT}/scripts/plan-waves.sh --stage=plan <ready-issue-numbers>` and keep stdout as the wave plan. Waves run serially, issues within a wave in parallel; ordering is priority, then `blocked by #N` / `depends on #N`, then shared paths. `--stage=plan` skips file-conflict detection.

```
Wave 1: plan #11, #12, #13 in parallel
Wave 2: plan #14 (serial — shares skills/status/SKILL.md with #11)
Wave 3: plan #15 (serial — blocked by #14)
```

`PIPELINE_FULL_SEND_WAVE_PLANNING_ENABLED=false` (default `true`) falls back to one parallel blast. Step 1b reuses this plan.

## Usage gate

Read [references/usage-gate.md](references/usage-gate.md) at the first wave top. Decision line: `proceed`/`skip` → continue, `pause-5h`/`halt-7d` → obey.

## Headless contract

When `PIPELINE_HEADLESS=true`, fullsend and every dispatched stage MUST NOT end a turn on a question — apply the named default, log one `HEADLESS-DEFAULT: <site> decision=<what> reason=<why>` line in the turn's TEXT (never via `echo`), continue.

- **merge-policy** (Step 9 non-greenlight merge). `HEADLESS-DEFAULT: merge-policy decision=apply-greenlight-gate reason=flag-is-the-answer` — gate the green subset (`--manual-merge` opts out); leave the rest.
- **unread-config-knob** (config key with no read site). `HEADLESS-DEFAULT: unread-config-knob decision=ignore-and-continue reason=not-a-contradiction`.
- **ci-red-budget** (Step 6b `red-retry`/`red-budget-exhausted`). `HEADLESS-DEFAULT: ci-red-budget decision=autonomous-retry-then-flag reason=continue-the-wave`.
- **permission-denied** (`PermissionRequest` bridge timeout/deny, or a Bash result containing `denied by the Claude Code auto mode classifier`). `HEADLESS-DEFAULT: permission-denied decision=skip-step reason=classifier-deny site=<step> issue=#<N>` — retry an identical classifier-denied command ONCE, then skip the step, label unchanged, list it Flagged in Step 8's table, continue the slate; a bridge timeout/deny skips without retry.
- **ci-wait** (any PR-CI wait). `HEADLESS-DEFAULT: ci-wait decision=foreground-poll reason=print-mode-exits-on-idle` — poll FOREGROUND via `scripts/await-pr-checks.sh` then `timeout 590 gh pr checks --watch` until terminal.
- **requirement-ambiguity** (under-specified requirement). `HEADLESS-DEFAULT: requirement-ambiguity decision=<choice> reason=<why> issue=#<N>` — take the most conservative reading meeting the acceptance criteria; record it under the PR body's `**Assumptions:**`. Destructive or irreversible choice: never default; skip the step, list it Flagged.

## Campaign mode

Read [references/campaign-mode.md](references/campaign-mode.md) when `--campaign` is in argv.

## Greenlight matrix

On an Approved `/pipeline:evaluate-issue-pr` verdict fullsend auto-merges (merge-commit) iff all four hold; otherwise the PR waits for manual merge with a `block-*` token.

```
| # | Condition                                                | Source                              |
|---|----------------------------------------------------------|-------------------------------------|
| 1 | Latest `## Evaluation` has `**Verdict:** Approved`       | scripts/auto-merge-gate.sh          |
| 2 | Every statusCheckRollup entry `conclusion == SUCCESS`    | gh pr view --json statusCheckRollup |
| 3 | `mergeable == MERGEABLE`                                 | gh pr view --json mergeable         |
| 4 | `mergeStateStatus == CLEAN` (not BLOCKED/BEHIND/DIRTY/UNSTABLE) | gh pr view --json mergeStateStatus |
```

Each `block-*` arm (e.g. **block-base-mismatch**) and the evaluation order: `references/auto-merge-gate.md`, read before acting on one.

**Three opt-outs:** (1) `FULL SEND --manual-merge` — flag may appear anywhere in argv; (2) `/pipeline:evaluate-issue-pr <N> --manual-merge` — records the opt-out for the orchestrator's gate; a direct evaluator invocation never merges (finish via `scripts/finish-manual-merge.sh`); (3) a `manual-merge` issue label.

## Auto-merge ownership

`scripts/auto-merge-gate.sh` (`auto_merge_should_fire <issue> <pr>`) returns one token and performs NO merge. **THE ORCHESTRATOR fires the gate** at Step 7, ONE batched call per wave, every PR; `/pipeline:evaluate-issue-pr` posts a verdict and stops. Step 8 is the **fallback**: re-run the gate for any `pr-open` issue Step 7 did not merge. Release-please PRs go through Step 7b. A `block-*` PR is merged by hand (`gh pr merge <PR> --merge --delete-branch`), never squashed. Post-token procedure: [references/auto-merge-gate.md](references/auto-merge-gate.md).

1. **Plan**

   **1a. Ingest attachments.** Run the sanctioned `filter-trusted-comments.sh fetch-attachments` wrapper once per slate (a direct `fetch-issue-attachments.sh` call is hook-denied); idempotent, one line per issue:

   ```bash
   PIPELINE_REPO="$PIPELINE_REPO" bash "${CLAUDE_PLUGIN_ROOT}/scripts/fullsend-fetch-attachments.sh" <slate-issue-numbers>
   ```

   **1b. Dispatch plan (classify inline).** Wave by wave per `## Wave plan`, run `/pipeline:plan-issue N` for every ready issue with no pipeline label (one parallel `pipeline:stage-reader` Agent per issue, prompt `Read ${CLAUDE_PLUGIN_ROOT}/skills/plan-issue/SKILL.md and follow it for issue #<N>`, `description='plan-issue #<N> (PATH <X>)'`, or `plan-issue #<N>` pre-classification); wait for all. The planner consumes a fresh trusted `## Classification` (`createdAt >= issue.updatedAt`) or posts one and applies the path label — NO `/pipeline:classify-issue N` Agent. **PATH D exclusion.** Issues already carrying `quick-fix` or a `<!-- pipeline:path=D -->` marker are EXCLUDED here: their collapsed Step 6 Agent PRODUCES `## Classification`+`quick-fix` and `## Implementation Plan`+`plan-pending`. A planner-classified D lands `quick-fix`+`plan-pending`, takes the D auto-flip, and Step 6 CONSUMES those comments. The wave plan still includes D.
   - **Stage-model pin:** before EACH plan dispatch resolve the model:
     ```bash
     PLAN_SPEC=$(PIPELINE_REPO="$PIPELINE_REPO" bash "${CLAUDE_PLUGIN_ROOT}/scripts/resolve-stage-model.sh" <N> plan)
     ```
     It emits `ISSUE=`/`STAGE=`/`PATH=`/`MODEL=`/`REASON=`/`EFFORT=`. Always pass `model=$MODEL` `effort=$EFFORT`; unpinned inherits the session's; relay `REASON=`. plan ⇒ `PIPELINE_PATH_<X>_MODEL_PLAN` (A/B/C, unset ⇒ `opus`); W2 high-uncertainty forces `opus`. Effort: plan `medium`, evals `high`, W2 ⇒ `high`. Unlabelled ⇒ PATH=B; pre-labelled D skips this (its collapsed dispatch carries the EXECUTE model).
   - **Usage gate** at the top of every plan wave per `## Usage gate`.
   - **Plan prompt contract:** before the first plan dispatch, Read `references/dispatch-routing.md` **Dispatch prompt contract**; every plan-issue prompt carries it.
   - **`--debug-first` propagation:** under `--debug-first` each prompt appends ` --debug-first` after `for issue #<N>` (plan-issue Step 4a via `$ARGV`).
   - **Verify plan comments** after all plan agents complete:
     ```bash
     PLAN_COUNT=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/filter-trusted-comments.sh" --json <N> \
       | jq '[.comments[] | select(.body | contains("## Implementation Plan"))] | length')
     ```
     `PLAN_COUNT == 0` (regardless of `plan-pending`) ⇒ re-run `/pipeline:plan-issue N` once; still missing ⇒ "Skipped (plan not posted)".
2. **Evaluate plans** — run `/pipeline:evaluate-issue-plan N` for every `plan-pending` issue (parallel `pipeline:stage-reader`, prompt per the dispatch-routing.md plan-eval terminal contract, with `Read ${CLAUDE_PLUGIN_ROOT}/skills/evaluate-issue-plan/SKILL.md`, `description='evaluate-issue-plan #<N>'`); wait for all.

   **Stage-model pin** — always pass `model=$MODEL` `effort=$EFFORT`:
   ```bash
   PLAN_EVAL_SPEC=$(PIPELINE_REPO="$PIPELINE_REPO" bash "${CLAUDE_PLUGIN_ROOT}/scripts/resolve-stage-model.sh" <N> plan-eval)
   ```
   It emits `tier-max(plan model, PIPELINE_STAGE_MODEL_PLAN_EVAL)` (unset ⇒ `opus`): the **gate never lands below its producer** (`REASON=follows-producer`).
   **Gate arms:** before the first plan-eval dispatch, Read `references/dispatch-routing.md` **Plan gate**; apply its Step 2 arm per `PLAN_EVAL_SPEC`'s `SKIP=`/`GATE=`.
3. **Re-plan loop** — on "Revise": re-run `/pipeline:plan-issue N` then `/pipeline:evaluate-issue-plan N` (same descriptions), **each re-dispatch re-resolving its stage pin** (`resolve-stage-model.sh <N> plan` / `<N> plan-eval`, `model=$MODEL` `effort=$EFFORT`). Max 3 iterations; still failing ⇒ skip and flag.

   **Binding rule:** from round 2, the re-plan prompt quotes the `Revise` prescription verbatim with "apply exactly this; add no new scenarios, tests or sections"; the re-evaluate prompt says "verify only that the prescribed change landed; a new finding is a new round only if BLOCKING".

   `GATE=single` and `GATE=annotate` replace this loop with their Step 3 arm in `references/dispatch-routing.md` **Plan gate**.

4. **Approve** — ONE wave call for every `plan-reviewed` issue; it runs `transition-issue.sh --batch <N>... --to plan-approved --from plan-reviewed` (one `TRANSITION=` line each). Steps 2/3 call it with `--from plan-pending --comment "<text>"`:
   ```bash
   PIPELINE_REPO="$PIPELINE_REPO" bash "${CLAUDE_PLUGIN_ROOT}/scripts/fullsend-approve.sh" <issues now at plan-reviewed>
   ```
### Execute the slate WAVE BY WAVE (Steps 5–7 per wave)

Each wave's worktrees are cut from **`origin/<base>`'s tip** (Step 5's explicit `--base`), so wave N+1 inherits wave N's merged work.

**Pass A — wave order (`--stage=execute`; `PIPELINE_OPTIMISTIC_EXECUTE=false` re-enables file-conflict waving).** Parse the `Wave N:` lines:

```bash
PIPELINE_REPO="$PIPELINE_REPO" bash ${CLAUDE_PLUGIN_ROOT}/scripts/plan-waves.sh --stage=execute <approved-slate>
```

**Pass B — the edge map (`--emit-edges`).** Parse `EDGE #<N> blockers=<csv> files=<csv>` lines:

```bash
PIPELINE_REPO="$PIPELINE_REPO" bash ${CLAUDE_PLUGIN_ROOT}/scripts/plan-waves.sh --stage=execute --emit-edges <approved-slate>
```

Multi-issue waves print no per-issue reason strings.

Per wave N: usage gate, then Steps 5 → 6 → 6a → 6b → 7 on ONLY that wave's issues, then the inter-wave base refresh.

5. **Set up worktrees** — per wave-N issue, sequentially:

   ```
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/setup-worktree.sh [--base <base>] <branch-name> <issue-number>
   ```

   Both positionals required: `<branch-name>` is `feature/<slug>` (slug from the title, lowercase-hyphenated — the `skills/status/SKILL.md` "Branch and worktree naming convention"), `<issue-number>` a bare integer. Worked example:

   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/setup-worktree.sh --base "$PIPELINE_BASE_BRANCH" feature/gmail-ci-filter 81
   ```

   Always pass `--base`: it cuts from the fetched `origin/<base>` tip. **Next-branch routing:** `${PIPELINE_NEXT_LABEL:-next}` or legacy `next-major-release` ⇒ `--base "${PIPELINE_NEXT_BRANCH:-next}"`; else `--base "$PIPELINE_BASE_BRANCH"`. **Do NOT invoke with only the issue number** — `setup-worktree.sh 81` fails the branch-prefix guard. Later prompts name the printed `Branch:` line (may carry `PIPELINE_BRANCH_SUFFIX`), never `<branch-name>`.
6. **Execute (wave N)** — dispatch ONLY wave N's issues (no cross-wave concurrency); conflict-free same-wave issues run concurrently.

   **Split dispatch.** Resolve specs in ONE call, then dispatch the wave as ONE foreground message of inline `Agent`s (up to `INLINE_MAX_CONCURRENT=`) per `references/dispatch-routing.md` **Split dispatch**.

   ```bash
   PIPELINE_REPO="$PIPELINE_REPO" bash "${CLAUDE_PLUGIN_ROOT}/scripts/fullsend-dispatch-specs.sh" <wave-N issues>
   ```

   Before the first execute dispatch, Read `references/dispatch-routing.md` **Inline execute dispatch prompt contract** (every execute prompt carries it) and `references/post-dispatch-verification.md` **Per-dispatch clean-main attribution** (baseline before, `--since` check after, each execute `Agent`) and **Live config**.

6a. **Post-dispatch completion verification.** Read [references/post-dispatch-verification.md](references/post-dispatch-verification.md) once the inline batch returns, before Step 6b.

6b. CI-fix loop (wave N) — gated on `[ "${PIPELINE_CI_FIX_LOOP_ENABLED-true}" = "true" ] && [ "${PIPELINE_CI_CHECK_ENABLED-true}" = "true" ]` (colon-LESS: unset ⇒ ON, `=""` ⇒ OFF). Per wave-N `pr-open` issue run `PIPELINE_REPO="$PIPELINE_REPO" bash ${CLAUDE_PLUGIN_ROOT}/scripts/check-ci-fix-loop.sh <N>` and act on `ACTION=`:

   | ACTION | Behavior |
   |--------|----------|
   | `green` | leave it for step 7 (Evaluate PRs). |
   | `pending` | defer; single-pass full send treats it as green so step 7 runs. |
   | `red-retry` | autonomous mode: ONE foreground `Agent(subagent_type='pipeline:stage-executor', model=$MODEL, effort=$EFFORT, description='execute-issue-plan #<N> (CI-fix)', prompt='cd <worktree-absolute-path>; PIPELINE_CI_FIX_CONTEXT=<LOG>; then Read ${CLAUDE_PLUGIN_ROOT}/skills/execute-issue-plan/SKILL.md and follow it for issue #<N>')` (`DISPATCH`-line model/effort). Interactive mode: propose "re-dispatch executor on #N (CI red, retry budget <NEXT>/<BUDGET>)". |
   | `red-budget-exhausted` | issue is already labelled `human` by the helper; mark "Flagged (CI persistent failure)" in the final report; skip its evaluate-issue-pr. |

7. **Evaluate PRs (wave N)** — preflight every wave-N `pr-open` issue, run `/pipeline:evaluate-issue-pr N` for each `PREFLIGHT=ok`, then fire the gate (`## Greenlight matrix`).

   **Preflight.** One call per wave; each `PREFLIGHT issue=#N` line wraps `pr-eval-preflight.sh`'s verdict. `block` ⇒ dispatch nothing, report `block-<REASON>`; `PREFLIGHT=ok` ⇒ dispatch with the line VERBATIM in the prompt. Tokens and fallbacks: [references/pr-eval-preflight.md](references/pr-eval-preflight.md).
   ```bash
   PIPELINE_REPO="$PIPELINE_REPO" bash "${CLAUDE_PLUGIN_ROOT}/scripts/fullsend-preflight.sh" <wave-N pr-open issues>
   ```

   **Stage-model pin** — always pass `model=$MODEL` `effort=$EFFORT`:
   ```bash
   PR_EVAL_SPEC=$(PIPELINE_REPO="$PIPELINE_REPO" bash "${CLAUDE_PLUGIN_ROOT}/scripts/resolve-stage-model.sh" <N> pr-eval)
   ```
   `PIPELINE_STAGE_MODEL_PR_EVAL` (unset ⇒ `opus`) is a REAL pin; relay any stderr WARN.

   **PR-eval invocation mode.** Every path dispatches inline:
   1. **Inline `pipeline:stage-reader` `Agent(...)` (PATH A, PATH B, PATH C, PATH D).** Prompt: `cd <worktree-absolute-path>; then Read ${CLAUDE_PLUGIN_ROOT}/skills/evaluate-issue-pr/SKILL.md and follow it for issue #<N>`, plus `MANUAL_MERGE=1` for the opt-out.

   Before the first PR-eval dispatch, Read `references/pr-eval-preflight.md` **Inline PR-eval dispatch prompt contract**; every PR-eval prompt carries it.

   **Fire the merge loop per WAVE.** Once the wave's evaluators return, ONE foreground call (Bash `timeout: 600000`). It sources `scripts/auto-merge-gate.sh`, threads `PIPELINE_CAPABILITY_REFUSAL_SOURCES` via `check-capability-refusal.sh --resolve-sources`, then orders, rebases, waits for CI and gates each PR:
   ```bash
   PIPELINE_REPO="$PIPELINE_REPO" bash "${CLAUDE_PLUGIN_ROOT}/scripts/fullsend-merge-loop.sh" <wave-N issues whose evaluator returned>
   ```
   Obey its `LOOP:` lines per [references/auto-merge-gate.md](references/auto-merge-gate.md).
7b. **Auto-merge green release PRs (opt-in)** — after step 7 (Evaluate PRs), before step 8. Fires only when `PIPELINE_RELEASE_PR_AUTO_MERGE=true` (default **off**) AND a release PR has `ci=pass`.

   ```bash
   PIPELINE_REPO="$PIPELINE_REPO" PIPELINE_RELEASE_PR_AUTO_MERGE="${PIPELINE_RELEASE_PR_AUTO_MERGE:-false}" bash "${CLAUDE_PLUGIN_ROOT}/scripts/fullsend-release-prs.sh"
   ```

### Inter-wave base refresh (fetch-only, before wave N+1)

**Wait for wave N's PRs to merge before setting up wave N+1**, then:

```bash
git -C "$MAIN_REPO" fetch --quiet origin "$PIPELINE_BASE_BRANCH"
```

### Scoped halt-and-report (closure sourced from `--emit-edges`)

A wave-N PR that fails to merge does **not** halt every later wave:

- **Transient (defer, do NOT halt):** `block-ci` or `pending` — let Step 6b run to terminal; green ⇒ proceed, `red-budget-exhausted` ⇒ hard block.
- **Hard block (scoped halt):** `block-mergestate`, `block-mergeable`, `block-verdict`, `no-verdict`, `block-capability-refused`, `block-base-mismatch`, `block-labels-unread`, `block-cage-tests-diff`, or an exhausted CI retry budget.

**Dependency closure.** Seed `{blocked issue}`; walk the `EDGE` map to a fixpoint, adding any issue whose `blockers=` names a member or whose `files=` shares a path with one, **transitively** — computed from the emitted edges, NOT from the human-readable `Wave N:` lines. In-closure issues are reported `Skipped (depends on blocked #<N>)`; **independent later-wave issues outside the closure may still proceed**; merged work is never rolled back.

### Self-mutation callout

An issue editing the fullsend machinery is a self-mutation: it takes effect **only after merge** (and the operator's pull). Work happens in an isolated **worktree**.
8. **Park, then report.** Headless: first label every slate issue this run gave up on before `in-progress`, or the Stop guard reads it as unfinished: `H="${PIPELINE_LABELS_HUMAN:-human}"; bash "${CLAUDE_PLUGIN_ROOT}/scripts/transition-issue.sh" --batch <N>... --to "${H%%|*}" --comment "<reason>"`. Report — a summary table of every issue's final stage and flags, with a **Classification mismatch** column (current-label path vs recommended, when they diverged):
   ```
   FULL SEND COMPLETE
   ================================================================
   Issue  Title                    Classification mismatch   Auto-merged?   Result
   --------------------------------------------------------------------------------
   #N     <title>                  B / C (med)               no (block-ci)  PR approved / Flagged / Skipped (plan failed)
   #N     <title>                                            yes (step8)    PR merged
   ================================================================
   The `Auto-merged?` column reflects the per-PR gate outcome: `yes (step7)` — the orchestrator's Step 7 gate merged it when that PR's evaluator returned; `yes (step8)` — Step 8's fallback pass merged it; `no (<block-reason>)` — manual merge required.
   ```
9. **Stop** — do NOT merge unless the greenlight matrix held at Step 7 (or Step 8’s fallback pass). Wait for explicit user confirmation before any non-greenlight merge.

## Dispatch routing by path tier (reference)

Read [references/dispatch-routing.md](references/dispatch-routing.md) when resolving a path tier's dispatch shape.

## Merge orchestration (reference)

The Step 7 loop owns order, rebase and the title check. Hand-driving and Step 8 run the advisory overlap scan first (`detect_merge_overlap` pairwise, `recommend_merge_order` fewest-overlap-first; never blocks):

```bash
PIPELINE_REPO="$PIPELINE_REPO" bash "${CLAUDE_PLUGIN_ROOT}/scripts/fullsend-merge-order.sh"
```

Then per PR in `ORDER:`: `fullsend-merge-rebase.sh` → `fullsend-gate.sh` → `fullsend-merge-green.sh` / `fullsend-block-merge.sh`; a diverged base ⇒ `scripts/retarget-pr.sh`.
