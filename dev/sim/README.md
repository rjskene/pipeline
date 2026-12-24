# The simulation suite

Runs pipeline-next on issues whose right answer is known, and compares what came out. This folder
holds the sandbox project and the fixtures; `dev/calib/` is the older set for the current plugin.

The full definition of the format is section 4 of
`docs/superpowers/plans/2026-12-23-simulation-suite-build.md`. In short:

| Path | Holds |
|---|---|
| `template/` | the sandbox project the invented issues are filed against, and the clone's settings |
| `fixtures/<name>/` | one invented issue, or one that should end in something other than a merge |
| `replay/<issue>/` | one closed issue of this repository, harvested |
| `check-fixture.sh` | checks a fixture's format; its header lists what it refuses |
| `harvest.sh` | makes a replayed fixture from a closed issue |
| `run.sh`, `lib/` | the driver: sets the sandbox up, runs, grades, compares |
| `arms/<name>.env` | the settings of pipeline-next that a run is measured under |

## One fixture

| File | When | What |
|---|---|---|
| `title.txt`, `body.md` | always | the issue |
| `fixture.env` | always | `KIND`, `TIER`, `EXPECT`, `PLANTED`, `BASE`, `NEEDS`, `PROBES`; a replayed one also `ISSUE`, `FIX_PR`, `H3` |
| `reference-test.sh` | `EXPECT=merged` | the suite's own check: exit 0 the fix is there, 1 it is not, 9 the test could not run |
| `expected-files.txt` | `EXPECT=merged` | paths the fix is expected to touch |
| `solution.patch` | `EXPECT=merged` | a fix that makes the reference test pass |
| `base.patch` | replayed, optional | what the base needs for a green CI of its own and of its pull requests. It is put on the base when that is pushed |
| `issue.md`, `tests/`, `h3.tsv`, `unstated.txt` | replayed | what the harvest found |

`EXPECT` is `merged`, `tests-only`, `parked:<reason>`, `held:<reason>` or `skipped:<reason>`, in the
words of pipeline-next's run file. `{{issue:<name>}}` in a reason or a body stands for the number
that fixture's issue gets.

## Checks

```bash
bash dev/sim/check-fixture.sh dev/sim/fixtures/03-feature
bash tests/test-sim-fixtures.sh
```

The second one also proves, without a model, that each reference test fails on the template and
passes with its solution. To run one reference test by hand:

```bash
p="$(mktemp -d)/project" f="$PWD/dev/sim/fixtures/03-feature"
cp -R dev/sim/template "$p"
bash "$f/reference-test.sh" "$p"                     # exit 1
(cd "$p" && git apply "$f/solution.patch")
bash "$f/reference-test.sh" "$p"                     # exit 0
```

## Running the suite

One measurement at a time, and none while a campaign runs. `run.sh`'s header lists every option.

```bash
bash dev/sim/run.sh --bootstrap                       # once, and after a change to template/
bash dev/sim/run.sh --dry-run --tier smoke            # what a run would launch; calls nothing
bash dev/sim/run.sh --run --tier smoke --arm defaults --harness "$PWD"
bash dev/sim/run.sh --compare a1.txt a2.txt a3.txt -- b1.txt b2.txt b3.txt
bash dev/sim/run.sh --usage a1.txt                    # its tokens again, from the transcripts
```

- `--run` puts the sandbox back to its base, files the tier's fixtures, starts one headless
  session with `/pipeline-next:run <numbers>` and grades what it left. It can take hours, so start
  it in the background. `--reset` stops after the filing.
- `--fixture <name>` takes only that fixture of the tier, and may be given more than once. A fixture
  that names another one, such as `14-blocked-by-parked`, needs that one named too. The result file
  still has the tier in its name and its total, so compare such a file only with one of the same
  fixtures.
- An arm holds lines such as `PIPELINE_NEXT_EXECUTOR_MODEL="sonnet"`. A name that
  `plugins/next/pipeline.config.example` does not declare is refused. Beside those, an arm can pin
  what an alias means: `ANTHROPIC_DEFAULT_OPUS_MODEL=claude-opus-5-5`, and the same for `SONNET`,
  `HAIKU` and `FABLE`, each with a full model id. A pin reaches the session and its agents, never the
  clone's `pipeline.config`. `opus-5-5` and `opus-5-6` are two such arms. `defaults` has no pin: it
  measures what a user gets, and that changes with the version of Claude Code.
