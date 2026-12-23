## Context

Issues filed with `<!-- pipeline:path-hint=D -->` (e.g. #1653, #1654, #1657, #1662) had the hint silently ignored: the classify hint parser accepts only `A-C`. Seen across campaign 3; the fold-wave issue #1699 had its D hint removed by hand for the same reason.

## Scope

- Either accept `D` in the hint parser (and route through the PATH D auto-flip), or have create-issues/the campaign filer refuse to emit `path-hint=D`. Pick one and make the two sides agree.
- Add a test that feeds `path-hint=D` through the parser.

## Acceptance

### A1: A `path-hint=D` on a filed issue is no longer silently ignored

- **Given:** an issue body that carries `<!-- pipeline:path-hint=D -->`, and the create-issues and campaign filing templates as they stand after the fix
- **When:** the `hint` subcommand of `scripts/plan-issue-classify.sh` parses that body
- **Expected:** one of the two, chosen once: the parser accepts `D` and the issue is routed through the PATH D auto-flip; or the parser does not accept `D` and create-issues and the campaign filer refuse to emit `path-hint=D`.

### A2 (review): The filing side and the parser agree

- **Given:** the create-issues and campaign filing templates that emit the `path-hint` marker, and the `hint` subcommand of `scripts/plan-issue-classify.sh`
- **When:** the reviewer compares the letters the templates may emit with the letters the parser accepts
- **Expected:** the two sides agree on `D`: either both take it, or the filing side refuses to emit it and the parser does not accept it.

### A3: A test feeds `path-hint=D` through the parser

- **Given:** the project's tests after the fix
- **When:** the test that passes a body with `path-hint=D` to the hint parser runs
- **Expected:** it passes, and it asserts the behaviour chosen in A1.

## Affected areas

- `scripts/plan-issue-classify.sh` (`hint` subcommand)
- `skills/create-issues/SKILL.md` (create-issues filing template that emits the marker)
- `skills/fullsend/references/campaign-mode.md` (campaign filing template that emits the marker)

## Notes

- The issue leaves the choice between the two fixes open: pick one and make the two sides agree.
- As filed, the issue carried the advisory marker below.

<!-- pipeline:path-hint=B -->
