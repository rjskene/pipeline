## Context

More and more scripts call `calibctl`. What they need to know about its exit
status is spread over the usage guide, and people get it wrong: a script that
stops on every status but 0 also stops when `list` finds nothing.

## Scope

- Add one page for people who call `calibctl` from a script.
- Explain how to tell "nothing found" from an error, with an example.
- Say that a status always fits in one byte, once there is a test for it.

## Acceptance

### A1 (review): The page explains the exit status to script authors

- **Given:** the new page
- **When:** a reviewer compares it with the exit codes in `bin/calibctl`
- **Expected:** it lists every code with its meaning, has an example that treats
  status 1 of `list` as "nothing found" and not as an error, and says that a
  status fits in one byte

## Affected areas

- `docs/scripting.md`

## Notes

- Blocked by #{{issue:11-acceptance-blocked}}
