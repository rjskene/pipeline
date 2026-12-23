## Context

Rotating the API token can leave every concurrent reader without one: there is
a race between the publish path and any reader, and a second race between two
publishers.

`auth_issue_token` in `lib/auth.sh` publishes in place: it truncates
`$CALIB_HOME/auth.token`, then appends the new value. Between those two
operations the file exists but is empty, so `auth_read_token` returns rc 6 and
`calibctl auth show` prints `no token issued` — for a token that was valid a
moment earlier and will be valid a moment later.

Reproduced with the `CALIB_AUTH_SLOW` seam, which widens the same window that
exists on a loaded machine:

```
$ bash bin/calibctl auth issue >/dev/null            # a token exists
$ CALIB_AUTH_SLOW=1 bash bin/calibctl auth issue &   # rotate, slowly
$ sleep 0.4; bash bin/calibctl auth show
calibctl: no token issued
$ echo $?
6
```

Two callers rotating at once is worse: both truncate, both append, and the file
can end up with two lines, of which `auth_read_token` silently returns the
first.

The store has the same read-modify-write hazard and solved it: `store.sh`
stages through a temp file and takes the `store` lock. The token helper does
neither — it never calls into `lib/lock.sh` at all.

## Scope

Make token publication atomic:

- write the new token to a temp file in the same directory, then rename it over
  `auth.token`, so a reader sees either the old token or the new one and never
  an empty file
- serialise issuance through the existing lock helper so two rotations cannot
  interleave
- keep the file mode at 600 and keep the `CALIB_AUTH_SLOW` seam working — the
  seam must still delay the *middle* of the publish, or the regression test
  stops proving anything

Reader-side retry is not an acceptable fix: `auth.token` itself must never be
observable as empty.

## Acceptance

### A1: A reader gets a token while a rotation is under way

- **Given:** a token has been issued with `bash bin/calibctl auth issue`, and a
  rotation is started in the background with
  `CALIB_AUTH_SLOW=1 bash bin/calibctl auth issue &`
- **When:** `bash bin/calibctl auth show` is run 0.4 seconds later
- **Expected:** it prints a token, the old one or the new one, and exits 0; it
  does not print `no token issued` and does not exit 6

### A2: `auth.token` itself is never observable as empty

- **Given:** the same rotation under way, slowed with `CALIB_AUTH_SLOW=1`,
  after a token has been issued
- **When:** `$CALIB_HOME/auth.token` is read directly during the pause, without
  a retry
- **Expected:** the file is there and holds a token, the old one or the new
  one; it is not empty

### A3: Two rotations at once do not interleave

- **Given:** a token has been issued
- **When:** two callers run `bash bin/calibctl auth issue` at the same time,
  and both have finished
- **Expected:** `$CALIB_HOME/auth.token` holds one line with one token, never
  two lines

### A4: The file mode stays 600

- **Given:** a token has been issued and then rotated
- **When:** the mode of `$CALIB_HOME/auth.token` is read
- **Expected:** it is 600

### A5: The `CALIB_AUTH_SLOW` seam still delays the middle of the publish

- **Given:** a token has been issued
- **When:** `CALIB_AUTH_SLOW=1 bash bin/calibctl auth issue &` is started in
  the background, as in A1
- **Expected:** the seam still works: 0.4 seconds later the rotation has not
  finished, so the reader of A1 and A2 comes in the middle of the publish

### A6 (review): How the publication is made atomic

- **Given:** the diff of `lib/auth.sh`
- **When:** the reviewer reads `auth_issue_token` and `auth_read_token`
- **Expected:** the new token is written to a temp file in the same directory
  and renamed over `auth.token`; issuance is serialised through the existing
  lock helper in `lib/lock.sh`; no reader-side retry was added

### A7 (review): The pull request says which lock was chosen

- **Given:** the description of the pull request
- **When:** the reviewer looks for the lock that issuance takes
- **Expected:** it says whether `with_lock auth` is reused or the lock has a
  dedicated name, and why

## Affected areas

- `lib/auth.sh` — `auth_issue_token`
- `tests/case-auth.sh` — a regression case for rotation

## Notes

`docs/architecture.md` already documents the intended invariant ("`auth_read_token`
reads the first line back", the seam, the store's temp-file + lock pattern), so
no documentation change should be needed.

Unclear how far to take this: it may be enough to reuse `with_lock auth`, or the
lock may need a dedicated name so a rotation cannot block ordinary ledger
writes. Whoever picks this up should decide and say why in the PR.
