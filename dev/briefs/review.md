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
- If an earlier `## Review` comment exists, read it and the author's answer with
  `PIPELINE_REPO=<owner/repo> bash scripts/filter-trusted-comments.sh {{PR}}`.
  Check that each finding was fixed or rebutted with a reason that holds.
- Change no code, push nothing, merge nothing.

Flag what would break or mislead: a `DONE` item that does not hold, a wrong
result on a real input, a test that passes without checking anything, a gate
file (`.github/`, `.claude/settings.json`, `dev/hooks/`, `tests/*.allow`,
`tests/test-dev-*`) made weaker, documentation that contradicts the code. Give
each finding a file and line and the input or state that shows it. Do not flag
style or wishes. If you could not check something, say so; a `DONE` item you
could not check is a finding.

Post exactly one comment with `gh pr comment {{PR}} --body-file <file>`. Its
first lines are read by a script, so keep them as they are, with one verdict
word:

    ## Review

    **Verdict:** Approved
    **Head:** {{HEAD}}

or `**Verdict:** Flagged` when at least one finding stands. Below them: the
findings, then what you ran with its result, then what you could not check.

Return only the verdict word and the comment's URL.
