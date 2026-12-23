# What the night can still build

**Date:** 2026-12-23. **Status:** written for the lead, after five rounds of packages. Three packages, all for the builder, all small, none needing the owner: 17 makes the hooks read a config line as bash does, 18 makes the path reader keep a tracked path that has a bracket in it, 19 corrects two sentences of pipeline-next's documents. Nothing else that was looked at is worth a package tonight; section 5 says what was looked at and section 7 why each thing was left. No new question for the owner.

## 1. How to use this document

- The lead sends one brief of section 4 at a time, as it stands, with the commit of this file.
- Section 2 says what may start when and beside what. Section 3 holds the rules every brief names.
- Tags: **[Checked]** read on `staging` at `ea9d25ac`, and no file a brief names differs at `48a28ddc`, after #1867; **[Tried]** run for this document on 2026-12-23 in a scratch clone of that commit or a scratch folder, never in a checkout; **[Read]** read from GitHub without changing anything there; **[Survey]** from one of two read-only subagents of this session, which read the 74 pull requests merged on 2026-12-22 and 2026-12-23 and compared the documents with the code. A package rests on nothing tagged [Survey] alone.
- Packages keep counting: brief 4.17 is package 17. Packages 15 and 16 are #1867 and #1868, both merged; their plan is #1866, which is not on `staging`, so nothing here links to it.

## 2. Order

| Order | Package | Brief | Role | May start | May run beside |
|---|---|---|---|---|---|
| 17 | The hooks read a config line as bash does | 4.17 | `build` | now | 4.18, 4.19, 4.9 |
| 18 | A tracked path with a bracket in it counts as a path | 4.18 | `build` | now | 4.17, 4.19, 4.9 |
| 19 | Two settings of pipeline-next as the code reads them | 4.19 | `build` | now | 4.17, 4.18, 4.9 |

- **Smallest useful first:** 17 is a fault of every hook at once, 18 of one function with three readers, 19 of two sentences.
- **Beside the open pull requests.** No file of 17, 18 or 19 is in #1845, #1852, #1860, #1828 or #1866, nor in the `OWNS` of 4.9, and none was changed by #1867 [Checked: their file lists on 2026-12-23]. The three share no file with each other.
- **No run.** None of the three needs the sandbox, the lease, a release, a ruleset or a token, and none is proved by a run of the simulation suite.

## 3. Rules that every brief names

Section 3 of the [first round](2026-12-23-overnight-packages.md), of the [second](2026-12-23-overnight-packages-2.md), of the [third](2026-12-23-overnight-packages-3.md) and of the [fourth](2026-12-23-overnight-packages-4.md) hold unchanged. Written out for this round:

- **A copied file is changed at its source.** A file that plugins/next/.assembled lists is changed under scripts/ or hooks/, and its copy under plugins/next/ is made by `bash scripts/build-next-plugin.sh`, never by hand. Source and copy are both in `OWNS`.
- **The live plugin keeps what it does today for every input it reads rightly today.** A change to a hook or a shared script alters only the inputs the brief names, makes no gate looser, and says so with a test that fails on today's code.
- **A package's own checks are its few test files, one at a time, each in a call of its own;** CI stands for the rest.

## 4. The briefs

### 4.17 `build`: the hooks read a config line as bash does

Good for: a `pipeline.config` that every script reads rightly no longer makes the hooks deny every pull request, or switch themselves off, because of a comment after a value.

