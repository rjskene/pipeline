# Work packages after the simulation suite

**Date:** 2026-12-23. **Status:** written on the owner's word to the lead of 2026-12-23: "im off to bed so i need you to keep pushing ahead and making changes and deveoping adding etc. with miinimal intervention. leave action items for me in the morning, choose defaults were you can, etc." Package 1 went to the lead ahead of the rest, at commit `2265975a`, and is built and merged (#1843, 09:14 UTC); section 4.1 is unchanged since and stays as the record. #1840 merged at 09:04 UTC.
**Brief format and standing rules:** [dev-structure.md](../../dev-structure.md). **The suite:** [dev/sim/README.md](../../../dev/sim/README.md). **pipeline-next:** [design](../specs/2026-12-20-pipeline-next-design.md), [build plan](2026-12-21-pipeline-next-build.md).

## 1. How to use this document

- Each block in section 4 is one brief. The lead copies a block as it is and fills nothing in.
- Section 2 gives the order, what each package waits for and which may run side by side. Section 3 holds the rules every brief relies on.
- Section 5 lists the defaults taken, section 6 what was looked at and left out, section 7 the points for the owner.
- Tags: **[Checked]** read or run for this document, on `staging` at `ecdd7c46` unless a later commit is named; **[Docs]** from the documentation of Claude Code or GitHub, not tried; **[Here]** chosen in this document.

## 2. Order

| # | Package | Brief | Role | Starts | May run beside |
|---|---|---|---|---|---|
| 1 | A result says where its tokens went | 4.1 | `build` | merged, #1843 | 2, 4 |
| 2 | A smaller start context for the acceptance agent and the executor | 4.2 | `build` | now | 1, 3, 4 |
| 3 | A run that does not depend on the owner's machine | 4.3 | `build` | when 1 is merged: now | 2, 4 |
| 4 | Four gaps a stage agent can slip through | 4.4 | `build` | when #1840 is merged: now | 1, 2, 3 |
| 5 | One `smoke` run on the new harness | 4.5 | `lab` | when 1, 2 and 3 are merged and the lead has said that the lab reported the baseline | no other run of either suite |

The start conditions as commands, each from the repository's folder:

- "1 is merged": `gh pr list --state merged --head claude/sim-usage --json number --jq length` prints `1`.
- "#1840 is merged": `gh pr view 1840 --json state --jq .state` prints `MERGED`.
- "1, 2 and 3 are merged": `for b in claude/sim-usage claude/next-lean-agents claude/sim-isolation; do gh pr list --state merged --head "$b" --json number --jq length; done | paste -sd' '` prints `1 1 1`.
- "the lab reported the baseline": the lead's own word; no command.

Why this order:

- **1 first:** the baseline's results arrive within hours. With 1 merged they can be read by kind of token and by role from the transcripts already on the machine, without a second run.
- **2 beside it:** it is the one change here that lowers the cost of every run, and it shares no file with 1.
- **3 after 1:** both change the driver's files. 3 changes what a run measures, so it lands before the next run, not during the baseline.
- **4 when #1840 is in:** both change `tests/test-next-agent-guard.sh`.
- **5 last:** it is the first proof that the agents still do their work with tool lists, and the first figure for what 2 saves.

No two packages that the last column lets run side by side own the same file (section 8 has the check). 1 and 3 share files and never run together.

**Slices [Here].** Every build brief allows 2 slices. While the baseline runs, the lead has at most two build packages out at once, 2 and 3 first and 4 when one of them is merged: 4 slices in all. One test call at a time over all of them. After the lab has reported: all three may be out, the usual 6 slices.

## 3. Rules stated once

- **The baseline is running.** Until the lead says the lab has reported: no `dev/sim/run.sh --run`, `--reset` or `--bootstrap`, nothing else against `rjskene/pipeline-calib` or the replay repository, no trunk lease, no campaign. `~/.claude/sim/` belongs to the running baseline: read it, change nothing in it.
- **Tests.** The machine measures wall time for the baseline. A package's own checks are the test files its brief names and `scripts/check-cross-cutting-guards.sh` (which runs three small test files itself): one call at a time, never two side by side, each with the Bash tool's `timeout` at 600000. Nobody runs `scripts/run-test-suite.sh` on this machine; CI stands for the rest. Where a `DONE` line says that a script exits 0, that is the script run by itself (`bash <script> > /dev/null; echo $?` prints `0`), not the pipe beside it.
- **Before the first slice:** `gh run list --branch staging --workflow ci --limit 1 --json conclusion --jq '.[0].conclusion'` prints `success`. An empty line means that the run is still going: wait for it.
- **Departures.** Where the code forces something else than a brief says, the builder does what the code needs and lists it under `## Departures from this plan` in the pull request. Every pull request has that heading, with `None.` under it when there is none.
- **Not without the owner:** a release, a GitHub ruleset or token, a setting of the owner's, a weaker gate, background sessions, pipeline-next on a real project, anything breaking. A brief stops before such a step and says so in its report.

## 4. The briefs

### 4.1 `build`: a result says where its tokens went

Good for: the baseline's figures can be read by kind of token and by role the hour they arrive, without a second run; blocked calls and reads of old sandbox work stop being found by hand.

