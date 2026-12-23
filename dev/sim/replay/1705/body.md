## Context

#1680 (PR #1695) made `fullsend-merge-green.sh` leave the issue open after a Refs-only merge. Two other paths still close it:
- `scripts/cleanup-worktree.sh`: status housekeeping closes a Refs-only issue and adds `merged` on the next run.
- `scripts/finish-manual-merge.sh`: closes the issue after a Refs-only manual merge.

## Scope

- Apply the same Refs-only read as `fullsend-merge-green.sh` (`closingIssuesReferences` or a `Closes|Fixes|Resolves #N` body keyword). When the PR doesn't close the issue, call `finalize-issue-labels.sh --refs-only`, comment, and leave it open.
- Ideally move the read into one shared helper used by all three scripts.

## Acceptance

### A1: Status housekeeping leaves a Refs-only issue open

- **Given:** an open issue whose merged PR does not close it: the PR has no `closingIssuesReferences` entry for the issue and no `Closes|Fixes|Resolves #N` keyword for it in its body
- **When:** status housekeeping runs `scripts/cleanup-worktree.sh` for that issue
- **Expected:** the script calls `finalize-issue-labels.sh --refs-only` for the issue and comments on it; the issue is not closed and does not get the `merged` label

### A2: A manual merge leaves a Refs-only issue open

- **Given:** an open issue whose manually merged PR does not close it, by the same read as in A1
- **When:** `scripts/finish-manual-merge.sh` runs for that issue
- **Expected:** the script calls `finalize-issue-labels.sh --refs-only` for the issue and comments on it; the issue is not closed

### A3: A PR that closes the issue is not read as Refs-only

- **Given:** an issue whose merged PR closes it: the PR lists the issue in `closingIssuesReferences`, or its body holds a `Closes|Fixes|Resolves #N` keyword for it
- **When:** `scripts/cleanup-worktree.sh` or `scripts/finish-manual-merge.sh` runs for that issue
- **Expected:** the script does not take the Refs-only path: it does not call `finalize-issue-labels.sh --refs-only`, and the issue is closed as before

## Affected areas

- `scripts/cleanup-worktree.sh`
- `scripts/finish-manual-merge.sh`
- `scripts/fullsend-merge-green.sh`

## Notes

- The shared helper for all three scripts is wished for ("ideally"), not required.

<!-- pipeline:path-hint=B -->
