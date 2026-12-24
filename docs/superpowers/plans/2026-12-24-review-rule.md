# The review rule: what blocks a merge, and where the rest goes

**Date:** 2026-12-24. **Status:** approved in substance. The owner answered "Go with recommendations" on 2026-12-24 to a list of the lead's. One point of it: change the review rule so that only findings with a concrete consequence block a merge. That is question 7.2 of the [overnight plan](2026-12-23-overnight-packages.md). This file turns that answer into one package. Its brief may be sent once this file is on `staging`.

**What changes:** a review blocks a merge only for a finding with a named consequence. Every other true finding goes into one issue, which the merge script opens, and the pull request merges.

Marks: **[Owner]** the owner's words or answer; **[Ran]** I ran it; **[Read]** read in the code; **[Mine]** my reading or choice where 7.2 says nothing.

## 1. The four points

| Point | Rule | Where it lives |
|---|---|---|
| What blocks | six kinds, listed in section 2; the review says what goes wrong before a follow-up could fix it [Owner] | `dev/briefs/review.md` |
| Follow-ups | everything else that is true: one issue per merged pull request, opened by the merge script with the label `excluded` [Owner] | `dev/briefs/review.md`, `dev/scripts/merge-pr.sh`; `dev/scripts/dev-status.sh` lists the open ones |
| A second review | looks at the blocking findings and the lines changed since the first, not at the whole pull request again [Owner]. Only after a first review that counts: one with a good audit record, which the merge script asks for too [Mine] | `dev/briefs/review.md` |
| The stop | after two `Flagged` reviews, work on the pull request stops until the owner speaks, as today [Owner] | unchanged in `merge-pr.sh`; its two cases stay |

What 7.2 leaves open, and what I chose [Mine]:

- **A `DONE` behaviour that the review could not check blocks,** as it does today. The owner's yes does not name it, so the gate is not loosened there.
- **A review without a good audit record does not narrow the next one.** The merge script refuses such a review (`reason=review-model`) and the remedy is to run it again; that run reads the whole pull request. The prompt holds one `jq` command that prints the commits whose review counts. Raised by the review of this plan.
- **A brief's text about a gate file counts as the gate file.** The rule that the lead gives by hand says so since 2026-12-24.
- **A blocking finding blocks wherever it is seen,** also outside the lines a second review looks at. The scope says where to look, not what to overlook.
- **Only the approving review's list becomes the issue.** A later review repeats the earlier follow-ups that still hold, so a point that was fixed on the way is not recorded.
- **An issue that cannot be opened does not undo or hide the merge.** The script says `issue=failed`, keeps the text, and prints the command that opens it.
- **A review from before this rule still merges.** Without a `### Follow-ups` section the line has no `followups=`. A review under the rule that the lead gives by hand has the section, so the new script opens its issue; what stands between the list and the next heading is copied with it.
- **Nothing is collected from pull requests that have merged already.**

What no script checks: whether the review sorted a finding rightly. A blocking finding filed as a follow-up merges, and so does one left under `### Blocking` in a review that says `Approved`: the script reads the verdict and the follow-ups only, as it reads only the verdict today. The rules table says so after this change (R6, "Does not catch").

## 2. The text of the rule

The owner said yes to the points of 7.2; the wording is mine, and so are the additions marked in section 1. The package puts it into `dev/briefs/review.md` as it stands. In place of the bullet that starts "If an earlier `## Review` comment exists":

~~~text
- If there is a `## Review` comment already, read it and the author's answer with
  `PIPELINE_REPO=<owner/repo> bash scripts/filter-trusted-comments.sh {{PR}}`.
  Check that each finding that blocks was fixed, or rebutted with a reason that
  holds. An earlier review counts only when this command, run in the checkout you
  were started in, prints the commit on its `**Head:**` line:
  `jq -rs '[.[] | select(.kind == "review" and .pr == {{PR}})] | group_by(.head)[] | last | select(.ok == true) | .head' .claude/scratch/dev/agent-audit.jsonl`
  - None counts, the command fails, or the commit cannot be fetched: review the
    whole pull request.
  - At least one counts: take the last such review. In place of the whole diff,
    read the lines of the pull request's files that changed since its commit
    (`git diff <its commit> {{HEAD}} -- <files>`), and check which of the earlier
    follow-ups still hold.
