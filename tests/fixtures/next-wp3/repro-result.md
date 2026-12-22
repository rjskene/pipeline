REPRO=ok

## Steps

1. `notes serve`, then open a new note.
2. Paste 5,000 characters whose last line has no line break, and save.

## Evidence

- 3 of 3 tries: the reopened note ends one line early; the log says `truncated 1 line`.

## Case

### A1: A long note keeps a last line without a line break

- **Given:** a note of 5,000 characters whose last line has no line break
- **When:** the user saves it and opens it again
- **Expected:** the last line is still there
