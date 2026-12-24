# Results of the simulation suite

One pair of files for each run of `dev/sim/run.sh`: `<UTC date>T<time>Z-<tier>-<arm>.txt` with the
graded lines, and beside it the `.log` with what the session and the reference tests printed. The
driver writes them and nobody edits them. How to read them, and how to compare two arms, is in
[dev/sim/README.md](../../../dev/sim/README.md#reading-a-result).

`2026-12-24-core-baselines-regraded-2da1d1d1.txt` is the one file made by hand: the six `core` runs of
2026-12-23 and 2026-12-24, with every merged commit graded again by the reference tests of 2da1d1d1.
To compare passes across those two days, use its grades and not the ones in the pairs.
