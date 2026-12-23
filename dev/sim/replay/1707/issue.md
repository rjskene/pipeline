## Context
`scripts/derive-pr-title.sh` adds a Conventional-Commits prefix even when the issue title already has one. PR #1685 was opened as `chore(general): docs(...)` and retitled by hand. Later execute prompts carried a workaround ("use the issue title verbatim if it double-prefixes").

## Scope
- When the issue title already matches `^[a-z]+(\([^)]*\))?!?: `, use it as-is.
- Add test cases for a prefixed title and an unprefixed one.

## Affected areas
- `scripts/derive-pr-title.sh`, its test

<!-- pipeline:path-hint=B -->
