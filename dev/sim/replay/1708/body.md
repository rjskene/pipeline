## Context

On this host (load around 24 on 4 cores while several agents run), a full test-suite run often can't finish within the 600s Bash tool cap. Seen in campaign 3:

- Executors fell back to `--changed-only` or sequential `--chunk k/N` (leg 1).
- The pr-eval full-suite run went past 600s, and `wait-for-sentinel` saw empty output until it finished (#1678 evals).
- The `enforce-test-timeout` hook still requires `timeout:600000` on a command that backgrounds the test run with `&` (PR #1689 eval), which pushes agents away from the background-and-wait shape.

## Scope

- Make chunked or changed-only the documented default for executor and evaluator local runs, with PR CI as the full-suite backstop. Or add a runner mode that checkpoints its progress, so a run interrupted at the cap can resume.
- `enforce-test-timeout`: treat a command whose test invocation is backgrounded with `&` (and whose output goes to a file) as not needing the foreground timeout.

## Acceptance

### A1: A backgrounded test run needs no foreground timeout

- **Given:** the `enforce-test-timeout` hook, and a Bash command whose test invocation is backgrounded with `&` and whose output goes to a file, without `timeout:600000`
- **When:** the hook judges that command
- **Expected:** the hook does not require the foreground timeout: the command is let through

### A2 (review): A local run of the suite no longer depends on finishing within the 600s cap

- **Given:** the execute and evaluate skill text and `scripts/run-test-suite.sh`
- **When:** a reviewer looks for how an executor's or an evaluator's local run of the test suite is meant to stay within the 600s Bash tool cap
- **Expected:** one of the two holds. Either chunked or changed-only is the documented default for executor and evaluator local runs, with PR CI as the full-suite backstop; or the runner has a mode that checkpoints its progress, so that a run interrupted at the cap can resume

## Affected areas

- `scripts/run-test-suite.sh`
- `hooks/enforce-test-timeout.py`
- `skills/execute-issue-plan/SKILL.md` execute skill text, near its word budget
- `skills/evaluate-issue-pr/SKILL.md` evaluate skill text, near its word budget

## Notes

- The first point of Scope names two ways; the issue leaves the choice between them open.
- Both skill texts are near their word budgets.

<!-- pipeline:path-hint=B -->
