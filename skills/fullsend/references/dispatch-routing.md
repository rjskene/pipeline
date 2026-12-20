# Dispatch routing by path tier

The per-path dispatch contract for the autonomous flow. `/pipeline:status` is read-only; fullsend owns all dispatch.

**Cost attribution key — every dispatch description carries the literal `#<N>`.** Binding on every orchestrator dispatch (classify, plan, plan-eval, execute, PATH C leaf, pr-eval, closing review): a bare integer attributes only via the narrow `issue|plan|eval <NN>` fallback, otherwise to nothing, and its cost vanishes from that issue's row. Canonical shapes: `classify-issue #<N>`, `plan-issue #<N>`, `evaluate-issue-plan #<N>`, `execute-issue-plan #<N>`, `execute-issue-plan #<N> target=<dir>/`, `evaluate-issue-pr #<N>`, `code review #<N>`. Suffixes are append-only (`(PATH B inline)`, `(PATH D collapsed inline tdd)`, `target=<dir>/`), and the description MUST BEGIN with its canonical stage token — `plan evaluation for #<N>` parses as `stage=plan`.

**Agent `subagent_type` namespacing convention.** One axis decides the prefix: **built-in vs plugin-provided**.

- **Harness built-ins are BARE**: `general-purpose`, `Explore`, `Plan`, `statusline-setup`. Do NOT namespace them.
- **Plugin-provided agents are NAMESPACED** `<plugin manifest \`name\`>:<agent frontmatter \`name\`>` — here `pipeline:tdd-implementer`, `pipeline:stage-reader`, `pipeline:stage-executor`. The bare form is absent from the registry and hard-fails at dispatch time.
- **Third-party plugin agents obey the same rule** (`<plugin>:<agent>`).
- **Resolution rule — DERIVE, never guess**: the namespace from the plugin's `.claude-plugin/plugin.json` `name`, the agent from its frontmatter `name:`. It is not host-dependent.
- **Guard:** `tests/test-dispatch-namespace-convention.sh` (forbidden set derived from the manifest's `agents[]`) and `tests/test-subagent-type-namespace.sh`.

**Stage agent types.** `pipeline:stage-reader` runs plan, plan-eval and pr-eval on every path (D included); `pipeline:stage-executor` runs execute on PATH A/B and PATH C inline. Both carry a narrow `tools:` list instead of the built-in catalogue. Every stage prompt names `${CLAUDE_PLUGIN_ROOT}/skills/<stage>/SKILL.md`; the orchestrator expands it to the absolute path before dispatch — never the literal placeholder — and the agent Reads it (the stage types carry no Skill tool). The built-in `general-purpose` stays for analyze-issues, evolve diagnose and the pre-PR reviewer. **Browser checks.** Both stage types and `pipeline:tdd-implementer` carry `mcp__playwright__*` and `mcp__plugin_pipeline_playwright__*` (their only MCP entries), so an issue whose `**Frontend changes:**` line is not `None` routes like any other (execute Step 6c, pr-eval Step 6).

**For planning and plan evaluation.** One `pipeline:stage-reader` per issue; `model=`/`effort=` from `resolve-stage-model.sh <N> plan` / `<N> plan-eval`:
     ```
     Agent(subagent_type='pipeline:stage-reader',
           model='<resolved-plan-model>',
           effort='<resolved-plan-effort>',
           description='plan-issue #<N> (PATH <X>)',
           prompt: 'Read ${CLAUDE_PLUGIN_ROOT}/skills/plan-issue/SKILL.md and follow it for issue #<N>. <terminal contract + HARNESS-FRICTION>')
     Agent(subagent_type='pipeline:stage-reader',
           model='<resolved-plan-eval-model>',
           effort='<resolved-plan-eval-effort>',
           description='evaluate-issue-plan #<N>',
           prompt: 'Read ${CLAUDE_PLUGIN_ROOT}/skills/evaluate-issue-plan/SKILL.md and follow it for issue #<N>. <terminal contract + HARNESS-FRICTION>')
     ```

**Dispatch prompt contract.** Each plan-issue prompt MUST end with a directive that the *only* valid terminal states are (a) `bash "${CLAUDE_PLUGIN_ROOT}/scripts/post-plan.sh" N <draft-file>` exited 0 → success line, or (b) it exited non-zero → FAILED line. Returning the plan body in chat is a failure — the plan exists only once `post-plan.sh` posted `## Implementation Plan` and applied `plan-pending`. Each plan-issue prompt also carries `SCRATCH=<project-abs>/.claude/scratch/plan-<N>` (per-issue temp dir, so concurrent planners never share temp names). **Friction capture:** the prompt MUST also direct the subagent to end its report with zero or more `HARNESS-FRICTION: <what the doc/hook said> | <what was true>` lines.

**Plan-eval terminal contract (mandatory).** Each `evaluate-issue-plan` prompt MUST end with: the *only* valid terminal states are **(a)** a `## Plan Evaluation` comment with an explicit `**Verdict:** Approve|Revise` line — on Approve the evaluator also runs `transition-issue.sh <N> --to plan-reviewed --from plan-pending`; Revise leaves `plan-pending` untouched (by design — the orchestrator's gate arm approves or re-plans); **(b)** a FAILED line. Returning the evaluation in chat is a failure. Each prompt also carries `SCRATCH=<project-abs>/.claude/scratch/plan-eval-<N>`. **Friction capture:** end with zero or more `HARNESS-FRICTION: <what the doc/hook said> | <what was true>` lines.

**Plan gate.** `SKILL.md` Steps 2 and 3 read `SKIP=` and `GATE=` from `PLAN_EVAL_SPEC` and apply these arms.

At Step 2 (Evaluate plans):

**Trust profile:** `PLAN_EVAL_SPEC` carries `SKIP=true` (`PIPELINE_TRUST_PROFILE=lean`, non-W2 PATH A/D) ⇒ do NOT dispatch: run `transition-issue.sh <N> --to plan-approved --from plan-pending --comment "plan-eval skipped: lean profile"` (Step 4's helper) and record `plan_eval=skip`.
**Plan gate:** read `GATE=<full|single|none|annotate>` (absent ⇒ `annotate`). `GATE=none` → the `SKIP=true` path via `transition-issue.sh`, comment `plan-eval skipped: plan-gate=none`, record `plan_eval=skip`. `GATE=single` → evaluate ONCE, then Step 3's capped arm. `GATE=full` → the full loop. `SKIP=true` wins.
**Plan gate — annotate:** `GATE=annotate` → evaluate exactly once, then Step 3's annotate arm (approve via `transition-issue.sh`). `SKIP=true` still wins.

At Step 3 (Re-plan loop), on `Revise`:

**Plan gate:** `GATE=single` ⇒ ONE evaluate + ONE binding re-plan, then approve HERE via `transition-issue.sh` (`plan-pending`→`plan-approved`), no second evaluate; record `plan_rounds=1`. `GATE=full` keeps the 3-iteration cap.

**Plan gate — annotate:** under `GATE=annotate` a `Revise` triggers NO re-plan: approve HERE via `transition-issue.sh` (`plan-pending`→`plan-approved`) `--comment "plan-eval: Revise carried into execute (plan-gate=annotate)"`, record `plan_gate=annotate`, `plan_rounds=1`; execute applies `**Recommendations:**` as binding amendments. Exception: `**Scope:** structural` runs ONE binding re-plan, then approves without re-evaluating.

**For PR evaluation (pr-open → evaluated).** The worktree already exists; route by tier. **Every** shape carries `model=$MODEL` `effort=$EFFORT` from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/resolve-stage-model.sh" <N> pr-eval` (`PIPELINE_STAGE_MODEL_PR_EVAL`, unset ⇒ `opus`):
   - **PATH A** (`docs-only`): dispatch inline:
     ```
     Agent(subagent_type='pipeline:stage-reader',
           model='<resolved-pr-eval-model>',
           effort='<resolved-pr-eval-effort>',
           description='evaluate-issue-pr #<N> (PATH A inline)',
           prompt: 'cd <worktree-absolute-path>; then Read ${CLAUDE_PLUGIN_ROOT}/skills/evaluate-issue-pr/SKILL.md and follow it for issue #<N>. <worktree-path>=<abs path>, slug=<slug>. MANUAL_MERGE=<0|1>')
     ```
   - **PATH B** (standard): dispatch inline:
     ```
     Agent(subagent_type='pipeline:stage-reader',
           model='<resolved-pr-eval-model>',
           effort='<resolved-pr-eval-effort>',
           description='evaluate-issue-pr #<N> (PATH B inline)',
           prompt: 'cd <worktree-absolute-path>; then Read ${CLAUDE_PLUGIN_ROOT}/skills/evaluate-issue-pr/SKILL.md and follow it for issue #<N>. <worktree-path>=<abs path>, slug=<slug>. MANUAL_MERGE=<0|1>')
     ```
     The execute Agent and the PR-eval Agent are SEPARATE inline contexts — an agent must not evaluate its own work.
   - **PATH C** (`multi-task`): inline `Agent(subagent_type='pipeline:stage-reader', model=$MODEL, effort=$EFFORT, ...)` as PATH B.
   - **PATH D**: PR evaluation stays `pipeline:stage-reader` (NOT `tdd-implementer`) — `Agent(subagent_type='pipeline:stage-reader', model=$MODEL, effort=$EFFORT, ...)`, shape identical to PATH A.

**Split dispatch for PATH D + PATH B + PATH C.** The wave's conflict-free PATH A/B/D issues — and PATH C — fan out as a **concurrent inline `Agent` batch in the FOREGROUND**, in **ONE message** up to the resolver's `INLINE_MAX_CONCURRENT=` header (`all` ⇒ every conflict-free issue in the wave); under a cap, one dispatch per hand-back. Resolve specs in ONE call, then dispatch per `## Dispatch routing by path tier (reference)` with `model=$MODEL` `effort=$EFFORT` from the `DISPATCH` line: PATH A/B — ONE `Agent(subagent_type='pipeline:stage-executor', model=$MODEL, effort=$EFFORT, description='execute-issue-plan #<N> (PATH B inline)', ...)` (`(PATH A inline)` on A) applying the `tdd-implementer` discipline and the FULL suite before `gh pr create`. PATH C, `PATH_C_FANOUT=off` (default) — ONE `Agent(subagent_type='pipeline:stage-executor', model=$MODEL, effort=$EFFORT, description='execute-issue-plan #<N> (PATH C inline)', ...)` as B; `PATH_C_FANOUT=on` — one `Agent(subagent_type='pipeline:tdd-implementer', model=$MODEL, effort=$EFFORT, ...)` per `target=<dir>` in its OWN per-leaf worktree (`scripts/path-c-split-worktree.sh`), same header bound. PATH D — `Agent(subagent_type='pipeline:tdd-implementer', model=$MODEL, effort=$EFFORT, ...)`. It is **one collapsed inline Agent** carrying classify+plan+execute forward in one context — not three separate dispatches; it CONSUMES carried-forward `## Classification`/`## Implementation Plan` comments, producing them only when absent. pr-eval stays a separate inline agent on every path (evaluator independence).

**Inline execute dispatch prompt contract.** Each inline PATH A/B/D (and PATH C under PATH_C_FANOUT=off) execute-issue-plan prompt MUST end with: the *only* valid terminal states are **(a)** PR opened and issue flipped to `pr-open`, reporting PR number + test status; **(b)** a FAILED line. Narrating an intention to "wait" — or returning prose instead of commit → push → `gh pr create` → label flip — is a **failure**: the turn ends when tool calls stop, so run to completion or block via foreground Bash. It MUST carry: stage ONLY plan paths via `git add <paths>`, never `git add -A|.|-u`; run `bash "${CLAUDE_PLUGIN_ROOT:-.}/scripts/check-cross-cutting-guards.sh"` pre-PR, abort on failure; the `tdd-implementer` discipline (failing test, `$PIPELINE_TEST_CMD` red, minimum impl, green, commit; ALL plan deliverables; FULL suite green before `gh pr create`). **Closing-review dispatch directive.** The resolver's `PRE_PR_REVIEW=` is truth: `on` ⇒ the execute agent runs Step 8's review before `gh pr create`, description `code review #<N>`; `off` ⇒ carry `PRE_PR_REVIEW=off`, log `PRE-PR-REVIEW: skipped reason=knob`. PATH D excluded. It may edit tests the plan names under `**Test changes:**`; one it finds WRONG is reported, never contorted around. **Git-anchoring + branch-assert.** Anchor every git command `git -C <worktree-abs-path>`; before ANY commit assert `git -C <worktree-abs-path> symbolic-ref --short HEAD` is the feature branch, else **STOP and report**. **Worktree-index staging.** `git -C <worktree-abs-path> add <paths>` into its OWN worktree index — never a bare `git add`, never `git -C <main-repo> add`. **Never `run_in_background` a test run.** Run `$PIPELINE_TEST_CMD` in the FOREGROUND with Bash `timeout: 600000` — the project command, never a plugin script; if it splits, run slices as sequential foreground calls, all green, exporting no `PIPELINE_*`. Split it instead of backgrounding it. No `| tail`/`| head` on commit-gating commands; wait via `${CLAUDE_PLUGIN_ROOT}/scripts/wait-for-sentinel.sh`, never `sleep`/`read -t`. **No hypothesised concurrent writer.** If changes turn up somewhere you did not expect, report the observed facts (`git -C <dir> status --short`, `log --oneline -5`, the commands you ran) and STOP; never blame a hypothesised concurrent writer you have not directly observed — the likely cause is your own unanchored `git`. **Boot-fence `CLAUDE_PLUGIN_ROOT`.** `${CLAUDE_PLUGIN_ROOT}` is valid only in a Bash call that ran the Boot fence first. **Friction capture:** end the report with zero or more `HARNESS-FRICTION: <what the doc/hook said> | <what was true>` lines. **One test file per `bash` invocation.** **Headless:** under `PIPELINE_HEADLESS=true` never end your turn on a question — apply the documented default, log `HEADLESS-DEFAULT: <site> decision=<what> reason=<why>`, continue.

**For execution (plan-approved → worktree setup).** After the worktree is set up, route by tier:
   - **PATH A** (`docs-only`): dispatch inline; `model=$MODEL` from `scripts/resolve-execute-dispatch.sh <N> A` (`PIPELINE_PATH_A_MODEL_EXECUTE`, unset ⇒ `opus`):
     ```
     Agent(subagent_type='pipeline:stage-executor',
           model='<resolved-model>',
           effort='<resolved-effort>',
           description='execute-issue-plan #<N> (PATH A inline)',
           prompt: 'cd <worktree-absolute-path>; then Read ${CLAUDE_PLUGIN_ROOT}/skills/execute-issue-plan/SKILL.md and follow it for issue #<N>. <worktree-path>=<abs path>, slug=<slug>. PRE_PR_REVIEW=<on|off> OUTDIR=<dir>')
     ```
   - **PATH B** (standard): dispatch inline — resolver-driven via `scripts/resolve-execute-dispatch.sh`. ONE execute agent (see **Per-path execute MODEL routing** below):
     ```
     Agent(subagent_type='pipeline:stage-executor',
           model='<resolved-model>',
           effort='<resolved-effort>',
           description='execute-issue-plan #<N> (PATH B inline)',
           prompt: 'cd <worktree-absolute-path>; then Read ${CLAUDE_PLUGIN_ROOT}/skills/execute-issue-plan/SKILL.md and follow it for issue #<N>. <worktree-path>=<abs path>, slug=<slug>. PRE_PR_REVIEW=<on|off> OUTDIR=<dir>')
     ```
     It applies the `tdd-implementer` discipline per plan task, completes ALL plan deliverables, and runs the FULL local suite green before `gh pr create`. `model=` defaults to `opus` when `PIPELINE_PATH_B_MODEL_EXECUTE` is unset. `PIPELINE_PATH_B_ELIGIBLE_SCOPE` defaults to `all`; a W2 carve-out always pins opus (`model=opus`).
   - **PATH C** (`multi-task`): dispatch inline by DEFAULT — resolve ONCE via `scripts/resolve-execute-dispatch.sh <N> C` and branch on the `DISPATCH` line's `PATH_C_FANOUT=` token. **`PATH_C_FANOUT=off` (default):** ONE `Agent(subagent_type='pipeline:stage-executor', model=$MODEL, effort=$EFFORT, description='execute-issue-plan #<N> (PATH C inline)', prompt: 'cd <worktree-absolute-path>; then Read ${CLAUDE_PLUGIN_ROOT}/skills/execute-issue-plan/SKILL.md and follow it for issue #<N>. <worktree-path>=<abs path>, slug=<slug>. PRE_PR_REVIEW=<on|off> PATH_C_FANOUT=off OUTDIR=<dir>')` exactly as PATH B (`PIPELINE_PATH_C_MODEL_EXECUTE`, unset ⇒ `opus`); it runs the `target=<dir>` tasks sequentially and owns Step 8, push, `gh pr create` and labels; no `path-c-split-worktree.sh`. **`PATH_C_FANOUT=on`:** every leaf gets the same `model=$MODEL` `effort=$EFFORT`; the orchestrator fans out one `Agent(subagent_type='pipeline:tdd-implementer', model='<resolved-model>', effort='<resolved-effort>', description='execute-issue-plan #<N> target=<dir>/ ...', prompt: 'cd <leaf-worktree>; target=<dir>/ ...')` per `target=<dir>`, **each in its OWN per-leaf worktree** (`scripts/path-c-split-worktree.sh setup`) so leaves never share a git index, up to the `INLINE_MAX_CONCURRENT=` bound. Then `path-c-split-worktree.sh reassemble <feature-worktree> <target>...` (cherry-pick; a conflict signals non-disjoint targets), `teardown`, push, `gh pr create`, labels. The orchestrator runs Step 8 itself per `PRE_PR_REVIEW=` (`off` ⇒ log `PRE-PR-REVIEW: skipped reason=knob`) — never as a leaf, since `tdd-implementer` has no `Skill` tool. **Cost attribution — dispatch descriptions are the attribution key:** every leaf is described `execute-issue-plan #<N> target=<dir>/ …`. The orchestrator MUST NOT `Edit`/`Write` impl files (a contract; no hook enforces it).
   - **PATH D** (`quick-fix`): dispatch inline via `Agent(subagent_type='pipeline:tdd-implementer', model=$MODEL, effort=$EFFORT, description='execute-issue-plan #<N> (PATH D collapsed inline tdd)', prompt: 'cd <worktree-absolute-path>; then follow ${CLAUDE_PLUGIN_ROOT}/skills/execute-issue-plan/SKILL.md for issue #<N>. <worktree-path>=<abs path>, slug=<slug>. OUTDIR=<dir>')` `model=$MODEL` from `scripts/resolve-execute-dispatch.sh <N> D`. The bare `tdd-implementer` does NOT resolve.

     **Collapsed-D ceremony.** **One collapsed inline `Agent`** doing **classify+plan+execute** in one carried-forward context — NOT three separate dispatches. pr-eval stays a SEPARATE inline agent (evaluator independence). Width per the `INLINE_MAX_CONCURRENT=` header (Step 6): ONE message, `all` ⇒ the whole wave. Consume-or-produce: upstream `## Classification` / `## Implementation Plan` comments are read when present, produced only when absent.

   - **Per-path execute MODEL routing — SINGLE-SOURCE resolver.** Before any PATH A/B/C/D **execute** `Agent` (every PATH C leaf carries the SAME model), do **NOT** hand-apply the model decision; consume the resolver's tokens **verbatim**. One wave call (`scripts/fullsend-dispatch-specs.sh <N>...`) derives the PATH from the label (`docs-only`→A, `multi-task`→C, `quick-fix`→D, else B) and prints, after an `INLINE_MAX_CONCURRENT=<n|all>` header line (`PIPELINE_INLINE_MAX_CONCURRENT`, default 0 = all), one `DISPATCH issue=#<N>` line of `scripts/resolve-execute-dispatch.sh` tokens: `MODEL=`, `EFFORT=`, `PRE_PR_REVIEW=`, `PATH_C_FANOUT=` (PATH C only), `OUTDIR=`, plus advisory `ELIGIBLE=`/`SCOPE=`/`REASON=` (it always exits 0).
     - **ALWAYS pass `model=$MODEL` `effort=$EFFORT`** on the execute `Agent(...)`; unpinned inherits the session's. `EFFORT=` defaults `high` (`PIPELINE_PATH_B_EFFORT_EXECUTE` / `PIPELINE_PATH_D_EFFORT_EXECUTE`; W2 ⇒ `high`).
     - **One execute agent** in the worktree, described `execute-issue-plan #<N>`.
     - **Relay `PRE_PR_REVIEW=` verbatim into the A/B (and PATH C PATH_C_FANOUT=off) execute prompt** — the agent keys Step 8 off it, never off env.
     - **Relay `OUTDIR=` verbatim into every inline execute prompt (A/B/C-off/D)** — the executor writes test logs under it.
     - **Relay `ELIGIBLE=`/`SCOPE=`/`REASON=` in the run log.**
     - **Trust profile:** log one `TRUST-PROFILE: profile=<p> issue=#N plan_eval=<run|skip> plan_gate=<full|single|none> plan_rounds=<k>` line per issue — `profile` is `PIPELINE_TRUST_PROFILE` (unset ⇒ `strict`), `plan_eval=skip` iff Step 2 skipped it, `plan_gate` the resolved `GATE=`, `k` the evaluate dispatches made.

     The resolver folds the per-path knobs (`PIPELINE_PATH_A_MODEL_EXECUTE`, `PIPELINE_PATH_B_MODEL_EXECUTE`, `PIPELINE_PATH_C_MODEL_EXECUTE`, `PIPELINE_PATH_D_MODEL_EXECUTE`) into one spec; each knob unset or empty defaults to `opus` (`REASON=default-opus`), and an explicit value (e.g. `=sonnet`) is honored verbatim. `PIPELINE_PATH_B_ELIGIBLE_SCOPE`, when unset or empty, defaults to `all` (opt-out `=low-blast`). For PATH D the W2 check is unconditional. Carve-outs reuse `scripts/path-b-execute-eligible.sh` + `scripts/_high-uncertainty-match.sh`:
     - **W2 high-uncertainty → Opus.** A PATH B `high-uncertainty` REASON, or a PATH D issue matching `HIGH_UNCERTAINTY_RE` (`concurrency`/`auth`/`lock`/`race`/`deadlock`/`security`/`crypto`/`migration`/`data-loss`), resolves `MODEL=opus`.
     - **PATH B `low-blast` lane.** `ELIGIBLE=<low-blast|high-blast>` is a dispatch-time estimate. Under `SCOPE=low-blast`, a `high-blast` PATH B pins opus (`model=opus`); under `SCOPE=all` the verdict is advisory.

     **pr-eval is NEVER defaulted to Sonnet.** The pr-eval dispatch is never gated by these execute knobs: it is pinned `opus` via `PIPELINE_STAGE_MODEL_PR_EVAL` (`resolve-stage-model.sh <N> pr-eval`). The execute resolver rejects stage words (exit 2), so it cannot emit a pr-eval model.
