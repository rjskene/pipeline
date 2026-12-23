## Context
On this host (load around 24 on 4 cores while several agents run), a full test-suite run often can't finish within the 600s Bash tool cap. Seen in campaign 3:
- Executors fell back to `--changed-only` or sequential `--chunk k/N` (leg 1).
- The pr-eval full-suite run went past 600s, and `wait-for-sentinel` saw empty output until it finished (#1678 evals).
- The `enforce-test-timeout` hook still requires `timeout:600000` on a command that backgrounds the test run with `&` (PR #1689 eval), which pushes agents away from the background-and-wait shape.

## Scope
- Make chunked or changed-only the documented default for executor and evaluator local runs, with PR CI as the full-suite backstop. Or add a runner mode that checkpoints its progress, so a run interrupted at the cap can resume.
- `enforce-test-timeout`: treat a command whose test invocation is backgrounded with `&` (and whose output goes to a file) as not needing the foreground timeout.

## Affected areas
- `scripts/run-test-suite.sh`, `hooks/enforce-test-timeout.py`
- execute/evaluate skill text (both near their word budgets)

<!-- pipeline:path-hint=B -->
