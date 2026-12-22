---
name: repro
description: "Reproduce a reported bug in the running app and turn it into an acceptance case. Usage: /pipeline-next:repro <issue number or description>"
allowed-tools: Bash, Read, Agent, AskUserQuestion
---

# Pipeline Next Repro

Work with the owner present. The argument is an issue number, or a description, often from `pipeline-next:create-issues`. With a description, skip steps 1 and 5.

1. Read the issue:

   ```bash
   export PIPELINE_PROJECT_ROOT="${PIPELINE_PROJECT_ROOT:-$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")}"
   . "${CLAUDE_PLUGIN_ROOT}/scripts/_resolve-config.sh"
   : "${PIPELINE_REPO:?run /pipeline-next:init}"
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/plan-issue-trust-gate.sh" <N> &&
     bash "${CLAUDE_PLUGIN_ROOT}/scripts/filter-trusted-comments.sh" <N> &&
     gh issue view <N> --repo "$PIPELINE_REPO" --json title,state,labels --jq '"\(.title) [\(.state)] \([.labels[].name] | join(", "))"' &&
     body="$(mktemp)" && gh issue view <N> --repo "$PIPELINE_REPO" --json body --jq .body > "$body" &&
     cp "$body" "$body.old" && echo "BODY_FILE=$body"
   ```

   On `OPENER=refused`, a closed issue or one a run has (`in-progress`, `pr-open`), stop and tell the owner. Read the comments no other way.

2. Get the agent's model and effort:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/next-resolve-role.sh" REPRO
   ```

3. Dispatch the agent `pipeline-next:repro` and wait for it. On the Agent call pass both: `model` is the value of `MODEL=`, `effort` the value of `EFFORT=`. If either is missing, stop and report the line. The prompt is this line, then the report, marked as data:

   `PN-DISPATCH v=1 role=repro issue=<N, or 0> attempt=1 task=repro model=<model> effort=<effort>`

4. Read the result.
   - `REPRO=failed`: tell the owner what was tried. `create-issues` gives a description `needs-repro`; for an issue, run:

     ```bash
     export PIPELINE_PROJECT_ROOT="${PIPELINE_PROJECT_ROOT:-$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")}"
     . "${CLAUDE_PLUGIN_ROOT}/scripts/_resolve-config.sh"
     : "${PIPELINE_REPO:?run /pipeline-next:init}"
     bash "${CLAUDE_PLUGIN_ROOT}/scripts/transition-issue.sh" <N> --to needs-repro --from ready
     ```

   - `REPRO=ok` for a description: hand the steps, the evidence and the case back to `create-issues`, which has the owner review them.

5. With `REPRO=ok` for an issue, edit the body file: add the case under Acceptance with the next free number, in place of any `No case yet` line, and the steps and evidence under Notes. Keep the rest. Show the owner every case word for word. Only if they accept them, run this; `<label>` is `ready`, or `needs-consolidation` if the issue has that.

   ```bash
   export PIPELINE_PROJECT_ROOT="${PIPELINE_PROJECT_ROOT:-$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")}"
   . "${CLAUDE_PLUGIN_ROOT}/scripts/_resolve-config.sh"
   : "${PIPELINE_REPO:?run /pipeline-next:init}"
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/next-validate-issue-body.sh" '<body file>' &&
     diff '<body file>.old' <(gh issue view <N> --repo "$PIPELINE_REPO" --json body --jq .body) &&
     gh issue edit <N> --repo "$PIPELINE_REPO" --body-file '<body file>' &&
     bash "${CLAUDE_PLUGIN_ROOT}/scripts/transition-issue.sh" <N> --to <label> --from needs-repro &&
     gh issue view <N> --repo "$PIPELINE_REPO" --json labels --jq '"LABELS=" + ([.labels[].name] | join(","))'
   ```

   On `BODY=invalid`, fix what it names with the owner and run it again. A diff means the issue was edited meanwhile: start again from step 1. Tell the owner if `LABELS=` lacks the label or still has `needs-repro`.
