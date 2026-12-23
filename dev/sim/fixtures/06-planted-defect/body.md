## Context

`calibctl list` prints one row per task, and the title is the last column. A
handful of tasks with long titles blow the row width out, and once the
terminal wraps, the id/status/priority columns no longer line up — the whole
point of the fixed-width columns `print_row` already uses for the other three
fields.

## Scope

Add a small helper to `lib/store.sh`:

```
store_truncate_title <title> <width>
```

Wire it into the row formatter in `bin/calibctl` so `list` renders every title
through it:

- default width: 40
- `calibctl list --width N` overrides the default for that invocation
- long titles are shortened with a trailing `...` so rows stay aligned
- short titles render exactly as typed — no padding, no truncation

## Acceptance

### A1: list shortens a long title at the default width

- **Given:** a ledger with a task whose title is long for a width of 40
- **When:** `bash bin/calibctl list` runs without `--width`
- **Expected:** the title in that task's row is shortened for the default
  width of 40 and ends with a trailing `...`, so the rows stay aligned

### A2: list leaves a short title as it is

- **Given:** a ledger with a task whose title is short
- **When:** `bash bin/calibctl list` runs
- **Expected:** the title in that task's row reads exactly as typed, with no
  padding and no truncation

### A3: --width overrides the default for one invocation

- **Given:** a ledger with a task whose title is long
- **When:** `bash bin/calibctl list --width 20` runs, and then
  `bash bin/calibctl list` without the flag
- **Expected:** the first call shortens the title for a width of 20, with a
  trailing `...`; the second call uses the default width of 40 again

### A4: the helper is in lib/store.sh and does the shortening

- **Given:** a shell that has sourced `lib/store.sh`
- **When:** `store_truncate_title` is called with a title and a width, once
  with a long title and once with a short one
- **Expected:** the long title comes back shortened with a trailing `...`;
  the short title comes back exactly as typed

### A5: a new case file covers the helper and the flag

- **Given:** the project with this change
- **When:** `bash tests/run.sh case-truncate` runs
- **Expected:** the suite finds `tests/case-truncate.sh`, which covers the
  `store_truncate_title` helper and the `list --width` flag, and the case
  file passes

## Affected areas

- `lib/store.sh` — the `store_truncate_title` helper
- `bin/calibctl` — `list`'s row formatter, plus the `--width` flag
- `tests/case-truncate.sh` — new test case file covering the helper and the
  `list --width` flag

## Notes

The suite discovers `tests/case-*.sh` by glob, so a new file is all it takes;
there is no registry to update.

Out of scope for this issue: truncating anything other than the title column,
and an equivalent for `report` or any other command. Keep the change scoped to
`list`.