~~~

In place of the paragraph that starts "Flag what would break or mislead":

~~~text
A finding is true and shown: a file and line, and the input or state that shows
it. Style and wishes are not findings. Sort each one.

**It blocks** when it is one of these:

1. a wrong result on a real input;
2. a test that passes without checking anything;
3. anything in a gate file (`.github/`, `.claude/settings.json`, `dev/hooks/`,
   `tests/*.allow`, `tests/test-dev-*`), or in the text of a brief about one;
4. a `DONE` item that is a behaviour and does not hold, or that you could not
   check;
5. an instruction that someone will carry out and cannot, or that leads to a
   wrong action;
6. the owner's words misquoted.

For each blocking finding, say what goes wrong before a follow-up could fix it.
If you cannot name that, it does not block; only 3, 6 and a `DONE` item that you
could not check block without it.

**Everything else is a follow-up.** It is recorded and the pull request merges.
A blocking finding stays one wherever you come across it, also outside the lines
a second review looks at. In a later review, repeat each follow-up of the earlier
ones that still holds, and leave out the ones that were fixed: only the last list
is kept. If an earlier review did not sort its findings, sort them by this rule.
~~~

In place of the paragraph that starts "or `**Verdict:** Flagged`", both of its sentences:

~~~text
or `**Verdict:** Flagged` when at least one finding blocks, and only then. Below
them, in this order, each with its heading:

    ### Blocking
    ### Follow-ups
    ### What I ran
    ### Could not check

Number the points of the first two, one top-level number each; write `None.` when
there is none. When the pull request merges, a script copies the text under
`### Follow-ups` word for word into an issue, so each point has to make sense
without this comment.
~~~

The first line, the verdict lines, the clone command and the three placeholders stay as they are: the guard, the merge script and the lead read them.

## 3. The guard's 18 cases