Built and merged as #1843; its four departures are in that pull request. The brief below is as it was sent. One slip in it: the files that its `OFF-LIMITS` gives to "package 2" are package 3's.

    ROLE: build
    GOAL: a result of the simulation suite says where its tokens went, what a hook blocked and what an agent read of older sandbox work, and a finished run can be read again without touching the sandbox.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages.md, section 3; the baseline is running, so this package starts no run and proves everything with the stubs of tests/test-sim-run.sh. Branch `claude/sim-usage` from `origin/staging`. At most 2 slices at once.
      - Why. The smoke run (docs/retros/sim/2026-12-23T0556Z-smoke-defaults.txt, session 9fe98cf1-f6a4-48d9-94cd-d8874693c188) counts 6,126,335 tokens. Counted again from its transcripts by kind: input 300, cache writes 517,922, cache reads 5,512,253 (90.0%), output 95,860, in 147 answers of the model. By role, in that order of kinds: acceptance 62 / 136,084 / 1,284,392 / 39,073 in 31 answers; executor 64 / 107,761 / 1,003,003 / 18,410 in 32; orchestrator 58 / 50,663 / 1,301,827 / 7,867 in 29; other 36 / 84,841 / 338,675 / 3,175 in 15; pr_eval 80 / 138,573 / 1,584,356 / 27,335 in 40. One number hides that a cache read costs a tenth of an input token and an output token five times one.
      - Six tool calls of that run were blocked by a hook, all by `enforce-test-timeout.py`: acceptance 2, executor 1, pr_eval 3. In a transcript such a call is a `tool_result` whose text starts with `PreToolUse:<tool> hook error:` and names the hook's file.
      - 1. Kinds. `measure` in dev/sim/lib/grade.sh keeps the four kinds apart, counted as today (one answer of the model once, by message id). Each `SIM-ROLE` line and the `SIM-TOTAL` line gain, after their last field today: `input= cache_write= cache_read= output= answers= weighted= blocked=`. The four kinds add up to `tokens`. Each `SIM` line gains `weighted= blocked= old_reads=`, and `SIM-TOTAL` gains `old_reads=`.
      - 2. `weighted` is input + 1.25 x cache writes + 0.1 x cache reads + 5 x output, rounded to a whole number. The four factors come from `SIM_WEIGHTS`, default `1,1.25,0.1,5`. It is not money: it compares runs whose roles ran on the same models. The README says so.
      - 3. `blocked` counts the tool results described above. For each hook that blocked something, one line `SIM-NOTE blocked hook=<file name> count=<n>`.
      - 4. `old_reads` counts Bash calls of the session and its agents whose command text reads GitHub work older than the run: `gh pr view`, `gh pr diff`, `gh pr checkout` or `gh issue view` with a number lower than the lowest number of the result's `SIM-ISSUES` line; `gh pr list` or `gh issue list` with `--state closed`, `--state merged`, `--state all` or `--search`; `gh api` with a path that holds `/pulls` or `/issues` and such a number or state. What the plugin's own scripts read is not in a command text and does not count. For each one: `SIM-NOTE old-read role=<role> issue=<number or -> call=<the first 120 characters of the command, spaces as _>`. `old_reads` does not change `pass`; the README says a result with one is read with care.
      - 5. `bash dev/sim/run.sh --usage <result file>...`: for every `SIM-NOTE session=<id>` in a file it reads that session's transcripts under `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects` and prints the `SIM-ROLE` lines and one `SIM-USAGE session=<id>` line with the fields that item 1 gives `SIM-TOTAL`, and the `SIM-NOTE` lines of items 3 and 4. It writes no file, calls neither `gh` nor `git fetch`, takes no lock (the baseline holds it) and needs no sandbox clone. A role comes from the first line of an agent's first message, `PN-DISPATCH v=1 role=<role> issue=<n>`; an agent without that line is `other`; the session itself is `orchestrator`. A session without transcripts gives `SIM-NOTE usage=unread session=<id>` and exit 0.
      - 6. `--compare` prints `middle=weighted` beside `middle=tokens` and `middle=wall`. A result file written before this change has no `weighted`: then that line says `n/a` for its side, and nothing fails.
      - 7. dev/sim/README.md, "Reading a result": the new fields, `--usage`, and what `weighted` is not.
      - Tests, new cases in tests/test-sim-run.sh with transcripts under tests/fixtures/sim-run/: SP4-18 the four kinds of every `SIM-ROLE` line add up to its `tokens`, and the roles to the total; SP4-19 `weighted` with the default factors and with `SIM_WEIGHTS=1,1,1,1` (then it equals `tokens`); SP4-20 a blocked call is counted for its role and named by hook, and a tool result that only quotes the words `hook error` further down is not; SP4-21 `old_reads` counts each form of item 4 and not a read of the run's own issue or pull request; SP4-22 `--usage` on a result file prints the same `SIM-ROLE` lines as the run that wrote it, with `gh` and `git` replaced by stubs that fail when called and with the lock held by another process; SP4-23 `--compare` with one old-format file on a side.
    OWNS: dev/sim/run.sh; dev/sim/lib/grade.sh; dev/sim/lib/compare.sh; dev/sim/README.md; tests/test-sim-run.sh; tests/fixtures/sim-run/**
    OFF-LIMITS: everything else; gate files; docs/retros/sim/ (the driver's own results; add none); dev/sim/lib/sandbox.sh, dev/sim/lib/fixtures.sh, dev/sim/arms/, dev/sim/template/ and dev/sim/fixtures/ (package 2 and the fixtures own them); plugins/next/; ~/.claude/sim/
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(sim): tokens by kind, blocked calls and old reads in a result`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-sim-run.sh | grep -o '^PASS: SP4-[0-9]*' | sort -u | wc -l` prints `23`, and the script exits 0
      - on this machine, `bash dev/sim/run.sh --usage docs/retros/sim/2026-12-23T0556Z-smoke-defaults.txt | grep -E '^SIM-(ROLE|USAGE) ' | grep -o 'role=[a-z_]* tokens=[0-9]*\|cache_read=[0-9]*\|blocked=[0-9]*' | paste -sd' '` prints `role=acceptance tokens=1459611 cache_read=1284392 blocked=2 role=executor tokens=1129238 cache_read=1003003 blocked=1 role=orchestrator tokens=1360415 cache_read=1301827 blocked=0 role=other tokens=426727 cache_read=338675 blocked=0 role=pr_eval tokens=1750344 cache_read=1584356 blocked=3 cache_read=5512253 blocked=6`
      - the same command's `SIM-USAGE` line holds `input=300 cache_write=517922 cache_read=5512253 output=95860 answers=147`; if the transcripts are gone from this machine, the report says so and this line and the one above count as not verified
      - `git status --porcelain docs/retros/sim | wc -l` prints `0`
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.2 `build`: a smaller start context for the acceptance agent and the executor

Good for: every answer of the acceptance agent and of the executor reads about 14,000 and 12,000 fewer tokens; in the smoke run those two roles gave 63 of the 118 answers of agents.

Rewritten on 2026-12-23 after the review of this document and the builder's spike. The spike is done; its results are in the brief, and nothing in it is to be run again.

    ROLE: build
    GOAL: the acceptance agent and the executor of pipeline-next start with the tools they use and no others, so that each of their answers reads a smaller context.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages.md, section 3. Branch `claude/next-lean-agents` from `origin/staging`. At most 2 slices at once.
      - Why. In the smoke run (session 9fe98cf1-f6a4-48d9-94cd-d8874693c188) the first answer of every agent read 19,400 to 20,400 tokens before the agent had done anything, and each later answer reads them again.
      - The spike, as the builder reported it (3 headless calls, haiku, Claude Code 2.1.353); it goes into the pull request under `## Spikes` as it is. (a) An agent hands its answer back whether or not its list names `SubagentHandback`; naming it costs nothing. (b) Tokens at the start without and with a list: acceptance 20,589 and 6,447; executor 20,988 and 8,597; pr-eval 18,453 and 15,474; repro 16,826 and 13,265, the last two with the Skill tool and no MCP entry. What stays for those two is the listing of the Skill tool. (c) `mcp__*` and `ToolSearch` in a list reach no MCP tool; only a server's own name does (`mcp__<server>__*`). (d) An agent with a list can call the Skill tool and dispatch an agent. This build offers no Grep and no Glob, listed or not; naming them does no harm.
      - 1. The lists [Here]. acceptance: `tools: Bash, Read, Edit, Write, Grep, Glob`. executor: `tools: Bash, Read, Edit, Write, Grep, Glob, Agent`; its step 2 dispatches searches. Neither names the Skill tool: neither text calls a skill, and its listing is most of what a list saves. That departs from the design (6.1: "Agents omit `tools` and so inherit Skill"); the design says so since this plan.
      - 2. pr-eval and repro stay without a `tools:` line. A project's browser check may run through the project's own MCP server, a list can name a server only by its name, and pipeline-next does not know that name. A cut-off browser check is worse than a large context.
      - 3. The tests that pin this today, and what each becomes. tests/fixtures/next-wp4/cases-agent.sh, lines 12 and 13 (run by tests/test-next-lock.sh): "at most 500 words" becomes at most 530, and "has no tools line, so it keeps the Skill tool" becomes: its `tools:` line holds Bash, Read, Edit and Write and does not hold Skill. tests/fixtures/next-wp5/cases-executor.sh, lines 8 and 9 (run by tests/test-next-check.sh): "at most 600 words and has no tools line" becomes at most 620 words, and a `tools:` line that holds Bash, Read, Edit, Write and Agent and not Skill. The pr-eval and repro assertions stay as they are (tests/fixtures/next-wp6/cases-context.sh:187-188, 900 words and no tools line; tests/fixtures/next-wp3/cases-repro.sh:105-106), and so do those files.
      - 4. The words. Today: acceptance 496 of 500, executor 599 of 600, pr-eval 884 of 900, counted over the whole file, frontmatter included. The 50 words that item 3 adds to the two caps come out of the reserve of 600 in section 2.5 of docs/superpowers/plans/2026-12-21-pipeline-next-build.md, which a brief may release; this brief does. The total cap of tests/test-next-words.sh (6,000; 4,878 today) holds unchanged.
      - 5. The timeout sentence. Five of the smoke run's six blocked calls came from acceptance and pr-eval. Their text never says that a test run needs the Bash `timeout` at 600000; executor.md says it in step 4. Add one sentence to acceptance.md and one to pr-eval.md, where each first runs a test. pr-eval has 16 words left under its cap: the sentence fits, or words go elsewhere in that file; its cap does not move.
      - 6. plugins/next/docs/reference.md: which agents carry a tool list and which tools, and why pr-eval and repro carry none. And where it says that a model may be a full model id: the run passes only the family's alias to an agent, because the Agent tool takes no full id [Docs], so the version is the one that the installed Claude Code gives the alias (Opus 5.5 on 2.1.353, Opus 5.6 from 2.1.354 [Docs]); `ANTHROPIC_DEFAULT_OPUS_MODEL` in the session's environment pins it [Docs]. The same in one comment line above the role settings of plugins/next/pipeline.config.example. Change no setting's name or value, and no line that starts with `# PIPELINE_NEXT_`: tests/fixtures/next-wp2/cases-resolve.sh reads those.
      - 7. tests/test-next-agent-tools.sh, new, cases `ON2-1` onward: acceptance and executor have a `tools:` line; neither holds Skill or a bare `*`; the executor's holds Agent, because its text dispatches one; pr-eval and repro have none; all four still have `name` and `description`; acceptance.md, executor.md and pr-eval.md each name the 600000 timeout.
      - Not here: a run. Whether the two agents still do their work without the Skill tool and without MCP tools shows in the smoke run of package 5; say so under "Not verified".
    OWNS: plugins/next/agents/acceptance.md; plugins/next/agents/executor.md; plugins/next/agents/pr-eval.md; plugins/next/docs/reference.md; plugins/next/pipeline.config.example; tests/test-next-agent-tools.sh; tests/fixtures/next-agent-tools/**; tests/test-next-docs.sh; tests/fixtures/next-wp4/cases-agent.sh; tests/fixtures/next-wp5/cases-executor.sh
    OFF-LIMITS: everything else; gate files; plugins/next/agents/repro.md; plugins/next/scripts/, plugins/next/hooks/ and the other files under plugins/next/docs/ (package 4 owns what it names there); every other file under tests/fixtures/next-wp*/; tests/test-next-words.sh; agents/ at the root (the live plugin); dev/sim/; ~/.claude/sim/; any run against rjskene/pipeline-calib
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(next): the acceptance agent and the executor carry a tool list`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-next-agent-tools.sh | grep -c '^  PASS: ON2-'` prints at least `5`, and the script exits 0
      - `grep -c '^tools: ' plugins/next/agents/*.md | paste -sd' '` prints `plugins/next/agents/acceptance.md:1 plugins/next/agents/executor.md:1 plugins/next/agents/pr-eval.md:0 plugins/next/agents/repro.md:0`
      - `grep -l 600000 plugins/next/agents/acceptance.md plugins/next/agents/executor.md plugins/next/agents/pr-eval.md | wc -l` prints `3`
      - `wc -w < plugins/next/agents/acceptance.md` prints at most `530`, `wc -w < plugins/next/agents/executor.md` at most `620`, `wc -w < plugins/next/agents/pr-eval.md` at most `900`
      - `bash tests/test-next-lock.sh`, `bash tests/test-next-check.sh`, `bash tests/test-next-eval.sh`, `bash tests/test-next-authoring.sh`, `bash tests/test-next-guards.sh`, `bash tests/test-next-words.sh`, `bash tests/test-next-docs.sh` and `bash tests/test-next-config-names.sh` exit 0, each in a call of its own
      - `bash scripts/build-next-plugin.sh --check` exits 0
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Spikes$'` prints `1`, with the four results above
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.3 `build`: a run that does not depend on the owner's machine

