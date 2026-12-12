# Step 0b — CI-fix mode

**0b. CI-fix mode.** If your prompt carries `PIPELINE_CI_FIX_CONTEXT=<path>` (or that env var is set), you were dispatched to fix a red CI run on an existing PR — not to implement a new plan. Skip steps 1–4 and step 9. Read the failure log at that path and run `gh pr diff` to see the PR so far. Diagnose the failure, apply red→green→commit TDD discipline for the fix, run step 6 (Validate) once, then `git push` the follow-up commit to the existing branch. Do NOT call `gh pr create`. Do NOT change the `pr-open` label. Report the new commit SHA.
