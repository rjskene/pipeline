# Operator playbook — dogfood gotchas & recovery

Durable operational lessons for driving the pipeline on the dogfood host. These
are things that bit a real run and the recovery that worked — kept in the repo
(not in per-operator auto-memory) so they survive operator/session turnover.

Related docs: [dogfood-setup.md](dogfood-setup.md) (install + symlink mechanics),
[plugin-architecture.md](plugin-architecture.md) (`CLAUDE_PLUGIN_ROOT` resolution
+ staleness), [release-cadence.md](release-cadence.md) (release gotchas),
[cost-architecture.md](cost-architecture.md) (ceremony-vs-cost framing).

---

## 1. Project-boundary rules (no guard hook enforces them)

The pipeline ships **no path-boundary or deletion hook** (#1418) — the rail is
the session's own permission mode. These boundary rules still bite, because the
harness classifier enforces them from outside the pipeline:

- **Write monitor/scratch output INSIDE the project boundary, never the system
  temp dir.** An inline execute agent that backgrounds a test monitor to a temp
  path and then tries to `Read` it can be denied and drop out — the root cause
  of the test-wait drop-out in the next section. Write scratch under
  `.claude/scratch/`.
- **Keep worktrees under the project root** (`.claude/worktrees/`), and call a
  script's worktree-local copy (`./scripts/derive-pr-title.sh <N>`) rather than
  a main-checkout absolute path — every worktree mirrors `scripts/`.
- **Release promotion lane (#1356).** `enforce-base-branch.py`, a surviving
  guard, denies every `gh pr create`/`gh pr edit --base` off the worktree base
  except the exact promotion shape
  `--base <PIPELINE_RELEASE_BRANCH> --head <PIPELINE_BASE_BRANCH>`; omit
  `--head` and it still blocks. See docs/release-cadence.md step 2.
- **Auditing a denial (#1352).** A surviving guard's denial appends a record to
  the gated `.claude/logs/hook-denials.jsonl` — see
  [docs/observability.md](observability.md#hook-denial-log). A permission-mode
  denial leaves no record there, so an unexplained boundary block with nothing
  in that log came from the harness, not from a pipeline hook.

## 2. Executor wedge classes & recovery

Dispatched executors (`claude -p` workers and inline `Agent` subagents) wedge in
a few recurring ways. Triage by the **commit count**, not the pane — a frozen
pane alone is not a stall. (The `--spawn` tmux run-queue and its `agent-stalled`
events were removed in #1636; the `claude -p` classes below still apply to the
calibration / evolve launchers.)

- **Healthy `claude -p` looks stalled.** A live headless worker shows
  `STAT Sl+`, `WCHAN ep_poll`, ~5% CPU, and a pane/log frozen at the spawn header
  (`-p` buffers output, no TUI paint). That is API-bound and **healthy**. The
  true progress signal is `git -C <worktree> log <base>..HEAD` advancing. Do NOT
  kill a `-p` worker on a frozen pane alone.

- **`pgrep`/`grep` self-match spin-loop.** Symptom: process
  tree alive + **no new commits** for many minutes + a `bash → sleep` child whose
  sleep PID increments each check. Cause: the agent improvised a wait-loop like
  `until ! pgrep -f "for t in tests/test"; do sleep 5; done` — `pgrep -f` matches
  the polling shell's OWN command line, so the condition never clears. Inspect
  `cat /proc/<pid>/cmdline | tr '\0' ' '`; if it is a self-match poll loop,
  `kill <bash-pid>` the spin-loop subscript ONLY. Control returns to the
  executor's Bash tool-call and it recovers. Do NOT kill the parent `claude`.

- **Early-hang.** Worker boots, writes its ~200-byte session header, makes one
  `gh` call, then idle-sleeps: `STAT=Sl+`, ~13s CPU over many minutes, log frozen
  at the boot header, **zero commits**, no spin-loop child. The claude turn
  itself stalled (likely API stream stall). Recovery: kill the worker + retry
  once. Distinguish from the benign buffered false-stall by commit count (a
  healthy sibling shows the same blank pane but *advancing* commits).

- **Re-dispatch can DIVERGE, not wedge.** A fresh `claude -p` worker re-reading a
  plan comment can latch onto issue-title phrasing over the plan body and build a
  coherent but **entirely unrelated** feature. Recovery playbook:
  1. **Salvage** the off-plan commits — `git branch <salvage>` at worktree HEAD,
     push, file an issue noting "implementation branch exists for adoption" (the
     build cost is sunk; don't toss coherent work).
  2. **Reset** the issue's branch — pull base, `git reset --hard origin/<base>`.
  3. **Re-execute plan-pinned** — an inline execute `Agent` (`pipeline:stage-executor`
     by default since #1530; `tdd-implementer` per leaf under
     `PIPELINE_PATH_C_FANOUT=true`) pointed at the worktree, the approved plan
     embedded, plus an **absolute file tripwire**: "you may create/edit ONLY
     these N files; if implementing needs any other file, or you find yourself
     building a feature not described, STOP and report." The orchestrator then
     opens the PR + labels (tdd-implementer is a leaf and won't). The recovery
     emphasis is the plan-pinning + file tripwire — not inline-vs-queue novelty;
     re-running a spawned worker that re-reads the comment is what diverged, so
     keep the re-execute plan-pinned rather than comment-driven.

- **Inline execute narrate-and-yield at the test-wait step.** Inline
  `general-purpose` PATH-B execute agents background a test monitor whose stdout
  lands under `/tmp`, try to `Read` it (boundary-blocked, §1), then yield —
  leaving work committed but unpushed, no PR, issue stuck `in-progress`.
  **Pre-empt it in the dispatch prompt:** "When you reach the test-wait step, run
  the suite SYNCHRONOUSLY (foreground, read its exit code directly) — do NOT
  background a monitor and Read its `/tmp` output; do NOT narrate-and-yield."
  Recovery when it already dropped: inspect the worktree for commits, then
  re-dispatch with an explicit "finish: run suite blocking → push →
  `gh pr create` (base = base branch) → flip `pr-open`" instruction.

  > Also recurring: stray untracked `.claude/migration-cleanup-claudemd.{patch,txt}`
  > get synced into every worktree — tell executors to leave them untracked,
  > never commit them.

## 3. Hand-driving raw scripts

When hand-driving the pipeline (dispatching agents + scripts manually instead of
via `/pipeline:fullsend`, e.g. because the orchestrator session serves stale
cached `Skill()` bodies — see [dogfood-setup.md](dogfood-setup.md)), a bare
`bash scripts/<x>.sh` does NOT get the skill's `## Boot` setup. Export the two
vars by hand:

```bash
source ./pipeline.config
export PIPELINE_REPO=<owner>/<repo>
export CLAUDE_PLUGIN_ROOT=<repo-working-tree>   # in dogfood the repo tree IS the plugin root
```

- Scripts that resolve sibling scripts need `CLAUDE_PLUGIN_ROOT` — the skill
  boot's `_resolve-plugin-root.sh` only runs inside a `Skill()` invocation, not a
  bare Bash call.
- `PIPELINE_REPO` does not reliably propagate into subshells; `export` it (also
  bites `post-plan.sh`, `derive-pr-title.sh`, `setup-worktree.sh`,
  `cleanup-worktree.sh`, `auto-merge-gate.sh`).
- Stale skill bodies are no longer a reason to hand-drive: run each campaign in a
  fresh `trunk` session ([dev-structure.md](dev-structure.md)).

## 4. Subagent type availability

No plugin ships a dedicated reviewer agent type to dispatch. `skills/execute-issue-plan/SKILL.md` Step 8b is the rule: `general-purpose` + the inline reviewer prompt shape, description `code review #<N>` (the cost-attribution key).

## 5. Standalone `execute-issue-plan` in a worktree

When `/pipeline:execute-issue-plan <N>` is invoked directly inside a feature
worktree (not inherited from `/pipeline:fullsend`), the boot
`source ./pipeline.config` may fail — `pipeline.config` is gitignored +
host-specific, and the main checkout's copy is not a worktree's to reach for.
`setup-worktree.sh` now copies `pipeline.config` into each worktree (#529), so
this is largely closed; if vars still resolve empty, derive state instead of
stopping:

- `PIPELINE_REPO` from `git remote -v`.
- `PIPELINE_BASE_BRANCH` from the worktree's `.claude/base-branch` file.
- Test cmd: shell repo, no `package.json` — CI runs
  `scripts/check-no-consumer-claude-writes.sh` and the `tests/test*.sh` loop.
  No separate typecheck step.
- Pass `PIPELINE_REPO` explicitly to helpers that need it
  (`PIPELINE_REPO=<owner>/<repo> ./scripts/derive-pr-title.sh <N>`).

## 6. PATH C delegation hook — retired (#1635)

Retired (#1635): the hook only fired under the legacy `spawn-claude.sh` transport, so it never guarded an inline PATH C run.
Under `PIPELINE_PATH_C_FANOUT=true` the orchestrator MUST NOT edit impl files — a written contract, no hook.

## 7. Label set (`labels.psv`) — four test files

The canonical label set lives in `shared/consumer-contract/labels.psv` (#1627);
`scripts/doctor.sh` loads it into `LABEL_TABLE` at startup. Changing it
requires updating **three** tests beyond the file itself:

1. `tests/test-doctor-fix-labels.sh` — the Case A count literal + append the row
   to the `expected=( ... )` array.
2. `tests/test-doctor-script.sh` — the `ALL_LABELS_JSON` fixture, the Case 5a/5c
   `labels_exist status=pass detail=N/N` assertions, AND the `OVERRIDE_JSON`
   payload in Case 5c. (`doctor.sh`'s own count is dynamic
   `${#LABEL_TABLE[@]}`, so the all-clean case fails when the fixture is stale.)
3. `tests/test-init-script.sh` — the Case 9 `gh label create` count literal
   (`/pipeline:init` delegates to `doctor.sh --fix labels`).

Plus `tests/test-consumer-contract.sh` — the L1 row-count literal (17) and the
D2 check that every label name appears in `docs/consumer-contract.md`.

When planning a label-set change, list `labels.psv`, `docs/consumer-contract.md`
and ALL FOUR test files.

## 8. Campaign / wave operations

Per-path concurrency caps govern a campaign (`/pipeline:fullsend --campaign`,
#647) — coordinated fullsends run wave-by-wave to merge, dependency-ordered.

- **Two equivalent entry points, one machinery (#904).** A campaign starts via
  either `/pipeline:fullsend --campaign` or the standalone `/pipeline:campaign`
  — they execute the IDENTICAL coordinated-leg loop (same caps, autonomy, and
  two-layer dedup contracts). The leg-loop prose lives ONCE in
  `skills/fullsend/SKILL.md` `## Campaign mode`; `skills/campaign/SKILL.md`
  defers to it, so the two routes can never drift. Neither is deprecated.

- **Caps apply to ALL dispatch stages, not just execute.** The "classify/plan are
  read-only ⇒ a flat parallel blast is free" assumption does NOT hold under a
  rate-limit budget: read-only agents consume the same budget. Batch/serialize
  classify and plan under the same caps as the execute legs. Typical caps: ≤2
  PATH B/C issues per wave, ≤4 PATH A/D per wave; parallelize within a wave by
  default, serialize only on dependency or file-conflict edges.
- **`/compact` at every wave boundary** during multi-wave campaigns. Context
  bloat across waves degrades planning quality and re-introduces earlier
  mistakes. Compact after a wave's PRs merge, before kicking off the next wave —
  the wave boundary is the natural seam (mid-wave compaction risks losing
  in-flight execution state).
- **Usage gate auto-pauses/resumes a campaign near the plan limit.** Wave/leg
  boundaries run `scripts/usage-gate.sh`; see [docs/usage-gate.md](usage-gate.md)
  for the pause/halt decision precedence and recurring re-check resume.

## 9. Dogfood instrumentation — no consumer crud

Self-improvement / measurement / observability work for this repo is built as
**repo-local dogfood**: new `scripts/` + `tests/` + a host-local cron, computing
signals **retroactively** over already-existing substrate (`git`, `gh`,
`.claude/logs/`) where possible — NOT as edits to the published skills/runtime,
and with **zero footprint in consumer repos**. (Plugin install clones the whole
tree into the consumer's plugin *cache*; dogfood scripts referenced by 0 skills
sit inert there, fine — but nothing may write to a consumer's own `.claude/`
working tree.) See CLAUDE.md "Namespace discipline" + "Observability".

A narrow runtime edit is acceptable ONLY when it rides infrastructure that
already exists and is already gated, with zero marginal consumer footprint (e.g.
adding a column to a write that is already wrapped in `if pipeline_logging_enabled`,
default `PIPELINE_LOGS_ENABLED=false` ⇒ logging off ⇒ no line ⇒ no crud). The
test is "does this add a new file / new write path / consumer-visible artifact,"
not "does this touch a shipped file."

## 11. Windows/MSYS CRLF-jq gotcha

On Windows/MSYS, `jq` emits a trailing carriage return (`\r`) at every
`jq -r` → shell boundary. A value captured with `VAR=$(... | jq -r ...)` then
carries an invisible trailing `\r`, which silently corrupts downstream numeric
comparisons, `case`/`[ = ]` status reads, label matches, and path
concatenations — the failure looks like a logic bug, not an encoding bug, because
the CR is invisible in most output. This bit many scripts across the tree.

- **Convention: strip-CR at every `jq → shell` boundary.** Any value that crosses
  from `jq -r` into a shell variable or `case`/test must be CR-stripped (e.g.
  `tr -d '\r'`, `${VAR%$'\r'}`, or an equivalent) right at the capture site — not
  later, and not only in the one script that happened to fail. The #1158 sweep
  applied this convention across the affected scripts; #1153/#1155/#1161/#1163/#1171
  were the incremental hardening PRs that closed the remaining `jq → shell`
  boundaries one surface at a time.
- **Where it hides.** Numeric/status/label reads are the usual victims: a status
  token that should equal `pass` compares unequal because it is actually
  `pass\r`; a PR-number arithmetic step fails because the number is `123\r`. When
  a comparison that "should" hold fails only on the Windows/MSYS host, suspect a
  CR before suspecting the logic.

## 12. Headless / unattended runs (issue #1286)

Headless mode is on by default (#1785): `PIPELINE_HEADLESS` defaults to `true`
in every project that has a `pipeline.config`. To opt out, set
`PIPELINE_HEADLESS="false"` there; a value in the environment wins over the
config. While it is on, fullsend and every stage it dispatches must
not end a turn on an operator question — at each of the six decision sites
(`merge-policy`, `unread-config-knob`, `ci-red-budget`, `permission-denied`,
`ci-wait`, `requirement-ambiguity`) it
applies the documented default, logs one
`HEADLESS-DEFAULT: <site> decision=<what> reason=<why>` line, and continues;
see `skills/fullsend/SKILL.md` for the full contract. `false` restores the
operator prompts.

**What an attended session gets (#1785).** A session you start yourself follows
the same contract:

- `merge-policy` applies the greenlight gate instead of asking about a merge.
- A denied step is skipped and listed as Flagged in the final report.
- PR CI is polled in the foreground.
- The Stop guard holds a fullsend or campaign session until its slate is finished.
- `/pipeline:evolve` that hits `pause-5h` ends without arming a resume cron: run
  `/pipeline:evolve resume` after `resume_at`, or opt out.

**Requirement ambiguity (#1722).** A planner or executor that meets an
under-specified requirement takes the most conservative reading that meets the
acceptance criteria. The choice lands under `**Assumptions:**` in the PR body,
where the PR evaluator may flag it. A destructive or irreversible choice is
never defaulted: that step is skipped and listed as Flagged.

**The CI-wait yield (#1424).** Print mode waits only on dispatched background
`Agent`s (`CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0`, #1306), so a backgrounded
Bash or `Monitor` CI poll lets the process exit the moment the model stops
calling tools — stranding the slate. Poll CI in the FOREGROUND. The
`enforce-ci-wait` Stop hook has two branches: the unchanged `evaluate-issue-pr`
sequence gate, and a headless slate gate for sessions started with
`/pipeline:fullsend` or `/pipeline:campaign`. The slate gate denies Stop while
any slate issue is `in-progress` or unparked `pr-open`, or has not reached
execute (no lifecycle label, `plan-pending`, `plan-reviewed`, `plan-approved`),
capped at 40 blocks per session then fail-open.

**Plan-stage stops (#1722).** The gate lets a session stop before execute when
its last `scripts/usage-gate.sh` decision was `pause-5h` (until `resume_at`) or
`halt-7d`, or while a background agent is running. An issue the run has given up
on must carry the human label (`PIPELINE_LABELS_HUMAN`): fullsend Step 8 applies
it with `scripts/transition-issue.sh`, and without it the gate reads the issue as
unfinished. That label also keeps the issue out of later runs until an operator
removes it.

**The ask block (#1722).** `hooks/enforce-headless-no-ask.py` denies the
`AskUserQuestion` tool unless the knob is `false`. This covers every session in a
project that has a `pipeline.config`, not only pipeline runs. Questions in plain
text still work outside fullsend and its stages. Hook
registrations are cached per session, so restart after an update.

## 13. Skill fences carry no awk field references (issue #1287)

The harness rewrites `$0`-`$9` at skill load, so ANY field reference inside a
bash fence in a SKILL.md arrives garbled — cycle-1 observed
`awk '{sub(/\r$/,"",1281)}'` in the pr-eval fence. Anything needing `$<n>`
lives in a script (e.g. `scripts/_extract-body-paths.sh`,
`scripts/evolve-projection.sh`), which the harness never rewrites. The guard
is `tests/test-skill-fence-positional-args.sh`.

## 14. Session-per-cycle evolve loop (issue #1303)

Plugin skill/agent/hook bodies load once per session, so a merged harness fix is invisible until the operator restarts.
Run `bash scripts/evolve-loop.sh` from the clone root — `--cycles` defaults to 3, a bounded block, not an unattended run; each cycle is a fresh `claude -p` (`CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0`, or print mode terminates 600 s into its first background agent — #1306), so every merge lands next cycle. At each block boundary the wrapper prints one `LOOP-YIELD` line per cycle (`merged=`/`loc=`/`rows_moved=`/`tokens=`/`friction=`); read it, decide, and relaunch (`--cycles N`) to continue.
The loop gates on `scripts/evolve-projection.sh`, the same line the skill gates on; a `pause-5h` from that pre-launch gate launches nothing and has no rc — it sleeps and re-reads the `paused` label each iteration.
A session that exits on `HEADLESS-DEFAULT: usage-pause` is slept out and relaunched, not counted as a failed resume — bounded by `--max-pauses K` consecutive pauses (default 6 ≈ 30 h), reset by any real progress.
`--dry-run` previews `LOOP-LAUNCH` and makes no network call. `LOOP-STOP reason=` is the exit contract (`paused`/`cycles-complete` 0, `halt-7d` 3, `resume-cap` 4, `pause-cap` 5, `diminishing` 6).
Interactive fallback at a cycle boundary: `/reload-plugins` — a built-in the model cannot invoke.

## 15. Headless permission bridge (issue #1421)

> **LATENT under `auto` — expect an empty queue.** The launchers pass
> `--permission-mode auto`, which escalates almost nothing, so in practice the
> queue stays empty and `bridge_prompts=` reads `0`. The rail is proven end-to-end
> under `--permission-mode manual`; it is the MODE, not the bridge, that decides
> whether a human ever sees a prompt. Do not treat the watch loop below as the
> thing standing between a headless run and an irreversible command until the mode
> changes. See [docs/security-model.md](security-model.md).
>
> Never hand-write an answer file. Use `permission-bridge.sh answer` — it writes
> via an atomic rename; a hand-rolled redirect can be read torn and resolve to a
> spurious deny.

NO launcher passes `--dangerously-skip-permissions` any more. `calibration-run.sh`
and `evolve-loop.sh` both launch under `--permission-mode auto
--permission-prompts none` and export a queue dir, which arms the
`PermissionRequest` bridge hook: an escalated tool call is queued for you instead
of being granted unseen.

You are the watcher, and nothing enforces it. From the LAUNCHING repo (the
harness for a calibration run, the clone for the evolve loop, the main repo for a
spawn), watch the queue in a persistent `Monitor` until-loop:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/permission-bridge.sh" pending
bash "${CLAUDE_PLUGIN_ROOT}/scripts/permission-bridge.sh" show <id>
bash "${CLAUDE_PLUGIN_ROOT}/scripts/permission-bridge.sh" answer <id> allow|deny [message]
```

An unanswered request is denied after the bridge timeout (840 s by default, held
under the 900 s hook timeout) with a skip-and-continue message: the session
continues and never retries that call, so a missed prompt costs one step, not the
run. Two unanswered prompts in one executor still eat ~31 % of the default
5400 s executor budget — that is the cost of not watching.

A `pending` row rendered `tool=(malformed)` is a pre-#1426 malformed queue entry —
a payload the hook queued before it gated on `hook_event_name` + `tool_name`. No
session is still blocked on it (the hook that wrote it has long since timed out),
so it is housekeeping, not a decision: answer it `deny` so `prune` reaps the pair,
or delete its `<id>.json` outright. Never `allow` it — you cannot see what it was.

`permission-bridge.sh prune` drops answered pairs older than a day; unanswered
requests are kept however old, because they are still open questions.

Set `PIPELINE_HEADLESS_PERMISSIONS=bypass` for a launch nobody will watch — a
detached `evolve-loop.sh`.
It restores the old flag for that run and exports no queue dir. If a calibration
run reports a high `bridge_prompts`, that knob is the rollback, not a revert.

The hook is INERT with no queue dir exported: it exits 0 having emitted nothing
and having read nothing, which is what makes its matcher-`*` registration safe in
your live interactive sessions.

## 16. Prose pins name tokens, not sentences (issue #1562)

A test that greps skill prose pins knob names, script names, `LOOP:`/`GATE:`/`DISPATCH`
contract lines and step headings, never sentences: a sentence pin breaks on every
rewording, and the rewording is usually the improvement. `tests/test-prose-pins-are-anchors.sh`
enforces this, flagging a 5+-word grep pattern run against a SKILL.md, `references/`,
`agents/` or `$*_BODY`-style input. Add an entry to `tests/prose-pins.allow` only for a
pin with no token or heading to anchor on, as `<path>:<pattern-prefix>` under a `#`
justification comment. The list only shrinks: an entry that matches no pin fails the
lint as `STALE:`, so converting a pin means deleting its entry in the same change.

## 17. Retiring a manifest-registered hook (session-cached hook registrations)

Hook registrations load once, at session start, from the plugin manifest the
session saw then. A later `git pull` or plugin update refreshes the script FILES
on disk but not the registrations a live session holds. Delete or rename a
registered hook script and every session that loaded the old manifest keeps
running it at its old path: the interpreter (`python3`/`bash`) exits 2 on the
missing file, and Claude Code treats that as a deny, so every tool call the
matcher covers (`Edit`, `Write`, `Bash`, ...) is refused in those sessions.

- **Fix:** restart the affected session. Re-pulling or reinstalling does not
  help; the stale registration lives in the session, not on disk.
- **Prevention:** retire a hook with a fail-open stub for one release (see
  [release-cadence.md](release-cadence.md#release-gotchas), "Retiring a
  manifest-registered hook").
- **Detection:** on a plugin upgrade, the doctor-on-update detector compares
  the manifest's hook `command` set with the last one it recorded
  (`.claude/logs/.doctor-on-update-hooks`) and relays
  `hook set changed — restart any other live sessions` when it differs. It
  fires only on a version change, so a mid-cycle dogfood `git pull` that changes
  the hook set gives no notice; restart by hand there.
- **CI:** `tests/test-plugin-manifest-hooks-exist.sh` fails when any manifest
  hook `command` does not resolve to an existing file.

## 18. No pipe into grep -q under pipefail (issue #1701)

`PRODUCER | grep -q NEEDLE` races under `set -o pipefail`. `grep -q` exits on its
first match; a producer that still has writes pending (more than one write, or
output larger than the pipe buffer) then dies on SIGPIPE, and the pipeline exits
141 instead of grep's 0. A positive assertion fails at random; a negated one
(`! … | grep -q`) passes when it should fail. The race depends on scheduling, so
it shows up as an intermittent red on a loaded host.

Never pipe into `grep -q` / `grep --quiet` in a file that runs under pipefail.
Use one pattern per producer shape:

| Producer | Write it as |
|----------|-------------|
| `echo "$V" \| grep -q P`, `printf '%s\n' "$V" \| grep -q P` | `grep -q P <<<"$V"` |
| `printf` with several args | `grep -q P <<<"$(printf '…' "$A" "$B")"` |
| `cat "$F" \| grep -q P` | `grep -q P "$F"` |
| `cmd \| grep -q P` (any command, including `grep A f`) | `_gq="$(cmd)" && grep -q P <<<"$_gq"` |
| `! cmd \| grep -q P` | `! { _gq="$(cmd)" && grep -q P <<<"$_gq"; }` |

- A here-string has no writer process, so there is nothing to SIGPIPE.
- The capture form keeps pipefail's meaning: `cmd` must succeed AND the
  output must match. Keep it inside an `if` or an `&&` / `||` list so a `set -e`
  script does not abort on a failing `cmd`. Wrap it in `{ …; }` after `!` or
  `||`.
- Never write `local out="$(cmd)"`: `local` hides the command's exit status.
  Pick a capture name that does not shadow an existing variable (the sweep
  uses `_gq`).
- **Empty-input caveat:** `printf '%s' "$V"` (no newline) feeds grep zero lines
  when `V` is empty, but `<<<"$V"` feeds one empty line. Where the grep uses
  `-v` or a pattern that matches an empty line (`^$`, `.*`, `''`), write
  `[ -n "$V" ] && grep … <<<"$V"`. `echo "$V"` and `printf '%s\n' "$V"` already
  feed one empty line, so they convert unchanged.
- In an `eval`'d assertion string, rewrite inside the string:
  `"grep -qx 'rc=0' <<<\"\$OUT\""`.

**Guard:** `tests/test-no-pipefail-filter-pipe-grep-q.sh` scans `tests/test*.sh`,
`tests/_lib/*.sh`, `scripts/*.sh` and `scripts/lib/*.sh`. A file is in scope when a
non-comment line sets pipefail. Sourced libraries (`tests/_lib/*`, `scripts/_*.sh`,
`scripts/lib/*`) are always in scope, because they run under the caller's
pipefail. `plugins/lite/` is generated and `dev/calib/` fixtures are frozen, so
neither is scanned. The guard is line-based: it catches a continuation line
that starts with the pipe, but not a pipe that ends one line with `grep -q` on
the next. Fix those by hand.

**Allow file:** `tests/pipefail-pipe-grep-q.allow` takes
`<repo-relative-path>:<fixed substring of the line>` entries, each block opened
by a `#` WHY line. Only data lines qualify (a needle or regex that contains the
pipe text), never a live pipeline. The list only shrinks: an entry that matches
no hit fails the guard as `STALE:`.
