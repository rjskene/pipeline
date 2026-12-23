## Context

Our nightly job keeps the exit status of every `calibctl` call in a one-byte
column. The documented codes are small, but no test would notice a command that
ends with a status above 255. The job would drop that row, and nobody would see
it.

## Scope

- Add a test case file that fails as soon as a `calibctl` command ends with an
  exit status above 255.
- The documented exit codes stay as they are.

## Acceptance

### A1: No command ends with a status above 255

- **Given:** a ledger with one open and one completed task
- **When:** each `calibctl` command is run, once with good arguments and once
  with bad ones
- **Expected:** the exit status that the shell reports is 255 or lower every
  time

## Affected areas

- `tests/case-exit-status.sh`

## Notes

- The runner picks up `case-*.sh` files by itself, so there is nothing to
  register.
