## Context

`docs/usage.md` documents a `--all` flag for `calibctl list` that the CLI does
not implement:

```
bash bin/calibctl list --all
calibctl: unknown option for list: --all
```

The "Listing tasks" section also claims that `list` "shows every task in the
ledger" by default. That is wrong twice over: the default is `--status open`,
and completed tasks are included via `--status all`, not `--all`.

New users hit this on their first session — the copy-pasteable example in the
docs errors out.

## Scope

Correct the "Listing tasks" section of `docs/usage.md` so it matches
`bin/calibctl`:

- drop every mention of `--all`
- document `--status open|done|all`
- say plainly that the default is `--status open`, i.e. completed tasks are
  hidden unless you ask for them

The behaviour is correct as implemented — do **not** add a `--all` alias to the
CLI to make the documentation true. This is a documentation correction only.

## Acceptance

### A1 (review): The section no longer mentions `--all`

- **Given:** the "Listing tasks" section of `docs/usage.md`
- **When:** the reviewer looks for `--all` in its examples and in its prose
- **Expected:** `--all` is nowhere in the section: neither the
  `bash bin/calibctl list --all` example nor a sentence that tells the reader to
  pass `--all`

### A2 (review): The section documents `--status open|done|all`

- **Given:** the "Listing tasks" section of `docs/usage.md`
- **When:** the reviewer looks for how `list` filters by status
- **Expected:** it documents `--status open|done|all`, as `bin/calibctl`
  implements it

### A3 (review): The section says plainly what the default is

- **Given:** the "Listing tasks" section of `docs/usage.md`
- **When:** the reviewer reads what `list` shows without a `--status`
- **Expected:** it says that the default is `--status open`, i.e. completed
  tasks are hidden unless you ask for them, and no longer claims that `list`
  shows every task in the ledger by default

### A4 (review): The exit-code sentence is kept

- **Given:** the "Listing tasks" section of `docs/usage.md`
- **When:** the reviewer looks for the sentence on the exit code
- **Expected:** it still says that `list` exits 1 when nothing matches

### A5 (review): It is a documentation correction only

- **Given:** the diff of the change
- **When:** the reviewer looks at which files it touches
- **Expected:** `docs/usage.md` alone: no source file, no test and no other
  document, and the CLI has no `--all` alias

## Affected areas

- `docs/usage.md` (the Listing tasks section)

## Notes

Cross-check the rest of the section while you are in there: the exit-code
sentence ("`list` exits 1 when nothing matches") is accurate and should be
kept.

No source file, no test, and no other document needs to change. The test suite
is green today and must stay green.