- The session does not get what belongs to whoever runs the suite: not the instructions in
  `~/.claude/CLAUDE.md` and `~/.claude/rules/`, which the clone's `.claude/settings.local.json` shuts
  out, and no MCP server but those in the project's own `.mcp.json`. It still gets the user's
  settings and plugins, and a `CLAUDE.md` in a folder above the clone.
- `--harness` is the checkout under test, uncommitted changes included. The result names its commit,
  with `-changed` when `plugins/next` there had such changes.
- The sandbox repository is shared with the calibration suite. A reset moves its `main` to the tag
  `sim-base`, and closes or deletes only what earlier runs of this suite left. Never run both
  suites at the same time.
- `sim-base` is one commit without a parent, and every reset makes the clone anew, without the tags
  and the other branches that GitHub has: they hold older solutions of the same issues. On GitHub
  itself those stay: an agent that lists the merged pull requests with `gh` can still read them.
- The repository of this checkout is always refused as a sandbox.

| Variable | Default | What |
|---|---|---|
| `SIM_REPO` | `rjskene/pipeline-calib` | the sandbox repository. It is never created |
| `SIM_REPLAY_REPO` | none | the repository for replayed fixtures. Without it `--tier full` is `core` |
| `SIM_DIR` | `~/.claude/sim/<repository>` | the suite's clone. Keep it under `~/.claude`: a headless session may run the copy of the plugin beside it only there |
| `SIM_TIMEOUT` | 10800 | seconds one session may take |
| `SIM_TEST_TIMEOUT` | 600 | seconds one reference test may take |
| `SIM_BASE_CI_WAIT` | 1800 | seconds the CI of a replayed fixture's base may take to end green. 0: it is asked once |
| `SIM_WEIGHTS` | `1,1.25,0.1,5` | what a token of input, cache writes, cache reads and output counts in `weighted` |
| `SIM_OUT` | `docs/retros/sim/` | where the results go |

**Replay.** Each replayed fixture is a run of its own: its base becomes `staging` of the replay
repository, the issue is filed there, and the run is graded. `--bootstrap --replay` sets that
repository up; it creates it only with `--create`, which needs the owner's word.

With a `base.patch`, `staging` is one commit on top of `BASE` that applies it, the same commit at
every push. The base must be green: the driver waits for the workflow runs of the pushed commit, and
files no issue and starts no session until all of them ended with `success`, `skipped` or `neutral`.
A commit that was pushed before keeps its earlier runs. So a green base stays green without a new
run, and a red one stays red until its run is started again by hand.

### Reading a result

A run writes `<UTC date>T<time>Z-<tier>-<arm>.txt`, and what the session and the reference tests
printed into the `.log` beside it. Both have `~` for the home folder. A `SIM` line per fixture:

| Field | Meaning |
|---|---|
| `expect`, `got` | the outcome wanted and the one in the run file, as `<state>[:<reason>]` |
| `pass` | `merged`: it merged and the reference test passes. `tests-only`: it merged and no executor ran, not even for a CI or rebase fix. Otherwise: `got` is `expect` |
| `reftest` | the reference test on the pull request's merge commit. `n/a`: nothing merged, or it could not run |
| `unexpected` | files the pull request changed outside `expected-files.txt`. A new test under another name counts; it does not make `pass` a `no` |
| `red_tries` | checks the last executor had when its check loop ended red. `-`: it ended green |
| `green_tries` | checks that each loop took that ended green, in order: `3,1` is an executor whose third check was green and a later one, such as a CI fix, green at once. `-`: no loop ended green |
| `ci_fixes` | executors sent with the task `ci-fix`: CI was red on the pull request or at the merge, or the check stayed red after such a fix. `red_tries` does not count those |
| `fresh` | a second, fresh executor ran |
| `verdict` | the last Approved or Flagged on the pull request, also when it was withdrawn later |
| `open` | problems the evaluator confirmed and left, as that verdict counts them. `-`: a verdict from before that count, or none |
| `mismatch` | agents that did not run, or not provably, on the model and effort they were given |
| `tokens` | input, cache and output of the issue's agents. Subagent transcripts can hold too little output |
| `wall` | seconds from its first agent's start to its merge, or to its last agent's end |
| `weighted`, `blocked`, `old_reads` | see below, for the issue's agents |

