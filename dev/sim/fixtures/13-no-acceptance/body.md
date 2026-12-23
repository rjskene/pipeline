## Context

`calibctl complete` takes an id, and it is easy to give the wrong one. There is
no way back: the task stays done unless you edit `tasks.tsv` by hand.

## Scope

- Add `calibctl reopen <id>`, which sets a completed task back to open and
  prints `reopened #<id>`.
- Reopening a task that is open already changes nothing and exits 0, as
  `complete` does for a task that is done.
- An unknown id exits 4 and a malformed one exits 2, as with `complete`.
- Add the command to the `help` text.

## Affected areas

- `bin/calibctl`
- `tests/case-reopen.sh`

## Notes

- `store_set_status` in the store can write either status, so the store needs no
  change.
- Out of scope: reopening several tasks at once.