Good for: a result changes when pipeline-next changes, and not with the owner's personal notes or an update of Claude Code; two results say themselves whether they may be compared.

    ROLE: build
    GOAL: a run of the simulation suite measures pipeline-next and not the machine it runs on: without the user's own instructions, on the models its arm names, and with a result that says under which driver and setup it ran.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages.md, section 3. Start when package 1 is merged: `gh pr list --state merged --head claude/sim-usage --json number --jq length` prints `1`. Branch `claude/sim-isolation` from `origin/staging`. At most 2 slices at once.
      - Why. In the smoke run every agent had the owner's `~/.claude/CLAUDE.md` in its context, and `opus` ran as Opus 5.5: what an alias means depends on the version of Claude Code, 5.5 on 2.1.353 and 5.6 from 2.1.354 [Docs]. And a result names the commit of plugins/next (`harness=`) but not of dev/sim, though a change of the driver changes what is measured.
      - 1. Spike first, in a scratch folder outside this repository and outside `~/.claude/sim/`, launched the way dev/sim/run.sh launches a session (the cleaned environment, `--permission-mode auto --permission-prompts none`), haiku at low effort unless said otherwise, at most 10 headless calls. (a) Does `claudeMdExcludes` with the absolute path of the user's file, in the project's `.claude/settings.local.json`, keep `~/.claude/CLAUDE.md` out of the session and out of a plugin agent that it dispatches, while the project's own `CLAUDE.md` still loads? [Docs: the setting exists; no example names the user's file.] Prove it with one phrase from each file that the session is asked to find in its instructions. Never copy a phrase of the user's file into the repository, the pull request or a log: name it by its line number. (b) With `ANTHROPIC_DEFAULT_OPUS_MODEL=<a full id>` in the launch environment, which model id do the transcripts name for a `--model opus` session and for an agent dispatched with `model: opus`? Two calls on Opus that answer one word. (c) What does a session start at with and without `--strict-mcp-config --mcp-config <a project's .mcp.json>`, does the `--plugin-dir` plugin still load with it, and is that project's server still offered? The results go into the pull request under `## Spikes`. If the session's auto-mode check refuses a headless call, stop and report `blocked` with its words; do not try another way.
      - 2. The user's file. If (a) holds: the reset of each clone (dev/sim/lib/sandbox.sh) writes the entry into the clone's `.claude/settings.local.json`, with the path of the machine it runs on; dev/sim/template/claude-settings.local.json itself holds no home path. The result's session line (`SIM-NOTE session=`) gains `user_md=excluded`. If (a) does not hold: nothing is written, the line says `user_md=loaded`, and the README says that a result depends on the user's file. Do not move `CLAUDE_CONFIG_DIR`: the login and the transcripts hang on it.
      - 3. Pins. The launch unsets `ANTHROPIC_DEFAULT_OPUS_MODEL`, `ANTHROPIC_DEFAULT_SONNET_MODEL` and `ANTHROPIC_DEFAULT_HAIKU_MODEL` when the shell that starts the driver exports them, as it unsets the `CLAUDE` names today, so that a pin comes from the arm alone. An arm file may hold, besides settings of pipeline-next, the lines `ANTHROPIC_DEFAULT_OPUS_MODEL=`, `ANTHROPIC_DEFAULT_SONNET_MODEL=` and `ANTHROPIC_DEFAULT_HAIKU_MODEL=` with a full model id [Docs for the three names; add the one for Fable if the documentation has one]. `read_arm` keeps them apart from the settings: they go into the environment of the launch only, never into the clone's pipeline.config, and `--dry-run` shows them on its `SIM-LAUNCH` line. Any other name is refused as today. Two new arms, `opus-5-5.env` and `opus-5-6.env`, one pin line each. `defaults.env` stays without a pin: it measures what a user gets. The session line gains `pins=<family>:<id>[,...]` or `pins=-`. If (b) shows that the variable does not reach an agent, the arms are not added and the pull request says so.
      - 4. MCP. The sandbox project brings its own server, dev/sim/template/.mcp.json (playwright), and fixture `10-web-filter` needs a browser; `--strict-mcp-config` alone would cut that server off with the user's [Docs]. So (c) tries `--strict-mcp-config --mcp-config <the clone's .mcp.json>`. If that shows at least 2,000 tokens fewer at the start, the plugin loads and the project's server is still offered to the session, the launch gets both options and the session line `mcp=project`. Otherwise nothing changes and the line says `mcp=user`.
      - 5. The session line gains `driver=<short commit of the checkout that holds run.sh>`, with `-changed` when dev/sim there has uncommitted changes, beside `harness=`.
      - 6. `--compare` prints `SIM-COMPARE differs: setup <field>...` as its first line when the session lines of its two sides differ in `user_md`, `mcp`, `pins`, `driver` or `cli`; a file without those fields counts as different. It refuses nothing. It also reads `green_tries`, which #1842 added to the `SIM` line and left out of the comparison: `SIM-COMPARE middle=green_tries`, the middle of each run's sum of first figures.
      - 7. dev/sim/README.md: the new fields and arms, and that a result from before this change and one from after are not one arm.
      - Tests, new cases in tests/test-sim-run.sh: SP4-24 the reset writes the entry with the stub home's path, and the template holds no path; SP4-25 an arm with a pin: the `SIM-LAUNCH` line carries it and the clone's pipeline.config does not; SP4-26 an arm with any other name is refused; SP4-27 the session line holds `driver=`, `user_md=`, `mcp=` and `pins=`; SP4-28 `--compare` says `differs: setup` for two files whose session lines differ, and not for two that agree; SP4-29 `middle=green_tries`.
    OWNS: dev/sim/run.sh; dev/sim/lib/**; dev/sim/arms/**; dev/sim/template/claude-settings.local.json; dev/sim/README.md; tests/test-sim-run.sh; tests/fixtures/sim-run/**
    OFF-LIMITS: everything else; gate files; dev/sim/fixtures/ and dev/sim/replay/; docs/retros/sim/; plugins/next/; `~/.claude/`, the user's CLAUDE.md and the user's settings: read for the spike, never changed; any run against rjskene/pipeline-calib or the replay repository
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(sim): runs without the user's instructions, on pinned models`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-sim-run.sh | grep -o '^PASS: SP4-[0-9]*' | sort -u | wc -l` prints `29`, and the script exits 0
      - `grep -c '/home/\|/Users/' dev/sim/template/claude-settings.local.json` prints `0`
      - `ls dev/sim/arms/ | paste -sd' '` prints `defaults.env executor-sonnet.env opus-5-5.env opus-5-6.env`, or the pull request says under `## Departures from this plan` why the two arms are missing
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Spikes$'` prints `1`, with one row each for (a), (b) and (c)
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.4 `build`: four gaps a stage agent can slip through

