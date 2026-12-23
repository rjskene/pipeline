# Work packages after the simulation suite

**Date:** 2026-12-23. **Status:** written on the owner's word to the lead of 2026-12-23: "im off to bed so i need you to keep pushing ahead and making changes and deveoping adding etc. with miinimal intervention. leave action items for me in the morning, choose defaults were you can, etc." Package 1 was sent ahead of the rest.
**Brief format and standing rules:** [dev-structure.md](../../dev-structure.md). **The suite:** [dev/sim/README.md](../../../dev/sim/README.md). **pipeline-next:** [design](../specs/2026-12-20-pipeline-next-design.md), [build plan](2026-12-21-pipeline-next-build.md).

## 1. How to use this document

- Each block in section 4 is one brief. The lead copies a block as it is and fills nothing in.
- Section 2 gives the order, what each package waits for and which may run side by side. Section 3 holds the rules every brief relies on.
- Section 5 lists the defaults taken, section 6 what was looked at and left out, section 7 the points for the owner.
- Tags: **[Checked]** read or run for this document, on `staging` at `ecdd7c46`; **[Docs]** from the documentation of Claude Code or GitHub, not tried; **[Here]** chosen in this document.

## 3. Rules stated once

- **The baseline is running.** Until the lead says the lab has reported: no `dev/sim/run.sh --run`, `--reset` or `--bootstrap`, nothing else against `rjskene/pipeline-calib` or the replay repository, no trunk lease, no campaign. `~/.claude/sim/` belongs to the running baseline: read it, change nothing in it.
- **Tests.** The machine measures wall time for the baseline. A package's own checks are the few test files its brief names, one at a time, each with the Bash tool's `timeout` at 600000. Nobody runs `scripts/run-test-suite.sh` on this machine; CI stands for the rest.
- **Before the first slice:** `gh run list --branch staging --workflow ci --limit 1 --json conclusion --jq '.[0].conclusion'` prints `success`.
- **Departures.** Where the code forces something else than a brief says, the builder does what the code needs and lists it under `## Departures from this plan` in the pull request. Every pull request has that heading, with `None.` under it when there is none.
- **Not without the owner:** a release, a GitHub ruleset or token, a setting of the owner's, a weaker gate, background sessions, pipeline-next on a real project, anything breaking. A brief stops before such a step and says so in its report.

## 4. The briefs

### 4.1 `build`: a result says where its tokens went

Good for: the baseline's figures can be read by kind of token and by role the hour they arrive, without a second run; blocked calls and reads of old sandbox work stop being found by hand.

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
