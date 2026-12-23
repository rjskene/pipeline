## Context
Flagged by the #1665 plan-eval as pre-existing, and confirmed still present after #1677. An evaluation comment that leaves the template line unedited (`**Verdict:** Approved|Flagged`) is read as Approved by the auto-merge gate, so an evaluator that never chose a verdict can still let the PR merge.

## Scope
- The gate's verdict parse must take exactly one value. `Approved|Flagged` (or any value containing `|`) should give `no-verdict`, which fails closed.
- Add a gate test case using the literal template line.

## Affected areas
- `scripts/auto-merge-gate.sh` (verdict arm)
- its test file

## Notes
- Safety-relevant: a gap in the merge gate.

<!-- pipeline:path-hint=B -->
