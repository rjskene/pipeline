## Context

Flagged by the #1665 plan-eval as pre-existing, and confirmed still present after #1677. An evaluation comment that leaves the template line unedited (`**Verdict:** Approved|Flagged`) is read as Approved by the auto-merge gate, so an evaluator that never chose a verdict can still let the PR merge.

## Scope

- The gate's verdict parse must take exactly one value. `Approved|Flagged` (or any value containing `|`) should give `no-verdict`, which fails closed.
- Add a gate test case using the literal template line.

## Acceptance

### A1: The unedited template line is no verdict

- **Given:** a PR whose evaluation comment still carries the template line `**Verdict:** Approved|Flagged`, unedited
- **When:** the auto-merge gate in `scripts/auto-merge-gate.sh` reads the verdict of that PR
- **Expected:** the gate answers `no-verdict` and does not let the PR merge; it does not read the line as Approved

### A2: A verdict value that contains `|` is no verdict

- **Given:** a PR whose evaluation comment has a `**Verdict:**` line whose value contains `|`, so that it names more than one value
- **When:** the auto-merge gate reads the verdict of that PR
- **Expected:** the gate answers `no-verdict` and does not let the PR merge

### A3: The gate's tests cover the literal template line

- **Given:** the gate's test file
- **When:** it is run
- **Expected:** it passes, and one of its cases gives the gate an evaluation comment with the literal template line `**Verdict:** Approved|Flagged` and expects `no-verdict`

## Affected areas

- `scripts/auto-merge-gate.sh` (verdict arm)
- `tests/test-auto-merge-greenlight.sh`

## Notes

- Safety-relevant: a gap in the merge gate.

<!-- pipeline:path-hint=B -->
