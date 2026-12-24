# Second round of overnight packages

**Date:** 2026-12-23. **Status:** written for the lead, for the time after packages 2 to 4 of the [first round](2026-12-23-overnight-packages.md). Three packages, 6 to 8, and a three-line one, 9, split off 8 on 2026-12-23 because #1845 (package 4.4) waits for the owner. No new question for the owner; the two of the first round stay as they are.

## 1. How to use this document

- The lead sends one brief of section 4 at a time to the builder, as it stands, with the commit of this file.
- Section 2 says what may start when and beside what. Section 3 holds the rules every brief names.
- Tags: **[Checked]** read on `staging` at `803582fb`; **[Tried]** run for this document on 2026-12-23, in a scratch copy of `803582fb` or in a scratch folder, never in a checkout; **[Docs]** from documentation or a changelog, not tried here; **[Here]** a choice of this document.
- Packages keep counting from the first round, so that "package 4" and "brief 4.4" still mean one thing. Brief 4.6 is package 6.

## 2. Order

| Order | Package | Brief | Role | May start | May run beside |
|---|---|---|---|---|---|
| 6 | The test-timeout hook sets the limit | 4.6 | `build` | now | 4.2, 4.3, 4.4, 7, 8 |
| 7 | The merge names the commit it checked | 4.7 | `build` | now | 4.2, 4.3, 4.4, 6, 8, 9 |
| 8 | Two holes in the trust checks | 4.8 | `build` | now | 4.2, 4.3, 4.4, 6, 7 |
| 9 | `security.md` follows the two changed hooks | 4.9 | `build` | when 4.4 and 8 are merged, and 6 is merged or dropped | 4.2, 4.3, 7 |

- **6 first:** it is the one that changes what a run costs. The hook rejected 22 calls in the first `core` run and 6 in the smoke run; each is one more answer over an agent's whole context.
- **7 beside it:** it closes the one way a commit nobody judged can be merged, and shares no file with 6.
- **8 third:** it shares no file with any other package since its three lines of `plugins/next/docs/security.md` went to package 9.
- **9 last:** `plugins/next/docs/security.md` is 4.4's file until #1845 is merged, and #1845 waits for the owner. Until 9 is merged that document is behind in three places: it still names `--comments` as a gap, and its two rows do not say what the hooks do now. It errs on the careful side in all three.
- **Start conditions as commands,** for 9. 4.4: `gh pr view 1845 --json state --jq .state` prints `MERGED`. Package 8: `gh pr list --state merged --head claude/trust-holes --json number --jq length` prints `1`. Package 6: the same with `claude/test-timeout-sets`, or the lead's word that 6 was dropped after its spike.
- **How many at once.** The first round's rule holds: while the baseline runs, the lead has at most two build packages out at once, each with 2 slices. After the lab has reported: three.
- **Package 5** (the smoke run, brief 4.5) does not wait for any of these. If package 6 is merged before it runs, its `blocked=` figure falls for two reasons at once, the sentence of 4.2 and this hook; the report then says which harness commit it ran on.

## 3. Rules that every brief names

Section 3 of the [first round](2026-12-23-overnight-packages.md) holds unchanged: the baseline is not disturbed, tests run one call at a time with the Bash tool's `timeout` at 600000, CI is green on `staging` before the first slice, each pull request has `## Departures from this plan`, and nothing on the owner's list is done without the owner. Added for this round:

- **Copied files.** A file that `plugins/next/.assembled` lists is changed at its source in the root. `bash scripts/build-next-plugin.sh` then writes the copy, and both are committed. `bash scripts/build-next-plugin.sh --check > /dev/null; echo $?` prints `0`.
- **The live plugin.** The root's `scripts/` and `hooks/` are what the owner's own runs use. A package keeps every exit code, token and output line that a caller reads today, unless its brief names the change. If the change cannot be made without breaking one, stop and report to the lead; that is not a departure to take.
- **The environment of a test.** An agent's shell has `AI_AGENT` set; CI has not [Tried]. A test that starts a hook says which of the two it means.
- **`gh pr merge`.** The session guard refuses every Bash line that holds it, a help call included [Tried]. No `DONE` line needs one; tests reach it only through a stub.

## 4. The briefs

### 4.6 `build`: the test-timeout hook sets the limit