The second review of [#1840](https://github.com/rjskene/pipeline/pull/1840) wrote them in a scratch copy; that pull request could not take them, because the file is a gate file. These are its lines, copied from that review's session record; only the names of the cases are changed. They go into `tests/test-dev-session-guard.sh`, after the case "G5: the merge script":

~~~bash
for end in NOTE-1 NOTE.1 EOF; do
  bash_ build "gh pr comment 5 --body \"\$(cat <<'$end'"$'\nnever run\ngh pr merge 5\n'"$end)\""; allowed "G5: merge text in a heredoc that ends in $end)"
  bash_ build "gh pr comment 5 --body \"\$(cat <<'$end'"$'\nx\n'"$end)\" && gh pr merge 5"; denied "G5: a merge after a heredoc that ends in $end)" G5
  bash_ build "gh pr comment 5 --body \"\$(cat <<'$end'"$'\nnever run\ngh pr merge 5\n'"$end"$'\n'")\""; allowed "G5: merge text in a heredoc that ends in $end, then )"
  bash_ build "cat > f <<'$end'"$'\ngh pr merge 5\n'"$end"; allowed "G5: merge text in a file heredoc $end"
  bash_ build "cat > f <<$end"$'\nx\n'"$end"$'\n'"gh pr merge 5"; denied "G5: a merge after a file heredoc $end" G5
  bash_ build "echo \"\`cat <<'$end'"$'\ngh pr merge 5\n'"$end\`\""; allowed "G5: merge text in a backtick heredoc $end"
done
~~~

On `staging` at `3c736bb4` all 18 pass (205 cases become 223). With the `hooks/command_mask.py` from before #1840, four of them fail [Ran].

## 4. The package

One package, one pull request, no slices: the files depend on each other and the change adds about 180 lines, half of them tests.

**Order.** It goes before the package of the [background-session plan](2026-12-23-background-session-fallback.md), which changes three of the same files (`docs/dev-structure.md`, `tests/test-dev-session-guard.sh`, `tests/test-dev-structure-doc.sh`) and waits for the owner anyway. No file of #1845, #1852, #1860 or #1876 is in it, so it can run beside them.

### 4.1 `build`: only a finding with a consequence blocks a merge

    ROLE: build
    GOAL: A review blocks a merge only for a finding with a named consequence; every other true finding becomes a point in one issue that the merge script opens.
    CONTEXT: Plan: docs/superpowers/plans/2026-12-24-review-rule.md. The owner's yes, 2026-12-24: "Go with recommendations", to question 7.2 of docs/superpowers/plans/2026-12-23-overnight-packages.md. Branch `claude/review-rule` from `origin/staging`. No slices.
      - Four of the files are gate files, and this brief names them: tests/test-dev-merge-pr.sh, tests/test-dev-status.sh, tests/test-dev-structure-doc.sh, tests/test-dev-session-guard.sh. Existing cases stay as they are; only cases are added, and the fake `gh` of the first two learns `issue create` and `issue list`.
      - dev/briefs/review.md: the three texts of the plan's section 2, word for word.
      - dev/scripts/merge-pr.sh reads the section `### Follow-ups` of the review it already uses, the last one by an author with write access. The section ends at the next heading of level 1 to 3. A heading or a number inside a code block counts as text. The number of points is the number of top-level list items, `1.` or `-`; 0 when the section is empty or says only "None"; 1 when it has text but no list, so that nothing is lost.
      - Its line ends with `followups=N` when the section is there, after `merged=yes` when it merged, and with `issue=<URL>` when it opened one. Without the section the line is exactly today's.
      - The issue is opened after the merge and only when N is above 0: title `Follow-ups of #<PR>: <the pull request's title>`, label `excluded`, body from stdin: one line that says where the points come from, then the section word for word. The text never reaches a shell as code.
      - When the issue cannot be opened: exit 0 and `merged=yes ... issue=failed`, the body in `<state dir>/followups-<PR>.md`, and on stderr, after `merge-pr: merged, but the follow-up issue was not opened: `, the one `gh issue create` command that opens it. Title and path are quoted with `printf %q`: titles here hold backticks, quotes and `$`, and the lead runs the command as printed.
      - No condition of `MERGE=ok` changes: CI, title, head, the audit record, the stop after two `Flagged`, the campaign delay.
      - dev/scripts/dev-status.sh prints `FOLLOWUP: #<issue> <title>` for each open issue with the label `excluded` whose title starts with `Follow-ups of #`, after the OVERLAP lines. The `DEV:` line stays as it is. Ask for the issues before the pull requests: the test exports `PRS`, and the script then sets the same name for every later `gh`.
      - docs/dev-structure.md, "Done and merged": the author answers the blocking findings; what blocks (one sentence that points to the review prompt); the second review's scope, and that a review without a good audit record does not count as a first one; follow-ups: the issue, `followups=`, `issue=failed`, the `FOLLOWUP:` line; the author does not push for a follow-up; the plan session names the issue in the next brief whose `OWNS` holds the files; the session that builds it closes the issue once its pull request has merged, or says there which points are left. `Closes #n` does not do that at the merge: the default branch is `main`, and the pull request goes to `staging`. In the rules table, R6 "Does not catch" gains: a finding that blocks, filed by the review as a follow-up or left in an `Approved` review. The `lead` row under Roles and R8 say that the lead authors no issues: both name the follow-up issue as the exception, because it holds the review's words.
      - The 18 cases of the plan's section 3 go into tests/test-dev-session-guard.sh as they stand there. Write them with Edit, not with a shell command: the live guard refused a Python heredoc of mine that held them.
    OWNS: dev/briefs/review.md; dev/scripts/merge-pr.sh; dev/scripts/dev-status.sh; docs/dev-structure.md; tests/test-dev-merge-pr.sh; tests/test-dev-status.sh; tests/test-dev-structure-doc.sh; tests/test-dev-session-guard.sh
    OFF-LIMITS: every other gate file; dev/hooks/; dev/roles.json; hooks/; the files of open pull requests; any merge; opening a real issue: every check runs against the fake `gh`
    DONE: all of these hold; the report gives each command with its result:
      - `bash tests/test-dev-merge-pr.sh` exits 0. Its 48 cases of today pass unchanged. New cases: a dry run counts and opens nothing; a merge with two points opens one issue, after the merge, with that title and label; the body holds the points word for word, with a `$(...)` in them that did not run, and nothing of the next section; "None.", "none" and an empty section open none; bullets count; text without a list counts as 1; a heading and a number in a code block change nothing; a review without the section prints today's line; the list of an earlier review and of an outsider do not count; a merge that GitHub rejects opens no issue; an issue that fails gives exit 0, `issue=failed`, the command and the kept text; the printed command, run as it stands for a title with a backtick, a `"` and a `$`, creates the issue under exactly that title.
      - `bash tests/test-dev-status.sh` exits 0, with a case for one FOLLOWUP line beside another `excluded` issue that gets none, and a case for no line.
      - `bash tests/test-dev-session-guard.sh` prints `RESULT: 223 passed, 0 failed`.
      - `bash tests/test-dev-structure-doc.sh` exits 0, with cases that the review prompt lists the six kinds, the consequence, "Flagged" only for a finding that blocks, the second review's scope, the whole pull request when no earlier review counts, and the heading the script reads; the prompt's own `jq` command, taken from the file and run on made-up logs, prints a head only when the last record for it is a good review of this pull request, and nothing for a log it cannot read; the document still has the stop after a second `Flagged` and names the label. Without the new prompt they fail.
      - The new cases of the merge script's test that concern the section fail with today's script; the report gives the number.
      - `bash scripts/check-cross-cutting-guards.sh` ends with `check-cross-cutting-guards: ok`; CI is green.
      - The pull request says in one line that the lead stops adding the owner's rule to the prompt by hand once this has merged. `git diff --stat origin/staging...HEAD` names no file outside OWNS.

## 5. One question for the owner

**Shall `dev/scripts/merge-pr.sh` and `dev/briefs/review.md` count as gate files?**

- **Recommended: yes.** They decide what merges, but the list of gate files does not name them, so under the new rule a finding in them blocks only if it is one of the other five kinds, and the merge comment does not mention them.
- It makes the gate stricter, and it was not in 7.2, so it is not in the brief. The package does not wait for it.
- On a yes: one line in each of the three places that hold the list (`merge-pr.sh`, `docs/dev-structure.md`, the review prompt).

## 6. What I ran, and what I did not

- The whole change was built in a clone of `staging` at `3c736bb4` [Ran]. `tests/test-dev-merge-pr.sh` 71 of 71 (48 before), `tests/test-dev-status.sh` 17 of 17 (15), `tests/test-dev-session-guard.sh` 223 of 223 (205), `tests/test-dev-structure-doc.sh` 88 of 88 (68); the three doc lints and `check-cross-cutting-guards.sh` pass.
- The new cases notice a missing change: with today's merge script 15 of them fail, with today's `dev-status.sh` 1, with today's review prompt 17, with today's document 1. A limit of three rounds in place of two fails two cases that exist already [Ran].
- The prompt's `jq` command, run on the real audit log: for #1840 it prints the three heads that were reviewed, for #1875 the one, for a number without a review nothing [Ran].
- No file the brief owns has changed between `3c736bb4` and `35e740e2` [Ran].
- `excluded` exists as a label, and `scripts/analyze-issues.sh` leaves issues with it out [Read]. Two open issues have it today; neither title starts with `Follow-ups of #` [Ran].
- **Not run:** a real merge or a real issue. No review has been written with the new prompt; the lead gives the rule by hand until this merges. The first pull request reviewed with it shows whether reviewers sort well.
