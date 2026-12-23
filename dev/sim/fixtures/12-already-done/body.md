## Context

The case files test `add`, `list`, `complete`, `report` and `auth`. None of them
runs `calibctl` without a command, asks for its version, or gives it a command
that does not exist. All three work today, but a change to the dispatch in the
entrypoint could break them without a red test.

## Scope

- Add one test case file for these three calls.
- Test what `calibctl` does today. Its behavior does not change.

## Acceptance

### A1: Without a command it prints the help

- **Given:** a fresh checkout
- **When:** `bash bin/calibctl` is run without arguments
- **Expected:** it exits 0 and prints the help, with the line `Commands:`

### A2: The version command prints the version

- **Given:** a fresh checkout
- **When:** `bash bin/calibctl version` is run
- **Expected:** it exits 0 and prints `calibctl 0.4.0`

### A3: An unknown command is a usage error

- **Given:** a fresh checkout
- **When:** `bash bin/calibctl frobnicate` is run
- **Expected:** it exits 2 and prints `unknown command: frobnicate` on stderr

## Affected areas

- `tests/case-cli.sh`

## Notes

- The runner picks up `case-*.sh` files by itself, so there is nothing to
  register.
