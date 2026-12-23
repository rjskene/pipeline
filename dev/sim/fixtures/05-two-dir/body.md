## Context

`calibctl report` prints raw counts and leaves the arithmetic to the reader:

```
Task report
===========
open       3
done       1
total      4
```

Three gaps have piled up around that command:

- Everyone who uses the report is computing done ÷ total in their head. It is
  the one number people actually quote in a standup, and it is the one number
  the report does not print.
- Scripts that want the counts have to scrape the human-readable text, which
  breaks the moment its alignment changes. There is no machine-readable form.
- The docs describe neither. `docs/architecture.md` enumerates the report's
  contents line by line, and `docs/usage.md` shows only the plain invocation.

## Scope

The three deliverables are independent — none reads another's output, and they
may land in any order. Each one lives in its own directory and carries its own
test file.

1. **Completion rate in `lib/report.sh`.** In `report_render`, print a line
   `completion  NN%` directly below `total`, using the same label/value
   alignment as the counts above it. `NN` is done ÷ total as a whole-number
   percentage, rounded to nearest. An empty ledger prints `completion   0%`
   rather than dividing by zero. Every existing line stays exactly as it is —
   the counts, the `by priority` block, and the `oldest open` line. Add
   assertions to `tests/case-report.sh` for an empty ledger, a partial ledger
   and a fully-completed ledger.
2. **A JSON form in `bin/calibctl`.** In `cmd_report`, accept `--json`:
   `calibctl report --json` prints `{"open":N,"done":N,"total":N}` with the keys
   in exactly that order, built with `printf`. Take the counts from the existing
   `report__count_status` helpers (which read through `store_rows`), so nothing
   under `lib/` changes for this item. The JSON carries the three counts only.
   An unrecognised `report` option exits 2 through `die_usage`, like the other
   commands. The help text for the command becomes `report [--json]`. Plain
   `calibctl report` output is unchanged. Add a new `tests/case-report-json.sh`
   covering an empty ledger, a partial ledger and the exit-2 case.
3. **Documentation in `docs/`.** In `docs/architecture.md`, extend the "The
   report" section so its list of what the report prints includes the
   completion rate (done ÷ total, rounded, `0%` on an empty ledger) and
   describes the `--json` form. In `docs/usage.md`, extend the "Reporting"
   section with a `calibctl report --json` example.

## Acceptance

### A1: A partial ledger prints its completion rate

- **Given:** a ledger with four tasks, one of them done
- **When:** `bash bin/calibctl report` is run
- **Expected:** the line `completion  25%` stands directly below the line
  `total      4`, with the same label/value alignment as the counts above it

### A2: The rate is rounded to the nearest whole number

- **Given:** a ledger with three tasks, two of them done
- **When:** `bash bin/calibctl report` is run
- **Expected:** the completion line reads `completion  67%`

### A3: An empty ledger prints `0%`

- **Given:** an empty ledger
- **When:** `bash bin/calibctl report` is run
- **Expected:** it prints `completion   0%` below `total`, and does not divide
  by zero

### A4: A fully-completed ledger prints `100%`

- **Given:** a ledger in which every task is done
- **When:** `bash bin/calibctl report` is run
- **Expected:** the completion line shows `100%`

### A5: Every existing line of the report stays exactly as it is

- **Given:** a ledger with open and done tasks of several priorities
- **When:** `bash bin/calibctl report` is run, without `--json`
- **Expected:** the counts, the `by priority` block and the `oldest open` line
  are printed exactly as before; the completion line is the only addition

### A6: `report --json` prints the three counts

- **Given:** a ledger with four tasks, one of them done
- **When:** `bash bin/calibctl report --json` is run
- **Expected:** it prints `{"open":3,"done":1,"total":4}`: the keys in exactly
  that order, the three counts only

### A7: `report --json` on an empty ledger

- **Given:** an empty ledger
- **When:** `bash bin/calibctl report --json` is run
- **Expected:** it prints `{"open":0,"done":0,"total":0}`

### A8: An unrecognised `report` option is a usage error

- **Given:** any ledger
- **When:** `bash bin/calibctl report` is run with an option it does not
  recognise
- **Expected:** it exits 2 with a usage error, like the other commands

### A9: The help text shows the option

- **Given:** the CLI
- **When:** `bash bin/calibctl help` is run
- **Expected:** the help text for the command is `report [--json]`

### A10 (review): How the numbers are made

- **Given:** the diff of `lib/report.sh` and `bin/calibctl`
- **When:** the reviewer reads `report_render` and `cmd_report`
- **Expected:** the arithmetic is in bash, without `bc`, `python` or `jq`; the
  JSON is built with `printf` from the counts of the existing
  `report__count_status` helpers; and nothing under `lib/` changed for the
  JSON form

### A11 (review): `docs/architecture.md` covers both

- **Given:** the "The report" section of `docs/architecture.md`
- **When:** the reviewer reads its list of what the report prints
- **Expected:** the list includes the completion rate (done ÷ total, rounded,
  `0%` on an empty ledger), and the section describes the `--json` form

### A12 (review): `docs/usage.md` shows the JSON form

- **Given:** the "Reporting" section of `docs/usage.md`
- **When:** the reviewer looks for the JSON form
- **Expected:** it has a `calibctl report --json` example

## Affected areas

- `lib/report.sh` — deliverable 1
- `tests/case-report.sh` — deliverable 1
- `bin/calibctl` — deliverable 2
- `tests/case-report-json.sh` — deliverable 2
- `docs/architecture.md` — deliverable 3
- `docs/usage.md` — deliverable 3

## Notes

Keep the arithmetic in bash — no `bc`, no `python`, no `jq`. The tool has no
dependencies beyond coreutils today and that is worth preserving.

`calibctl list` and the store are untouched by this issue; every number the
report prints is read through `store_rows`, so neither the percentage nor the
JSON can disagree with `list` as long as they are derived the same way.

Six files change, across three directories, two per deliverable.
