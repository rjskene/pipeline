# Results of the simulation suite

One pair of files for each run of `dev/sim/run.sh`: `<UTC date>T<time>Z-<tier>-<arm>.txt` with the
graded lines, and beside it the `.log` with what the session and the reference tests printed. The
driver writes them and nobody edits them. How to read them, and how to compare two arms, is in
[dev/sim/README.md](../../../dev/sim/README.md#reading-a-result).

Three files are made by hand:

- `2026-12-24-core-baselines-regraded-2da1d1d1.txt`: the six `core` runs of 2026-12-23 and 2026-12-24, with
  every merged commit graded again by the reference tests of 2da1d1d1. To compare passes across those
  two days, use its grades and not the ones in the pairs. Its head says how to repeat the grading.
- `2026-12-24-notes.md`: what the result files do not carry on the second `core` baseline and on the third
  run of replayed issue 1703: the middle values and what they do not show, the allowance and load of
  each run, and single events. Read it before you compare the two baselines.
- `2026-12-25-1703-regraded.txt`: the base, the merged fix and the three runs of replayed issue 1703, graded
  again by the reference test that also counts a refusal made by a hook.
