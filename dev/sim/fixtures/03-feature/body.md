## Context

Once a ledger passes a few dozen entries there is no way to find a task
without piping `list --status all` through `grep` by hand. Every user ends up
writing the same one-liner, and the ids get lost because `grep` mangles the
column alignment when the terminal is narrow.

`list` already knows how to filter by status and priority; text is the obvious
third axis.

## Scope

Add a `search` command:

```
bash bin/calibctl search release
#1    open  high  write the release notes
```

Required behaviour:

- `calibctl search <term>` prints matching tasks in exactly the same row format
  as `list` (`#id`, status, priority, title)
- the match is a case-insensitive substring test against the **title** and the
  **tags**
- `search` looks at every task regardless of status — completed tasks are
  included (unlike `list`, which defaults to open)
- no match: print `no matching tasks` and exit 1, matching `list`
- no term: exit 2 with a usage error, like every other malformed invocation

The row-formatting helper already exists in `bin/calibctl`; the row selection
belongs next to the other query helpers in `lib/store.sh`.

## Acceptance

### A1: `search` prints a match in the row format of `list`

- **Given:** a ledger whose task 1 is open, has priority high and the title
  `write the release notes`
- **When:** `bash bin/calibctl search release` is run
- **Expected:** it prints `#1    open  high  write the release notes`, exactly
  the row that `list` prints for that task (`#id`, status, priority, title)

### A2: The match on the title is a case-insensitive substring test

- **Given:** a ledger with a task titled `write the release notes`
- **When:** `search` is run with a part of the title in another case, such as
  `RELEASE` or `Eleas`
- **Expected:** the row of that task is printed

### A3: The tags are searched too

- **Given:** a ledger with a task that carries a tag which is no part of its
  title
- **When:** `search` is run with that tag, or a part of it, in any case
- **Expected:** the row of that task is printed

### A4: Completed tasks are included

- **Given:** a ledger with a completed task and an open task that both match a
  term
- **When:** `bash bin/calibctl search` is run with that term
- **Expected:** both rows are printed, the completed one too, though `list`
  without a `--status` shows only the open one

### A5: No match

- **Given:** a ledger in which no title and no tag contains the term
- **When:** `bash bin/calibctl search` is run with that term
- **Expected:** it prints `no matching tasks` and exits 1, as `list` does

### A6: No term

- **Given:** any ledger
- **When:** `bash bin/calibctl search` is run without a term
- **Expected:** it exits 2 with a usage error, like every other malformed
  invocation

### A7: The help text names the command

- **Given:** the CLI
- **When:** `bash bin/calibctl help` is run
- **Expected:** the list of commands includes `search`

### A8 (review): Each part is where it belongs

- **Given:** the diff of `bin/calibctl` and `lib/store.sh`
- **When:** the reviewer looks for where the rows are selected and where they
  are formatted
- **Expected:** the row selection is a query helper in `lib/store.sh`, next to
  the other query helpers, and the rows are printed with the row-formatting
  helper that `bin/calibctl` already has

## Affected areas

- `bin/calibctl` — dispatch, argument handling, `help` text
- `lib/store.sh` — the query helper
- `tests/case-search.sh` — new test case file for the new command

## Notes

Out of scope for this issue: regular-expression search, `--status` /
`--priority` flags on `search`, and searching the created-at timestamp. Keep
the first cut to a plain substring so the behaviour is easy to describe.

The suite discovers `tests/case-*.sh` by glob, so a new file is all it takes;
there is no registry to update.
