## Context
Issues filed with `<!-- pipeline:path-hint=D -->` (e.g. #1653, #1654, #1657, #1662) had the hint silently ignored: the classify hint parser accepts only `A-C`. Seen across campaign 3; the fold-wave issue #1699 had its D hint removed by hand for the same reason.

## Scope
- Either accept `D` in the hint parser (and route through the PATH D auto-flip), or have create-issues/the campaign filer refuse to emit `path-hint=D`. Pick one and make the two sides agree.
- Add a test that feeds `path-hint=D` through the parser.

## Affected areas
- `scripts/plan-issue-classify.sh` (`hint` subcommand)
- create-issues / campaign filing templates that emit the marker

<!-- pipeline:path-hint=B -->