Why: the scripts source `pipeline.config` with bash; the hooks read it with a parser of their own, hooks/_pipeline_config.py. For `KEY=value   # note` bash reads `value`, the hooks read `value   # note`. For `export KEY=value` bash reads `value`, the hooks read nothing and take the default [Tried].

    ROLE: build
    GOAL: the hooks' config reader gives the value bash gives for an unquoted value followed by a comment and for a line that starts with `export`, and gives what it gives today for every other line.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-6.md, section 3. Branch `claude/hooks-config-comment` from `origin/staging`. One slice.
      - What is known. hooks/_pipeline_config.py `read` takes a quoted value with a comment after it rightly (#1722) and returns an unquoted one whole. Seven hooks read through it, these keys among them: `PIPELINE_BASE_BRANCH`, `PIPELINE_RELEASE_BRANCH`, `PIPELINE_NEXT_BRANCH`, `PIPELINE_HEADLESS`, `PIPELINE_LOGS_ENABLED`, `PIPELINE_REPO`, `PIPELINE_TEST_CMD` [Checked]. With `PIPELINE_BASE_BRANCH=staging   # the base`, hooks/enforce-base-branch.py answers a correct `gh pr create --base staging` with "must target 'staging   # the base' or 'next'" [Tried]. With `PIPELINE_HEADLESS=true # note` and no such variable in the environment, `headless()` is false, so the hooks of an unattended run stay off; with `PIPELINE_LOGS_ENABLED=true # on` nothing is logged [Tried]. With `export PIPELINE_BASE_BRANCH=staging` the base-branch hook takes its default, `main` [Tried]. pipeline.config.example has 8 lines with a comment after an unquoted value, none of them a key the hooks read; the fault needs an operator who writes such a line.
      - 1. hooks/_pipeline_config.py, `read`: a line may start with `export` and whitespace. An unquoted value ends before the first whitespace that is followed by `#`; `KEY=a#b` stays `a#b`, as in bash; a value that is only a comment (`KEY=   # note`) is empty. The quoted forms and every line without a comment read as today. The module's header says so. No other function changes. This works as written [Tried: the regular expression gets `(?:export\s+)?` before the key and a group for the whitespace after `=`; the unquoted return cuts `\s+#.*$`].
      - 2. plugins/next/hooks/_pipeline_config.py is the copy; make it with `bash scripts/build-next-plugin.sh`.
      - 3. tests/test-plugin-hooks-runtime-config.sh, after the cases of #1722: a config with `PIPELINE_BASE_BRANCH=staging   # the base`, `PIPELINE_LOGS_ENABLED=true # on`, `export PIPELINE_NEXT_BRANCH=next`, `export PIPELINE_RELEASE_BRANCH="main"   # release`, `PIPELINE_REPO=a#b`, `PIPELINE_LABELS_HUMAN=   # nothing` and `PIPELINE_HEADLESS=true`, a tab, `# tab`. For each key two checks: `read` gives `staging`, `true`, `next`, `main`, `a#b`, the empty string and `true`; and bash, sourcing the same file in an empty environment, gives the same. One more: `headless()` is true. The second check of each pair is what keeps the reader and bash from drifting apart again. With rough versions of these the file passes 29 checks, 22 of them today's, and 7 of the new ones fail on today's reader [Tried].
      - Not here: every hook that calls `read`; `$(...)` and `${OTHER}` in a value, which the reader does not expand and bash does; a space around `=`, which the reader takes and bash does not; pipeline.config.example; scripts/doctor.sh.
    OWNS: hooks/_pipeline_config.py; plugins/next/hooks/_pipeline_config.py; tests/test-plugin-hooks-runtime-config.sh
    OFF-LIMITS: everything else; gate files; every other file under hooks/ and plugins/next/; pipeline.config and pipeline.config.example; any run of the simulation suite
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging fix(hooks): a config value ends where bash ends it`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `gh pr view <PR> --json files --jq '[.files[].path] | sort | join(" ")'` prints `hooks/_pipeline_config.py plugins/next/hooks/_pipeline_config.py tests/test-plugin-hooks-runtime-config.sh`
      - `d=$(mktemp -d); printf 'PIPELINE_BASE_BRANCH=staging   # the base\nexport PIPELINE_NEXT_BRANCH=next\nPIPELINE_REPO=a#b\n' > "$d/pipeline.config"; CLAUDE_PROJECT_DIR="$d" python3 -c 'import sys; sys.path.insert(0, "hooks"); import _pipeline_config as c; print(c.read("PIPELINE_BASE_BRANCH"), c.read("PIPELINE_NEXT_BRANCH"), c.read("PIPELINE_REPO"))'` prints `staging next a#b`
      - `cmp hooks/_pipeline_config.py plugins/next/hooks/_pipeline_config.py; echo $?` prints `0`, and `bash scripts/build-next-plugin.sh --check >/dev/null 2>&1; echo $?` prints `0`
      - `o=$(mktemp); bash tests/test-plugin-hooks-runtime-config.sh > "$o" 2>&1; echo "$? $(grep -c ', 0 failed$' "$o")"` prints `0 1`, and `grep -o '[0-9]* passed' "$o"` prints at least `29 passed`
      - `bash tests/test-enforce-base-branch.sh`, `bash tests/test-pipeline-logs-enabled-gate.sh` and `bash tests/test-doctor-base-branch-enforcement.sh` exit 0, each in a call of its own
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.18 `build`: a tracked path with a bracket in it counts as a path

Good for: in a project whose routes are folders such as `app/[id]/`, two issues that change the same route file are kept in different waves, and the model choice for an issue counts that file.

Why: scripts/_extract-body-paths.sh drops every token that holds `[`, to keep patterns such as `src/[ab].py` out (#1347). A real file `app/[id]/page.tsx` goes with them, from an issue's body and from a plan's "Files to change" alike. scripts/plan-waves.sh builds its overlaps from these lists, so two issues on that file plan as one wave [Tried: a made-up repository and two made-up issues]. #1806 named it as a known limit. No consumer is known to have met it; the frameworks that name folders this way are common.

    ROLE: build
    GOAL: the shared path reader keeps a token with `[` in it when that token is a tracked file as it stands, and drops every other such token as today.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-6.md, section 3. Branch `claude/body-paths-brackets` from `origin/staging`. One slice.
      - What is known. `bp_body_paths` and `bp_plan_files` each end in `grep -vE '[*?[]'`. Three scripts read through them: scripts/plan-waves.sh (which issues are kept apart), scripts/path-b-execute-eligible.sh (the size of an issue, for its model) and plugins/next/scripts/next-validate-issue-body.sh [Checked]. tests/test-body-path-extractor.sh, case B7, pins that `src/[ab].py` is dropped; that stays. By its form a route `pages/[id].tsx` cannot be told from a pattern `src/[ab].py`; the tree can tell them.
      - 1. scripts/_extract-body-paths.sh: a filter of its own, `bp_drop_patterns`, takes the place of both `grep -vE '[*?[]'` lines. It drops a token that holds `*` or `?`. It drops a token that holds `[`, unless the token, without a leading `./`, is a line of `bp_tree_index`, the list of tracked files the reader already keeps. Every other token passes. A comment says why, and that a new file in such a folder is not tracked yet and is still dropped. This works as written [Tried: 18 lines added, 2 removed].
      - 2. plugins/next/scripts/_extract-body-paths.sh is the copy; make it with `bash scripts/build-next-plugin.sh`.
      - 3. tests/test-body-path-extractor.sh, three cases, each with a `pass_msg` that starts `ON18`. The fixture repository gets two tracked files, `app/[id]/page.tsx` and `pages/[...slug].tsx`. A body whose "Affected areas" names both, a file `app/[id]/not-there-yet.tsx` and `src/[ab].py` gives exactly the two tracked ones. A plan whose "Files to change" names `app/[id]/page.tsx` and `src/[ab].py` gives the first only. Two issues that name `app/[id]/page.tsx` plan with a `Wave 2:` line that cites it. With rough versions of the three the file passes 30 checks, 27 of them today's, and all three fail on today's reader [Tried].
      - What else was run with the change, each green [Tried]: tests/test-plan-waves.sh (14), tests/test-plan-waves-path-normalization.sh (8), tests/test-plan-waves-bare-paths.sh (3), tests/test-path-b-execute-eligible.sh (17), tests/test-next-authoring.sh (112).
      - Not here: a new file in a bracket folder; a Markdown link `[docs/x.md](docs/x.md)`, whose path is dropped today and stays dropped; `bp_normalize_tokens`; the three readers; tests/fixtures/next-wp3/cases-body.sh, which is in #1845, so no case here asks pipeline-next's validator about a bracket path.
    OWNS: scripts/_extract-body-paths.sh; plugins/next/scripts/_extract-body-paths.sh; tests/test-body-path-extractor.sh
    OFF-LIMITS: everything else; gate files; scripts/plan-waves.sh; scripts/path-b-execute-eligible.sh; every other file under plugins/next/; tests/fixtures/; any run of the simulation suite
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging fix(scripts): a tracked path with a bracket in it counts as a path`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `gh pr view <PR> --json files --jq '[.files[].path] | sort | join(" ")'` prints `plugins/next/scripts/_extract-body-paths.sh scripts/_extract-body-paths.sh tests/test-body-path-extractor.sh`
      - `d=$(mktemp -d); git -C "$d" init -q; mkdir -p "$d/app/[id]"; : > "$d/app/[id]/page.tsx"; git -C "$d" add -A; (cd "$d" && . "$OLDPWD/scripts/_extract-body-paths.sh" && bp_body_paths '- `app/[id]/page.tsx` and `src/[ab].py` and `tests/*.sh`')` prints `app/[id]/page.tsx` and no other line
      - `cmp scripts/_extract-body-paths.sh plugins/next/scripts/_extract-body-paths.sh; echo $?` prints `0`, and `bash scripts/build-next-plugin.sh --check >/dev/null 2>&1; echo $?` prints `0`
      - `o=$(mktemp); bash tests/test-body-path-extractor.sh > "$o" 2>&1; echo "$? $(grep -c 'PASS: ON18' "$o") $(grep -c ', 0 failed$' "$o")"` prints `0`, at least `3`, and `1`
      - `bash tests/test-plan-waves.sh`, `bash tests/test-path-b-execute-eligible.sh` and `bash tests/test-next-authoring.sh` exit 0, each in a call of its own
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

### 4.19 `build`: two settings of pipeline-next as the code reads them

Good for: an operator who follows pipeline-next's reference does not switch off the routing of issues for the next branch, and knows how often the acceptance command runs.

Why: two sentences say something the code does not do, and following either has a cost [Checked, both; Tried, the first].

    ROLE: build
    GOAL: plugins/next/docs/reference.md and plugins/next/pipeline.config.example say of `PIPELINE_NEXT_LABEL`, `PIPELINE_NEXT_BRANCH` and `PIPELINE_NEXT_ACCEPTANCE_CMD` what the scripts do.
    CONTEXT: Rules: docs/superpowers/plans/2026-12-23-overnight-packages-6.md, section 3. Branch `claude/next-docs-two-settings` from `origin/staging`. One slice. Documents only.
      - What is known, the label. reference.md, under "### Labels", lists six settings, `PIPELINE_NEXT_LABEL` and `PIPELINE_NEXT_BRANCH` among them, and then says "Each takes one or more names separated by `|`. Run `/pipeline-next:init` again after a change, so that the labels exist." Only plugins/next/scripts/next-intake.sh splits that value at `|`. The merge gate (`_amg_base_for_labels`) and scripts/pr-eval-preflight.sh compare the whole value with one label's name: with `PIPELINE_NEXT_LABEL="next|breaking"` an issue labeled `next` is routed to the base branch, where the default sends it to `next` [Tried: the gate's function with both values]. That is the old plugin's gate too, which reads the same `pipeline.config`. And init seeds only the rows of plugins/next/contract/labels.psv, which has none for this label, so "so that the labels exist" does not hold for it.
      - What is known, the command. pipeline.config.example says of `PIPELINE_NEXT_ACCEPTANCE_CMD`: "Empty means PIPELINE_TEST_CMD followed by the list." plugins/next/scripts/next-check.sh runs a command without `{files}` once for each file, the file after it; reference.md says so already ("one file at a time"). An operator who goes by the example expects one run and gets one per file, all inside one `PIPELINE_NEXT_CHECK_TIMEOUT_SECS`.
      - 1. plugins/next/docs/reference.md, that one sentence under the labels table: the four `PIPELINE_LABELS_` settings take one or more names separated by `|`, and init creates them; `PIPELINE_NEXT_LABEL` and `PIPELINE_NEXT_BRANCH` "take one name each", in those words, because the merge gate compares the whole value with a label's name; init does not create that label. The sentence after it, on lifecycle.md, stays.
      - 2. plugins/next/pipeline.config.example, the comment above `PIPELINE_NEXT_ACCEPTANCE_CMD`: with `{files}` the command runs once for all files; without it, "once for each file", in those words, the file after it; empty means `PIPELINE_TEST_CMD`, run that way. Only comment lines change.
      - With rough versions of both, tests/test-next-docs.sh (16), tests/test-next-config-names.sh (14) and tests/test-next-words.sh (9) pass, and `bash scripts/build-next-plugin.sh --check` exits 0 [Tried].
      - Not here: making the gate split the value, which would change a merge script; a row for the label in labels.psv; plugins/next/docs/lifecycle.md; plugins/next/docs/operations.md and security.md, which are in #1845; the old plugin's documents, which name one label [Checked: docs/release-cadence.md].
    OWNS: plugins/next/docs/reference.md; plugins/next/pipeline.config.example
    OFF-LIMITS: everything else; gate files; every script and hook; every other file under plugins/next/; any run of the simulation suite
    DONE: `gh pr view <PR> --json state,baseRefName,title --jq '"\(.state) \(.baseRefName) \(.title)"'` prints `OPEN staging docs(next): two settings as the code reads them`
      - `gh pr checks <PR> --json bucket --jq '[.[] | select(.bucket != "pass" and .bucket != "skipping")] | length'` prints `0`
      - `gh pr view <PR> --json files --jq '[.files[].path] | sort | join(" ")'` prints `plugins/next/docs/reference.md plugins/next/pipeline.config.example`
      - `grep -c 'Each takes one or more names' plugins/next/docs/reference.md` prints `0`, and `grep -c 'PIPELINE_NEXT_BRANCH. take one name each' plugins/next/docs/reference.md` prints `1`
      - `grep -c 'followed by the list' plugins/next/pipeline.config.example` prints `0`, and `grep -c 'once for each file' plugins/next/pipeline.config.example` prints `1`
      - `git diff origin/staging -- plugins/next/pipeline.config.example | grep -c '^[-+][^-+#]'` prints `0`
      - `bash tests/test-next-docs.sh` and `bash tests/test-next-config-names.sh` exit 0, each in a call of its own
      - `bash scripts/check-cross-cutting-guards.sh 2>&1 | grep -c '^check-cross-cutting-guards: ok$'` prints `1`
      - `gh pr view <PR> --json body --jq .body | grep -c '^## Departures from this plan$'` prints `1`

## 5. What was looked at, and what it gave

| Where | What it gave |
|---|---|
| What the five rounds left out or named as follow-up | nothing free: each one waits for a parked pull request (section 6) or for a run |
| The follow-ups of the 74 pull requests merged on 2026-12-22 and 2026-12-23 [Survey: every body, ten reviews] | packages 17 and 18; the other faults it named are in sections 6 and 7 |
| The open issues, seven | one in the queue, #1664; three carry `human` (#1248, #1256, #1267), three are logs or excluded (#1129, #1271, #1615) [Read] |
| The four faults of routing to the next branch, named with #1819 and #1821 | all four are closed: three by #1821, the fourth by #1822, hardened by #1824 [Survey; Checked: scripts/auto-merge-gate.sh reads the labels]. Two smaller ones from their reviews are in section 7 |
| Reference tests that pipe into `grep -q` under `pipefail` | no package: section 7 |
| A hard floor for `gh` in the doctor | no package: section 7 |
| Documents against the code merged in those two days [Survey] | largely in step; package 19, and four lesser points in section 7 |

**#1664** (the retro's gate yield counts only `Closes #N`). If it is built, a session-built package is the right way and a campaign is not: it is one expression at three places in scripts/run-retro.sh, a fixture and a case, and a campaign needs the trunk lease for it. It is not built tonight, because nothing shows that the figure is wrong today: of the last 400 merged pull requests, 8 close an issue with another keyword or spelling only, the newest of them #1393, and a pull request the pipeline opens writes `Closes #N` when it closes an issue [Read: a count over their bodies]. It can stay in the queue as the quick fix it is filed as.

## 6. Waiting for a parked pull request, one line each

- **#1845** (four gaps of a stage agent):
  - 4.9, which also waits for #1852.
  - A guard that refuses a dispatch without an effort: plugins/next/hooks/next-agent-guard.py.
  - Open points in the run's closing lines and the operator's table: plugins/next/scripts/next-step.sh, plugins/next/docs/operations.md.
  - A label with a colon and a bare name under "Affected areas" (#1806): plugins/next/scripts/next-validate-issue-body.sh.
  - No upper bound for `PIPELINE_NEXT_CHECK_RETRY_MAX` (#1797): next-step.sh.
  - No test for the park `gate-labels-unread` (#1824's review): next-step.sh and its fixtures.
  - A case that asks pipeline-next's validator about a bracket path, after package 18: tests/fixtures/next-wp3/cases-body.sh.
- **#1852** (the comments option, a failed opener read):
  - A failed read of the association counts as a stranger's issue (#1806, #1808): scripts/plan-issue-trust-gate.sh.
  - `gh issue view --comments` passes the trust hook (#1808): hooks/enforce-comment-trust.py.
- **#1860** (reference tests judge content):
  - `grep -q` under `pipefail` in the reference tests of fixtures 01, 02, 05, 07 and 10 (#1864).
  - The wording check of 01 fails on a line break (#1858); 09 wants `sort -u` or `uniq` and failed a right fix (#1857).
  - A fixture of 1703's kind for the `core` tier.
- **#1866** (the fifth plan) waits for the owner after two flagged reviews. Its package 15 is merged as #1867; nothing in this round rests on the plan.

## 7. Left out, one line each

- **Cleanup after a pull request that was closed, not merged** (#1808): scripts/cleanup-worktree.sh then closes the issue as completed and labels it `merged` [Checked: it takes every state but `OPEN`]. Real, and reached by hand only: housekeeping passes merged pull requests. Left, because the fix decides what becomes of abandoned work: an issue left open returns to the queue and is planned again; one closed as not planned does not. That choice is not a package's.
- **A hard floor for `gh` in the doctor:** the doctor warns below 2.73.0 and names what fails at 2.13.0 and 2.50.0 (#1856). A failure below 2.13.0 would name the wrong floor (below 2.50.0 the state of CI is not read either) and would fail a host that may still plan and execute today, with its merges made by hand.
- **Reference tests of fixtures 03 and 04 and the calibration helper pipe into `grep -q`:** each pipes one `printf` of a short captured output. That is one write, done before `grep` can have matched and left, so no pipe breaks below the pipe's size of 64 KB [Checked: the lines]. #1864 fixed the helper whose output was large. The replay folders' test files are copies of this repository's tests at an older commit and stay as they were.
- **The merge gate's check for a changed cage test pipes into `grep -q`** (scripts/auto-merge-gate.sh, two lines): it misses from about 64 KB of file names: 0 of 300 tries with 301 files, 256 of 300 with 1,501 [Survey: a probe by hand]. A merge script, and no pull request comes near that size.
- **Seven spellings that the base-branch hook lets through** (#1821's and #1824's reviews, #1840) [Survey]: the merge gate still refuses the wrong base, so the cost is a block, and the list of spellings has no end.
- **The base-branch hook's older scan denies a correct `gh pr create`** whose body quotes `--base main` before a line with an apostrophe (#1821's review) [Survey]: one retry.
- **A fork's pull request with our branch name hides ours** (#1797, #1798, #1808): scripts/_fullsend-resolve-pr.sh. It blocks and never merges the wrong one.
- **plan-waves.sh reads a plan comment without looking at its author** (#1807, #1808): it can change which issues are kept apart, nothing else; it belongs beside #1852.
- **Routing to the next branch, two smaller points:** two pull requests into next that share a file are not stacked, so the second needs one more round (#1821); and when `gh pr view` fails and the worktree has no `.claude/base-branch`, the rebase check names the base branch (#1819's review). The second needs both failures at once.
- **The suite's time limit covers all test files of a replayed fixture together,** while the harvested test gives each file the same limit [Survey]. No figure shows a reference test near 600 seconds.
- **Lesser points of the documents** [Survey]: dev/sim/README.md says `--reset` stops after the filing, and for a replayed fixture it files nothing and says so itself; docs/dev-structure.md's table of merge results lacks `reason=gh` and `reason=merge-failed`; the same document says a guard's denial is logged, which holds only with `PIPELINE_LOGS_ENABLED=true`; dev/sim/run.sh removes every `PIPELINE_` variable from a session, a pin set in the shell among them, and no document says so. None of them made anything fail that was looked at.

## 8. Defaults chosen

| Choice | Default taken | Why |
|---|---|---|
| A bracket in a path | a path when the tree has that file, a pattern otherwise | the form cannot tell `pages/[id].tsx` from `src/[ab].py`; the pinned case of #1347 stays |
| A new file in a bracket folder | still dropped | it is in no tree yet; the miss is the one of today |
| `export` in the config | read | bash reads it; without it the hooks take a default that the scripts do not |
| The next label with a list | the document is corrected, the gate is not changed | the gate is a merge script, and one name is what the old plugin's documents say |
| #1664 | left in the queue | section 5 |

## 9. For the owner

Nothing new, and nothing here waits for him. The questions of the earlier rounds stand as they are. One thing from section 7 will want a word when there is time, without hurry: what cleanup does with the issue of a pull request that was closed unmerged.

## 10. Verified

- **Package 17** [Tried, in a scratch clone at `ea9d25ac`]: the change, the copy made by the build script, and rough cases. tests/test-plugin-hooks-runtime-config.sh: 29 passed, 0 failed; with today's reader 22 passed, 7 failed. tests/test-enforce-base-branch.sh, tests/test-pipeline-logs-enabled-gate.sh, tests/test-plugin-hooks-phase2-coexistence.sh and tests/test-doctor-base-branch-enforcement.sh: exit 0. The base-branch hook with the config line of the brief: blocked with today's reader, let through with the new one.
- **Package 18** [Tried, same clone]: the filter, the copy, three rough cases. tests/test-body-path-extractor.sh: 30 passed, 0 failed; with today's reader 27 passed, 3 failed. A first try that told a path from a pattern by its form failed case B7 and was dropped. The five other test files of the brief: exit 0.
- **Package 19** [Tried, same clone]: both sentences; the three test files of the brief exit 0; the gate's function routes a `next` issue to `staging` when the setting holds a list.
- **Every `DONE` line that needs no pull request** prints in that clone what its brief says.
- **The three titles** pass `scripts/check-conventional-title.sh`.
- **No `OWNS` path** of 4.17, 4.18 or 4.19 is in an open pull request (#1845, #1852, #1860, #1828, #1866) or in #1867, which merged while this was written, in the `OWNS` of 4.9, in another brief of this round, or a gate file; every copied file has its source beside it [Tried: a script over the file lists].
- **The session guard's dry run** accepts each of the three briefs as `build` and refuses each without `DONE:` and without `OWNS:` [Tried].

## 11. Not verified

- **Everything tagged [Survey] that no package rests on:** the faults of section 7 were not probed again here, except the cleanup script's state check and the lines of fixtures 03 and 04.
- **Reviews of 64 of the 74 merged pull requests:** their bodies were read, their reviews were not.
- **That a consumer has met the fault of package 17 or 18.** Both are shown with made-up input only.
- **pipeline-next's validator with a bracket path:** its cases are in #1845.
- **A real `gh` below 2.73.0,** and what still works on one between 2.0 and 2.13.