Good for: an agent that forgets the ten-minute limit on a test run loses nothing; 22 rejected calls in the first `core` run and 6 in the smoke run become none on a current Claude Code.

    ROLE: build
    GOAL: a test run that an agent sends without the ten-minute limit runs with the limit instead of being rejected, wherever Claude Code is known to keep a hook's change to a call; everywhere else it is rejected as today.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-2.md, section 3. Branch `claude/test-timeout-sets` from `origin/staging`. At most 2 slices at once.
      - Why. hooks/enforce-test-timeout.py rejects a Bash call that runs tests without `timeout >= 600000`. In the first `core` run it rejected 22 calls (acceptance 9, pr-eval 11, executor 2), in the smoke run 6. The agent then sends the same call again: one more answer over its whole context.
      - What is known [Docs]. A PreToolUse hook may print `hookSpecificOutput.updatedInput`; it replaces the whole input, and with no `permissionDecision` the permission rules judge the changed call. From the changelog of Claude Code: hooks can change a tool's input since 2.0.10 and plugins exist since 2.0.12; 2.1.290 fixed permission rules that were not applied after such a change; 2.1.326 "Improved how a PreToolUse hook's `updatedInput` is kept when more than one hook answers a tool call". Both plugins register several PreToolUse hooks for Bash, so 2.1.326 is the floor.
      - What was tried, by the planner, on Claude Code 2.1.353: one headless session on haiku in a scratch folder, a clean environment, `--permission-mode auto`, a plugin with three PreToolUse hooks for Bash, one of them this hook changed as item 1 says. A call sent without a limit at 10:05:47 returned at 10:07:53 with the output of a test that sleeps 125 seconds, in the foreground. A PostToolUse hook saw `timeout: 600000` on that call and on the call of a `general-purpose` agent. The hooks' environment held `AI_AGENT=claude-code_2-1-353_harness` both times. That variable is in no documentation; the Bash tool of a desktop session shows `claude-code_2-1-354_agent`.
      - 1. The hook. At the place where it rejects today, the end of `_run`: if the environment's `AI_AGENT` matches `^claude-code_(\d+)-(\d+)-(\d+)(_|$)` and that version is 2.1.326 or later, it prints one JSON object on stdout and exits 0. The object: `hookSpecificOutput` with `hookEventName` `"PreToolUse"`, `updatedInput` (every field of `tool_input` as it came, and `timeout` 600000) and `additionalContext` (one sentence: the hook set the limit and the call ran as written). No `permissionDecision`, nothing on stderr, no `log_denial`. In every other case, the variable missing, of another shape or of an older version, it rejects exactly as today: exit 2, the same message, the same log entry. A `timeout` below 600000 is raised the same way. What passes today passes unchanged and prints nothing: a limit of 600000 or more, `run_in_background`, the `&` exemption, a `timeout` that is no number, an event it cannot read.
      - 2. The copy: `bash scripts/build-next-plugin.sh`, then commit plugins/next/hooks/enforce-test-timeout.py with the source.
      - 3. tests/test-enforce-test-timeout.sh starts the hook with `env -i`, so every case of today holds unchanged: no `AI_AGENT`, a rejection [Tried]. New cases, labels `ON6-1` onward, with `AI_AGENT` passed to `run_hook`: version 2.1.326 and a call without a limit: exit 0, empty stderr, and the object of item 1 with every field of the input kept; a limit of 300000 is raised; version 2.1.325: exit 2 and the message of today; `claude-code_3-0-0_agent` sets; `claude-code_x`, an empty value and `other_2-1-400_x` reject; with a new version, a call with the limit, a call with `run_in_background` and a command that runs no test each exit 0 with empty stdout.
      - 4. tests/test-next-build.sh, lines 132 to 133, starts the copied hook with the environment of whoever runs the test and expects exit 2. In CI that holds. In an agent's shell the hook sets the limit and the check fails [Tried]. Make the check say what it means: the rejection with `AI_AGENT` unset, and one more check beside it for the change with `AI_AGENT=claude-code_2-1-326_harness`. Nothing else in that file.
      - 5. A spike after items 1 to 4, at most 6 headless calls on haiku in a scratch folder, nothing against a sandbox, a clean environment, and the options dev/sim/run.sh launches a run with (`--permission-mode auto --permission-prompts none`). With `plugins/next` of the branch loaded by `--plugin-dir`, which has five hooks for Bash in one group: (a) a test file that sleeps 125 seconds, sent without a limit, returns its output in the foreground; (b) the same from an agent that the session dispatches. With the root plugin of the branch loaded instead, whose manifest has three groups for Bash of one hook each, in a scratch project whose own `.claude/settings.json` registers one more PreToolUse hook that prints nothing: (c) the same as (a). The planner's trial had one group of three hooks; a change that is lost in another arrangement would let the call run with no limit and no rejection, which is weaker than today. The results go under `## Spikes`. If (a), (b) or (c) fails: no pull request; report to the lead with the lines of the transcript.
      - 6. docs/plugin-architecture.md, the paragraph on this hook: where it sets the limit and where it rejects, in two sentences. The hook's own header comment the same.
      - Not here: plugins/next/docs/security.md (package 9 corrects its row); the sentence on the limit in the agents' texts, which an older Claude Code still needs; .claude-plugin/plugin.json and plugins/next/hooks/hooks.json; a log entry for a changed call; a second hook that checks afterwards that the change was kept.
    OWNS: hooks/enforce-test-timeout.py; plugins/next/hooks/enforce-test-timeout.py; tests/test-enforce-test-timeout.sh; tests/test-next-build.sh; docs/plugin-architecture.md
    OFF-LIMITS: everything else; gate files; every other file under hooks/ and under plugins/next/; dev/sim/; ~/.claude/sim/; any run against rjskene/pipeline-calib or the replay repository
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging feat(hooks): the test-timeout hook sets the limit instead of rejecting`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `printf '%s' '{"tool_name":"Bash","tool_input":{"command":"bash tests/test-x.sh","description":"d"}}' | env -i PATH=/usr/bin:/bin AI_AGENT=claude-code_2-1-326_harness python3 hooks/enforce-test-timeout.py | jq -c '.hookSpecificOutput | [.hookEventName, .updatedInput.command, .updatedInput.description, .updatedInput.timeout, has("permissionDecision")]'` prints `["PreToolUse","bash tests/test-x.sh","d",600000,false]`
      - the same input with `AI_AGENT=claude-code_2-1-325_harness` and `2>/dev/null; echo $?` in place of the `jq` call prints `2`; with no `AI_AGENT` in the `env -i` line it prints `2` as well
      - `bash tests/test-enforce-test-timeout.sh | grep -c '^  PASS: ON6-'` prints at least `9`, and the script exits 0
      - `bash tests/test-next-build.sh > /dev/null; echo $?` prints `0` from the builder's own shell, and `env -u AI_AGENT bash tests/test-next-build.sh > /dev/null; echo $?` prints `0`
      - `bash tests/test-hook-stdin-timeout.sh`, `bash tests/test-advisory-text.sh` and `bash tests/test-plugin-hooks-registration.sh` exit 0, each in a call of its own
      - `bash scripts/build-next-plugin.sh --check > /dev/null; echo $?` prints `0`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Spikes$'` prints `1`, with (a), (b) and (c) and the version of Claude Code
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.7 `build`: the merge names the commit it checked

