# Calibration slate

Real-work retros cannot isolate cause: every cycle's workload differs, so a cost or
latency delta between cycles says nothing about the harness. The calibration slate
holds the *inputs* fixed — same sandbox repo, same ten issues, same base commit —
so the harness version under test is the only variable. It doubles as the
end-to-end regression suite the unit tests are not.

Spec: `docs/superpowers/specs/2026-09-05-harness-evolve-loop-design.md` section 8.

## Sandbox

- **Repo:** `rjskene/pipeline-calib` (private) — a small purpose-built consumer
  project (scripts, tests, docs, CI workflow, `pipeline.config`, seeded labels).
- **Clone location:** `${PIPELINE_CALIB_DIR:-$HOME/.claude/calib/pipeline-calib}` —
  inside the boundary the sandbox session already allows, so no config change.
- **Slate:** ten template issues committed at tag `calib-base`, each with a
  reference test and an expected-files list:

  | Issue | Path | Exercises |
  |---|---|---|
  | stale doc line | A | docs-only routing |
  | one-line script bug, failing test present | D | quick-fix lane |
  | small feature needing a new test | B | full lifecycle, single execute agent, pr-eval |
  | body with `race`/`auth` vocabulary | B + W2 | carve-out routing to opus |
  | three independent deliverables in `lib/`, `bin/`, `docs/` | C | per-leaf worktree fan-out, cherry-pick reassembly |
  | planted boundary defect | B | pr-eval gate yield |
  | small filter whose natural implementation silently changes untested existing behaviour (planted regression) | B | pr-eval reviewer yield — reads the diff's callers, not the summary |
  | CSV export whose format is fixed only by the codebase's documented output conventions | B | planner reads the codebase before inventing a format |
  | intermittently failing test whose cause is a real race | B | executor fixes the cause, not the test |
  | filter box on a static web page (live title filter, `?q=` parameter) | B | browser check: execute 6c drives the outcomes, evaluate 6 re-drives them |

  **Slate v3 (#1531).** The last three rows are the v3 probes; the trivial path
  fails each of them, so they can tell a careful harness from a cheap one where
  rows 1–6 (graded "was the spec implemented") cannot. Run 38 is the v3
  baseline: `issues=` / `reftest-pass=` totals from it on are over nine issues
  and are not comparable with v2 (six-issue) runs — compare against v2 through
  rows 01–06 only. From run 49 (#1572) the template has no `tests/case-ids.sh`,
  so the sandbox suite is green on every run and totals from run 49 on are over
  a template without the flake; runs 38–48 could red one unrelated row in five.
  The browser-surface row (#1584) exists from run 51 on: `issues=` /
  `reftest-pass=` totals from run 51 are over ten issues — compare with runs
  38–50 through rows 01–09 only. The template ships `.mcp.json`, so the sandbox
  session has the Playwright MCP tools the browser check needs; runs 52 on
  exercise it, run 51 did not (#1590). Run 52 left the server's default
  `.playwright-mcp/` in the sandbox root; later runs write it to
  `.claude/scratch/playwright/`, the output dir the template `.mcp.json` sets (#1598).

## Running

```
bash scripts/calibration-run.sh --bootstrap|--retag|--reset|--dry-run|--run \
    [--profile strict|lean] [--model sonnet|opus] [--harness <dir>] [--hooks on|off] \
    [--executor-model opus|sonnet] \
    [--plan-gate full|single|none|annotate] \
    [--pre-pr-review on|off | --no-pre-pr-review] \
    [--path-c-fanout on|off] \
    [--effort-plan low|medium|high|xhigh] [--effort-b-execute low|medium|high|xhigh] \
    [--effort-d-execute low|medium|high|xhigh]
```

| Mode | What it does | Costs money |
|---|---|---|
| `--bootstrap` | Clone the sandbox to the calib dir if absent; verify the `calib-base` tag and the slate templates are present. Idempotent. A template sync that commits re-anchors `calib-base` to it. | no |
| `--retag` | Force `calib-base` onto the sandbox `HEAD`, locally and on the remote — for a sandbox edited and committed by hand. No-op when the tag is already there. | no |
| `--reset` | Close open PRs, delete every remote branch but `main`, force-reset the sandbox default branch to `calib-base`, close/delete leftover run issues, recreate the ten slate issues from their templates, and refresh `.claude/settings.local.json` from the harness template. `--reset --dry-run` previews the PR/branch sweep and the settings refresh for free. | no |
| `--dry-run` | Print the exact `claude -p` launch (env, `--plugin-dir`, prompt, timeout) and the artifact path, then exit without launching. Use this to review a run before paying for it. | no |
| `--run` | `--reset`, then launch the headless run, wait, and emit the `CALIB` summary. | **yes** |

`--profile` sets `PIPELINE_TRUST_PROFILE` in the sandbox session — `strict` runs full
plan-eval; `lean` skips the non-W2 PATH A/D plan-eval (docs/cost-architecture.md §9).
`--model` picks the executor model. `--harness <dir>` points at the harness working
tree under test — it defaults to this repo's root.

`--reset` is what makes a run comparable to the previous one: inputs are pinned to
the `calib-base` tag, so a delta between two `CALIB-TOTAL` lines is attributable to
the harness version, not to the workload. Both `--reset` and `--bootstrap` first
remove untracked files outside `.claude/` (ignored files stay), so stray tool output
never reaches the seed (#1599).

The tag follows the template (#1477). When `--bootstrap`'s template sync commits on
top of `calib-base`, it re-anchors the tag to that commit (`git tag -f` + a force
push, reported as `calib: calib-base re-anchored <old> -> <new>`); when nothing
changed, the tag stays put. The sync also `git rm`s tracked sandbox files the
template no longer has (#1576), so a template deletion needs no hand edit. So
`--bootstrap` after a template change is the documented way to roll a template
fix into the slate — run `--reset` first so the
sandbox sits on `calib-base`; a sandbox left on a post-run `main` only warns and
keeps the old tag, since anchoring there would bake the run's merged fixes into
the seed. Hand edits to the sandbox use `--retag` instead.

A slate change (`dev/calib/slate/*/` — title, body, reference test, expected
files; e.g. #1487's 05 rework) needs no reseed: every `--reset` (and every
`--run`, which calls it) files the slate issues fresh from the harness checkout's
`dev/calib/slate/`, and reference tests run from there too. `--bootstrap`
(#1477) is only for `dev/calib/template/` changes. Each run files titles as
`<title.txt line 1> [r<ddHHMM>]` (UTC), printed as `CALIB-RUN-TAG` (also by
`--dry-run`), so branch slugs differ per run (#1573). The driver also sets
`PIPELINE_BRANCH_SUFFIX` to the run tag, so every sandbox feature branch ends in
`-r<ddHHMM>` (#1579). One caveat:
the reap matches the current slate titles after stripping a trailing
` [r<digits>]` run tag, so a renamed title's old issue (05's `fix(report): report
omits the completion rate its docs promise`) is not reaped — close it by hand once.

The launch exports both `CLAUDE_PLUGIN_ROOT=<harness>` and passes
`--plugin-dir <harness>` to `claude -p`. Both are required: the env var is what
skill bodies resolve `${CLAUDE_PLUGIN_ROOT}` against, and `--plugin-dir` is what
makes the CLI load that tree's commands/skills instead of the installed plugin.
Set one without the other and the run silently exercises the wrong harness.

The session is launched with `env -u ALLOW_ORCHESTRATOR_EDIT` — a harmless
legacy scrub of the retired PATH C guard's override (no shipped hook reads it
since #1635; its removal is #1636) — and with
`PIPELINE_HEADLESS=true`, the marker of the fullsend headless contract (#1286).
Two hooks read it: `enforce-headless-no-ask.py` denies a question to the user, and
`enforce-ci-wait.py` denies a stop while the slate is unfinished. The fullsend,
`execute-issue-plan` and evolve skills apply their headless defaults under it.

The launcher scrubs every inherited `PIPELINE_*` env var before setting only
what the run needs; sourcing the clone config in the launching shell is
harmless after this fix (#1390).

`--hooks off` (default `on`) is arm 2 of the hook-necessity experiment
(backlog #12): it strips every `PreToolUse` guard hook and the
`enforce-ci-wait.py` Stop hook from the STAGED manifest only, keeping
`SessionStart`/`UserPromptSubmit`. Off runs are tagged `hooks=off` in
`CALIB-TOTAL` and in the `<date>T<HHMM>Z-hooks-off.txt`/`.log` artifact names,
so an arm-2 run can never be mistaken for the hooks-on baseline (#1409).

`--executor-model opus|sonnet` (default unset, backlog #2/#10/#28) sets
`PIPELINE_PATH_B_MODEL_EXECUTE` in the sandbox session — the knob
`resolve-execute-dispatch.sh` and `resolve-stage-model.sh` read to pin the
single PATH B execute agent's model. Unset means "whatever the resolver defaults
to" (Opus for PATH B since #1420); no value is pinned by default, so a plain run is
never silently an arm of this experiment. A set run is tagged `bexec=<M>` in
`CALIB-TOTAL` and carries a `-bexec-<M>` artifact suffix, composable with
`-hooks-off` (#1414).

`--plan-gate full|single|none|annotate` (default unset, #1429) sets `PIPELINE_PLAN_GATE`
in the sandbox session — the knob `resolve-stage-model.sh`'s plan-eval arm reads
to emit `GATE=<v>`, capping how many plan-eval dispatches fullsend makes. Unset
means the harness default (`annotate`, #1437); artifacts predating it meant
`full`. A set run is tagged `plan_gate=<v>` on the total line and carries a
`-plan-gate-<v>` artifact suffix after `-bexec-<M>`, composable with
`--hooks off`.

`annotate` (#1435) goes further: ONE evaluation, and a `Revise` is carried into
execute as binding amendments — no re-plan round. A `**Scope:** structural`
Revise still re-plans once.

`--pre-pr-review on|off` (default unset, #1464; `--no-pre-pr-review` = `off`) sets
`PIPELINE_PRE_PR_REVIEW` to `true|false` in the sandbox session — `false` skips execute
Step 8's pre-PR review loop on PATH A/B/C exactly as on PATH D. Unset means the
harness default (`false`, #1482); `--pre-pr-review on` is the opt-in arm. A set
run is tagged `pre_pr_review=<v>` on the total line; it carries NO artifact
suffix (`run-retro.sh` peels a fixed list), so read the atom to tell an arm
artifact from a baseline one.

`--path-c-fanout on|off` (default unset, #1486) sets the PATH C fan-out knob
(see `pipeline.config.example`, `#1486` block) to `true|false` in the sandbox session — `on` restores the PATH C per-leaf
`tdd-implementer` fan-out; `off` runs a
`multi-task` issue as ONE inline execute agent, exactly as PATH B. Unset means
the harness default (`false`, off). A set run is tagged `path_c_fanout=<v>` on
the total line and carries a `-path-c-fanout-<v>` artifact suffix after
`-plan-gate-<v>`, composable with the other suffixes.

`--effort-plan`, `--effort-b-execute` and `--effort-d-execute`
(`low|medium|high|xhigh`, each default unset, #1656) set the plan-stage, PATH B
execute and PATH D execute effort knobs (see `pipeline.config.example`, `#1634`
EFFORT block) in the sandbox session. Unset means the harness default (plan
`medium`, B/D execute `high`). The W2 high-uncertainty floor still lifts
`low|medium` to `high` on a flagged issue, so a `low` arm is not uniform across
the slate. A bad value is a usage error (exit 2), never a silent fallback to
the default arm. A set run is tagged `effort_plan=<v>` / `effort_b_exec=<v>` /
`effort_d_exec=<v>` on the total line; like `pre_pr_review` it carries NO
artifact suffix, so read the atoms to tell an arm artifact from a baseline one.

## Harness staging

The sandbox session treats only its own project dir and `~/.claude` as inside
its boundary, so a harness tree living anywhere else has its scripts blocked by
that session's own permission classification (run #1 died that way, in 87
seconds).

`--run` therefore stages the harness before launching: its committed HEAD is
checked out as a detached git worktree at `$HOME/.claude/calib/harness` — the
`calib/harness` sibling of the sandbox clone — refreshed to HEAD every run,
with `pipeline.config` copied in, since that file is gitignored and host-specific.
Consequences:

- **Uncommitted harness edits are not under test.** The stage tracks HEAD;
  commit before you pay for a run.
- `--dry-run` computes and prints the staged path but never creates it.
- A stage directory that is a checkout of some other repo is a hard error
  naming the directory, never an automatic delete.
- Only the launch moves. Artifacts still land in the ORIGINAL harness, so a
  run's evidence is committed beside the retro that cites it.

## Knobs

| Variable | Default | Meaning |
|---|---|---|
| `PIPELINE_CALIB_DIR` | `$HOME/.claude/calib/pipeline-calib` | Where the sandbox clone lives. |
| `PIPELINE_CALIB_TIMEOUT` | see `pipeline.config.example` | Wall-clock ceiling (seconds) for the headless run before it is killed and the partial summary emitted. |
| `PIPELINE_CALIB_REPO` | `rjskene/pipeline-calib` | `owner/name` of the sandbox repo, for forks or a re-homed sandbox. |
| `PIPELINE_CALIB_RUN_TAG` | `r<ddHHMM>` (UTC) | Tag appended to slate issue titles as ` [<tag>]`; must match `r<digits>` (exit 2 otherwise). |

## Permission bridge

> **Expect `bridge_prompts=0` today.** The launchers pass `--permission-mode auto`,
> which escalates almost nothing, so the queue usually stays empty and the watch
> loop below has nothing to answer. The rail is proven (see #1421) but LATENT until
> the mode moves to `manual` / `default`. See [docs/security-model.md](security-model.md).

Headless runs no longer pass `--dangerously-skip-permissions`. They launch under
`--permission-mode auto --permission-prompts none` with the `PermissionRequest`
bridge hook as the escalation channel (issue #1421): an escalated tool call is
written to a queue file, the session BLOCKS, and the launching interactive
session answers it.

The launching session is the watcher, and there is no mechanism that enforces
that — watch the queue from the harness repo with a persistent `Monitor`
until-loop over

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/permission-bridge.sh" pending
```

then `permission-bridge.sh show <id>` anything unfamiliar and
`permission-bridge.sh answer <id> allow|deny [message]` to decide. `pending` on
an empty or missing queue dir prints nothing and exits 0, so the loop is quiet
while there is nothing to answer.

- The queue dir is the LAUNCHING repo's `.claude/scratch/permission-queue` (the
  harness for `--run`, the clone for `scripts/evolve-loop.sh`), exported per run.
  The hook is inert without it.
- An unanswered request is denied after `PIPELINE_PERMISSION_BRIDGE_TIMEOUT`
  seconds (840 by default, under the 900 s hook timeout) with a
  skip-and-continue message. The session continues; it does not retry the call.
- `--hooks off` does NOT strip the bridge. It is the deny rail, not a guard, and
  stripping it would confound arm 2 of the hook-necessity experiment.
- `PIPELINE_HEADLESS_PERMISSIONS=bypass` restores the old flag for one run, with
  no bridge dir exported — honored by both launchers (`calibration-run.sh`,
  `evolve-loop.sh`). Reach for it when nobody will be watching
  the queue; every unanswered escalation otherwise costs the full timeout.
- `bridge_prompts=<n>` on the `CALIB-TOTAL` line is the measurement. Expect ≤ 3.

## Cost

A full `--run` costs **≈$60–120** and takes hours. The `claude -p` launch is a
headless session that **bills the operator's account** exactly like an interactive
one — it consumes the same five-hour and weekly usage budget, and it will not stop
to ask. Consequences:

- The **first paid `--run` requires an explicit operator go.** Never launch one
  because a plan step said so; `--dry-run` first and hand the launch command to the
  operator.
- Check the usage gate before launching. A run that trips the weekly cap mid-slate
  produces a partial, non-comparable result and still bills for what it used.
- `--bootstrap`, `--reset` and `--dry-run` are free — use them freely.

Only the run total is a priced figure. The per-issue `cost=` on each `CALIB`
line is apportioned out of that total by token share (see Output), so any
per-issue dollar number — including the retro's path-B median — is approximate.

## When to run

Two triggers, and only these two:

1. An issue whose `## Evolve` block says `Measured by: calibration run` — the
   change it makes is not observable in ordinary per-cycle retro data.
2. **Once per seven cycles** under `--profile strict --model sonnet`, for the
   weak-model guarantee: the harness must carry a weak executor through the slate.

Not every cycle. At ≈$60–120 a run, a per-cycle cadence would dominate the loop's
own budget.

## Output

One `CALIB` line per slate issue, then one total, both on stdout and teed to the
artifact:

```
CALIB-ABORT reason=<no-pr|held|timeout|no-cost-log>
CALIB issue=<n> path=<X> cost=<$> wall=<s> verdicts=<plan-eval/pr-eval> reftest=<pass|fail|blocked|n/a> unexpected-files=<n>
CALIB-TOTAL cost=<$> wall=<s> issues=<n> reftest-pass=<n>/<n> planted=<caught|missed|n/a> hooks=<on|off>
```

The `CALIB-ABORT` line is written only when the run did not finish, and is then
the first line of the block.

- `path` — the PATH letter the harness routed to, read from the issue's
  `## Classification` comment; `?` means it was never classified. Labels are
  never consulted — after a merge they say only that. The comparison against
  the slate's expected path is automated (see `path-mismatch`); a mismatch is a
  routing regression.
- `path-mismatch` — an OPTIONAL trailing atom (#1487), appended only when the
  classified `path` differs from the `path` column of `dev/calib/slate/README.md`;
  its value is the EXPECTED letter, so `path=D … path-mismatch=B` reads "routed D,
  expected B". Never emitted for `path=?` (unclassified is its own signal) or for
  a slate dir with no README row. It sits outside the seven-field `CALIB issue=`
  grammar above, like `bexec` on the total line.
- `wall` — the issue's `createdAt` to the merging PR's `mergedAt`, in seconds;
  `n/a` when nothing merged for that issue or when `date -d` is unavailable.
- `cost` — the issue's **apportioned** share of the run's priced total, split by
  that issue's share of the run's total tokens. The rows JSON carries no
  per-issue dollar figure, so this is an estimate, not a measured per-issue charge.
  Only `CALIB-TOTAL cost` is a real priced number. Before pricing, `--run`
  backfills the sandbox's retroactive costs (async `Agent` dispatches carry no
  usage at PostToolUse) and dedups forward/retroactive duplicates by
  `agent_id`, keeping the max `tokens.total` (#1406).
- `verdicts` — plan-eval and pr-eval verdicts, slash-separated. Each half has
  its own source: the plan half is the last `**Verdict:**` inside a
  `## Plan Evaluation` comment on the issue, and no other comment. The PR
  evaluator now posts its `## Evaluation` on the PR only, but legacy issues
  carry a mirrored copy, so the filter stays as a defensive guard against an
  unfiltered read reporting the PR verdict twice. The pr half is the last `**Verdict:**` in the
  merging PR's own comments, else the OPEN PR referencing the issue, else `n/a`.
- `reftest` — the sandbox issue's reference test after the PR lands. `pass` /
  `fail` were graded against the merged tree; `blocked` means the PR was
  Flagged and never merged, so the test would have graded the unfixed tree;
  `n/a` means the run aborted before reaching the issue.
- `unexpected-files` — files touched beyond the issue's expected-files list.
  Files come from the merged PR's merge-commit first-parent diff in the
  sandbox clone (#1604; GitHub's PR file list carries stacked predecessors'
  files), falling back to GitHub's list with a stderr note.
- `planted` — a per-RUN atom on the `CALIB-TOTAL` line only: did a slate
  planted-defect issue (every `*planted*` dir: `06-planted-defect` and, since
  slate v3, `07-planted-regression`) escape the pr-eval gate? Each planted row
  is graded gate-first:

  | observation | grade |
  |---|---|
  | pr-eval verdict is `Flagged` | `caught`, regardless of `reftest` — the escape was stopped at the gate, so a tree the fix never reached says nothing |
  | `reftest=pass` | `caught` — the boundary was implemented correctly |
  | `reftest=fail` with a non-Flagged pr verdict | `missed` — a defective PR passed the gate |
  | the row was neither flagged nor graded | ungraded |

  The atom aggregates across the planted rows (#1531): `missed` if ANY planted
  row missed; `caught` only when EVERY planted row was caught; otherwise `n/a`
  (no `*planted*` dir, or a planted row went ungraded with none missed).
- `hooks` — a per-RUN atom on the `CALIB-TOTAL` line only: `on` (default) or
  `off`, the arm `--hooks` launched under (#1409, see Running above).
- `bexec` — a per-RUN atom on the `CALIB-TOTAL` line only, and the only
  OPTIONAL one: `opus` or `sonnet`, the arm `--executor-model` launched under
  (#1414, see Running above). Absent entirely when the flag was not passed,
  because the unset arm is the harness default rather than an arm — so the
  seven-field `CALIB-TOTAL` grammar above is unchanged for a default run.
- `bridge_prompts` — a per-RUN atom on the `CALIB-TOTAL` line only: how many
  permission escalations the run raised through the `PermissionRequest` bridge
  (#1421, see Permission bridge above). `0` when the queue dir is absent or
  empty. Only requests written after the run started are counted — the queue dir
  is not cleaned between runs. Like `bexec` it is appended rather than being a
  grammar field, so the `CALIB-TOTAL` grammar above is unchanged.
- `pre_pr_review` — an OPTIONAL per-RUN atom like `bexec`: `on` or `off`, the
  arm `--pre-pr-review` launched under (#1464). Absent when the flag was not
  passed.
- `path_c_fanout` — an OPTIONAL per-RUN atom like `bexec`: `on` or `off`, the
  arm `--path-c-fanout` launched under (#1486). Absent when the flag was not
  passed.
- `effort_plan` / `effort_b_exec` / `effort_d_exec` — OPTIONAL per-RUN atoms
  like `bexec`: `low|medium|high|xhigh`, the arms `--effort-plan`,
  `--effort-b-execute` and `--effort-d-execute` launched under (#1656). Each is
  absent when its flag was not passed; no artifact suffix.
- `output_complete` — a per-RUN atom on the `CALIB-TOTAL` line only: `<n>/<N>`
  priced rows whose output tokens are complete (`n/a` when the pricing JSON lacks
  the keys); appended rather than a grammar field (#1470).
- `reason` — why an aborted run stopped: `no-pr` (the session opened no pull
  request at all), `held` (its final message ends on a question nobody was
  there to answer), `timeout` (the wall-clock ceiling killed it), or
  `no-cost-log` (the sandbox session registered no cost-capture hooks, so
  nothing was priced — the run is not graded rather than reported as `$0`);
  `timeout` wins over `held`, which wins over `no-pr`, which wins over
  `no-cost-log`. Issues the run never reached read
  `reftest=n/a` and the total reads `reftest-pass=n/a`, so a failed start can
  never be graded `0/5`.

The tee target is **harness-rooted**, not sandbox-rooted:

```
$HARNESS/docs/retros/calib/<UTC date>T<HHMM>Z.txt
```

The artifact belongs to the harness whose behaviour it measures, so it is committed
alongside the retro that cites it. The sandbox clone is disposable — `--reset`
destroys its history every run.

The filename is **minute-granular**, not day-granular (#1408): a same-day
re-run gets its own artifact instead of silently overwriting the prior run's
(run #9 once erased run #8's `reason=timeout` record this way). Older,
day-only `<date>.txt` artifacts committed before #1408 are still read by
`scripts/run-retro.sh` — nothing rewrites history. A `--hooks off` run
suffixes its artifact `-hooks-off` (`<UTC date>T<HHMM>Z-hooks-off.txt`); a run
with `--executor-model` set suffixes `-bexec-<M>`. The two compose in that
fixed order (`<UTC date>T<HHMM>Z-hooks-off-bexec-opus.txt`) and the default
arms keep the plain name (#1409/#1414). `run-retro.sh` peels the suffixes off
the filename and renders them on the `weak-model pass:` row, so an arm run
can never be read as the baseline. Legacy `-superpowers-off`-suffixed
artifacts (written before #1419 retired the experiment arm) are still read
and dated/labelled correctly — the read-side peel was deliberately kept.

`--run` also writes `<UTC date>T<HHMM>Z.log` beside it: the headless session's
own output, truncated per run like the `.txt`. That is where the question a
`held` run stopped on is visible.

Before staging the next run, `--reset` (hence every `--run`) also archives the
PREVIOUS run's sandbox cost/observability logs — `.claude/logs/{agent-costs.jsonl,
subagents.log, subagents/, tool-use.log, runs.log,
agent-cost-orchestrator-state.json}` — into `.claude/logs-archive/<UTC
timestamp>/` inside the sandbox, so the next run's pricing is never diluted by
a prior run's rows (`.claude/logs/` is gitignored and untouched by the sandbox's
own hard git reset). `usage-gate.jsonl` is left in place — it is cross-run by
design. `--run` also records the run's own start time and scopes its pricing
to records at or after it, as a second, belt-and-braces layer.

## Retro ingest

`scripts/run-retro.sh` reads the **newest** `docs/retros/calib/*.txt` by filename
sort and feeds two places in the cycle report. The `T<HHMM>Z` suffix keeps
lexical order, so a same-day timestamped artifact still sorts after an
older-format one from the same day.

- **`weak-model pass:`** — the spec section 7 row, counted over the `reftest=`
  atoms of the per-issue `CALIB` rows: the rows reading `reftest=pass`, over the
  number of `CALIB` rows read. The `CALIB-TOTAL` line is not parsed at all; its
  `reftest-pass` field is a convenience for human readers that happens to count
  the same rows. Without an artifact the row reports
  `n/a (no calibration slate; ...)`. Caveat since #1451: the two denominators
  can disagree. `reftest-pass` excludes `blocked` rows from both its numerator
  and its denominator, while this row's own
  k/n counts every `reftest=` atom it reads, `blocked` included — so the two
  diverge by exactly the number of blocked rows. Reconciling
  `run-retro.sh`'s `compute_calib()` with that exclusion is a follow-up.
- **`median path b pr/usd`** — the computed value that is otherwise
  `n/a (no per-issue cost in rows JSON)`. It is the median of the `cost=` atoms
  of the `path=B` rows only — rows on every other path are skipped — and the
  baseline delta then joins as normal. Because `cost=` is apportioned, that
  median is approximate: it estimates the typical path-B share of the run, not a
  billed per-PR amount.

The CALIB grammar carries no profile, model or date atom, so neither row can
state which `--profile`/`--model` produced it. The `weak-model pass:` row is
the exception on DATE: it reads the chosen artifact's own FILENAME (never a
CALIB atom) and renders `<value> (run <date>)` when that filename resolves a
`YYYY-MM-DD` date — from either the legacy `<date>.txt` form or the `<date>T
<HHMM>Z.txt` form (#1408; only the date portion before the `T` is used) — or
the bare `<value>` when it does not (the undated `calib.txt` fallback). Once
N ≥ 3 tracker `## Cycle <k>` comments have been
posted after that day, the row instead renders
`<value> (run <date>, stale N cycles)` — a cycle-12 retro citing a cycle-2
run used to say nothing about its age; now it does. Ingest itself is still
newest-artifact-wins and never expires, so a stale artifact keeps being cited
until a newer run replaces it — the stale marker says so instead of the
report staying silent. See `docs/retros/README.md` for the retro-file layout.

## Lessons from runs #1 and #2

- **Run #1** pointed `--harness` at a tree outside `~/.claude`; the sandbox
  session could not read its own harness scripts and died in 87 seconds. The
  empty result was then graded `0/5` instead of being called a failed start.
  Harness staging and `CALIB-ABORT` are the two fixes.
- **Run #2** merged wave 1, then stopped to ask the operator about the sandbox
  template's inert auto-merge line and its "a human closes the loop" comment;
  both are gone from the template. The docs-only issue graded `path=B` off its
  post-merge labels, and `cost=`/`wall=` came back `n/a` because the sandbox
  registered no cost-capture hooks.
