## Context
#1680 (PR #1695) made `fullsend-merge-green.sh` leave the issue open after a Refs-only merge. Two other paths still close it:
- `scripts/cleanup-worktree.sh`: status housekeeping closes a Refs-only issue and adds `merged` on the next run.
- `scripts/finish-manual-merge.sh`: closes the issue after a Refs-only manual merge.

## Scope
- Apply the same Refs-only read as `fullsend-merge-green.sh` (`closingIssuesReferences` or a `Closes|Fixes|Resolves #N` body keyword). When the PR doesn't close the issue, call `finalize-issue-labels.sh --refs-only`, comment, and leave it open.
- Ideally move the read into one shared helper used by all three scripts.

## Affected areas
- `scripts/cleanup-worktree.sh`, `scripts/finish-manual-merge.sh`, `scripts/fullsend-merge-green.sh`

<!-- pipeline:path-hint=B -->
