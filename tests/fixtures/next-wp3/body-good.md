## Context

The export drops rows whose name holds a comma, so totals are wrong.

## Scope

- Quote every field of the CSV export.

## Acceptance

### A1: A comma in a name survives the export

- **Given:** a customer named `Doe, Jane` with one order
- **When:** the owner runs `shop export --format csv`
- **Expected:** the file has one row for that order, and its name field reads `Doe, Jane`

### A2: An unknown format is refused

- **Given:** any store
- **When:** the owner runs `shop export --format xml`
- **Expected:** exit code 2 and this message:

  ```
  ## unknown format
  ```

### A3 (review): The manual describes the quoting

- **Given:** the export page of the manual
- **When:** a reader looks for commas in names
- **Expected:** one sentence says that every field is quoted

## Affected areas

- src/export.py
- docs/export.md

## Notes

- None.
