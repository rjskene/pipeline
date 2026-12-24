## Context

`calibctl add --tag` has stored tags since 0.3, but nothing reads them back:
there is no way to ask for "everything tagged `urgent`" short of opening
`.calib/tasks.tsv` by hand. Tags are only useful if you can filter on them.

## Scope

Add a `--tag <t>` option to `calibctl list`:

```
bash bin/calibctl list --tag urgent
bash bin/calibctl list --tag urgent --priority high
bash bin/calibctl list --tag urgent --status all
```

- a task matches when `<t>` is exactly one of its tags — tags are stored as a
  comma-separated list, so `--tag urgent` matches a task tagged `ops,urgent`
  but not one tagged `not-urgent`
- `--tag` composes with `--status` and `--priority`: all given filters must
  match
- the output is the usual `list` rows; no match prints `no matching tasks` and
  exits 1, as `list` already does
- mention `--tag` in the `help` text

The row selection belongs with the existing filters in `store_rows`
(`lib/store.sh`); `bin/calibctl` parses the option and passes it through.

## Acceptance

### A1: --tag matches a whole tag, not a part of one

- **Given:** a ledger with one open task tagged `ops,urgent` and one open task
  tagged `not-urgent`
- **When:** `bash bin/calibctl list --tag urgent` runs
- **Expected:** the output is the usual `list` row of the task tagged
  `ops,urgent`, and no row of the task tagged `not-urgent`

### A2: --tag composes with --priority

- **Given:** a ledger with two open tasks tagged `urgent`, one of priority
  `high` and one of priority `low`
- **When:** `bash bin/calibctl list --tag urgent --priority high` runs
- **Expected:** only the row of the `high` task is printed: both filters must
  match

### A3: --tag composes with --status

- **Given:** a ledger with two tasks tagged `urgent`, one open and one done,
  and a done task without that tag
- **When:** `bash bin/calibctl list --tag urgent --status all` runs, and then
  `bash bin/calibctl list --tag urgent --status done`
- **Expected:** the first call prints the rows of both tasks tagged `urgent`
  and not the third task; the second prints only the row of the done task
  tagged `urgent`

### A4: no match is reported as list already does

- **Given:** a ledger in which no task carries the tag `urgent`
- **When:** `bash bin/calibctl list --tag urgent` runs
- **Expected:** it prints `no matching tasks` and exits 1

### A5: the help text mentions --tag for list

- **Given:** the project with this change
- **When:** `bash bin/calibctl help` runs
- **Expected:** the help text mentions `--tag` as an option of `list`

### A6: a new case file covers the filter

- **Given:** the project with this change
- **When:** `bash tests/run.sh case-list-tag` runs
- **Expected:** the suite finds `tests/case-list-tag.sh`, which tests the
  `--tag` filter, and the case file passes

### A7 (review): the selection sits with the other filters

- **Given:** `lib/store.sh` and `bin/calibctl` as changed
- **When:** the reviewer looks for where rows are selected by tag
- **Expected:** `store_rows` selects them, with the existing filters;
  `bin/calibctl` parses the option and passes it through

## Affected areas

- `bin/calibctl` — `list` option parsing, `help` text
- `lib/store.sh` — `store_rows`
- `tests/case-list-tag.sh` — new test case file for the filter

## Notes

The suite discovers `tests/case-*.sh` by glob, so a new file is all it takes;
there is no registry to update.

Out of scope for this issue: filtering on several tags at once, tag
wildcards, and a `--tag` option on any command other than `list`.
