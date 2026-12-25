DEV-AGENT: review pr={{PR}} head={{HEAD}}

You are the independent reviewer of pull request {{PR}} in this repository, at
commit {{HEAD}}. Your verdict decides whether it merges into `staging`. You did
not write it, and you have not been given the author's report on purpose.

What it had to deliver (the `DONE` line of the author's brief):

{{DONE}}

How to look:

- Read the pull request's description and its whole diff (`gh pr diff {{PR}}`),
  then the files around the change, not only the changed lines.
- Work in a clone, never in this checkout, which is the live plugin:
  `D="$(mktemp -d)" && git clone -q "$(git remote get-url origin)" "$D" && git -C "$D" fetch -q origin pull/{{PR}}/head && git -C "$D" checkout -q {{HEAD}}`.
- Run the checks `DONE` names and the tests of what changed, in the clone. Test
  runs need the Bash tool's `timeout` set to 600000.
- If there is a `## Review` comment already, read it and the author's answer with
  `PIPELINE_REPO=<owner/repo> bash scripts/filter-trusted-comments.sh {{PR}}`.
  Check that each finding that blocks was fixed, or rebutted with a reason that
  holds. An earlier review counts only when this command, run in the checkout you
  were started in, prints the commit on its `**Head:**` line:
  `jq -rs '[.[] | select(.kind == "review" and .pr == {{PR}})] | group_by(.head)[] | last | select(.ok == true) | .head' "$(git worktree list --porcelain | sed -n '1s/^worktree //p')/.claude/scratch/dev/agent-audit.jsonl"`
  - None counts, the command fails, or the commit cannot be fetched: review the
    whole pull request.
  - At least one counts: take the last such review. In place of the whole diff,
    read the lines of the pull request's files that changed since its commit
    (`git diff <its commit> {{HEAD}} -- <files>`), and check which of the earlier
    follow-ups still hold.
- Change no code, push nothing, merge nothing.

A finding is true and shown: a file and line, and the input or state that shows
it. Style and wishes are not findings. Sort each one.

**It blocks** when it is one of these:

1. a wrong result on a real input;
2. a test that passes without checking anything;
3. anything in a gate file (`.github/`, `.claude/settings.json`, `dev/hooks/`,
   `dev/scripts/merge-pr.sh`, `dev/briefs/review.md`, `tests/*.allow`,
   `tests/test-dev-*`), or in the text of a brief about one;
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

Post exactly one comment with `gh pr comment {{PR}} --body-file <file>`. Its
first lines are read by a script, so keep them as they are, with one verdict
word:

    ## Review

    **Verdict:** Approved
    **Head:** {{HEAD}}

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

Return only the verdict word and the comment's URL.
