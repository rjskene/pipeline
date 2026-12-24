## Context

`scripts/derive-pr-title.sh` adds a Conventional-Commits prefix even when the issue title already has one. PR #1685 was opened as `chore(general): docs(...)` and retitled by hand. Later execute prompts carried a workaround ("use the issue title verbatim if it double-prefixes").

## Scope

- When the issue title already matches `^[a-z]+(\([^)]*\))?!?: `, use it as-is.
- Add test cases for a prefixed title and an unprefixed one.

## Acceptance

### A1: A title that already has a prefix is used as it is

- **Given:** an issue whose title already matches `^[a-z]+(\([^)]*\))?!?: `, as the `docs(...)` title behind PR #1685 did
- **When:** `scripts/derive-pr-title.sh` derives the pull request's title from it
- **Expected:** it prints the issue title as-is, with no second prefix before it (no `chore(general): docs(...)`)

### A2: The test covers a prefixed title and an unprefixed one

- **Given:** the test of `scripts/derive-pr-title.sh` after the change
- **When:** `bash tests/test-derive-pr-title.sh` runs
- **Expected:** it passes, and it holds a case for a title that already has a prefix and a case for a title that has none

## Affected areas

- `scripts/derive-pr-title.sh`
- `tests/test-derive-pr-title.sh`

## Notes

None.

<!-- pipeline:path-hint=B -->