Good for: a missing acceptance case is caught before an executor is paid for, and three things the build plan's incident list still shows as unguarded in pipeline-next are refused or reported.

    ROLE: build
    GOAL: four things a stage agent of pipeline-next can do today without the run noticing are refused or reported.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages.md, section 3. Start when #1840 is merged (`gh pr view 1840 --json state --jq .state` prints `MERGED`; it did at 09:04 UTC): it changed tests/test-next-agent-guard.sh. Branch `claude/next-agent-gaps` from `origin/staging`. At most 2 slices at once. Sources: rows 55, 210 and 12 of the incident list in docs/superpowers/plans/2026-12-21-pipeline-next-build.md, and "Not verified" of #1795.
      - 1. A case left out. The acceptance agent's table can miss a case of the issue. Today only the evaluator finds that, after a whole executor run (#1795, #1798). In `stage_acceptance` of plugins/next/scripts/next-step.sh, once `next-lock.sh record` has succeeded: every case id of the issue's `## Acceptance` section is in the manifest's `cases`. The ids come from one reader: plugins/next/scripts/next-validate-issue-body.sh, which reads them today (`read_as_run`), gains a way to print them, and the step calls that; no third copy of the reader. A gap sends the agent back once the way a missing table does today (`once_more`, reason `acceptance-failed`, the missing ids in the reason's text); a second gap ends as that reason ends today. `once_more` hands the acceptance agent no report and acceptance.md reads none, so the fresh agent is not told the ids: that is accepted here, and acceptance.md is package 2's. The same on `task=recheck`.
      - 2. `--no-verify`. plugins/next/hooks/next-agent-guard.py denies a stage agent's `git commit` with `--no-verify` or `-n`, and `git push --no-verify`, with one line that names the right way: fix what the project's hook reports. `--force-with-lease` stays allowed; the rebase fix needs it.
      - 3. The title. Nothing stops a pull request whose title is not conventional: the copied merge loop only prints `TITLE: ... non-conventional`. In next-step.sh, where it has the answer `EXEC=green` of next-verify-executor.sh and before the stage moves on: it reads the pull request's title, and a title that `check-conventional-title.sh` refuses sends the executor back once through `once_more` with the reason `executor-incomplete` and the text `title`, as `no-pr` or `wrong-base` do today. next-verify-executor.sh itself stays as it is: its cases and their `gh` stub (tests/test-next-check.sh, tests/fixtures/next-wp5/) are not this package's. No new state and no new reason. The run's own tests-only pull request, titled `test: ...` by next-step.sh, passes.
      - 4. The run's own state. `leak_check` in next-step.sh lists what changed in the main checkout while agents were out, and leaves out `.claude/scratch/pipeline-next/`, which holds what the run decides by. Add to the snapshot a checksum of each `issue-<n>.json` there whose issue is out with an agent. Not the run file: the step itself and the Stop hook (plugins/next/hooks/next-run-guard.py) write it while agents are out, and the snapshot lives in it. Not what the hooks write either: dispatch records, check files, agent counters, green loops, logs. A change is listed as a `LEAK:` path like any other, and repaired no more than the others.
      - plugins/next/docs/operations.md and security.md: each of the four, in the place that describes its neighbour today. tests/test-next-docs.sh checks names, commands and links in these files and is package 2's: keep it green without changing it.
      - Not here: row 11 (the capability-refusal arm), a lock for new files in a locked folder, and the six faults in files copied from the live plugin (section 6 of the plan says why).
      - Tests, cases `ON4-1` onward. In tests/test-next-agent-guard.sh, written inline as #1840 wrote its cases (the command table tests/fixtures/next-wp5/cases-guard.psv is not this package's): `git commit --no-verify` is denied; `git commit -n` is denied; `git commit -m "say -n"` passes; `git push --no-verify` is denied; `git push --force-with-lease` passes. As step parts under tests/fixtures/next-wp7/step/: a table that misses one case is sent back once and then ends as `acceptance-failed` does; a complete table goes on; a pull request with a title that is not conventional sends the executor back; a `test:` title passes; a changed `issue-<n>.json` while agents are out gives a `LEAK:` line; a changed `dispatches.jsonl` gives none, and neither does the run file. For the validator's new way to print the ids: one case in tests/fixtures/next-wp3/cases-body.sh.
    OWNS: plugins/next/scripts/next-step.sh; plugins/next/scripts/next-validate-issue-body.sh; plugins/next/hooks/next-agent-guard.py; plugins/next/docs/operations.md; plugins/next/docs/security.md; tests/test-next-agent-guard.sh; tests/test-next-run.sh; tests/test-next-run-step-*.sh; tests/fixtures/next-wp7/**; tests/fixtures/next-wp3/cases-body.sh
    OFF-LIMITS: everything else; gate files; every file that plugins/next copies from the live plugin (plugins/next/.assembled lists them; a change there belongs in the source and is not this package); plugins/next/scripts/next-verify-executor.sh, tests/test-next-check.sh and tests/fixtures/next-wp5/; plugins/next/agents/, plugins/next/docs/reference.md, plugins/next/pipeline.config.example and tests/test-next-docs.sh (package 2); a new setting, state or reason; any run against rjskene/pipeline-calib
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging fix(next): four gaps a stage agent could slip through`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `bash tests/test-next-agent-guard.sh | grep -c '^  PASS: ON4-'` prints at least `5`, and the script exits 0
      - `bash tests/test-next-run-step-1.sh` to `-4.sh`, each in a Bash call of its own, exit 0, and their four outputs together hold at least `6` lines that start with `  PASS: ON4-`
      - `bash tests/test-next-run.sh intake waves status`, `bash tests/test-next-docs.sh` and `bash tests/test-next-authoring.sh` (it runs tests/fixtures/next-wp3/cases-body.sh) exit 0, each in a call of its own (the step part of the first is what the four step files run)
      - `bash scripts/build-next-plugin.sh --check` exits 0
      - `git diff --stat origin/staging...HEAD -- plugins/next/pipeline.config.example plugins/next/contract | wc -l` prints `0`
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.5 `lab`: one `smoke` run on the new harness

Good for: the first proof that the agents still do their work with tool lists, and the first figure for what packages 1 to 3 changed, at the cost of one small run.

    ROLE: lab
    GOAL: one `smoke` run of pipeline-next on the harness that holds packages 1, 2 and 3, read against the first smoke run.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages.md, section 3. How to run and read: dev/sim/README.md. One `smoke` run is small: the owner decided on 2026-12-22 that small measurements run freely. Start only when all three hold: the lead has said that the baseline is reported; `for b in claude/sim-usage claude/next-lean-agents claude/sim-isolation; do gh pr list --state merged --head "$b" --json number --jq length; done | paste -sd' '` prints `1 1 1`; no campaign holds the lease (`dev/scripts/trunk-lease.sh status`). Otherwise report `blocked`. Work in your worktree at `origin/staging`, branch `claude/sim-smoke-2`; `--harness` is that worktree.
      - `bash dev/sim/run.sh --run --tier smoke --arm defaults --harness <your worktree>`, in the background.
      - A `SIM-ABORT` is a result: report it with its reason and the end of the log. Run a second time only if the cause lay outside the suite and pipeline-next (the network, GitHub, a usage limit). Never a third time.
      - Then, without a run: `bash dev/sim/run.sh --usage docs/retros/sim/2026-12-23T0556Z-smoke-defaults.txt`, which gives the first run's figures in the new form, and `bash dev/sim/run.sh --compare docs/retros/sim/2026-12-23T0556Z-smoke-defaults.txt -- <the new file>`.
      - Do not repair the driver, a fixture or pipeline-next. What is wrong goes into the report as a proposed fix, with the file.
      - The report gives, for the first run and the new one side by side: passed; tokens by kind, `weighted` and answers, in total and by role; what one agent of each role started at (the context of its first answer, from its transcript); blocked calls by hook (the first run: 6, all `enforce-test-timeout.py`); `old_reads`; the session line's `cli`, `driver`, `user_md`, `mcp` and `pins`; the models by role.
      - It says whether any agent wanted a tool that its list does not hold: search the new run's transcripts for a refused or unknown tool call and quote each one with its role. None found is a finding too. Package 2 could not check this.
      - It says plainly: one run against one run is a signal and not a comparison, and the two runs differ in everything packages 1 to 3 changed, so a difference belongs to all three together.
      - Commit the result file and its log, and open the pull request, as the first smoke run did (#1839); the lead has it reviewed and merged.
    OWNS: docs/retros/sim/** (result files and logs; not its README.md)
    OFF-LIMITS: everything else; gate files; dev/sim/; plugins/next/; the main checkout; a run larger than one `smoke` run; a second arm; the replay repository
    DONE: `ls docs/retros/sim/*-smoke-defaults.txt | wc -l` prints `2` or `3`, and the newest of them holds one line that matches `^SIM-(TOTAL|ABORT) `
      - when that line is `SIM-TOTAL`: `grep -c ' weighted=' <the new file>` prints at least `1`, and `grep -c ' driver=' <the new file>` prints `1`. When it is `SIM-ABORT`, the file has neither, and the report gives the reason and the end of the log instead
      - `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging chore(sim): smoke run with tool lists`, and `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - the report holds the side-by-side figures, the answer about missing tools, and the sentence about one run
      - `git status --porcelain` in the main checkout is what it was before, and `dev/scripts/trunk-lease.sh status` shows no lease of yours

## 5. Defaults taken

| Default | Why | Where |
|---|---|---|
| Measurement comes first: packages 1 and 3 before more product work | the baseline's figures arrive within hours and should be readable; a later run should not repeat the first one's faults | section 2 |
| `weighted` = input + 1.25 x cache writes + 0.1 x cache reads + 5 x output, and it is not money | the usual price ratios between the four kinds [Assumed]; prices differ by model, so it compares runs on the same models only | 4.1 |
| Reads of old sandbox work are counted, not prevented, and do not change `pass` | a pull request cannot be deleted from GitHub; a fresh sandbox repository for each baseline would need the owner | 4.1 |
| The acceptance agent and the executor get a tool list without the Skill tool; pr-eval and repro get none | the builder's spike: 20,589 against 6,447 tokens at the start, and 20,988 against 8,597; neither text calls a skill; a list cannot name a project's MCP server, and a cut-off browser check would be worse than a large context | 4.2 |
| 50 words of the pipeline-next word reserve go to the caps of those two agents | the `tools:` line and the timeout sentence do not fit in 4 and 1 spare words | 4.2 |
| The test-timeout hook keeps blocking tonight; the two agents that never heard the rule get the sentence | the better fix, a hook that sets the timeout itself, is a change in the live plugin's hook; section 6 | 4.2 |
| pipeline-next keeps the aliases, so its models follow Claude Code; the documents say so | the Agent tool takes no full id [Docs]; a pin is the user's environment variable | 4.2 |
| The suite keeps the user's own CLAUDE.md out of its runs; pipeline-next itself does not | in a suite it is noise from one machine; for a user it is their own instruction | 4.3 |
| The `defaults` arm has no pin; `opus-5-5` and `opus-5-6` exist as arms | `defaults` measures what a user gets; the two arms make the versions comparable when the owner wants that | 4.3 |
| A title that is not conventional sends the executor back once; no new state or reason | the contract of states and reasons stays as merged | 4.4 |
| A change in the run's own state folder is listed as a `LEAK:` line and not repaired | the same as every other write into the main checkout | 4.4 |
| After the three packages: one `smoke` run, not a second baseline | one `smoke` run is inside the owner's decision 2 of 2026-12-22; a baseline is question 7.1 | 4.5 |
| While the baseline runs: at most 4 slices, one test file at a time, no full suite on the machine | the baseline measures wall time | sections 2 and 3 |

## 6. Looked at and left out

pipeline-next, from the build plan, the design and the merged pull requests' own "Not verified" and "Left out" lists:

- **WP8 and WP9:** both are merged (#1811, #1820), and the follow-up issue #1810 is closed by #1823. The inventory found no `DONE` line unmet; it did not run their tests again.
- **Six faults in files copied from the live plugin** (#1808, "Left out"): next in line after these five. They change the live plugin's merge and trust scripts.
- **The test-timeout hook could set the timeout instead of blocking:** a PreToolUse hook may return a changed input, and the permission rules then judge the changed call [Docs]. It is the live plugin's hook, copied into pipeline-next: it goes with the six faults above. Package 1 counts the blocked calls until then.
- **A tool list for pr-eval and repro:** it would save about 3,000 tokens an answer and would need a setting in which a project names its MCP servers. A new setting; not tonight.
- **A lock manifest over about 500 files** parks the issue: rare, and a new manifest format.
- **A new file in a locked folder is not noticed:** the design's own choice [Decided]; changing it is the owner's.
- **The capability-refusal arm** (incident row 11) is copied but no script of pipeline-next sets it: it needs a decision on what an agent's refusal should do there, and no run has shown one.
- **A full model id in a setting** selects the family only: documented by package 2. A check of the version would need a new field on the dispatch line.
- **A deny on a model or effort mismatch** (WP8's mechanism M4): waits, as #1811 decided, for a `MISMATCH` line in a real run; the smoke run had none.
- **A check longer than 600 s in the stop hook; a campaign of several legs through `next-step.sh`; `/clear`; an interactive terminal and the desktop app:** not tried. Each needs a live pause, an attended session or a longer run than tonight allows.
- **Nobody has followed the documents from install to a merged issue:** needs pipeline-next on a real project, the owner's.
- **`next` is 176 commits behind `staging`; `staging` is 47 commits ahead of `main`, so the fixes since 0.27.0 are unreleased:** a breaking line and a release, both the owner's.

The lab's findings from the smoke run:

- **`opus` ran as Opus 5.5:** packages 2 (documents) and 3 (pins and arms).
- **Every agent loaded the owner's CLAUDE.md:** package 3.
- **Six blocked calls:** counted by package 1, the sentence by package 2.
- **The evaluator and the acceptance agent use the most tokens; 90% are cache reads:** package 1 splits the figure, package 2 cuts the start context. What is left is the number of answers (pr-eval 40 and acceptance 31 for three issues), which wants the baseline's figures before any text is changed.

From the builder, the reviewers and the trunk:

- **Old pull requests and closed issues of the sandbox stay visible:** counted by package 1. Removing them means a fresh repository for each baseline, the owner's.
- **A case for `tests/test-dev-session-guard.sh` from #1840:** a gate file; the 18 cases exist in the second review's scratch copy. They go with the next package that names that file: the review rule's (7.2) or the one of #1828.
- **A release pull request gets no CI:** it is opened with GitHub's own token, so its checks wait for an approval [Docs]. At the next release the trunk session closes and reopens it under the owner's login and records whether CI then runs; one line in `docs/release-cadence.md` follows from that. Nothing can be proved without a release, so no package tonight. **Decided on 2026-12-25:** the owner wants the check on the release pull request before it merges, and not a second time at the merge; brief 4.3 of the [twelfth plan](2026-12-25-packages-12.md) builds it, and the close and reopen stays as the way out when no checks show.

Open issues:

- **#1664:** pipeline work with a quick-fix hint: for the first campaign after the baseline, not for a session.
- **#1256, #1267, #1248** (label `human`): each is a choice in the old pipeline that its label gives to the owner. No question is added for them tonight, to keep the list at two. For #1256 the remedy is one command of the owner's, `/pipeline:doctor --fix config`. pipeline-next already lists a changed `pipeline.config` as a `LEAK:` line, the guard that #1267 asks for. **Decided on 2026-12-25:** the owner answered #1267 ("Agents can't edit config. Report the need l, ask for permission from lead or parent. Do the fix.") and #1248 ("I think C."); briefs 4.1 and 4.2 of the [twelfth plan](2026-12-25-packages-12.md) build them. #1256 stays as this line says.

Others:

- **The review rule:** still held; it is question 7.2. No brief tonight, because it changes what blocks a merge.
- **Background sessions (#1828):** with the lead and the owner.

## 7. For the owner

Two questions. Each can be answered with yes or no.

### 7.1 A second baseline

**May the lab run the baseline again, `core` three times at the defaults, once packages 1 to 4 are merged and the smoke run of package 5 is in?**

- **Recommended: yes.**
- The first baseline was taken with the owner's CLAUDE.md in every agent, without tool lists and with `opus` wherever the installed Claude Code puts it. Every later comparison (an arm, a new version of a skill, Opus 5.6) needs a baseline on the corrected setup, or it compares two things at once.
- Cost: what the first baseline cost; the lab's report has the figure. If the smoke run of package 5 shows fewer tokens, less.
- On a no: the first baseline stays the reference, and every result names in its session line how its setup differs.

### 7.2 The review rule

**Shall the review rule change so that only a finding with a named consequence blocks a merge, and every other true finding is recorded as a follow-up?**

- **Recommended: yes.** The owner said of the reviews: "their will be findings on every review" and "some findings should be an approved PR with follow up development for future building". Today every finding blocks, and after two `Flagged` the work stops until the owner speaks; #1840 took both tonight before it merged.
- What would block: a wrong result on a real input; a test that checks nothing; any finding in a gate file; a `DONE` item that is a behaviour and does not hold; an instruction that someone will carry out and cannot, or that leads to a wrong action; the owner's words misquoted. A blocking finding states what goes wrong before a follow-up could fix it.
- Everything else that is true becomes a follow-up: one issue per merged pull request, opened by the merge script with the label `excluded`, picked up by the session that owns the files.
- A second review covers the blocking findings and the lines changed since the first, not the whole pull request again.
- The stop after two `Flagged` stays.
- On a yes: the planner writes the brief; one package for the build session in `dev/briefs/review.md`, `dev/scripts/merge-pr.sh`, `dev/scripts/dev-status.sh`, `docs/dev-structure.md` and their two tests, which are gate files. The guard's cases from #1840 go with it.

## 8. Verified

On `staging` at `ecdd7c46`, 2026-12-23, and the two merges after it where named:

- **The smoke run's figures in 4.1 and 4.2.** Counted from the transcripts of session 9fe98cf1-f6a4-48d9-94cd-d8874693c188 with a script of my own: the sums by role equal the `SIM-ROLE` lines of the result file; six tool results start with `PreToolUse:Bash hook error:` and name `enforce-test-timeout.py`.
- **A probe for 4.2.** One headless session on haiku in a scratch folder, Claude Code 2.1.353, two stub agents from a `--plugin-dir` plugin: 17,772 tokens at the start without a `tools:` line, 5,286 with six tools. The second did not hand its answer back; the first version of 4.2 took a missing `SubagentHandback` for the cause, and the builder's spike showed that it is not. The cause is not known.
- **The tests that pin what a brief changes,** read for 4.2, 4.3 and 4.4 after the review: the two fixture files of 4.2, item 3, with their per-file word caps; `tests/fixtures/next-wp2/cases-resolve.sh` for the example's setting lines; `tests/test-next-guards.sh` for the executor's search sentence, which stays. For 4.3 only `tests/test-sim-run.sh` reads the driver, its library, the arms and the template. For 4.4: `tests/test-next-agent-guard.sh`, the step parts under `tests/fixtures/next-wp7/` with their own `gh` stub, and `tests/fixtures/next-wp3/cases-body.sh`, all in its `OWNS`; `next-verify-executor.sh`, whose cases are not, stays untouched; `tests/test-next-guards.sh` and `tests/fixtures/next-wp6/gate/cases-merge.sh` put a stub in place of `next-step.sh`.
- **A role is readable without the dispatch records:** the first message of every agent of the smoke run starts with `PN-DISPATCH v=1 role=<role> issue=<n>`; the three agents without it are the ones the result counts as `other`.
- **The agent definitions** of pipeline-next have no `tools:` line, and four tests and the design's 6.1 say so on purpose; `executor.md` names the 600000 timeout, `acceptance.md` and `pr-eval.md` do not.
- **Every brief** passes the guard's start check as a dry run at its role's row and is refused without `DONE:`; the four `build` briefs are refused without `OWNS:`.
- **Files:** no path is in the `OWNS` of two packages that section 2 lets run side by side.
- **#1840** changed `tests/test-next-agent-guard.sh` and no file of packages 1 to 3; it merged at 09:04 UTC (`4aafc2ae`). **#1843**, package 1, merged after it (`efffed4c`): its test has the cases SP4-1 to SP4-23, and its lines carry `weighted=`, `blocked=` and `old_reads=`.
- **A fresh subagent** checked about 105 statements of sections 2 to 5 and 8 against the code: 13 wrong and 7 in doubt, all corrected in this version. It recounted the token figures and confirmed that no `OWNS` path is a gate file or a file copied from the live plugin.
- **`leak_check`** in `next-step.sh` already lists a changed `pipeline.config` by checksum.

## 9. Not verified

- Nothing in the briefs was built or run.
- Everything tagged [Docs]: what an alias resolves to by version, that the Agent tool takes no full model id, the three `ANTHROPIC_DEFAULT_*_MODEL` names, `claudeMdExcludes` for the user's file, that a hook may change a call's input, why a release pull request's checks wait. The spike of 4.3 tries the third and the fourth.
- The builder's spike for 4.2 is taken from the lead's message, not read in a pull request.
- That the acceptance agent and the executor never need a skill of the project's or one of its MCP tools. The sandbox project is one case; a real project may differ.
- That the stage agents still do their work with tool lists: the smoke run of 4.5.
- The price ratios behind `weighted`.
- The inventory of open points in pipeline-next was made by a subagent from the two documents, the tree and the merged pull requests' bodies. It ran no test, read no review thread, and checked 7 of the 211 incident rows against the tree.
- The lab's findings are taken from the lead's summary and from the transcripts; the lab's own report was not read.
- That a fresh acceptance agent, sent back without being told which case it left out, writes the full table the second time (4.4, item 1).
- The corrections that followed the subagent's check were not checked a second time.