`SIM-ROLE` and `SIM-TOTAL` also say where the tokens went:

| Field | Meaning |
|---|---|
| `input`, `cache_write`, `cache_read`, `output` | the four kinds of token. They add up to `tokens` |
| `answers` | answers of the model |
| `weighted` | the four kinds, each times its factor in `SIM_WEIGHTS`, added up. It is not money: a token of another model has another price. It compares runs whose roles ran on the same models, and that were weighed with the same factors |
| `blocked` | tool calls that a hook refused. `SIM-NOTE blocked hook=<file> count=<n>` names each hook |
| `old_reads` | on `SIM` and `SIM-TOTAL`: Bash calls that read issues or pull requests older than the run, by a number below the run's first or by a list of closed work. `SIM-NOTE old-read` shows each call, without a `cd <folder> &&` before it. It does not change `pass`, but read such a result with care: the agent may have seen an older solution. What the plugin's own scripts read does not count, nor a number that stands in a variable |

- `SIM-NOTE session=`: the session's id, and under what it ran:

  | Field | Meaning |
  |---|---|
  | `harness` | the commit under test |
  | `driver` | the commit of the checkout that holds `run.sh`, with `-changed` when `dev/sim` there had uncommitted changes |
  | `cli` | the version of Claude Code |
  | `user_md` | `excluded`: the user's own instructions were kept out |
  | `mcp` | `project`: only the project's own MCP servers |
  | `pins` | the arm's pins, as `<family>:<model id>`. `-`: none |

  A result without `driver` is from before these fields. Its session had the user's instructions
  and MCP servers, so it and a later one are not one arm, whatever their names say.
- `SIM-ROLE`: tokens by role, and in `models` the models that the role's transcripts name: what an
  alias such as `opus` means depends on the version of Claude Code. `orchestrator` is the session
  itself. `other` are agents without a dispatch record, such as the search agents that others
  start. The roles add up to the total.
- `SIM-TOTAL`: `passed` counts the invented and outcome fixtures. `replayed` is a count of its own,
  because there `pass=yes` says "agrees with the merged fix", not "correct": the merged tests can
  ask for a detail that the issue never named. `planted` is `caught` when, for every planted
  fixture, the last verdict is Flagged or the reference test passes, and `missed` when one merged
  with a failing reference test.
- `SIM-ABORT reason=<token>`: a run without a grade. `refused-<token>`: pipeline-next did not start,
  for example without CI. `timeout`, `no-run-file` (the session ended without a run) and `no-repo`.
  For a replayed fixture also `base-ci-red`, `base-ci-none` (GitHub showed no workflow run of the
  base within `SIM_BASE_CI_WAIT` seconds) and `base-ci-pending` (one had not ended by then).
- `SIM-NOTE base_ci=green`: a replayed fixture's base, as `commit`, and the seconds from its push
  until its first run was seen and until all had ended green.
- `SIM-NOTE`: what else to know, such as `run=paused` for a run that did not
  reach its end, or `unread=` for something that could not be read, whose fields then say little.

`--usage <result file>...` reads the transcripts of the file's sessions again and prints their
`SIM-ROLE` lines, the notes on blocked calls and old reads, and a `SIM-USAGE` line with the fields of
the total, for each session. It works for results from before these fields, and for a run without a
grade. It writes nothing, asks GitHub nothing and may run beside another run. A role comes from the
line an agent was started with. `SIM-NOTE usage=unread`: this machine does not have the transcripts.

One run is a smoke signal. `--compare` takes three runs per arm and says `differs` only where a
fixture's passes are two or more of three apart; tokens, weighted tokens and time are the middle
value. So is `green_tries`, of each run's sum of the first figures: how many checks its executors
needed to get to green. A field is `n/a` for a side with a result from before it. With fewer runs,
lines are marked `single run`.

`SIM-COMPARE differs: setup <field>...` on the first line: the results did not all run under the same
`user_md`, `mcp`, `pins`, `driver` or `cli`, or one of them does not say. Nothing is refused: two arms
with different pins are meant to differ in `pins`. Any other field there may be the cause of what
the lines below show. A different `driver` can bring other reference tests: then a fixture that
`differs` may say nothing about the pipeline. [docs/retros/sim/README.md](../../docs/retros/sim/README.md)
names the runs that were graded again with one set of tests.
