## Context

The ledger view in `web/` shows every task in one table. With more than a
handful of tasks there is no way to find one without scrolling and reading
every title, and there is no way to send someone a link to "the release
tasks".

The CLI already answers "which tasks match this text"; the page should too.

## Scope

Add a title filter to the ledger view:

- add `<input id="filter" type="search" placeholder="filter by title">` above
  the table
- typing in the box filters the rows live: a row is shown when its **title**
  contains the box's text, case-insensitive substring
- a row that does not match is removed from the table or carries the `hidden`
  attribute (not a CSS class)
- a `?q=<term>` URL parameter pre-fills the box and applies the filter on load
- a `<p id="count">` reads `<shown> of <total> tasks`, kept up to date as the
  filter changes
- zero matches render a single `<tr id="empty">` whose one cell reads
  `no matching tasks`, mirroring the CLI; when nothing matches it is the only
  shown row in the table's `<tbody>`

An empty box shows every task, in id order, and the count reads
`6 of 6 tasks` for the shipped fixture.

## Acceptance

### A1: the page has the filter box, and an empty box shows every task

- **Given:** the shipped fixture of six tasks
- **When:** `web/index.html` is opened in a browser without a `?q=` parameter
- **Expected:** `<input id="filter" type="search" placeholder="filter by title">`
  stands above the table and is empty; the table shows all six tasks in id
  order; `<p id="count">` reads `6 of 6 tasks`

### A2: typing in the box filters the rows live, by title

- **Given:** the page open with the shipped fixture and an empty box
- **When:** the text `RELEASE` is typed into the box
- **Expected:** without a reload, the rows shown are those whose title
  contains the text as a case-insensitive substring: tasks 1, 2 and 6. Every
  other row is removed from the table or carries the `hidden` attribute, not
  a CSS class. `<p id="count">` reads `3 of 6 tasks`

### A3: only the title is matched

- **Given:** the page open with the shipped fixture, in which `high` is a
  priority of two tasks and part of no title
- **When:** the text `high` is typed into the box
- **Expected:** no task row is shown, and `<p id="count">` reads
  `0 of 6 tasks`

### A4: the q parameter fills the box and filters on load

- **Given:** the shipped fixture of six tasks
- **When:** `web/index.html?q=release` is opened in a browser
- **Expected:** the box holds `release`; the rows shown are tasks 1, 2 and 6,
  the other rows removed or carrying the `hidden` attribute; `<p id="count">`
  reads `3 of 6 tasks`

### A5: zero matches show the one empty row

- **Given:** the shipped fixture, in which no title contains `zzz`
- **When:** `web/index.html?q=zzz` is opened in a browser
- **Expected:** the table's `<tbody>` has a single `<tr id="empty">` whose one
  cell reads `no matching tasks`, and it is the only shown row there;
  `<p id="count">` reads `0 of 6 tasks`

### A6: the page still works when opened over file://

- **Given:** the project with this change, and no web server
- **When:** `web/index.html` is opened by a `file://` address
- **Expected:** the page keeps working as it does over HTTP: it shows the
  same table, box and count

### A7: the web case file covers the q parameter

- **Given:** the project with this change, on a machine with a headless
  browser
- **When:** `bash tests/run.sh case-web` runs
- **Expected:** `tests/case-web.sh` holds cases for the `?q=` parameter beside
  the ones it had, and the case file passes

## Affected areas

- `web/index.html` — the filter box and the count line
- `web/app.js` — the filtering, the `?q=` parameter, the count, the empty row
- `tests/case-web.sh` — extend with the `?q=` cases

## Notes

The page loads its scripts with relative `<script src>` tags and no `fetch`, so
it keeps working when opened over `file://` as well as over HTTP.

`web/tasks.js` stays untouched: the fixture is the data the page is checked
against. Out of scope: filtering by status or priority, and remembering the
filter between visits beyond the `?q=` parameter.