Good for: a push that arrives between the gate's last look and the merge is refused by GitHub instead of merged without a verdict, in the live plugin and in pipeline-next.

    ROLE: build
    GOAL: the merge script merges only the commit that was the pull request's head before the gate's last check, so that a later push is refused by GitHub and not merged unjudged.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-2.md, section 3. Branch `claude/merge-names-commit` from `origin/staging`. At most 2 slices at once.
      - Why. scripts/fullsend-merge-green.sh asks the gate once more (`auto_merge_should_fire`) and then calls `gh pr merge <P> --merge --delete-branch`. GitHub merges whatever the head is at that moment (#1808, "Left out"). pipeline-next merges through the same file, copied.
      - The option [Docs]: `gh pr merge --match-head-commit <SHA>`, "Commit SHA that the pull request head must match to allow merge"; the REST call answers 409 when the head is another. gh here is 2.91.0. The session guard refuses every Bash line with `gh pr merge`, so nobody tries it by hand: the tests' stubs stand for it.
      - 1. The read. Before every call of `auto_merge_should_fire` in the loop, the first one after the base check and the one of each retry: `HEAD_OID=$(gh pr view "$PR_NUM" --repo "$PIPELINE_REPO" --json headRefOid --jq .headRefOid 2>/dev/null)`, a call of its own, tried up to three times `PIPELINE_MERGEABILITY_POLL_SECS` (default 5) apart, as `_amg_labels` in scripts/auto-merge-gate.sh reads the labels. The base read stays as it is: tests/test-fullsend-merge-green-regate.sh counts the calls that name `baseRefName`. Still empty after three tries: print `MERGE: issue=#<N> pr=#<P> reason=block-merge-failed detail="head commit not read"` and go on to the next issue, with no merge. As for every `block-merge-failed` today, the block script then comments on the pull request and sets `manual-merge`; that is why the read gets three tries.
      - 2. The merge call becomes `gh pr merge "$PR_NUM" --repo "$PIPELINE_REPO" --merge --delete-branch --match-head-commit "$HEAD_OID"`. The option goes last: tests/test-evaluate-pr-auto-merge-prose.sh and tests/test-fullsend-auto-merge-gate-invocation.sh look for `--merge --delete-branch` side by side in the script's text. A retry after "Head branch is out of date" sends the value read before its own gate check, so a branch that was updated and judged green again still merges, as #1570 meant. A refusal for another head goes the way of every failed merge today: `block-merge-failed` with the first line of stderr as `detail`. No new token, no retry for it, and nothing changes for fullsend-block-merge.sh, which handles the line. Accepted: a push that lands between the read and the gate's check, with a gate that then passes on the new commit, is refused by GitHub and ends as a block. The window is the few calls between the two, and a block is the safe side.
      - 3. The script's header comment (the order that must not change) and `usage()` name the read and the option, a clause each.
      - 4. The copy: `bash scripts/build-next-plugin.sh`, then commit plugins/next/scripts/fullsend-merge-green.sh with the source.
      - 5. The stubs that pin this [Tried, with items 1 and 2 in a scratch copy]. Four tests answer an unknown `pr view` with an empty line, and their green cases turn into `block-merge-failed`: tests/test-fullsend-helpers.sh, tests/test-fullsend-merge-green-regate.sh, tests/test-fullsend-merge-loop.sh, tests/test-fullsend-multi-round.sh. With one arm in each stub, `*headRefOid*) echo "${GH_HEAD-head0}" ;;` before the `*mergeCommit*` arm, all four pass again with nothing else changed. In pipeline-next's gate test, tests/fixtures/next-wp6/gate/gh-head.sh answers only the field pair `isCrossRepository,headRefOid` and uses up a line of `head-<N>` for each answer, and tests/fixtures/next-wp6/gate/cases-merge.sh, line 9, holds the merge call as an exact rule: eight checks of tests/test-next-gate.sh fail. They pass again with an arm in gh-head.sh for `--json headRefOid` alone, which prints the branch's commit and uses up no line, and with the rule ending in `--match-head-commit *`.
      - 6. New cases, labels `ON7-1` onward, in tests/test-fullsend-merge-green-regate.sh: the merge call in the stub's log ends in `--match-head-commit` and the value the stub gave; the head is read before the gate's own calls, by the order of the log; a head that stays unread gives the line of item 1 after three reads, exit 0 and no `pr merge` in the log; a merge that the stub refuses with `Head branch was modified` gives `block-merge-failed` with that text as `detail` and is not tried again; after an out-of-date refusal the head is read again before the second gate check, and the second merge call carries the value read then; a head that answers on the third try merges. These cases set `PIPELINE_MERGEABILITY_POLL_SECS=0`. In tests/fixtures/next-wp6/gate/cases-merge.sh one check: the merge rule names the commit of the branch, not `*`.
      - Not here: scripts/auto-merge-gate.sh and its copy plugins/next/scripts/_auto-merge-gate-core.sh (the gate does not say which commit it judged; reading the head first and letting GitHub compare closes the gap without it); scripts/fullsend-release-prs.sh and the merge lines in the hotfix and evolve skills; skills/fullsend/references/auto-merge-gate.md (16 tests name it, and what it says stays true); tests/fixtures/next-wp7/ (its `gh` answers `headRefOid` and ignores the options of `pr merge`); scripts/_fullsend-resolve-pr.sh.
    OWNS: scripts/fullsend-merge-green.sh; plugins/next/scripts/fullsend-merge-green.sh; tests/test-fullsend-helpers.sh; tests/test-fullsend-merge-green-regate.sh; tests/test-fullsend-merge-loop.sh; tests/test-fullsend-multi-round.sh; tests/fixtures/next-wp6/gate/**
    OFF-LIMITS: everything else; gate files; every other file under scripts/, skills/ and plugins/next/; tests/fixtures/next-wp7/; dev/sim/; ~/.claude/sim/; any run against rjskene/pipeline-calib or the replay repository; any `gh pr merge` line in a shell
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging fix(merge): the merge names the commit it checked`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `grep -c -- '--merge --delete-branch --match-head-commit "\$HEAD_OID"' scripts/fullsend-merge-green.sh` prints `1`
      - `bash tests/test-fullsend-merge-green-regate.sh | grep -c '^  PASS: ON7-'` prints at least `5`, and the script exits 0
      - `bash tests/test-fullsend-helpers.sh`, `bash tests/test-fullsend-merge-loop.sh`, `bash tests/test-fullsend-multi-round.sh`, `bash tests/test-next-gate.sh`, `bash tests/test-evaluate-pr-auto-merge-prose.sh` and `bash tests/test-fullsend-auto-merge-gate-invocation.sh` exit 0, each in a call of its own
      - `bash tests/test-next-run-step-1.sh` to `-4.sh` exit 0, each in a call of its own: they merge through the copy
      - `bash scripts/build-next-plugin.sh --check > /dev/null; echo $?` prints `0`
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.8 `build`: two holes in the trust checks

Good for: an agent cannot read strangers' comments with `--comments`, and an owner's issue is not labelled as a stranger's because GitHub failed to answer once.

    ROLE: build
    GOAL: `gh issue view` and `gh pr view` with the comments option are refused like the `--json comments` form, and a failed read of an opener's association no longer labels the issue as a stranger's.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-2.md, section 3. Branch `claude/trust-holes` from `origin/staging`. At most 2 slices at once.
      - Why, 1. hooks/enforce-comment-trust.py refuses `gh issue view` and `gh pr view` with `--json` and the field `comments`, and lets the option `--comments` through; its own header names that as a gap, and so does plugins/next/docs/security.md. The hook runs in this repository's sessions and in pipeline-next, not in the live plugin's manifest.
      - Why, 2. scripts/plan-issue-trust-gate.sh reads the opener's association with one `gh api` call. When that call fails, the empty answer counts as a stranger: refuse-untrusted-opener.sh posts a comment and sets the `human` label on an owner's issue (#1808, "Left out"). pipeline-next's intake reads the association itself first for this reason (plugins/next/scripts/next-intake.sh, the comment above line 230).
      - 1. The hook. In `_reads_comments`, for a `gh issue view` or `gh pr view` segment: also true for the word `--comments`, for `--comments=<value>` unless the value is `false`, and for a short-option word (one dash, then letters only) that holds `c`. The message names the form, ``BLOCKED: raw `gh ... view --comments` bypasses the comment-trust filter.``, followed by the hint of today; exit 2 and the log entry as for the other form. `_legacy_scan`, the path for a command with an open quote, refuses `--comments` after `gh issue view` or `gh pr view` too. A command that names filter-trusted-comments.sh passes first, as today. The header comment: gap (2) is closed; reads through `gh api` are the gap that stays.
      - 2. The trust gate. The association is read up to three times, two seconds apart, as long as the call fails or prints nothing. Still nothing: one line on stderr that says so, `OPENER=refused assoc=unread` on stdout, exit 3, and refuse-untrusted-opener.sh is not called: no comment, no label. Exit 3 and the start `OPENER=refused ` are what the callers read (skills/plan-issue/SKILL.md, step 0a; plugins/next/scripts/next-intake.sh, lines 242 to 243; three skills of pipeline-next), so none of them changes: the issue is not planned in this run and nothing sticks to it. `usage()` gains the line. An answer that GitHub gives, `NONE` included, is handled as today on the first try.
      - 3. The copies: `bash scripts/build-next-plugin.sh`, then commit plugins/next/hooks/enforce-comment-trust.py and plugins/next/scripts/plan-issue-trust-gate.sh with their sources.
      - 4. Tests. tests/test-enforce-comment-trust.sh, labels `ON8-1` onward: refused are `gh issue view 5 --comments`, `gh pr view 5 --comments`, `gh issue view 5 -c`, `gh issue view 5 --comments=true`, `bash -c 'gh issue view 5 --comments'` and the open-quote form; passing are `gh issue view 5 --comments=false`, `gh issue view 5 -R o/r --json body`, `gh issue list --search comments`, a `grep` whose pattern spells the form, and a command that goes through filter-trusted-comments.sh. tests/test-plan-issue-helpers.sh: with a `sleep` on `PATH` that returns at once, a `gh` that fails twice and then answers `OWNER` gives `OPENER=trusted assoc=OWNER`; one that always fails gives `OPENER=refused assoc=unread`, exit 3, three `gh api` calls in the log and no call that writes; `NONE` is refused on the first call with the comment and the label as today.
      - Not here: plugins/next/docs/security.md, which names `--comments` as a gap in one sentence: it is package 4.4's file while #1845 is open, and package 9 corrects it; say so under "Not verified" in the pull request; comments read through `gh api` (telling a read from a write there needs the call's method and fields; the filter script stays the boundary); scripts/evaluate-issue-plan-opener-gate.sh, which has the same single read but another contract (exit 0, a `REFUSED:` line, a comment and no label); the sentence of skills/plan-issue/SKILL.md, step 0a, which stays true for an opener that GitHub names; scripts/plan-waves.sh; refuse-untrusted-opener.sh and filter-trusted-comments.sh themselves; skills/; plugins/next/scripts/next-intake.sh; `.claude/settings.json`, which registers the hook here and is a gate file.
    OWNS: hooks/enforce-comment-trust.py; plugins/next/hooks/enforce-comment-trust.py; scripts/plan-issue-trust-gate.sh; plugins/next/scripts/plan-issue-trust-gate.sh; tests/test-enforce-comment-trust.sh; tests/test-plan-issue-helpers.sh
    OFF-LIMITS: everything else; gate files; every other file under hooks/, scripts/, skills/ and plugins/next/, plugins/next/docs/security.md among them; dev/sim/; ~/.claude/sim/; any run against rjskene/pipeline-calib or the replay repository
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging fix(trust): the comments option is refused, and a failed opener read labels nothing`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `printf '%s' '{"tool_input":{"command":"gh issue view 5 --comments"}}' | python3 hooks/enforce-comment-trust.py 2>&1 >/dev/null | grep -c '^BLOCKED: '` prints `1`, and the same with `gh issue view 5 -R o/r --json body` prints `0`
      - `bash tests/test-enforce-comment-trust.sh | grep -c '^  PASS: ON8-'` prints at least `9`, and the script exits 0
      - `bash tests/test-plan-issue-helpers.sh | grep -c 'assoc=unread'` prints at least `1`, and the script exits 0
      - `bash tests/test-cage-invariant-enforce-comment-trust.sh`, `bash tests/test-hook-denial-log.sh`, `bash tests/test-refuse-untrusted-opener.sh`, `bash tests/test-next-build.sh`, `bash tests/test-next-authoring.sh` and `bash tests/test-next-run.sh intake` exit 0, each in a call of its own
      - `git diff --stat origin/staging...HEAD -- plugins/next/docs | wc -l` prints `0`
      - `bash scripts/build-next-plugin.sh --check > /dev/null; echo $?` prints `0`
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.9 `build`: `security.md` follows the two changed hooks

Good for: the one document that tells a project what pipeline-next's hooks refuse says what they do after packages 6 and 8.

    ROLE: build
    GOAL: plugins/next/docs/security.md describes `enforce-comment-trust.py` and `enforce-test-timeout.py` as packages 8 and 6 left them.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-2.md, section 3. Branch `claude/next-security-rows` from `origin/staging`. One slice. Start when `gh pr view 1845 --json state --jq .state` prints `MERGED` and `gh pr list --state merged --head claude/trust-holes --json number --jq length` prints `1`, and when the same command with `claude/test-timeout-sets` prints `1` or the lead says that package 6 was dropped.
      - Why. This file was package 4.4's while #1845 was open, so packages 6 and 8 left it alone.
      - 1. The row of `enforce-comment-trust.py` in the table of hooks names the option `--comments` beside the `--json` form.
      - 2. The sentence on that hook's gaps keeps `gh api` and loses `--comments`.
      - 3. Only if package 6 is merged: the row of `enforce-test-timeout.py` says that the hook sets the limit on Claude Code 2.1.326 or later and rejects on an older one.
      - tests/test-next-docs.sh (names, commands, links) and tests/test-next-guards.sh (a scan of every hand-written file for label options) read this file: keep both green without changing them.
    OWNS: plugins/next/docs/security.md
    OFF-LIMITS: everything else; gate files
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging docs(next): security.md follows the two changed hooks`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `grep -c -- '--comments' plugins/next/docs/security.md` prints at least `1`, and `grep -c 'does not see `gh issue view --comments`' plugins/next/docs/security.md` prints `0`
      - if package 6 is merged: `grep -c '2\.1\.326' plugins/next/docs/security.md` prints at least `1`
      - `git diff --stat origin/staging...HEAD | tail -1` names `1 file changed`
      - `bash tests/test-next-docs.sh` and `bash tests/test-next-guards.sh` exit 0, each in a call of its own
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

## 5. Defaults taken

| Default | Why | Where |
|---|---|---|
| The hook changes the call only when `AI_AGENT` names Claude Code 2.1.326 or later; anything else is rejected as today | the changelog names 2.1.326 for keeping a change among several hooks; the variable is not documented, so an unknown value must not open the gate. Nobody gets a weaker check than today | 4.6 |
| The changed call carries no `permissionDecision` | the permission rules and auto mode then judge it like any call; `allow` would skip a prompt the project wants | 4.6 |
| A changed call is not written to the denial log | it is not a denial; the simulation's `blocked=` then counts what is still rejected | 4.6 |
| The head is read before each of the gate's checks, in a call of its own with three tries, and an unread head blocks | read after the check, a push between the two would pass; the base read stays untouched because a test counts its calls | 4.7 |
| A refusal for another head is `block-merge-failed`, with no new token | every caller handles that token today | 4.7 |
| The skill's reference text on the merge is not touched | 16 tests name it, and it stays true | 4.7 |
| Three tries, two seconds apart, for the opener's association | long enough for a passing failure, short enough for a wave | 4.8 |
| An unread association is `OPENER=refused assoc=unread` with exit 3 | callers read exit 3 and the start of the line; a new exit code would need new text in a skill whose words are budgeted | 4.8 |
| The short option counts when a one-dash word of letters holds `c` | `-c` may stand in a group; a wrong refusal costs one call through the filter script | 4.8 |
| The three lines of `plugins/next/docs/security.md` are a package of their own, 9, after 4.4 and 8 | #1845 waits for the owner and owns that file; package 8 then needs neither 4.4 nor 6. Until 9 the document names a gap that is closed, which misleads nobody into an unsafe call | section 2 |
| All three for the builder, none for the lab | each ends in a pull request with tests; none needs a run | section 2 |

## 6. Looked at and left out

**Of the six faults in files copied from the live plugin** (#1808, "Left out"): packages 7 and 8 take three.

- **`_fullsend-resolve-pr.sh` takes a fork's pull request with the same branch name:** a stall only, and package 7 makes a wrong merge impossible in any case. `tests/test-fullsend-multi-round.sh` holds the exact call as a contract of #1680.
- **`plan-waves.sh` reads a plan comment without looking at its author:** it can change which issues are kept apart and nothing else; 21 tests name the script.
- **`cleanup-worktree.sh` closes an issue as merged when its pull request was closed unmerged:** what such an issue should become, open again or closed as not planned, is a choice about the lifecycle. It goes to the owner with the old pipeline's open issues, not into a default.

**Near the packages.**

- **`fullsend-release-prs.sh` merges a release pull request without naming the commit:** releases are the owner's.
- **The merge lines in the hotfix and evolve skills:** an operator runs them and sees the pull request.
- **The doctor's floor for `gh` stays 2.0** (`scripts/doctor.sh:554`), while `--match-head-commit` came with gh 2.13.0 [review of #1848, from gh's release notes; not checked here]. An older `gh` refuses the option, and the merge ends as `block-merge-failed`: no merge, the safe side. The review notes that the merge loop already needs a later `gh` for `gh pr checks --json`. Raising the floor is a change to the doctor, next in line.
- **Comments read through `gh api`:** a read and a write differ there by method and fields. The filter script stays the boundary.
- **`evaluate-issue-plan-opener-gate.sh` has the same single read of the opener's association:** a failed read posts a comment there and sets no label. Its contract differs (exit 0 and a `REFUSED:` line), and it is not copied into pipeline-next. Next in line with the same three tries.
- **`skills/plan-issue/SKILL.md`, step 0a, says that a failed check goes through the refusal script:** true for an opener GitHub names; after package 8 an unread one stops the same way without the comment and the label. One clause, for whoever next changes that skill: its words are budgeted and many tests read it.
- **A second hook that checks afterwards that the limit was kept, and a log entry for each changed call:** a new registration in two manifests. Wanted only if a run shows a change that was lost.
- **With `--no-verify` refused (4.4), a project whose pre-commit hook runs its tests refuses the acceptance agent's commit of tests that fail on purpose:** acceptable until pipeline-next runs on a real project. Every fix lets one role skip a project's own hook, which is a weaker gate and the owner's choice; `operations.md` says what a project does today.

**The number of answers.** Amended on 2026-12-23, after the baseline (#1857: three `core` runs on harness `ecdd7c46`, 529, 587 and 565 answers) [Tried: `dev/sim/run.sh --usage` on the three result files, and counted from the transcripts]. **No package follows from the count.** The [fourth round](2026-12-23-overnight-packages-4.md), section 5, has the figures by role and what they point at.

- **The orchestrator** gave 84, 90 and 92 answers. It starts at 29,758, 29,756 and 29,533 tokens and ends at 149,217, 149,949 and 149,150. Each run has 33 dispatches and 38, 42 and 45 calls of Bash: 71 to 78 calls in 84 to 92 answers, so nearly every answer is one call that the design needs. Its tool results are 54,000 characters in every run; what the agents and the queued notes send it is 104,000 to 112,000.
- **Why no package.** The orchestrator is 14 to 15% of a run's `weighted` figure (1.10M, 1.14M and 1.16M of 7.18M, 8.39M and 7.84M). Shorter final reports would cut into its growth, not into its count, and would change the agents' texts and what the step reads, for a part of that share. The three runs differ by 17% among themselves, so such a gain could not be shown.
- **The stage agents** ran tests 195, 226 and 209 times: acceptance 81, 87 and 94 for 12 agents, pr-eval 60, 75 and 64 for 11, executor 52, 60 and 47 for 10, and 2, 4 and 4 by the reviews an evaluator starts [one rule for all three runs; the first count of run 1, with a narrower one, was 187]. In the baseline 22 calls of each run were sent twice because the timeout hook rejected them; since #1851 that is 0 [lead's message, from the lab's second `smoke` run].
- **The acceptance agents** wrote 201,026, 239,257 and 197,383 output tokens, about 40% of that role's `weighted` figure. About a quarter of them is text and tool input in the transcripts; the rest is thinking, which the role's effort sets. That is a matter for an arm, and a run of one is the owner's.
- **`04-race-auth`** is a fault of the scenario's reference test, not of the evaluator [lead's message, from the lab; not checked here]: on the merged code every check of the token rotation and the full suite passed in three runs, and the one failing check wants the regression case in exactly `tests/case-auth.sh`, while the agent wrote `tests/case-auth-rotation.sh` and no acceptance case names the file. The lead gives the builder a small pull request after 6 and 7 that accepts any `tests/case-*.sh`; no brief here.

## 7. For the owner

Nothing new. The two questions of the first round, section 7, stand as they are.

## 8. Verified

On `staging` at `803582fb`, 2026-12-23:

- **The hook change** of 4.6 was written in a scratch copy and tried in one headless session: the figures are in the brief. With it, `tests/test-enforce-test-timeout.sh`, `tests/test-hook-stdin-timeout.sh`, `tests/test-advisory-text.sh` and `tests/test-plugin-hooks-registration.sh` pass unchanged; `tests/test-next-build.sh` fails in an agent's shell at the one check the brief names.
- **The merge change** of 4.7 was written in a scratch copy. Without the stub arms, four tests and eight checks of `tests/test-next-gate.sh` fail. With the arms of item 5, all pass, and so do `tests/test-evaluate-pr-auto-merge-prose.sh`, `tests/test-fullsend-auto-merge-gate-invocation.sh`, `tests/test-evaluate-issue-pr-already-closed-guard.sh`, `tests/test-pr-closes-issue.sh`, `tests/test-release-merge-strategy.sh` and `tests/test-next-build.sh`. The four step tests, `tests/test-next-run-step-1.sh` to `-4.sh`, pass with it untouched; they were run with a single read, before the three tries were added. With the three tries and the read before each retry, the four tests and `tests/test-next-gate.sh` were run again and pass.
- **The trust changes** of 4.8 were written in a scratch copy, items 1 and 2 without their new cases, the new message and the open-quote arm. With them these pass unchanged: `tests/test-enforce-comment-trust.sh`, `tests/test-cage-invariant-enforce-comment-trust.sh`, `tests/test-hook-denial-log.sh`, `tests/test-stage-plan-fetch-blocks.sh`, `tests/test-skill-fences-no-raw-comments-fetch.sh`, `tests/test-doc-claims-match-scripts.sh`, `tests/test-plan-issue-helpers.sh`, `tests/test-plan-issue-mass-budget.sh`, `tests/test-refuse-untrusted-opener.sh`, `tests/test-next-authoring.sh`, `tests/test-next-guards.sh` and `tests/test-next-run.sh intake`.
- **Who reads what.** `tests/test-next-build.sh` starts the copied hooks and pins behaviour for three of them (lines 128 to 133); its check of `enforce-comment-trust.py` uses the `--json comments` form, which package 8 leaves alone. The stub `tests/fixtures/next-wp7/step/gh.sh` answers `headRefOid` from the branch and ignores the options of `pr merge`. `plugins/next/docs/security.md` names the `--comments` gap in one sentence and has one row for each of the two hooks.
- **No path** is in the `OWNS` of two packages that section 2 lets run side by side, the first round's 4.2, 4.3 and 4.4 included. No `OWNS` path is a gate file.
- **A fresh subagent** read briefs 4.6 to 4.8 against the tree, before 4.9 was split off, without running a test: no pin outside an `OWNS`, two wrong statements and seven doubts, all taken into this version. It ran 161 `gh issue view` and `gh pr view` lines from skills, agents, documents and scripts through the hook before and after the change of 4.8: no verdict changes.
- **The briefs** pass the session guard's dry run for `build`; without `DONE:` or `OWNS:` each is refused.

## 9. Not verified

- `gh pr merge --match-head-commit` against GitHub itself: the option is in gh's manual, the session guard refuses the call, and the tests use stubs.
- That `AI_AGENT` keeps its shape in later versions of Claude Code. If it changes, the hook rejects as it does today.
- A change kept among the hooks of the real `plugins/next`, among the three groups of the live plugin's manifest beside a project's own hook, and under `--permission-prompts none`: the spike of 4.6. The planner's trial used one group of three hooks and `--permission-mode auto`.
- The corrections that followed the subagent's check were not checked a second time, except the merge change with three tries, which was run again.
- A consumer's own PreToolUse hook that also returns `updatedInput` for the same Bash call: none of the spike's three cases of 4.6 has such a neighbour, and which change then wins is not known. No such hook is in either plugin's manifest or in this repository's settings [review of #1848].
- Brief 4.9 and the shortened 4.8 were written after the subagent's check and after the review of #1848, which approved 4.6 to 4.8 as they stood at `50c9a4c9`. The trial of 4.8 never touched `security.md`, so its test results hold as they are.
- Everything tagged [Docs].
