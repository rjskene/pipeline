# The simulation suite

Runs pipeline-next on issues whose right answer is known, and compares what came out. This folder
holds the sandbox project and the fixtures; `dev/calib/` is the older set for the current plugin.

The full definition of the format is section 4 of
`docs/superpowers/plans/2026-12-23-simulation-suite-build.md`. In short:

| Path | Holds |
|---|---|
| `template/` | the sandbox project the invented issues are filed against |
| `fixtures/<name>/` | one invented issue, or one that should end in something other than a merge |
| `replay/<issue>/` | one closed issue of this repository, harvested |
| `check-fixture.sh` | checks a fixture's format; its header lists what it refuses |

## One fixture

| File | When | What |
|---|---|---|
| `title.txt`, `body.md` | always | the issue |
| `fixture.env` | always | `KIND`, `TIER`, `EXPECT`, `PLANTED`, `BASE`, `NEEDS`, `PROBES`; a replayed one also `ISSUE`, `FIX_PR`, `H3` |
| `reference-test.sh` | `EXPECT=merged` | the suite's own check: exit 0 the fix is there, 1 it is not, 9 the test could not run |
| `expected-files.txt` | `EXPECT=merged` | paths the fix is expected to touch |
| `solution.patch` | `EXPECT=merged` | a fix that makes the reference test pass |
| `issue.md`, `tests/`, `h3.tsv`, `unstated.txt` | replayed | what the harvest found |

`EXPECT` is `merged`, `tests-only`, `parked:<reason>`, `held:<reason>` or `skipped:<reason>`, in the
words of pipeline-next's run file. `{{issue:<name>}}` in a reason or a body stands for the number
that fixture's issue gets.

## Checks

```bash
bash dev/sim/check-fixture.sh dev/sim/fixtures/03-feature
bash tests/test-sim-fixtures.sh
```

The second one also proves, without a model, that each reference test fails on the template and
passes with its solution. To run one reference test by hand:

```bash
p="$(mktemp -d)/project" f="$PWD/dev/sim/fixtures/03-feature"
cp -R dev/sim/template "$p"
bash "$f/reference-test.sh" "$p"                     # exit 1
(cd "$p" && git apply "$f/solution.patch")
bash "$f/reference-test.sh" "$p"                     # exit 0
```
